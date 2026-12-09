extends CanvasLayer
## Automatic map (Tab / controller Back). Shows every visited room of the current building
## as a box, the current room highlighted, Arnold as a dot at his real position.
## Doors, stairs and ladder exits become lines; an exit into a room not visited yet is a
## short stub with "?". Secret walls are no exits, so they never show up as a stub.
##
## Each visited room is drawn as a small sketch: walls, ladders, ropes, doors, stairs, hazards,
## gates and drawbridges (in their current state; locked doors in the key color).
## Data: map_cell, building, the exits and the sketch come from the room scenes. Only
## GameState.visited_rooms is game state, so moving a room on the map in the editor also fixes
## the map of old save games.
## The game is paused while the map is open (process_mode = Always in main.tscn).

const ROOM_DIR := "res://scenes/rooms/"
const ROOM_SCRIPT := preload("res://scripts/room.gd")
const ROOM_SIZE := Vector2(1280, 720)
const EXIT_PROPERTIES := ["target_room", "exit_up_room", "exit_down_room"]

const MAX_CELL_WIDTH := 256.0          # a room box is never wider than this (px, 1/5 of the room)
const GAP_RATIO := 0.25                # gap between boxes, as part of the horizontal spacing
const MARGIN := Vector2(80, 110)       # free space around the map (title at the top)
const STUB_RATIO := 0.7                # a stub reaches this far into the gap
const LINK_WIDTH := 4.0
const DOT_RADIUS := 5.0

const COLOR_DIM := Color(0, 0, 0, 0.85)
const COLOR_ROOM := Color(0.10, 0.10, 0.14)
const COLOR_CURRENT := Color(0.17, 0.16, 0.22)
const COLOR_WALL := Color(0.60, 0.58, 0.64)
const COLOR_CLIMB := Color(0.72, 0.52, 0.28)
const COLOR_DOOR := Color(0.85, 0.62, 0.35)
const COLOR_GATE := Color(0.45, 0.50, 0.58)
const COLOR_WATER := Color(0.20, 0.38, 0.65)
const COLOR_PIT := Color(0.35, 0.10, 0.10)
const COLOR_BORDER := Color(0.55, 0.55, 0.65)
const COLOR_CURRENT_BORDER := Color(0.95, 0.80, 0.30)
const COLOR_LINK := Color(0.55, 0.55, 0.65)
const COLOR_STUB := Color(0.75, 0.70, 0.45)
const COLOR_DOT := Color(1.0, 0.85, 0.15)
const COLOR_TEXT := Color(0.9, 0.9, 0.95)

var _canvas: Control
var _rooms: Dictionary = {}   # cache: room_id -> read_room() result
var _scenes: Dictionary = {}  # room_id -> PackedScene, kept so the loaded scenes stay in memory
var _pending: Array[String] = []  # room ids whose scene is still loading in the background
var _model: Dictionary = {}
var _player_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	visible = false
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	preload_rooms()


## Starts loading every room scene in the background (while the title screen shows), so the
## building list, the map and the end/game over numbers need not wait for the disk later.
func preload_rooms() -> void:
	for file in ResourceLoader.list_directory(ROOM_DIR):
		if file.get_extension() != "tscn":
			continue
		var id := file.get_basename()
		if _scenes.has(id) or _pending.has(id):
			continue
		if ResourceLoader.load_threaded_request(ROOM_DIR + file) == OK:
			_pending.append(id)


## The scene of a room: from the background load (waits if it is not finished yet) or loaded now.
func room_scene(room_id: String) -> PackedScene:
	if _scenes.has(room_id):
		return _scenes[room_id]
	var path := ROOM_DIR + room_id + ".tscn"
	var scene: PackedScene = null
	if _pending.has(room_id):
		_pending.erase(room_id)
		scene = ResourceLoader.load_threaded_get(path) as PackedScene
	elif ResourceLoader.exists(path):
		scene = load(path) as PackedScene
	if scene != null:
		_scenes[room_id] = scene
	return scene


## Pure: the building a room scene belongs to, read from the saved scene data without building
## the room (fast). Without a stored value the export's default from room.gd applies.
static func scene_building(scene: PackedScene) -> String:
	var state := scene.get_state()
	for i in state.get_node_property_count(0) if state.get_node_count() > 0 else 0:
		if state.get_node_property_name(0, i) == "building":
			return str(state.get_node_property_value(0, i))
	# A constant, not GDScript.get_property_default_value(): that returns nothing in an exported game.
	return ROOM_SCRIPT.DEFAULT_BUILDING


func _unhandled_input(event: InputEvent) -> void:
	if visible:
		if event.is_action_pressed("map") or event.is_action_pressed("pause"):
			close()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map") and can_open():
		open()
		get_viewport().set_input_as_handled()


## Not during a room change, in a menu or in game over.
func can_open() -> bool:
	var main := get_parent()
	return main.room != null and not main._changing and not main.menu.visible and not GameState.game_over


func open() -> void:
	AudioManager.play_sfx("map_open")
	var main := get_parent()
	_player_pos = main.player.global_position - main.room.global_position
	_model = build(GameState.visited_rooms, GameState.current_room)
	visible = true
	main.hud.visible = false  # its texts (room title, hints) would shine through
	get_tree().paused = true
	_canvas.queue_redraw()


func close() -> void:
	AudioManager.play_sfx("map_open")
	visible = false
	get_parent().hud.visible = true
	get_tree().paused = false


# --- Data --------------------------------------------------------------------

## Map data of one room, read from a temporary instance of its scene (never added to the
## tree, so no _ready() runs): {"building", "cell", "title", "number", "exits", "sketch"}.
## {} if the room does not exist. Cached: the scenes do not change while the game runs.
func read_room(room_id: String) -> Dictionary:
	if _rooms.has(room_id):
		return _rooms[room_id]
	var info := {}
	var scene := room_scene(room_id)
	if scene != null:
		var room: Node = scene.instantiate()
		info = {
			"building": room.building,
			"cell": room.map_cell,
			"title": room.room_title if room.room_title != "" else room_id,
			"number": room.room_number,
			"exits": [],
			"sketch": [],
			"curiosities": 0,
			"raffled": [],
			"coins": 0,
		}
		_scan(room, room, room_id, info)
		room.free()
	_rooms[room_id] = info
	return info


## Collects exits and the sketch (walls, ladders, doors ...) of every node below root.
## Sketch items: {"t": type, "r": Rect2 in room pixels, ...}; gates, drawbridges, secret
## walls and locked doors carry the id their current state depends on (see item_color()).
func _scan(node: Node, root: Node, room_id: String, info: Dictionary) -> void:
	for child in node.get_children():
		_scan(child, root, room_id, info)
	if node == root:
		return
	if node.get("dev_only") == true and not GameState.dev_mode():
		return  # removes itself in release builds
	for prop in EXIT_PROPERTIES:
		if prop in node and node.get(prop) is String and node.get(prop) != "":
			if not info["exits"].has(node.get(prop)):
				info["exits"].append(node.get(prop))
	var sketch: Array = info["sketch"]
	if node is TileMapLayer:
		if node.name == "Tiles":
			sketch.append_array(_tile_walls(node))
		return
	var script: Script = node.get_script()
	if script == null:
		return
	var p := _pos_in_room(node, root)
	var own_id := "%s/%s" % [room_id, node.name]
	if script.resource_path.get_file() == "item_pickup.gd" \
			and GameState.ITEMS.get(node.item_id, {}).get("kind") == "curiosity":
		info["curiosities"] += 1
		if GameState.is_raffled(node.item_id):
			info["raffled"].append(own_id)
	if script.resource_path.get_file() == "coin.gd":
		info["coins"] += int(node.value)
	match script.resource_path.get_file():
		"block.gd":
			sketch.append({"t": "wall", "r": Rect2(p, node.size)})
		"ramp.gd":
			# Drawn as one wall strip per step.
			var d: float = 1.0 if node.direction == "right" else -1.0
			for i in node.steps:
				var x: float = p.x + i * node.step_width * d
				sketch.append({"t": "wall", "r": Rect2(minf(x, x + node.step_width * d),
						p.y - (i + 1) * node.step_height, node.step_width, node.step_height)})
		"secret_wall.gd":
			sketch.append({"t": "secret", "r": Rect2(p, node.size), "id": own_id})
		"hazard.gd":
			sketch.append({"t": node.kind, "r": Rect2(p, node.size)})
		"climbable.gd":
			var w := 32.0 if node.kind == "ladder" else 4.0
			sketch.append({"t": node.kind, "r": Rect2(p.x - w / 2.0, p.y, w, node.height)})
		"door.gd":
			var dw := 48.0 if node.kind == "door" else 64.0
			sketch.append({"t": "door" if node.kind == "door" else "stairs",
					"r": Rect2(p.x - dw / 2.0, p.y - 80.0, dw, 80.0), "id": own_id, "key": node.required_key,
						"item": node.required_item})
		"gate.gd":
			var gate_lever: String = node.lever if node.lever != "" else str(node.name)
			sketch.append({"t": "gate", "r": Rect2(p, node.size), "lever": _lever_id(gate_lever, room_id),
					"open_when_on": node.open_when_on})
		"drawbridge.gd":
			var x0: float = p.x - node.length if node.side == "left" else p.x
			sketch.append({"t": "bridge", "r": Rect2(x0, p.y, node.length, node.THICKNESS),
					"lever": _lever_id(node.lever, room_id), "open_when_on": node.open_when_on})


## Solid tiles as walls, neighbouring cells of a row merged into one rectangle.
static func _tile_walls(layer: TileMapLayer) -> Array:
	var tile := Vector2(layer.tile_set.tile_size) if layer.tile_set else Vector2(32, 32)
	var rows := {}
	for c in layer.get_used_cells():
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	var out := []
	for y in rows:
		var xs: Array = rows[y]
		xs.sort()
		var run_start: int = xs[0]
		var prev: int = xs[0]
		for i in range(1, xs.size() + 1):
			if i < xs.size() and xs[i] == prev + 1:
				prev = xs[i]
				continue
			out.append({"t": "wall", "r": Rect2(Vector2(run_start, y) * tile, Vector2(prev - run_start + 1, 1) * tile)})
			if i < xs.size():
				run_start = xs[i]
				prev = xs[i]
	return out


static func _pos_in_room(node: Node, root: Node) -> Vector2:
	var p := Vector2.ZERO
	var n := node
	while n != null and n != root:
		if n is Node2D:
			p += n.position
		n = n.get_parent()
	return p


static func _lever_id(lever: String, room_id: String) -> String:
	return lever if lever.contains("/") else "%s/%s" % [room_id, lever]


## Current map color of a sketch item; transparent = not drawn (open gate, raised
## drawbridge, discovered secret wall: then the way through shows on the map).
func item_color(item: Dictionary) -> Color:
	match item["t"]:
		"wall":
			return COLOR_WALL
		"secret":
			return Color.TRANSPARENT if GameState.is_secret_discovered(item["id"]) else COLOR_WALL
		"ladder", "rope":
			return COLOR_CLIMB
		"door", "stairs":
			if item["key"] != "" and not GameState.is_door_unlocked(item["id"]):
				return GameState.key_color(item["key"])
			if item.get("item", "") != "" and not GameState.is_door_unlocked(item["id"]):
				return COLOR_GATE
			return COLOR_DOOR
		"gate":
			var open: bool = GameState.is_switch_on(item["lever"]) == item["open_when_on"]
			return Color.TRANSPARENT if open else COLOR_GATE
		"bridge":
			var down: bool = GameState.is_switch_on(item["lever"]) == item["open_when_on"]
			return COLOR_WALL if down else Color.TRANSPARENT
		"water":
			return COLOR_WATER
		"pit":
			return COLOR_PIT
		"grate":
			return COLOR_GATE
	return Color.TRANSPARENT


## Pure: a rectangle in room pixels scaled into the room box on the map.
static func to_box(r: Rect2, box: Rect2) -> Rect2:
	var k := box.size / ROOM_SIZE
	return Rect2(box.position + r.position * k, (r.size * k).max(Vector2(1.5, 1.5)))


## Number of rooms per building: {building id: count}. Only reads the building from each scene.
func room_counts() -> Dictionary:
	var counts := {}
	for file in ResourceLoader.list_directory(ROOM_DIR):
		if file.get_extension() == "tscn":
			var scene := room_scene(file.get_basename())
			if scene != null:
				var b := scene_building(scene)
				counts[b] = counts.get(b, 0) + 1
	return counts


## Number of curiosities in all rooms of a building, before the raffle.
func curiosity_candidates(building: String) -> int:
	return _building_sum(building, "curiosities")


## Pickup ids of the curiosities the raffle may leave out (without "always").
func curiosity_pool(building: String) -> Array[String]:
	var pool: Array[String] = []
	for file in ResourceLoader.list_directory(ROOM_DIR):
		if file.get_extension() == "tscn":
			var info := read_room(file.get_basename())
			if info.get("building", "") == building:
				for id: String in info["raffled"]:
					pool.append(id)
	return pool


## Number of curiosities lying in this game: after the raffle of the current game if it is
## in this building, otherwise all of them.
func curiosity_total(building: String) -> int:
	var total := curiosity_candidates(building)
	if building != GameState.building or not GameState.curiosities_drawn:
		return total
	var pool := curiosity_pool(building)
	var left_out := 0
	for id in pool:
		if not GameState.active_curiosities.has(id):
			left_out += 1
	return total - left_out


## Value of the coins lying in all rooms of a building (without the coins of enemies).
func coin_total(building: String) -> int:
	return _building_sum(building, "coins")


func _building_sum(building: String, key: String) -> int:
	var total := 0
	for file in ResourceLoader.list_directory(ROOM_DIR):
		if file.get_extension() == "tscn":
			var info := read_room(file.get_basename())
			if info.get("building", "") == building:
				total += int(info[key])
	return total


## Everything the map shows for the building of the current room.
func build(visited: Array, current: String) -> Dictionary:
	var infos := {}
	for id in visited:
		var info := read_room(id)
		if info.is_empty():
			continue
		infos[id] = info
		for target in info["exits"]:
			if not infos.has(target):
				var t := read_room(target)
				if not t.is_empty():
					infos[target] = t
	var building: String = read_room(current).get("building", "")
	var model := connections(infos, visited, building)
	model["building"] = building
	model["current"] = current
	model["infos"] = infos
	var cells := {}
	for id in model["rooms"]:
		cells[id] = infos[id]["cell"]
	model["cells"] = cells
	return model


## Pure: which rooms, links and stubs the map of a building shows.
## infos: room_id -> {"building", "cell", "exits"} (visited rooms and their exit targets).
## Returns {"rooms": [visited ids in the building], "links": [[a, b]], "stubs": [[from, to]]}.
## Exits into another building are left out (their direction on this map is meaningless).
static func connections(infos: Dictionary, visited: Array, building: String) -> Dictionary:
	var rooms: Array[String] = []
	var links: Array = []
	var stubs: Array = []
	for id in visited:
		if infos.has(id) and infos[id]["building"] == building and not rooms.has(id):
			rooms.append(id)
	for id in rooms:
		for target in infos[id]["exits"]:
			if not infos.has(target) or infos[target]["building"] != building or target == id:
				continue
			if visited.has(target):
				var pair := [id, target] if id < target else [target, id]
				if not links.has(pair):
					links.append(pair)
			elif not stubs.has([id, target]):
				stubs.append([id, target])
	return {"rooms": rooms, "links": links, "stubs": stubs}


## Pure: screen rectangle of every cell (16:9 boxes), scaled and centered to fit into area.
## cells: id -> Vector2i (x to the right, y downwards: negative = higher up).
## Returns {"rects": id -> Rect2, "origin": Vector2, "spacing": Vector2, "min": Vector2i}.
static func layout(cells: Dictionary, area: Rect2) -> Dictionary:
	if cells.is_empty():
		return {"rects": {}, "origin": area.get_center(), "spacing": Vector2.ZERO, "min": Vector2i.ZERO}
	var lo: Vector2i = cells.values()[0]
	var hi: Vector2i = lo
	for c in cells.values():
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var cols := hi.x - lo.x + 1
	var rows := hi.y - lo.y + 1
	# Horizontal spacing s: box width s * (1 - GAP_RATIO), vertical spacing = box height + gap.
	var v_factor := (1.0 - GAP_RATIO) * 9.0 / 16.0 + GAP_RATIO
	var s := minf(minf(area.size.x / cols, area.size.y / (rows * v_factor)), MAX_CELL_WIDTH / (1.0 - GAP_RATIO))
	var gap := s * GAP_RATIO
	var box := Vector2(s - gap, (s - gap) * 9.0 / 16.0)
	var spacing := Vector2(s, box.y + gap)
	var total := Vector2(cols * spacing.x - gap, rows * spacing.y - gap)
	var origin := area.position + (area.size - total) / 2.0
	var rects := {}
	for id in cells:
		var c: Vector2i = cells[id]
		rects[id] = Rect2(origin + Vector2(c - lo) * spacing, box)
	return {"rects": rects, "origin": origin, "spacing": spacing, "min": lo}


## Pure: end point of a stub from the box `from` towards the (not shown) cell `to_center`.
static func stub_end(from: Rect2, to_center: Vector2, gap: float) -> Vector2:
	var c := from.get_center()
	var dir := (to_center - c).normalized()
	if dir == Vector2.ZERO:
		return c
	var half := from.size / 2.0
	var edge := INF
	if absf(dir.x) > 0.001:
		edge = half.x / absf(dir.x)
	if absf(dir.y) > 0.001:
		edge = minf(edge, half.y / absf(dir.y))
	return c + dir * (edge + gap * STUB_RATIO)


# --- Drawing -----------------------------------------------------------------

func _on_draw() -> void:
	var screen := _canvas.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(Vector2.ZERO, screen), COLOR_DIM)
	if _model.is_empty():
		return
	var infos: Dictionary = _model["infos"]
	var current: String = _model["current"]

	var title: String = tr(infos[current]["title"]) if infos.has(current) else ""
	_canvas.draw_string(font, Vector2(0, 60), title, HORIZONTAL_ALIGNMENT_CENTER, screen.x, 32, COLOR_TEXT)
	_canvas.draw_string(font, Vector2(0, screen.y - 30), tr("Tab / Esc: close"), HORIZONTAL_ALIGNMENT_CENTER,
			screen.x, 16, COLOR_BORDER)

	var area := Rect2(MARGIN, screen - 2.0 * MARGIN)
	var lay := layout(_model["cells"], area)
	var rects: Dictionary = lay["rects"]
	var spacing: Vector2 = lay["spacing"]
	var gap := spacing.x * GAP_RATIO

	for pair in _model["links"]:
		_canvas.draw_line(rects[pair[0]].get_center(), rects[pair[1]].get_center(), COLOR_LINK, LINK_WIDTH)
	for stub in _model["stubs"]:
		# Center of the target cell in the same grid, even if it lies outside the shown range.
		var to_cell: Vector2i = infos[stub[1]]["cell"]
		var box: Vector2 = rects[stub[0]].size
		var to_center: Vector2 = lay["origin"] + Vector2(to_cell - lay["min"]) * spacing + box / 2.0
		var from_rect: Rect2 = rects[stub[0]]
		var end := stub_end(from_rect, to_center, gap)
		_canvas.draw_line(from_rect.get_center(), end, COLOR_STUB, LINK_WIDTH)
		_canvas.draw_string(font, end + Vector2(-5, 6), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLOR_STUB)

	for id in rects:
		var r: Rect2 = rects[id]
		var is_current: bool = id == current
		_canvas.draw_rect(r, COLOR_CURRENT if is_current else COLOR_ROOM)
		for item in infos[id]["sketch"]:
			var color := item_color(item)
			if color.a > 0.0:
				_canvas.draw_rect(to_box(item["r"], r), color)
		_canvas.draw_rect(r, COLOR_CURRENT_BORDER if is_current else COLOR_BORDER, false, 2.0)
		var caption: String = tr(infos[id]["title"])
		if GameState.debug_overlay():
			caption = "%s  %s" % [GameState.room_label(infos[id]["number"]), caption]
		_canvas.draw_string(font, r.position + Vector2(0, r.size.y + 15), caption, HORIZONTAL_ALIGNMENT_LEFT,
				r.size.x, 12, COLOR_TEXT)
		if is_current:
			# The position is at the feet; the dot sits on the body.
			var dot := r.position + (_player_pos / ROOM_SIZE).clamp(Vector2.ZERO, Vector2.ONE) * r.size + Vector2(0, -4)
			_canvas.draw_circle(dot, DOT_RADIUS + 1.5, Color.BLACK)
			_canvas.draw_circle(dot, DOT_RADIUS, COLOR_DOT)
