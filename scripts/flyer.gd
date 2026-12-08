extends Node2D
## Flyer: a DEFEATABLE enemy (moth or hornet). Flies back and forth on a fixed line between its start
## and start + travel, with an optional wait at both ends. The position is computed
## from time alone, so the movement is fully predictable (like the spider).
## Origin = start position (body center). No gravity, no collision with the world.
## Jumping on it defeats it, any other touch costs a life (player.touch_enemy()).

## Path from the start point, e.g. (320, 0) horizontal, (0, 200) vertical.
@export var travel: Vector2 = Vector2(256, 0)
@export var speed: float = 90.0
## Pause at each end (seconds).
@export var wait: float = 0.0
## Start offset in seconds.
@export var phase: float = 0.0
## Look. "auto" picks one from room id and node name (stable, nothing is saved).
## Enemy slot tier: beginner slots are used in every mode with enemies, advanced and expert
## slots only in those modes (see GameState.MODES).
@export_enum("beginner", "advanced", "expert") var tier: String = "beginner"
@export_enum("auto", "moth_jagged", "moth_cave", "hornet") var variant: String = "auto"

const BODY_SIZE := Vector2(26, 16)  # harmful area (the wings are drawn wider but harmless)
const DEFEAT_TIME := 0.4
const VARIANTS := ["moth_jagged", "moth_cave", "hornet"]
## 4 frames (wings up, middle, down, middle), drawn from the _2x files at half size.
## Looking right; the body center (thorax) is at ANCHOR px of the 48 x 44 picture.
const FRAME_PATH := "res://assets/enemies/flyer_%s_%d_2x.png"
const FRAMES := 4
const ANCHOR := Vector2(26, 26)
const DRAW_SCALE := 1.0             # size on screen (1.0 = 48 x 44 px)
const FRAME_RATE := {"moth_jagged": 10.0, "moth_cave": 10.0, "hornet": 14.0}  # wing beats per second
const DEFEAT_FRAME := 2

static var _textures := {}          # variant -> Array (empty when the pictures are missing)

var _time: float = 0.0
var _scared: float = 0.0   # > 0: scared (posthorn), flies its path backwards
var _body: Area2D
var _defeated: float = -1.0
var _facing: float = 1.0
var _look: String = ""


func _ready() -> void:
	add_to_group("enemy")
	_body = Area2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 2
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = BODY_SIZE
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)
	_body.position = offset_at(0.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_look = look_for(variant, _room_id(), name)


## The look of a flyer (pure): an explicit variant, or a stable pick from room and node name.
static func look_for(wanted: String, room_id: String, node_name: String) -> String:
	if wanted in VARIANTS:
		return wanted
	return VARIANTS[absi(hash(room_id + "/" + node_name)) % VARIANTS.size()]


## Wing frame at time t (pure); the clock may run backwards (posthorn).
static func frame_for(look: String, t: float, start_phase: float) -> int:
	return posmod(int(floorf(t * FRAME_RATE.get(look, 10.0) + start_phase)), FRAMES)


## The frames of a look, loaded once; empty if a picture is missing (then the old ball is drawn).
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


## Posthorn: flies its path backwards for a moment (turns away).
func scare(seconds: float) -> void:
	_scared = seconds


func is_scared() -> bool:
	return _scared > 0.0


func is_defeated() -> bool:
	return _defeated >= 0.0


func cycle_time() -> float:
	return 2.0 * (travel.length() / speed + wait)


## Body center relative to the start point at time t (pure: depends only on the exports).
func offset_at(t: float) -> Vector2:
	var leg := travel.length() / speed
	if leg <= 0.0:
		return Vector2.ZERO
	var c := fposmod(t + phase, cycle_time())  # fposmod: also for a clock running backwards
	if c < leg:
		return travel * (c / leg)
	c -= leg
	if c < wait:
		return travel
	c -= wait
	if c < leg:
		return travel * (1.0 - c / leg)
	return Vector2.ZERO


func bottom_y() -> float:
	return _body.global_position.y + BODY_SIZE.y / 2.0


func _physics_process(delta: float) -> void:
	if is_defeated():
		_defeated += delta
		queue_redraw()
		if _defeated >= DEFEAT_TIME:
			queue_free()
		return
	_scared = maxf(_scared - delta, 0.0)
	_time += -delta if _scared > 0.0 else delta  # scared: back along its path
	var old := _body.position
	_body.position = offset_at(_time)
	if absf(_body.position.x - old.x) > 0.01:
		_facing = signf(_body.position.x - old.x)
	for b in _body.get_overlapping_bodies():
		if b.is_in_group("player") and b.touch_enemy(bottom_y(), _body.global_position.x):
			_defeat()
			break
	queue_redraw()


func _defeat() -> void:
	_defeated = 0.0
	_body.set_deferred("monitoring", false)
	var room := get_tree().get_first_node_in_group("room")
	if room:
		room.enemy_defeated(self, _body.global_position)


func _draw() -> void:
	var frames := frames_of(_look)
	if frames.is_empty():
		_draw_ball()
		return
	var alpha := 1.0
	var squash := 1.0
	var frame := frame_for(_look, _time, phase)
	if is_defeated():
		var t := _defeated / DEFEAT_TIME
		alpha = 1.0 - t
		squash = lerpf(0.4, 0.15, t)
		frame = DEFEAT_FRAME
	# _2x picture at half size, thorax on the body center, mirrored when flying left.
	draw_set_transform(_body.position, 0.0, Vector2(_facing, squash) * 0.5 * DRAW_SCALE)
	draw_texture(frames[frame], -ANCHOR * 2.0, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Fallback without pictures: the old drawn ball with wings.
func _draw_ball() -> void:
	var c := _body.position
	var alpha := 1.0
	var squash := 1.0
	var flap := sin(Time.get_ticks_msec() / 70.0)
	if is_defeated():
		var t := _defeated / DEFEAT_TIME
		alpha = 1.0 - t
		squash = lerpf(0.4, 0.15, t)
		flap = 0.0
	var wing := Color(0.52, 0.42, 0.58, alpha)
	for side in [-1.0, 1.0]:
		var tip := c + Vector2(side * 22.0, -8.0 * flap * squash)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(side * 6.0, -4.0 * squash), tip, c + Vector2(side * 14.0, 4.0 * squash),
			c + Vector2(side * 6.0, 4.0 * squash)]), wing)
	draw_set_transform(c, 0.0, Vector2(1.0, squash))
	draw_circle(Vector2.ZERO, 9.0, Color(0.64, 0.50, 0.70, alpha))
	draw_set_transform(Vector2.ZERO)
	if not is_defeated():
		draw_circle(c + Vector2(_facing * 4.0 - 2.5, -2.0), 1.8, Color(1.0, 0.4, 0.3))
		draw_circle(c + Vector2(_facing * 4.0 + 2.5, -2.0), 1.8, Color(1.0, 0.4, 0.3))
