@tool
extends StaticBody2D
## Drawbridge: a platform that a lever lowers (walkable) or raises (upright, only decoration,
## no collision: whoever stands on it falls). Origin = hinge at the top of the walking surface.
## Stores nothing itself; it shows the state of its lever (GameState.switches).

@export var length: float = 128.0:
	set(value):
		length = value
		_rebuild()
## Which way the bridge reaches when it is down.
@export_enum("right", "left") var side: String = "right":
	set(value):
		side = value
		_rebuild()
## Node name of a lever in the same room, or "<room_id>/<node name>" for a lever elsewhere.
@export var lever: String = ""
## false: the lever raises this bridge instead of lowering it.
@export var open_when_on: bool = true

const THICKNESS := 12.0
const MOVE_TIME := 0.8

var _shape: CollisionShape2D
var _down_amount: float = 1.0   # 0 = up, 1 = down (drawing)
var _want_down: bool = true


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	collision_layer = 1
	collision_mask = 0
	_want_down = _lever_says_down()
	_down_amount = 1.0 if _want_down else 0.0  # entering a room: no animation
	_shape.disabled = not _want_down
	GameState.switch_changed.connect(_on_switch_changed)


func is_down() -> bool:
	return not _shape.disabled


func _dir() -> float:
	return -1.0 if side == "left" else 1.0


func _lever_id() -> String:
	if lever.contains("/"):
		return lever
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", lever]


func _lever_says_down() -> bool:
	return GameState.is_switch_on(_lever_id()) == open_when_on


func _on_switch_changed(id: String, _on: bool) -> void:
	if id == _lever_id():
		var was := _want_down
		_want_down = _lever_says_down()
		if _want_down != was:
			AudioManager.play_sfx("drawbridge_move")
		if not _want_down:
			_shape.disabled = true  # raising: no platform any more right away


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var target := 1.0 if _want_down else 0.0
	if _down_amount != target:
		_down_amount = move_toward(_down_amount, target, delta / MOVE_TIME)
		queue_redraw()
		if _down_amount == 1.0:
			AudioManager.play_sfx("drawbridge_land")
	# Walkable only once it lies flat.
	_shape.disabled = not (_want_down and _down_amount >= 1.0)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(length, THICKNESS)
	_shape.shape = rect
	_shape.position = Vector2(_dir() * length / 2.0, THICKNESS / 2.0)
	queue_redraw()


func _draw() -> void:
	var dir := _dir()
	var a := lerpf(-PI / 2.0, 0.0, _down_amount)  # -90 degrees = up, 0 = down
	var d := Vector2(dir * cos(a), sin(a))         # along the bridge
	var n := Vector2(-sin(a) * dir, cos(a))        # thickness side (down when lying flat)
	var wood := Color(0.55, 0.38, 0.22)
	var dark := Color(0.35, 0.24, 0.14)
	var tip := d * length
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, tip, tip + n * THICKNESS, n * THICKNESS]), wood)
	# Planks
	var x := 16.0
	while x < length:
		draw_line(d * x, d * x + n * THICKNESS, dark, 2.0)
		x += 16.0
	# Chain from a wall bracket above the hinge to the tip.
	var anchor := Vector2(0, -length * 0.75)
	draw_line(anchor, tip, Color(0.6, 0.6, 0.65), 2.0)
	draw_rect(Rect2(anchor - Vector2(6, 4), Vector2(12, 8)), Color(0.3, 0.3, 0.34))
	draw_circle(Vector2.ZERO, 5.0, Color(0.3, 0.3, 0.34))
