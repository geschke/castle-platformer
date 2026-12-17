extends RefCounted
## Builds a room scene from a text sketch (see tools/rooms/README.md for the format).
## Used by tools/build_rooms.gd (command line) and by the smoke test.
##
## parse(text)  -> {"ok": bool, "error": String, ...sketch data}
## build(sketch) -> Node2D room (not in the tree; pack it or free it)
## save(sketch, path, replace) -> "built" / "skipped (exists)" / error text

const COLS := 40
const ROWS := 23
const TILE := 32
const ROOM_SIZE := Vector2(1280, 720)
## Theme, look and tone pick the TileSet (scripts/themes.gd, assets/tiles/themes.json).
const Themes := preload("res://scripts/themes.gd")
const TONES := ["light", "mid", "dark", "outdoor"]
const BG_TILE := Vector2i(0, 5)      # background in the atlas (tools/build_tiles.gd BG_POS)
const TERRAIN_STONE := 0
const TERRAIN_WOOD := 1
## Widest gap (tiles) a jump surely clears on the same height (player.gd: ~180 px).
const MAX_JUMP_GAP := 5
## Highest step (tiles) a jump surely reaches (player.gd: ~108 px).
const MAX_JUMP_ROWS := 3

const LEGEND := {
	".": "empty", "#": "stone", "=": "wood", "H": "ladder", "|": "rope",
	"~": "water", "_": "pit", "x": "grate", "S": "secret", "c": "coin",
	"/": "ramp up to the right", "\\": "ramp up to the left", "%": "floor surface of the look (cobblestones, linoleum ...)",
	"W": "wall look without collision (facade, Arnold walks in front of it)",
}
const HAZARDS := {"~": "water", "_": "pit", "x": "grate"}
const HEADERS := ["title", "building", "map_cell", "number", "all_enemies", "dark", "theme", "look", "tone", "backdrop"]

const SCENES := {
	"door": "res://scenes/door.tscn",
	"stairs": "res://scenes/stairs.tscn",
	"key": "res://scenes/key_pickup.tscn",
	"item": "res://scenes/item_pickup.tscn",
	"armor": "res://scenes/armor_pickup.tscn",
	"treasure": "res://scenes/treasure.tscn",
	"coin": "res://scenes/coin.tscn",
	"lever": "res://scenes/lever.tscn",
	"gate": "res://scenes/gate.tscn",
	"drawbridge": "res://scenes/drawbridge.tscn",
	"climbable": "res://scenes/climbable.tscn",
	"hazard": "res://scenes/hazard.tscn",
	"secret": "res://scenes/secret_wall.tscn",
	"ramp": "res://scenes/ramp.tscn",
	"walker": "res://scenes/walker.tscn",
	"flyer": "res://scenes/flyer.tscn",
	"spider": "res://scenes/spider.tscn",
	"fireplace": "res://scenes/fireplace.tscn",
	"squirrel": "res://scenes/squirrel.tscn",
	"cow": "res://scenes/cow.tscn",
	"chair_spot": "res://scenes/chair_spot.tscn",
	"seesaw": "res://scenes/seesaw.tscn",
	"spout": "res://scenes/water_spout.tscn",
	"prop": "res://scenes/prop.tscn",
	"backwall": "res://scenes/backwall.tscn",
}
## Object type -> parent node in the room.
const PARENTS := {
	"door": "Doors", "stairs": "Doors", "key": "Items", "item": "Items", "armor": "Items",
	"treasure": "Items", "coin": "Items", "lever": "Mechanics", "gate": "Mechanics", "drawbridge": "Mechanics", "enemy": "Enemies", "ramp": "Ramps",
	"fireplace": "Props", "squirrel": "Props", "cow": "Props", "prop": "Props", "chair_spot": "Mechanics",
	"seesaw": "Mechanics", "spout": "Props",
}


# --- Parsing -----------------------------------------------------------------

## Reads a sketch. On failure "ok" is false and "error" names the line.
func parse(text: String) -> Dictionary:
	var sketch := {"ok": false, "error": "", "header": {}, "grid": [], "objects": [], "hints": []}
	var lines := text.replace("\r", "").split("\n")
	var n := 0
	# Header
	while n < lines.size():
		var line := lines[n].strip_edges()
		if line == "" or line.begins_with("//"):
			n += 1
			continue
		var colon := line.find(":")
		if colon < 0 or line.length() == COLS and _is_grid_line(line):
			break
		var key := line.substr(0, colon).strip_edges()
		if not HEADERS.has(key):
			return _fail(sketch, n, "unknown header '%s' (known: %s)" % [key, ", ".join(HEADERS)])
		sketch["header"][key] = line.substr(colon + 1).strip_edges()
		n += 1
	for key in ["title", "building", "map_cell", "number"]:
		if not sketch["header"].has(key):
			return _fail(sketch, n, "missing header '%s'" % key)
	# Grid
	for r in ROWS:
		if n >= lines.size():
			return _fail(sketch, n, "the grid needs %d rows, found %d" % [ROWS, r])
		var row := lines[n]
		if row.length() != COLS:
			return _fail(sketch, n, "grid row %d has %d characters, needs %d" % [r, row.length(), COLS])
		for c in COLS:
			if not LEGEND.has(row[c]):
				return _fail(sketch, n, "unknown character '%s' in column %d" % [row[c], c])
		sketch["grid"].append(row)
		n += 1
	# Objects
	while n < lines.size():
		var line := lines[n].strip_edges()
		if line != "" and not line.begins_with("//"):
			var tokens := _tokens(line)
			if tokens.size() < 2:
				return _fail(sketch, n, "an object needs a type and a name")
			var obj := {"type": tokens[0], "name": tokens[1], "args": {}, "line": n + 1}
			if obj["type"] == "enemy":
				if tokens.size() < 3:
					return _fail(sketch, n, "enemy needs a kind (walker, flyer, spider)")
				obj["kind"] = tokens[2]
				tokens.remove_at(2)
			for t: String in tokens.slice(2):
				var eq := t.find("=")
				if eq < 0:
					return _fail(sketch, n, "expected key=value, got '%s'" % t)
				obj["args"][t.substr(0, eq)] = t.substr(eq + 1)
			if not obj["args"].has("at"):
				return _fail(sketch, n, "object '%s' needs at=column,row" % obj["name"])
			sketch["objects"].append(obj)
		n += 1
	sketch["ok"] = true
	sketch["hints"] = gap_hints(sketch["grid"])
	return sketch


func _is_grid_line(line: String) -> bool:
	for ch in line:
		if not LEGEND.has(ch):
			return false
	return true


func _fail(sketch: Dictionary, line_index: int, message: String) -> Dictionary:
	sketch["ok"] = false
	sketch["error"] = "line %d: %s" % [line_index + 1, message]
	return sketch


## Splits on spaces, keeps "quoted text" together (quotes removed, \n = line break).
func _tokens(line: String) -> Array[String]:
	var out: Array[String] = []
	var current := ""
	var quoted := false
	for ch in line:
		if ch == "\"":
			quoted = not quoted
		elif ch == " " and not quoted:
			if current != "":
				out.append(current)
			current = ""
		else:
			current += ch
	if current != "":
		out.append(current)
	for i in out.size():
		out[i] = out[i].replace("\\n", "\n")
	return out


## Hints (no errors): gaps between standable surfaces on the same row wider than a jump, and
## ladders longer than climbable.gd MAX_CLIMB_LENGTH (ropes may be longer).
func gap_hints(grid: Array) -> Array[String]:
	var hints: Array[String] = []
	var max_climb: float = load("res://scripts/climbable.gd").get_script_constant_map()["MAX_CLIMB_LENGTH"]
	for run in _column_runs(grid, "H"):
		var length := minf(float(run.end.y * TILE), ROOM_SIZE.y) - run.position.y * TILE
		if length > max_climb:
			hints.append("ladder in column %d is %d px long (rule: at most %d, build a level in between)"
					% [run.position.x, length, max_climb])
	for r in range(1, ROWS):
		var last_end := -1
		for c in COLS:
			if _solid(grid, c, r) and not _solid(grid, c, r - 1):
				if last_end >= 0 and c - last_end - 1 > MAX_JUMP_GAP:
					var between := true
					for k in range(last_end + 1, c):
						between = between and not _solid(grid, k, r)
					if between:
						hints.append("row %d: gap of %d tiles between columns %d and %d" % [r, c - last_end - 1, last_end, c])
				last_end = c
	hints.append_array(reach_hints(grid))
	return hints


## Wooden platforms nobody can jump onto: no standing surface at most MAX_JUMP_ROWS below
## (or on the same height) within MAX_JUMP_GAP columns, and no ladder, rope or ramp nearby.
func reach_hints(grid: Array) -> Array[String]:
	var hints: Array[String] = []
	for r in range(1, ROWS):
		var c := 0
		while c < COLS:
			if grid[r][c] != "=" or _solid(grid, c, r - 1):
				c += 1
				continue
			var a := c
			while c < COLS and grid[r][c] == "=" and not _solid(grid, c, r - 1):
				c += 1
			var b := c - 1
			var reachable := false
			for rr in range(r, mini(r + MAX_JUMP_ROWS, ROWS - 1) + 1):
				for cc in range(maxi(a - MAX_JUMP_GAP, 0), mini(b + MAX_JUMP_GAP, COLS - 1) + 1):
					if rr == r and cc >= a and cc <= b:
						continue
					var standing := _solid(grid, cc, rr) and not _solid(grid, cc, rr - 1)
					reachable = reachable or standing or grid[rr][cc] in ["H", "|", "/", "\\"]
			if not reachable:
				hints.append("row %d: platform in columns %d-%d is out of jump reach (nothing %d rows below)"
						% [r, a, b, MAX_JUMP_ROWS])
	return hints


func _solid(grid: Array, c: int, r: int) -> bool:
	return r >= 0 and r < ROWS and c >= 0 and c < COLS and grid[r][c] in ["#", "=", "S", "%"]


# --- Building ----------------------------------------------------------------

## Error of the last build() (empty = fine).
var last_error := ""


## Builds the room node tree. Returns null on an error (see last_error).
func build(sketch: Dictionary, room_id: String) -> Node2D:
	last_error = ""
	var h: Dictionary = sketch["header"]
	var grid: Array = sketch["grid"]
	var room := Node2D.new()
	room.name = room_id.to_pascal_case()
	room.set_script(load("res://scripts/room.gd"))
	room.room_id = room_id
	room.room_title = h["title"]
	room.building = h["building"]
	room.room_number = int(h["number"])
	var cell: PackedStringArray = str(h["map_cell"]).split(",")
	room.map_cell = Vector2i(int(cell[0]), int(cell[1]))
	if h.get("all_enemies", "false") == "true":
		room.all_enemies = true
	if h.get("dark", "false") == "true":
		room.dark = true
	var tone: String = h.get("tone", "light")
	if not tone in TONES:
		last_error = "tone must be light, mid, dark or outdoor (not '%s')" % tone
		room.free()
		return null
	var theme: String = h.get("theme", Themes.DEFAULT_THEME)
	var look_id: String = h.get("look", Themes.DEFAULT_LOOK)
	if not Themes.has_theme(theme):
		last_error = "unknown theme '%s' (themes: %s)" % [theme, ", ".join(Themes.theme_ids())]
		room.free()
		return null
	if not Themes.is_valid(theme, look_id, tone):
		last_error = "theme %s has no look '%s' with tone %s (looks: %s)" % [theme, look_id, tone, ", ".join(Themes.looks(theme))]
		room.free()
		return null
	room.theme = theme
	room.look = look_id
	room.tone = tone
	room.backdrop = h.get("backdrop", "")
	var outdoor := tone == "outdoor"

	var tile_set: TileSet = load(Themes.tileset_path(theme, look_id, tone))
	var bg := TileMapLayer.new()
	bg.name = "Background"
	bg.tile_set = tile_set
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add(room, room, bg)
	var tiles := TileMapLayer.new()
	tiles.name = "Tiles"
	tiles.tile_set = tile_set
	tiles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add(room, room, tiles)
	var stone: Array[Vector2i] = []
	var wood: Array[Vector2i] = []
	var secret: Array[Vector2i] = []
	var floor_cells: Array[Vector2i] = []
	var facade: Array[Vector2i] = []
	for r in ROWS:
		for c in COLS:
			if not outdoor:
				bg.set_cell(Vector2i(c, r), 0, BG_TILE)  # outdoors the backdrop shows through
			match grid[r][c]:
				"#":
					stone.append(Vector2i(c, r))
				"%":
					floor_cells.append(Vector2i(c, r))
				"W":
					facade.append(Vector2i(c, r))
				"=":
					wood.append(Vector2i(c, r))
				"S":
					secret.append(Vector2i(c, r))
	# Secret walls count as stone while the tiles pick their edges (so nothing gives the
	# secret away). Their tiles then move from "Tiles" (collision) into the wall's own layer.
	if not floor_cells.is_empty() and not Themes.has_floor(theme, look_id, tone):
		last_error = "the floor surface (%%) needs a look with a floor layer (%s/%s/%s has none)" % [theme, look_id, tone]
		room.free()
		return null
	var stone_and_secret := stone.duplicate()
	stone_and_secret.append_array(secret)
	stone_and_secret.append_array(floor_cells)
	stone_and_secret.append_array(facade)
	tiles.set_cells_terrain_connect(stone_and_secret, 0, TERRAIN_STONE)
	# Floor surface: same shape as the stone tile there (so wall and ground join without an
	# edge), but the alternative tile with the floor texture of the look.
	for cc in floor_cells:
		tiles.set_cell(cc, 0, tiles.get_cell_atlas_coords(cc), Themes.FLOOR_ALT)
	# Facade: picked its edges together with the stone (it joins the ground and walls without an
	# edge, like a secret wall), then its tiles move to their own layer without collision.
	if not facade.is_empty():
		var front := TileMapLayer.new()
		front.name = "Facade"
		front.tile_set = tile_set
		front.collision_enabled = false
		front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_add(room, room, front)
		room.move_child(front, tiles.get_index())
		for f in facade:
			front.set_cell(f, 0, tiles.get_cell_atlas_coords(f))
			tiles.erase_cell(f)
	tiles.set_cells_terrain_connect(wood, 0, TERRAIN_WOOD)
	var secret_tiles := {}
	for s in secret:
		secret_tiles[s] = tiles.get_cell_atlas_coords(s)
		tiles.erase_cell(s)

	var groups := {}
	for g in ["Secrets", "Ramps", "Hazards", "Climbables", "Mechanics", "Props", "Doors", "Items", "Enemies", "Spawns"]:
		var holder := Node2D.new()
		holder.name = g
		_add(room, room, holder)
		groups[g] = holder
	# Props (trees, well, fireplace ...) stand behind the tiles: platforms and the ground edge
	# are in front of them, Arnold anyway.
	room.move_child(groups["Props"], tiles.get_index())

	var secret_rects := _rects(grid, "S")
	for i in secret_rects.size():
		var rect: Rect2i = secret_rects[i]
		var wall := _instance("secret", "SecretWall%d" % (i + 1))
		wall.position = Vector2(rect.position * TILE)
		wall.size = Vector2(rect.size * TILE)
		_add(room, groups["Secrets"], wall)
		var look := TileMapLayer.new()
		look.name = "Look"
		look.tile_set = tile_set
		look.collision_enabled = false
		look.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for y in rect.size.y:
			for x in rect.size.x:
				look.set_cell(Vector2i(x, y), 0, secret_tiles[rect.position + Vector2i(x, y)])
		_add(room, wall, look)
	for ch in HAZARDS:
		var rects := _rects(grid, ch)
		for i in rects.size():
			var rect: Rect2i = rects[i]
			var hz := _instance("hazard", "%s%d" % [HAZARDS[ch].capitalize(), i + 1])
			hz.kind = HAZARDS[ch]
			var px := Rect2(Vector2(rect.position * TILE), Vector2(rect.size * TILE))
			px.end.y = minf(px.end.y, ROOM_SIZE.y)
			hz.position = px.position
			hz.size = px.size
			_add(room, groups["Hazards"], hz)
	var climbables := {}  # Vector2i cell -> node
	for kind in ["ladder", "rope"]:
		var runs := _column_runs(grid, "H" if kind == "ladder" else "|")
		for i in runs.size():
			var run: Rect2i = runs[i]
			var node := _instance("climbable", "%s%d" % [kind.capitalize(), i + 1])
			node.kind = kind
			node.position = Vector2(run.position.x * TILE + TILE / 2.0, run.position.y * TILE)
			node.height = minf(float(run.end.y * TILE), ROOM_SIZE.y) - run.position.y * TILE
			_add(room, groups["Climbables"], node)
			for r in range(run.position.y, run.end.y):
				climbables[Vector2i(run.position.x, r)] = node
	# Ramps from the grid: a diagonal chain of "/" (up to the right) or "\\" (up to the left)
	# is ONE ramp of 32 x 32 steps (45 degrees). The cells below the slope stay ".".
	var ramp_n := 0
	for ch in ["/", "\\"]:
		var step := Vector2i(1, -1) if ch == "/" else Vector2i(-1, -1)
		for r in ROWS:
			for c in COLS:
				if grid[r][c] != ch or _char_at(grid, Vector2i(c, r) - step) == ch:
					continue  # only start at the low end of a chain
				var steps := 1
				while _char_at(grid, Vector2i(c, r) + step * steps) == ch:
					steps += 1
				ramp_n += 1
				var ramp := _instance("ramp", "Ramp%d" % ramp_n)
				ramp.steps = steps
				ramp.step_width = TILE
				ramp.step_height = TILE
				ramp.direction = "right" if ch == "/" else "left"
				ramp.position = _ramp_origin(c, r, ramp.direction)
				_add(room, groups["Ramps"], ramp)
	var coin_n := 0
	for r in ROWS:
		for c in COLS:
			if grid[r][c] == "c":
				coin_n += 1
				var coin := _instance("coin", "Coin%d" % coin_n)
				coin.position = _center(c, r)
				_add(room, groups["Items"], coin)

	for obj in sketch["objects"]:
		var err := _build_object(room, groups, climbables, obj)
		if err != "":
			last_error = "line %d (%s): %s" % [obj["line"], obj["name"], err]
			room.free()
			return null
	return room


func _build_object(room: Node2D, groups: Dictionary, climbables: Dictionary, obj: Dictionary) -> String:
	var args: Dictionary = obj["args"].duplicate()
	var at_parts: PackedStringArray = str(args["at"]).split(",")
	if at_parts.size() != 2:
		return "at needs column,row"
	var c := int(at_parts[0])
	var r := int(at_parts[1])
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return "at=%d,%d is outside the room" % [c, r]
	args.erase("at")
	if _find(room, obj["name"]) != null:
		return "the name is used twice in this room"
	var node: Node
	match obj["type"]:
		"door", "stairs":
			node = _instance(obj["type"], obj["name"])
			node.position = _feet(c, r)
			if obj["type"] == "stairs":
				var dir: String = args.get("kind", "up")
				if not dir in ["up", "down"]:
					return "stairs kind must be up or down"
				node.kind = "stairs_" + dir
				args.erase("kind")
			var target: PackedStringArray = str(args.get("target", "")).split("/")
			if target.size() != 2:
				return "target=room/spawn is missing"
			node.target_room = target[0]
			node.target_spawn = target[1]
			args.erase("target")
			if args.has("key"):
				node.required_key = args["key"]
				args.erase("key")
		"key":
			node = _instance("key", obj["name"])
			node.position = _center(c, r)
			node.key_color = args.get("color", "red")
			args.erase("color")
		"item":
			node = _instance("item", obj["name"])
			node.position = _center(c, r)
			node.item_id = args.get("id", "")
			args.erase("id")
		"armor", "treasure", "coin":
			# coin: like "c" in the grid, for cells that must keep their facade or tile
			node = _instance(obj["type"], obj["name"])
			node.position = _center(c, r)
		"ramp":
			# Flatter stairs: at = the cell where the ramp starts at its low end.
			node = _instance("ramp", obj["name"])
			var dir: String = args.get("direction", "right")
			if not dir in ["right", "left"]:
				return "ramp direction must be right or left"
			node.direction = dir
			args.erase("direction")
			node.position = _ramp_origin(c, r, dir)
		"lever", "fireplace", "squirrel", "cow", "prop", "chair_spot":
			node = _instance(obj["type"], obj["name"])
			node.position = _feet(c, r)
		"seesaw":
			# at = the cell whose lower left corner is the pivot (floor under the barrel).
			node = _instance("seesaw", obj["name"])
			var side: String = args.get("direction", "right")
			if not side in ["right", "left"]:
				return "seesaw direction must be right or left"
			node.direction = side
			args.erase("direction")
			node.position = Vector2(c * TILE, (r + 1) * TILE)
		"spout":
			# at = the cell of the picture's top left corner.
			node = _instance("spout", obj["name"])
			node.position = Vector2(c * TILE, r * TILE)
		"backwall":
			# at = top left cell, size = columns,rows. Lies right above the background layer, below the
			# facade and the tiles (created on first use, so rooms without one stay as they were).
			var cells := _vec(args.get("size", "1,1"))
			if cells.x < 1 or cells.y < 1 or c + cells.x > COLS or r + cells.y > ROWS:
				return "the back wall %d,%d size %d,%d leaves the room (%d x %d cells)" % [c, r, cells.x, cells.y, COLS, ROWS]
			args.erase("size")
			node = _instance("backwall", obj["name"])
			node.position = Vector2(c * TILE, r * TILE)
			node.size = cells * TILE
			var tone: String = args.get("tone", "mid")
			if not ResourceLoader.exists(node.texture_path(args.get("texture", node.texture), tone)):
				return "texture %s not found" % node.texture_path(args.get("texture", node.texture), tone)
			var holder := room.get_node_or_null("Backwalls")
			if holder == null:
				holder = Node2D.new()
				holder.name = "Backwalls"
				_add(room, room, holder)
				room.move_child(holder, room.get_node("Background").get_index() + 1)
			_add(room, holder, node)
			return _apply(node, args)
		"gate":
			node = _instance("gate", obj["name"])
			node.position = Vector2(c * TILE, r * TILE)
			node.size = _vec(args.get("size", "1,4")) * TILE
			args.erase("size")
		"drawbridge":
			# at = the cell the hinge stands in: hinge at its lower left corner (top of the floor below).
			node = _instance("drawbridge", obj["name"])
			node.position = Vector2(c * TILE, (r + 1) * TILE)
		"enemy":
			var kind: String = obj["kind"]
			if not kind in ["walker", "flyer", "spider"]:
				return "unknown enemy kind '%s'" % kind
			node = _instance(kind, obj["name"])
			match kind:
				"walker":
					node.position = _feet(c, r)
				"flyer":
					node.position = _center(c, r)
					if args.has("travel"):
						node.travel = _vec(args["travel"]) * TILE
						args.erase("travel")
				"spider":
					node.position = Vector2(c * TILE + TILE / 2.0, r * TILE)
		"spawn":
			node = Marker2D.new()
			node.name = obj["name"]
			node.position = _feet(c, r)
			_add(room, groups["Spawns"], node)
			return _apply(node, args)
		"ladder", "rope":
			var climb: Node = climbables.get(Vector2i(c, r))
			if climb == null or climb.kind != obj["type"]:
				return "there is no %s at %d,%d" % [obj["type"], c, r]
			climb.name = obj["name"]
			for dir in ["up", "down"]:
				if args.has(dir):
					var target: PackedStringArray = str(args[dir]).split("/")
					if target.size() != 2:
						return "%s=room/spawn expected" % dir
					climb.set("exit_%s_room" % dir, target[0])
					climb.set("exit_%s_spawn" % dir, target[1])
					args.erase(dir)
			return _apply(climb, args)
		"text":
			var label := Label.new()
			label.name = obj["name"]
			label.position = Vector2(c * TILE, r * TILE)
			label.text = args.get("text", "")
			label.add_theme_font_size_override("font_size", int(args.get("size", "18")))
			args.erase("text")
			args.erase("size")
			_add(room, room, label)
			return _apply(label, args)
		_:
			return "unknown object type '%s'" % obj["type"]
	_add(room, groups[PARENTS[obj["type"]]], node)
	return _apply(node, args)


## Sets the remaining key=value pairs as properties, converted to the property's type.
func _apply(node: Node, args: Dictionary) -> String:
	for key in args:
		if not key in node:
			return "%s has no property '%s'" % [node.name, key]
		var value: String = args[key]
		match typeof(node.get(key)):
			TYPE_BOOL:
				node.set(key, value == "true")
			TYPE_INT:
				node.set(key, int(value))
			TYPE_FLOAT:
				node.set(key, float(value))
			TYPE_VECTOR2:
				node.set(key, _vec(value))
			_:
				node.set(key, value)
	return ""


# --- Saving ------------------------------------------------------------------

## Builds and saves a room. Never overwrites an existing file unless replace is true.
func save(sketch: Dictionary, room_id: String, path: String, replace: bool) -> String:
	if FileAccess.file_exists(path) and not replace:
		return "skipped (exists)"
	var room := build(sketch, room_id)
	if room == null:
		return "ERROR " + last_error
	var packed := PackedScene.new()
	var err := packed.pack(room)
	room.free()
	if err != OK:
		return "ERROR packing: " + error_string(err)
	err = ResourceSaver.save(packed, path)
	if err != OK:
		return "ERROR saving: " + error_string(err)
	return "built"


# --- Helpers -----------------------------------------------------------------

func _instance(kind: String, node_name: String) -> Node:
	var node: Node = (load(SCENES[kind]) as PackedScene).instantiate()
	node.name = node_name
	return node


func _add(room: Node, parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = room


func _find(room: Node, node_name: String) -> Node:
	for holder in room.get_children():
		if holder.name == node_name:
			return holder
		for child in holder.get_children():
			if child.name == node_name:
				return child
	return null


## Origin of a ramp whose low end is in cell (c, r): bottom corner on the low side.
func _ramp_origin(c: int, r: int, direction: String) -> Vector2:
	return Vector2((c if direction == "right" else c + 1) * TILE, (r + 1) * TILE)


func _char_at(grid: Array, cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= COLS or cell.y >= ROWS:
		return ""
	return grid[cell.y][cell.x]


func _feet(c: int, r: int) -> Vector2:
	return Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE)


func _center(c: int, r: int) -> Vector2:
	return Vector2(c * TILE + TILE / 2.0, r * TILE + TILE / 2.0)


func _vec(text: String) -> Vector2:
	var p := text.split(",")
	return Vector2(float(p[0]), float(p[1])) if p.size() == 2 else Vector2.ZERO


## Rectangles of equal characters (greedy: extend right, then down).
func _rects(grid: Array, ch: String) -> Array[Rect2i]:
	var used := {}
	var out: Array[Rect2i] = []
	for r in ROWS:
		for c in COLS:
			if grid[r][c] != ch or used.has(Vector2i(c, r)):
				continue
			var w := 1
			while c + w < COLS and grid[r][c + w] == ch and not used.has(Vector2i(c + w, r)):
				w += 1
			var h := 1
			while r + h < ROWS:
				var full := true
				for k in w:
					full = full and grid[r + h][c + k] == ch and not used.has(Vector2i(c + k, r + h))
				if not full:
					break
				h += 1
			for y in h:
				for x in w:
					used[Vector2i(c + x, r + y)] = true
			out.append(Rect2i(c, r, w, h))
	return out


## Vertical runs of a character, one per column piece, sorted by column, then row.
func _column_runs(grid: Array, ch: String) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for c in COLS:
		var r := 0
		while r < ROWS:
			if grid[r][c] == ch:
				var start := r
				while r < ROWS and grid[r][c] == ch:
					r += 1
				out.append(Rect2i(c, start, 1, r - start))
			else:
				r += 1
	return out
