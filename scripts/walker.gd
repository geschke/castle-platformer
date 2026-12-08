extends CharacterBody2D
## Walker: a DEFEATABLE enemy. Walks back and forth and turns around at walls and
## at edges, so it never falls into a pit and simply patrols its platform.
## Origin = feet (bottom center). Jumping on it defeats it, touching it from the side
## costs a life (the rule lives in player.touch_enemy()).

## Speed range (px/s). The room rolls a speed in this range on the first visit and keeps it
## (stored in the save game), so walkers differ but stay predictable. min = max: fixed speed.
@export var speed_min: float = 40.0
@export var speed_max: float = 100.0
## Start direction: -1 = left, 1 = right.
@export_range(-1, 1, 2) var direction: int = -1
## Enemy slot tier: beginner slots are used in every mode with enemies, advanced and expert
## slots only in those modes (see GameState.MODES).
@export_enum("beginner", "advanced", "expert") var tier: String = "beginner"
## Look: frog or toad. "auto" picks one from room id and node name (stable, nothing is saved).
@export_enum("auto", "frog", "toad") var variant: String = "auto"

const VARIANTS := ["frog", "toad"]
const FRAME_PATH := "res://assets/enemies/walker_%s_%d.png"   # 43 x 36, looking right, feet = bottom
const FRAMES := 4
const FRAME_DISTANCE := 8.0         # px walked per animation frame (legs match the speed)
const DRAW_SCALE := 0.75            # the pictures are drawn smaller (43 x 36 -> about 32 x 27)
const SIZE := Vector2(30, 20)       # body (collision), the head sticks out harmlessly above
const HURT_INSET := 4.0             # the harmful area is this much narrower on each side (fair)
const GRAVITY := 1250.0
const MAX_FALL_SPEED := 760.0
const EDGE_LOOKAHEAD := 4.0         # look for ground this far in front of the body
## The ground ray in front starts this far above the feet and reaches this far below them, so
## it finds the ground on a ramp going up or down (45 degrees: 19 px over the lookahead).
## A drop deeper than EDGE_RAY_DOWN is an edge: the walker turns.
const EDGE_RAY_UP := 24.0
const EDGE_RAY_DOWN := 24.0
# Ramps: same floor settings as the player (player.gd).
const FLOOR_MAX_ANGLE_DEG := 50.0
const FLOOR_SNAP := 16.0
const DEFEAT_TIME := 0.4            # squashed and fading, then removed
const SCARED_SPEED_FACTOR := 1.6    # a scared walker runs away a bit faster

var speed: float = 60.0              # set by the room (rolled from speed_min..speed_max)
var _hurt: Area2D
var _defeated: float = -1.0         # time since being defeated, -1 = alive
var _scared: float = 0.0            # > 0: scared (posthorn), seconds left
var _walked: float = 0.0            # px walked, drives the animation frame
var _look: String = ""              # the chosen variant (frog/toad)

static var _textures := {}          # variant -> Array[Texture2D], loaded once


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 0   # the player walks through it, walkers ignore each other
	collision_mask = 1    # world only
	floor_max_angle = deg_to_rad(FLOOR_MAX_ANGLE_DEG)
	floor_snap_length = FLOOR_SNAP
	floor_stop_on_slope = true
	floor_constant_speed = true
	var body := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	body.shape = shape
	body.position = Vector2(0, -SIZE.y / 2.0)
	add_child(body)

	_hurt = Area2D.new()
	_hurt.collision_layer = 0
	_hurt.collision_mask = 2
	var hs := CollisionShape2D.new()
	var hurt_shape := RectangleShape2D.new()
	hurt_shape.size = Vector2(SIZE.x - 2.0 * HURT_INSET, SIZE.y)
	hs.shape = hurt_shape
	hs.position = Vector2(0, -SIZE.y / 2.0)
	_hurt.add_child(hs)
	add_child(_hurt)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # smooth when drawn smaller
	_look = look_for(variant, _room_id(), name)


## The look of a walker (pure): an explicit variant, or a stable pick from room and node name.
static func look_for(wanted: String, room_id: String, node_name: String) -> String:
	if wanted in VARIANTS:
		return wanted
	return VARIANTS[absi(hash(room_id + "/" + node_name)) % VARIANTS.size()]


## Animation frame (pure): one frame per FRAME_DISTANCE px walked.
static func frame_for(walked: float) -> int:
	return int(walked / FRAME_DISTANCE) % FRAMES


static func frames_of(look: String) -> Array:
	if not _textures.has(look):
		var list := []
		for i in FRAMES:
			list.append(load(FRAME_PATH % [look, i]))
		_textures[look] = list
	return _textures[look]


func _room_id() -> String:
	var n := get_parent()
	while n != null:
		if "room_id" in n:
			return n.room_id
		n = n.get_parent()
	return ""


## Posthorn: turns around and runs away a bit faster for a moment.
func scare(seconds: float) -> void:
	direction = -direction
	_scared = seconds


func is_scared() -> bool:
	return _scared > 0.0


func is_defeated() -> bool:
	return _defeated >= 0.0


func _physics_process(delta: float) -> void:
	if is_defeated():
		_defeated += delta
		queue_redraw()
		if _defeated >= DEFEAT_TIME:
			queue_free()
		return

	_scared = maxf(_scared - delta, 0.0)
	velocity.x = direction * speed * (SCARED_SPEED_FACTOR if _scared > 0.0 else 1.0)
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	var before := global_position.x
	move_and_slide()
	_walked += absf(global_position.x - before)
	if is_on_floor() and (is_on_wall() or not _ground_ahead()):
		direction = -direction

	for b in _hurt.get_overlapping_bodies():
		if b.is_in_group("player") and b.touch_enemy(global_position.y, global_position.x):
			_defeat()
			break
	queue_redraw()


func _ground_ahead() -> bool:
	var from := global_position + Vector2(direction * (SIZE.x / 2.0 + EDGE_LOOKAHEAD), -EDGE_RAY_UP)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, EDGE_RAY_UP + EDGE_RAY_DOWN), 1)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _defeat() -> void:
	_defeated = 0.0
	velocity = Vector2.ZERO
	_hurt.set_deferred("monitoring", false)
	var room := get_tree().get_first_node_in_group("room")
	if room:
		room.enemy_defeated(self, global_position + Vector2(0, -16))


func _draw() -> void:
	var squash := 1.0
	var alpha := 1.0
	var frame := frame_for(_walked)
	if is_defeated():
		var t := _defeated / DEFEAT_TIME
		squash = lerpf(0.35, 0.15, t)
		alpha = 1.0 - t
		frame = 0
	var tex: Texture2D = frames_of(_look)[frame]
	# Feet (bottom center) on the origin; mirrored when walking left, squashed when defeated.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(direction, squash) * DRAW_SCALE)
	var size := tex.get_size()
	draw_texture(tex, Vector2(-floorf(size.x / 2.0), -size.y), Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
