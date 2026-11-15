@tool
extends StaticBody2D
## Gate (portcullis): blocks the way until its lever opens it. Origin = top-left corner.
## Stores nothing itself; it shows the state of its lever (GameState.switches).
## Never closes on the player: while he stands below, it waits.

@export var size: Vector2 = Vector2(32, 128):
	set(value):
		size = value
		_rebuild()
## Node name of a lever in the same room, or "<room_id>/<node name>" for a lever elsewhere.
@export var lever: String = ""
## false: the lever closes this gate instead of opening it.
@export var open_when_on: bool = true

const MOVE_TIME := 0.5
const BAR_SPACING := 10.0

var _shape: CollisionShape2D
var _open_amount: float = 0.0   # 0 = closed, 1 = open (drawing)
var _want_open: bool = false


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	collision_layer = 1
	collision_mask = 0
	_want_open = _lever_says_open()
	_open_amount = 1.0 if _want_open else 0.0  # entering a room: no animation
	_shape.disabled = _want_open
	GameState.switch_changed.connect(_on_switch_changed)


func is_open() -> bool:
	return _want_open and _shape.disabled


func is_closed() -> bool:
	return not _shape.disabled


func _lever_id() -> String:
	if lever.contains("/"):
		return lever
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", lever]


func _lever_says_open() -> bool:
	return GameState.is_switch_on(_lever_id()) == open_when_on


func _on_switch_changed(id: String, _on: bool) -> void:
	if id == _lever_id():
		_want_open = _lever_says_open()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var step := delta / MOVE_TIME
	if _want_open:
		_shape.disabled = true  # passable right away
		if _open_amount < 1.0:
			_open_amount = minf(_open_amount + step, 1.0)
			queue_redraw()
	elif _open_amount > 0.0 or _shape.disabled:
		if _shape.disabled and _player_below():
			return  # never close on the player
		_shape.disabled = false
		_open_amount = maxf(_open_amount - step, 0.0)
		queue_redraw()


func _player_below() -> bool:
	var rect := RectangleShape2D.new()
	rect.size = size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = rect
	query.transform = Transform2D(0.0, global_position + size / 2.0)
	query.collision_mask = 2
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = size / 2.0
	queue_redraw()


func _draw() -> void:
	var iron := Color(0.30, 0.30, 0.34)
	var light := Color(0.55, 0.55, 0.60)
	# Beam at the top stays; the grid slides up into it.
	draw_rect(Rect2(-4, -8, size.x + 8, 8), Color(0.42, 0.32, 0.22))
	var h := size.y * (1.0 - _open_amount)
	if h <= 1.0:
		return
	var x := BAR_SPACING / 2.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, h), light, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3, h - 2), Vector2(x + 3, h - 2), Vector2(x, h + 5)]), light)
		x += BAR_SPACING
	var y := 16.0
	while y < h - 6.0:
		draw_line(Vector2(0, y), Vector2(size.x, y), iron, 4.0)
		y += 28.0
