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
## A gate without a lever that is pried open with this tool (E in front of it). It then
## stays open: its own id "<room_id>/<node name>" is switched on in GameState.switches.
@export var required_item: String = ""
## Look: "bars" = vertical bars (drawn), "lattice" = forged diamonds, "grid" = square grid
## (both tile a picture from assets/doors over the area).
@export_enum("bars", "lattice", "grid") var style: String = "bars":
	set(value):
		style = value
		_tile = tile_texture(value)
		queue_redraw()

const PRY_REACH := 40.0   # how far in front of the gate E works

const MOVE_TIME := 0.5
const BAR_SPACING := 10.0
## Tiles for lattice/grid: _2x pictures drawn at half size, seamless in both directions.
const TILE_PATH := "res://assets/doors/gate_%s_2x.png"
const FRAME_WIDTH := 3.0   # iron frame left and right (lattice/grid)

static var _tiles := {}    # style -> Texture2D or null, loaded once

var _shape: CollisionShape2D
var _open_amount: float = 0.0   # 0 = closed, 1 = open (drawing)
var _want_open: bool = false
var _player_near: bool = false
var _tile: Texture2D       # lattice/grid picture, null = bars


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
	if required_item != "":
		_add_pry_area()


func is_open() -> bool:
	return _want_open and _shape.disabled


func is_closed() -> bool:
	return not _shape.disabled


func _lever_id() -> String:
	if lever.contains("/"):
		return lever
	var room := get_tree().get_first_node_in_group("room")
	# A gate to pry open has no lever: its own id carries the state.
	return "%s/%s" % [room.room_id if room else "", lever if lever != "" else str(name)]


## E in front of a gate that needs a tool.
func _add_pry_area() -> void:
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size.x + 2.0 * PRY_REACH, size.y)
	shape.shape = rect
	shape.position = size / 2.0
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("player") and not _want_open:
			_player_near = true
			GameState.hint_changed.emit(tr("E: Pry the gate open") if GameState.has_item(required_item) else tr("The gate is stuck")))
	area.body_exited.connect(func(body: Node) -> void:
		if body.is_in_group("player") and _player_near:
			_player_near = false
			GameState.hint_changed.emit(""))


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not _player_near or _want_open:
		return
	if Input.is_action_just_pressed("interact"):
		pry()


## Tries to open the gate with its tool.
func pry() -> void:
	if not GameState.use_item(required_item, _lever_id()):
		GameState.toast.emit(GameState.item_missing_text(required_item))
		return
	GameState.toast.emit(GameState.item_fit_text(required_item))
	GameState.hint_changed.emit("")
	_player_near = false
	GameState.set_switch(_lever_id(), true)


func _lever_says_open() -> bool:
	return GameState.is_switch_on(_lever_id()) == open_when_on


func _on_switch_changed(id: String, _on: bool) -> void:
	if id == _lever_id():
		var was := _want_open
		_want_open = _lever_says_open()
		if _want_open != was:
			AudioManager.play_sfx("gate_move")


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
	if _tile != null:
		_draw_tiles(_tile, h)
		draw_rect(Rect2(0, 0, FRAME_WIDTH, h), iron)
		draw_rect(Rect2(size.x - FRAME_WIDTH, 0, FRAME_WIDTH, h), iron)
		var px := BAR_SPACING / 2.0
		while px < size.x:
			draw_colored_polygon(PackedVector2Array([Vector2(px - 3, h - 2), Vector2(px + 3, h - 2), Vector2(px, h + 5)]), light)
			px += BAR_SPACING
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


## The tile picture of a look (null for bars or a missing file), loaded once and not inside
## _draw() (a first load there while the room is being built drew the area white).
static func tile_texture(look: String) -> Texture2D:
	if not _tiles.has(look):
		var path := TILE_PATH % look
		_tiles[look] = load(path) if look != "bars" and ResourceLoader.exists(path) else null
	return _tiles[look]


## Tiles the picture over the visible part (height h): anchored at the bottom edge (it slides
## up with the gate), cut off at the top and on the right.
func _draw_tiles(tile: Texture2D, h: float) -> void:
	var src := tile.get_size()          # _2x pixels
	var t := src / 2.0                  # size on screen
	var bottom := h
	while bottom > 0.0:
		var top := maxf(bottom - t.y, 0.0)
		var x := 0.0
		while x < size.x:
			var w := minf(t.x, size.x - x)
			var dest := Rect2(x, top, w, bottom - top)
			var region := Rect2(0, (t.y - (bottom - top)) * 2.0, w * 2.0, (bottom - top) * 2.0)
			draw_texture_rect_region(tile, dest, region)
			x += t.x
		bottom -= t.y
