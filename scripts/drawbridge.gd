@tool
extends StaticBody2D
## Drawbridge: a platform that a lever lowers (walkable) or raises (upright, only decoration,
## no collision: whoever stands on it falls). Origin = hinge at the top of the walking surface.
## Stores nothing itself; it shows the state of its lever (GameState.switches).
## The hinge stands at the edge of a wall (opposite `side`); two chains run from a pulley block
## on that wall, anchor_height above the hinge, to the ring at the tip. The smoke test checks the
## wall is there. Pictures from tools/art/draw_drawbridge.py (2x, drawn at half size); without
## them the bridge, chains and an iron eye are drawn by hand.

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

const THICKNESS := 14.0
const MOVE_TIME := 0.8
const ANCHOR_SHARE := 0.75       # default eye height as a share of the length
const LINK := 6.0                # px per chain link
const CHAIN_OFFSET := Vector2(2.0, -3.0)   # back chain, slightly behind (x towards the wall)
const IRON := Color(0.3, 0.3, 0.34)
const CHAIN_FRONT := Color(0.62, 0.62, 0.68)
const CHAIN_BACK := Color(0.40, 0.40, 0.45)
const DECK_PICTURE := "res://assets/props/drawbridge_deck_2x.png"
const CHAIN_PICTURE := "res://assets/props/drawbridge_chain_2x.png"
const PULLEY_PICTURE := "res://assets/props/drawbridge_pulley_2x.png"
const DECK_RING := Vector2(497.0 / 512.0, 2.5)  # chain ring on the deck: share of the length, px below the top
const PULLEY_SIZE := Vector2(40, 32)             # drawn size (half of the 2x picture), wall on its left
const PULLEY_CHAIN := Vector2(33, 22)            # where the chain leaves the wheel, from the top-left corner
const CHAIN_TILE := Vector2(6, 10)               # one chain tile drawn (two links)
const BACK_CHAIN_TINT := Color(0.6, 0.6, 0.65)   # the chain behind the bridge is darker

static var _pictures := {}

var _shape: CollisionShape2D
var _down_amount: float = 1.0   # 0 = up, 1 = down (drawing)
var _want_down: bool = true


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for path in [DECK_PICTURE, CHAIN_PICTURE, PULLEY_PICTURE]:
		_picture(path)  # never for the first time inside _draw()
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


## A picture, loaded once; null when the file is missing (then the bridge is drawn by hand).
static func _picture(path: String) -> Texture2D:
	if not _pictures.has(path):
		_pictures[path] = load(path) if ResourceLoader.exists(path) else null
	return _pictures[path]


## Where the chains start, in local coordinates, eye_height above the hinge: on the wheel of
## the pulley block (which sticks out of the wall), or without pictures at the wall edge.
func anchor_point() -> Vector2:
	var x := PULLEY_CHAIN.x * _dir() if _picture(PULLEY_PICTURE) else 0.0
	return Vector2(x, -eye_height(length, anchor_height))


## A point just inside the wall at the height of the chains: there must be wall (smoke test).
func wall_point() -> Vector2:
	return Vector2(wall_side() * 4.0, -eye_height(length, anchor_height))


## The chain ring at the tip of the bridge for a turn angle (0 = down, -PI/2 = up).
func ring_point(angle: float) -> Vector2:
	var d := Vector2(_dir() * cos(angle), sin(angle))
	var n := Vector2(-sin(angle) * _dir(), cos(angle))
	if _picture(DECK_PICTURE):
		return d * length * DECK_RING.x + n * DECK_RING.y
	return d * length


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
	var eye := anchor_point()
	var ring := ring_point(a)
	var back := Vector2(wall_side() * CHAIN_OFFSET.x, CHAIN_OFFSET.y)
	# The back chain behind the deck, the front chain in front of it.
	_draw_chain(eye + back, ring + back, true)
	var deck := _picture(DECK_PICTURE)
	if deck:
		# The picture lies along the bridge (its top edge is the walking surface); the basis
		# (d, n) mirrors it by itself for side = left.
		draw_set_transform_matrix(Transform2D(d, n, Vector2.ZERO))
		draw_texture_rect(deck, Rect2(0, 0, length, THICKNESS), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		var tip := d * length
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, tip, tip + n * THICKNESS, n * THICKNESS]),
				Color(0.55, 0.38, 0.22))
		var x := 16.0
		while x < length:
			draw_line(d * x, d * x + n * THICKNESS, Color(0.35, 0.24, 0.14), 2.0)
			x += 16.0
		draw_circle(Vector2.ZERO, 5.0, IRON)
	_draw_chain(eye, ring, false)
	var pulley := _picture(PULLEY_PICTURE)
	if pulley:
		# Left edge on the wall edge, the chain point on the anchor; mirrored for side = left.
		var top_left := Vector2(0.0, eye.y - PULLEY_CHAIN.y)
		draw_set_transform(top_left, 0.0, Vector2(dir, 1.0))
		draw_texture_rect(pulley, Rect2(Vector2.ZERO, PULLEY_SIZE), false)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		# The eye: an iron plate set into the wall, the ring half in the wall edge.
		var w := wall_side()
		draw_rect(Rect2(eye + Vector2(minf(0.0, w * 10.0), -7.0), Vector2(10, 14)), IRON)
		draw_arc(eye, 5.0, 0.0, TAU, 16, Color(0.2, 0.2, 0.23), 2.5)
		draw_arc(eye, 5.0, 0.0, TAU, 16, Color(0.55, 0.55, 0.6), 1.0)


## A chain from a to b: the chain picture tiled along the line (starting at a), or by hand.
func _draw_chain(a: Vector2, b: Vector2, behind: bool) -> void:
	var along := b - a
	var total := along.length()
	if total < 1.0:
		return
	var tile := _picture(CHAIN_PICTURE)
	if tile == null:
		_draw_chain_by_hand(a, b, CHAIN_BACK if behind else CHAIN_FRONT)
		return
	var dir := along / total
	# Picture y runs along the chain, x across it (centered on the line).
	draw_set_transform_matrix(Transform2D(Vector2(-dir.y, dir.x), dir, a))
	var tint := BACK_CHAIN_TINT if behind else Color.WHITE
	var src := Vector2(tile.get_size())
	var y := 0.0
	while y < total:
		var h := minf(CHAIN_TILE.y, total - y)
		draw_texture_rect_region(tile, Rect2(-CHAIN_TILE.x / 2.0, y, CHAIN_TILE.x, h),
				Rect2(0, 0, src.x, src.y * h / CHAIN_TILE.y), tint)
		y += CHAIN_TILE.y
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Fallback without the picture: alternating links (a ring, then one seen from the side).
func _draw_chain_by_hand(a: Vector2, b: Vector2, color: Color) -> void:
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
