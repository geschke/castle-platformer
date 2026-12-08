extends Node2D
## Spider on a thread: a FIXED enemy, cannot be defeated, you dodge it by timing.
## Origin = anchor point at the ceiling. Cycle: wait at the top, drop, wait at the
## bottom, climb back up. The position is computed from time alone. Within one cycle the
## movement is predictable; the speed may change up to twice per cycle (slow, then fast ...)
## and differs from cycle to cycle, the cycle time stays the same. Only the body hurts,
## the thread is harmless.

## How far the spider drops (px).
@export var drop: float = 240.0
@export var wait_top: float = 2.0
@export var wait_bottom: float = 1.0
## Speed while dropping and climbing (px/s).
@export var speed: float = 260.0
## Start phase in seconds. -1 = automatic (spiders in a room get spread phases).
@export var phase: float = -1.0
## true: the same speed all the way, as before (puzzle rooms, tests).
@export var steady: bool = false
## Look. "auto" picks one from room id and node name (stable, nothing is saved).
## Enemy slot tier: beginner slots are used in every mode with enemies, advanced and expert
## slots only in those modes (see GameState.MODES).
@export_enum("beginner", "advanced", "expert") var tier: String = "beginner"
@export_enum("auto", "cross", "widow", "cave") var variant: String = "auto"

## Body hangs this far below the anchor when at the top (the picture reaches 28 px above the
## body center, so it never pokes into the ceiling).
const TOP_OFFSET := 28.0
const BODY_RADIUS := 14.0
const VARIANTS := ["cross", "widow", "cave"]
## 4 frames (legs wriggling), front view, not mirrored; drawn from the _2x files at half size.
## The body center is at ANCHOR px of the 56 x 50 picture, the thread ends at THREAD_END.
const FRAME_PATH := "res://assets/enemies/spider_%s_%d_2x.png"
const FRAMES := 4
const ANCHOR := Vector2(28, 28)
const THREAD_END := Vector2(28, 9)
const FRAME_RATE := 8.0     # frames per second
const THREAD_COLOR := Color(0.85, 0.85, 0.9, 0.6)

static var _textures := {}  # variant -> Array (empty when the pictures are missing)
## Speed profile per cycle: the path down and up (0..2) in 1 to 3 sections with these factors.
const SPEED_FACTORS := [0.6, 1.0, 1.5]
const CHANGE_WEIGHTS := [2, 3, 3]   # how often 0, 1 or 2 speed changes are drawn
const MIN_SECTION := 0.3            # shortest section (share of the path down)
const MIN_SPEED := 0.5              # real speed limits after normalising (x speed)
const MAX_SPEED := 1.6
const SCARE_LIFT := 0.6        # posthorn: pulls itself up this share of its current drop
const SCARE_LIFT_TIME := 0.25  # seconds to pull up (and to come back)

var _time: float = 0.0
var _scared: float = 0.0   # > 0: scared (posthorn), seconds left
var _last_progress: float = -1.0  # for the drop sound (-1: not known yet, no sound on entry)
var _lift: float = 0.0     # 0..1, how far it has pulled itself up
var _body: Area2D
var _look: String = ""
var _seed: int = 0                 # set once in _ready(); tests may set it
var _profile_cycle: int = -1
var _profile: Array = []


func _ready() -> void:
	add_to_group("enemy")
	_body = Area2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = BODY_RADIUS
	var cs := CollisionShape2D.new()
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_look = look_for(variant, _room_id(), name)
	_seed = randi()
	_update_body()


## The look of a spider (pure): an explicit variant, or a stable pick from room and node name.
static func look_for(wanted: String, room_id: String, node_name: String) -> String:
	if wanted in VARIANTS:
		return wanted
	return VARIANTS[absi(hash(room_id + "/" + node_name)) % VARIANTS.size()]


## Leg frame at time t (pure); the start phase shifts it, so spiders don't wriggle in step.
static func frame_for(t: float, start_phase: float) -> int:
	return posmod(int(floorf(t * FRAME_RATE + start_phase * 3.0)), FRAMES)


## The frames of a look, loaded once; empty if a picture is missing (then it is drawn by hand).
static func frames_of(look: String) -> Array:
	if not _textures.has(look):
		var list := []
		for i in FRAMES:
			var path := FRAME_PATH % [look, i]
			if not ResourceLoader.exists(path):
				list = []
				break
			list.append(load(path))
		_textures[look] = list
	return _textures[look]


func _room_id() -> String:
	var n := get_parent()
	while n != null:
		if "room_id" in n:
			return n.room_id
		n = n.get_parent()
	return ""


## A fixed enemy: it never comes toward Arnold (room.gd lets it hang closer to an entry).
func is_fixed() -> bool:
	return true


func cycle_time() -> float:
	return wait_top + wait_bottom + 2.0 * drop / speed


func set_auto_phase(index: int, count: int) -> void:
	phase = cycle_time() * index / count


## 0 = at the top, 1 = at the bottom.
func progress() -> float:
	var total := _time + maxf(phase, 0.0)
	var t := fposmod(total, cycle_time())
	if t < wait_top:
		return 0.0
	var profile := _profile_for(floori(total / cycle_time()))
	var moving := 2.0 * drop / speed
	var m := (t - wait_top) / moving        # share of the moving time
	var bottom := time_share(profile, 1.0)  # share of the moving time spent going down
	if m >= bottom:
		m = maxf(bottom, m - wait_bottom / moving)  # waiting at the bottom
	var way := path_at(profile, minf(m, 1.0))
	return way if way <= 1.0 else 2.0 - way


func _profile_for(cycle: int) -> Array:
	if steady:
		return [[2.0, 1.0]]
	if cycle != _profile_cycle:
		_profile_cycle = cycle
		_profile = make_profile(_seed, cycle)
	return _profile


## A speed profile for one cycle (pure, the same for the same seed and cycle): sections
## [length, factor] over the path 0..2 (down 0..1, up 1..2), 0 to 2 changes, neighbours
## differ. The factors are only relative: the moving time stays 2 * drop / speed, and the
## real speed stays within MIN_SPEED..MAX_SPEED.
static func make_profile(seed_value: int, cycle: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cycle])
	# The number of changes is drawn once (keeps the weights); only cuts and factors are redrawn.
	var roll := rng.randi_range(0, CHANGE_WEIGHTS[0] + CHANGE_WEIGHTS[1] + CHANGE_WEIGHTS[2] - 1)
	var changes := 0 if roll < CHANGE_WEIGHTS[0] else (1 if roll < CHANGE_WEIGHTS[0] + CHANGE_WEIGHTS[1] else 2)
	for attempt in 50:
		var cuts: Array = []
		for c in changes:
			cuts.append(rng.randf_range(MIN_SECTION, 2.0 - MIN_SECTION))
		cuts.sort()
		var edges: Array = [0.0] + cuts + [2.0]
		var ok := true
		for k in range(1, edges.size()):
			ok = ok and edges[k] - edges[k - 1] >= MIN_SECTION
		if not ok:
			continue
		var profile: Array = []
		var last := -1
		for k in range(1, edges.size()):
			var f := rng.randi_range(0, SPEED_FACTORS.size() - 1)
			while f == last:
				f = rng.randi_range(0, SPEED_FACTORS.size() - 1)
			last = f
			profile.append([edges[k] - edges[k - 1], SPEED_FACTORS[f]])
		if changes == 0:
			profile[0][1] = 1.0  # steady: the normal speed
		var scale := _moving_time(profile) / 2.0
		for section in profile:
			var real: float = section[1] * scale
			ok = ok and real >= MIN_SPEED - 0.0001 and real <= MAX_SPEED + 0.0001
		if ok:
			return profile
	return [[2.0, 1.0]]


## Time the profile needs for the whole path with factor 1 = 1 px per px.
static func _moving_time(profile: Array) -> float:
	var t := 0.0
	for section in profile:
		t += section[0] / section[1]
	return t


## The way (0..2) after the share u (0..1) of the moving time (pure).
static func path_at(profile: Array, u: float) -> float:
	var left := clampf(u, 0.0, 1.0) * _moving_time(profile)
	var way := 0.0
	for section in profile:
		var t: float = section[0] / section[1]
		if left <= t:
			return way + left * section[1]
		left -= t
		way += section[0]
	return 2.0


## Share of the moving time until the way w is reached (inverse of path_at).
static func time_share(profile: Array, w: float) -> float:
	var left := clampf(w, 0.0, 2.0)
	var t := 0.0
	for section in profile:
		if left <= section[0]:
			return (t + left / section[1]) / _moving_time(profile)
		left -= section[0]
		t += section[0] / section[1]
	return 1.0


## Posthorn: pulls itself up part of the way (SCARE_LIFT) for a moment.
func scare(seconds: float) -> void:
	_scared = seconds


func is_scared() -> bool:
	return _scared > 0.0


## Body center relative to the anchor.
func body_offset() -> Vector2:
	return Vector2(0, TOP_OFFSET + drop * progress() * (1.0 - SCARE_LIFT * _lift))


func _physics_process(delta: float) -> void:
	_time += delta
	var p := progress()
	if p > 0.0 and _last_progress == 0.0 and _scared <= 0.0:
		AudioManager.play_sfx("spider_drop")  # leaves the top
	_last_progress = p
	_scared = maxf(_scared - delta, 0.0)
	_lift = move_toward(_lift, 1.0 if _scared > 0.0 else 0.0, delta / SCARE_LIFT_TIME)
	_update_body()
	for b in _body.get_overlapping_bodies():
		if b.is_in_group("player"):
			b.hit_by_enemy(true, _body.global_position.x)  # a spider breaks the armor completely


func _update_body() -> void:
	_body.position = body_offset()
	queue_redraw()


func _draw() -> void:
	var frames := frames_of(_look)
	if frames.is_empty():
		_draw_by_hand()
		return
	var c := body_offset()
	# Thread from the anchor to the top of the abdomen, the picture over it (_2x at half size).
	draw_line(Vector2.ZERO, c + THREAD_END - ANCHOR, THREAD_COLOR, 1.5)
	draw_set_transform(c, 0.0, Vector2(0.5, 0.5))
	draw_texture(frames[frame_for(_time, maxf(phase, 0.0))], -ANCHOR * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Fallback without pictures: the old spider made of circles and lines.
func _draw_by_hand() -> void:
	var c := body_offset()
	draw_line(Vector2.ZERO, c, THREAD_COLOR, 1.5)
	var leg := Color(0.42, 0.30, 0.36)
	for side in [-1.0, 1.0]:
		for i in 4:
			var y := -6.0 + i * 4.0
			var knee := c + Vector2(side * 14.0, y - 6.0)
			draw_line(c + Vector2(side * 6.0, y * 0.5), knee, leg, 2.5)
			draw_line(knee, knee + Vector2(side * 5.0, 10.0), leg, 2.5)
	draw_circle(c, 11.0, Color(0.50, 0.32, 0.42))
	draw_circle(c + Vector2(0, -9), 7.0, Color(0.58, 0.38, 0.48))
	draw_circle(c + Vector2(-3, -10), 1.8, Color(1.0, 0.85, 0.3))
	draw_circle(c + Vector2(3, -10), 1.8, Color(1.0, 0.85, 0.3))
