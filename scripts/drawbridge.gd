@tool
extends StaticBody2D
## Drawbridge: a platform that a lever lowers (walkable) or raises (upright, only decoration,
## no collision: whoever stands on it falls). Origin = hinge at the top of the walking surface.
## Stores nothing itself; it shows the state of its lever (GameState.switches).
## The hinge stands at the edge of a wall (opposite `side`); two chains run from an iron eye in
## that wall, anchor_height above the hinge, to the tip. The smoke test checks the wall is there.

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
## Height of the chain eye above the hinge (px); below 0 = 0.75 * length.
@export var anchor_height: float = -1.0:
	set(value):
		anchor_height = value
		queue_redraw()

const THICKNESS := 12.0
const MOVE_TIME := 0.8
const ANCHOR_SHARE := 0.75       # default eye height as a share of the length
const LINK := 6.0                # px per chain link
const CHAIN_OFFSET := Vector2(2.0, -3.0)   # back chain, slightly behind (x towards the wall)
const IRON := Color(0.3, 0.3, 0.34)
const CHAIN_FRONT := Color(0.62, 0.62, 0.68)
const CHAIN_BACK := Color(0.40, 0.40, 0.45)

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


## Height of the chain eye above the hinge (pure).
static func eye_height(length_px: float, height: float) -> float:
	return height if height >= 0.0 else length_px * ANCHOR_SHARE


## The chain eye in local coordinates: on the wall edge straight above the hinge.
func anchor_point() -> Vector2:
	return Vector2(0, -eye_height(length, anchor_height))


## -1 = the wall is on the left of the hinge, 1 = on the right (opposite the bridge).
func wall_side() -> float:
	return -_dir()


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
	draw_circle(Vector2.ZERO, 5.0, IRON)
	# Chains from the eye in the wall to the tip: the back one first, a little behind.
	var eye := anchor_point()
	var back := Vector2(wall_side() * CHAIN_OFFSET.x, CHAIN_OFFSET.y)
	_draw_chain(eye + back, tip + back, CHAIN_BACK)
	_draw_chain(eye, tip, CHAIN_FRONT)
	# The eye: an iron plate set into the wall, the ring half in the wall edge.
	var w := wall_side()
	draw_rect(Rect2(eye + Vector2(minf(0.0, w * 10.0), -7.0), Vector2(10, 14)), IRON)
	draw_arc(eye, 5.0, 0.0, TAU, 16, Color(0.2, 0.2, 0.23), 2.5)
	draw_arc(eye, 5.0, 0.0, TAU, 16, Color(0.55, 0.55, 0.6), 1.0)


## A chain of alternating links (a ring, then one seen from the side) from a to b.
func _draw_chain(a: Vector2, b: Vector2, color: Color) -> void:
	var along := b - a
	var count := maxi(int(along.length() / LINK), 1)
	var step := along / count
	var dir := along.normalized()
	for i in count:
		var mid := a + step * (i + 0.5)
		if i % 2 == 0:
			draw_arc(mid, LINK * 0.45, 0.0, TAU, 10, color, 1.4)
		else:
			draw_line(mid - dir * LINK * 0.6, mid + dir * LINK * 0.6, color, 2.0)
