extends Area2D
## Squirrel (a gag, not an enemy: not in the group "enemy", the posthorn ignores it).
## Origin = feet (bottom center). Sits in a corner; when Arnold comes close it runs away from
## him, fades out and is back at its place after RETURN_TIME. Touching it from the side does
## nothing. Jumping on it costs a life, armor or not ("You don't jump on squirrels."):
## player_hurt(false, "squirrel"), main.gd decides. Nothing is saved.

## Arnold closer than this (px) and it runs.
@export var flee_distance: float = 110.0
## How far it runs (px) before it disappears (or until a wall or an edge).
@export var flee_run: float = 160.0
## Where it looks while sitting: 1 = right, -1 = left (best: toward the room).
@export_range(-1, 1, 2) var facing: int = 1

const IDLE_PATH := "res://assets/props/squirrel_idle_%d_2x.png"   # 80 x 80 (40 x 40), feet = bottom
const RUN_PATH := "res://assets/props/squirrel_run_%d_2x.png"     # 96 x 64 (48 x 32), feet = bottom
const FRAMES := 4
const IDLE_RATE := 4.0          # frames per second
const RUN_RATE := 8.0
const RUN_SPEED := 150.0        # px/s
const FADE_TIME := 0.3          # fading out after running, fading in when it is back
const RETURN_TIME := 8.0        # seconds gone before it sits at its place again
const POOF_TIME := 0.4          # little dust cloud after being stepped on
const SIZE := Vector2(24, 20)   # touch area (body)
const WALL_LOOKAHEAD := 6.0     # px in front of the body: a wall or an edge stops the run

enum Mode { IDLE, RUN, FADE, GONE, POOF }

static var _textures := {}

var mode: Mode = Mode.IDLE
var _home: Vector2
var _dir: int = 1               # current look/run direction
var _time: float = 0.0          # time in the current mode
var _ran: float = 0.0           # px run in this escape


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	shape.position = Vector2(0, -SIZE.y / 2.0)
	add_child(shape)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Load the pictures here, not for the first time inside _draw().
	for i in FRAMES:
		texture(IDLE_PATH, i)
		texture(RUN_PATH, i)
	_home = position
	_dir = facing


static func texture(path: String, i: int) -> Texture2D:
	var p := path % i
	if not _textures.has(p):
		_textures[p] = load(p) if ResourceLoader.exists(p) else null
	return _textures[p]


## Animation frame (pure).
static func frame_for(t: float, rate: float) -> int:
	return posmod(int(t * rate), FRAMES)


## Which way to run (pure): away from Arnold; straight above it, the other way it looks.
static func flee_direction(own_x: float, player_x: float, looking: int) -> int:
	if is_equal_approx(own_x, player_x):
		return -looking
	return 1 if own_x > player_x else -1


func is_visible_now() -> bool:
	return mode == Mode.IDLE or mode == Mode.RUN


func _set_mode(m: Mode) -> void:
	mode = m
	_time = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	match mode:
		Mode.IDLE:
			# Fading back in after returning: modulate goes up over FADE_TIME.
			modulate.a = minf(modulate.a + delta / FADE_TIME, 1.0)
			if player and player.global_position.distance_to(global_position) < flee_distance:
				_dir = flee_direction(global_position.x, player.global_position.x, _dir)
				_ran = 0.0
				_set_mode(Mode.RUN)
				AudioManager.play_sfx("squirrel_chitter")
		Mode.RUN:
			var step := RUN_SPEED * delta
			if _blocked_ahead() or _ran >= flee_run:
				_set_mode(Mode.FADE)
			else:
				position.x += _dir * step
				_ran += step
		Mode.FADE:
			modulate.a = 1.0 - _time / FADE_TIME
			if _time >= FADE_TIME:
				_set_mode(Mode.GONE)
		Mode.POOF:
			if _time >= POOF_TIME:
				_set_mode(Mode.GONE)
		Mode.GONE:
			modulate.a = 0.0
			if _time >= RETURN_TIME:
				position = _home
				_dir = facing
				_set_mode(Mode.IDLE)
	if is_visible_now() and player:
		for body in get_overlapping_bodies():
			if body == player and player.has_method("is_stomping") and player.is_stomping(global_position.y):
				stepped_on()
				break
	queue_redraw()


## A wall in front, or no floor in front (it never falls down an edge).
func _blocked_ahead() -> bool:
	var space := get_world_2d().direct_space_state
	var front := global_position + Vector2(_dir * (SIZE.x / 2.0 + WALL_LOOKAHEAD), 0)
	var wall := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -SIZE.y / 2.0),
			front + Vector2(0, -SIZE.y / 2.0), 1)
	if not space.intersect_ray(wall).is_empty():
		return true
	var floor_ray := PhysicsRayQueryParameters2D.create(front + Vector2(0, -4), front + Vector2(0, 12), 1)
	return space.intersect_ray(floor_ray).is_empty()


## Arnold jumped on it: no bounce, no coin. A life is gone (main.gd), the squirrel vanishes
## in a little dust cloud and comes back later.
func stepped_on() -> void:
	_set_mode(Mode.POOF)
	modulate.a = 1.0
	GameState.player_hurt.emit(false, "squirrel")


func _draw() -> void:
	if mode == Mode.POOF:
		var u := _time / POOF_TIME
		var dust := Color(0.75, 0.72, 0.68, 0.8 * (1.0 - u))
		for i in 6:
			var a := TAU * i / 6.0 + 0.4
			draw_circle(Vector2(cos(a) * 14.0 * u, -10.0 + sin(a) * 8.0 * u), 6.0 * (1.0 - 0.5 * u), dust)
		return
	if mode == Mode.GONE:
		return
	var running := mode == Mode.RUN or mode == Mode.FADE
	var tex := texture(RUN_PATH if running else IDLE_PATH, frame_for(_time, RUN_RATE if running else IDLE_RATE))
	if tex == null:
		draw_circle(Vector2(0, -8), 8.0, Color(0.65, 0.35, 0.15))   # fallback: a brown dot
		return
	var size := tex.get_size() / 2.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_dir, 1))
	draw_texture_rect(tex, Rect2(-size.x / 2.0, -size.y, size.x, size.y), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
