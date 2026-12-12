extends Area2D
## Door or stairs. Origin = feet (bottom center).
## A door is opened with E (or X on a controller); stairs are taken with up or down.
## Both only know where they lead and whether they need a key.
## Once unlocked it stays unlocked (stored in the save game); it is drawn closed all the same.
## The key is not consumed and also fits other doors of the same color.

## door = E/Enter, stairs_up = up, stairs_down = down. Left/right never triggers anything.
@export_enum("door", "stairs_up", "stairs_down") var kind: String = "door"
@export var target_room: String = ""
@export var target_spawn: String = "start"
## Empty = not locked. Otherwise one of GameState.KEY_COLORS.
@export var required_key: String = ""
## Empty = no tool needed. Otherwise an item id (e.g. "meat_hook" for a boarded door).
## Like a key it opens the door for good (unlock_door); a consumed tool is used up.
@export var required_item: String = ""
## Opens only from the other side: locked from here until it is opened from there (the door back
## has no lock and unlocks this one, see _find_mirror()). The main entrance of the school.
@export var inside_only: bool = false
## Nailed shut with boards (look only; the tool is required_item).
@export var boarded: bool = false
## Caption above the door (usually the room behind it; translated when drawn).
@export var label: String = ""
## Only in debug builds (editor, smoke test): in release exports the door removes itself.
@export var dev_only: bool = false
## Look of a door (assets/doors/doors.json): one of its ids, or "auto" = a stable pick from
## the two rooms it connects, so the door back looks the same (nothing is saved). Stairs take one of
## STAIRS_STYLES the same way (stairs up and the stairs back down share the material).
## A door without a lock whose door back has one (key, tool, boards) shows that lock too and its
## state: it is the same door seen from the other side (see _find_mirror()).
@export var style: String = "auto"
## Look once it is open (doors only), e.g. "school_osb" for a door whose barrier tape was cut:
## while locked the door shows `style` (the tape), afterwards this one. Empty = always `style`.
## Set it on both sides of the passage: the door back follows the state of the locked one.
@export var unlocked_style: String = ""

const DOORS_JSON := "res://assets/doors/doors.json"
const Themes := preload("res://scripts/themes.gd")
const DOOR_PATH := "res://assets/doors/door_%s%s_2x.png"   # 96 x 160, drawn at half size
const DOOR_RECT := Rect2(-24, -80, 48, 80)                 # the picture relative to the origin (feet)
const KEY_TINT := 0.15                                     # pull a key door this much toward its color
const PLATE_SIZE := Vector2(6, 8)                          # key color plate at the lock
const STAIRS_STYLES := ["stone", "wood", "slate"]
const STAIRS_PATH := "res://assets/stairs/stairs_%s_%s_2x.png"   # 128 x 160, drawn at half size
const STAIRS_RECT := Rect2(-32, -80, 64, 80)                     # same as the collision shape
## Direction triangle in the free part of the picture (stairs up rise to the right: free top left;
## stairs down fall to the right: free top right), its top level with the top step. Drawn in code.
const STAIRS_ARROW_SIZE := Vector2(13, 12)
const STAIRS_ARROW_AT_UP := Vector2(-14, -60)
const STAIRS_ARROW_AT_DOWN := Vector2(14, -60)
const STAIRS_ARROW_FILL := Color(0.98, 0.94, 0.80)
const STAIRS_ARROW_LINE := Color(0.12, 0.09, 0.08)
const STAIRS_ARROW_BOB := 1.5      # px back and forth in the arrow's direction
const STAIRS_ARROW_PERIOD := 1.2   # s
## Key plate / medallion directly below the triangle, also in the free part.
const STAIRS_LOCK_AT_UP := Vector2(-19, -42)
const STAIRS_LOCK_AT_DOWN := Vector2(19, -42)

static var _doors: Dictionary = {}       # id -> data from doors.json (loaded once)
static var _door_textures: Dictionary = {}
static var _stairs_textures: Dictionary = {}
static var _mirror_cache: Dictionary = {}   # "<room_id>/<name>" -> lock of the door back (or {})

var _player_inside: bool = false
var _style: String = ""
## The lock of the door back: {key, item, boarded, id}, empty when it has none (or this door has its own).
var _mirror: Dictionary = {}


func _ready() -> void:
	if dev_only and not GameState.dev_mode():
		queue_free()
		return
	collision_layer = 0
	collision_mask = 2
	if required_key != "" and not GameState.is_key_color(required_key):
		push_warning("%s: unknown key color '%s'" % [_door_id(), required_key])
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if kind == "door":
		_style = style_for(style, _room_id(), target_room, _theme())
		if required_key == "" and required_item == "" and not inside_only:
			_mirror = _find_mirror()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# Load the pictures here, not for the first time inside _draw() (see gate.gd).
		door_texture(_style, false)
		if unlocked_style != "":
			door_texture(unlocked_style, false)
	else:
		_style = stairs_style_for(style, _room_id(), target_room, _theme())
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		stairs_texture(_style, kind == "stairs_up")


## All door looks from doors.json (id -> {size, arched, lock}), loaded once. The file also
## describes the gate tiles (gate.gd); only entries with a lock are doors.
static func door_styles() -> Dictionary:
	if _doors.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(DOORS_JSON))
		if data is Dictionary:
			for id in data:
				if data[id] is Dictionary and data[id].has("lock"):
					_doors[id] = data[id]
	return _doors


## The look of a door (pure): an explicit id, or a stable pick from the two rooms it connects.
## The rooms are sorted, so both sides of a passage look the same (the door back is the same door).
## "auto" picks only from the looks of the room's theme (scripts/themes.gd): a school room gets
## school doors, a castle room castle doors. So new looks of one theme never change another's.
## An explicit look is kept, whatever its theme.
static func style_for(wanted: String, room_id: String, target: String, theme := Themes.DEFAULT_THEME) -> String:
	if door_styles().has(wanted):
		return wanted
	return pick_style(Themes.ids_of_theme(door_styles().keys(), theme), wanted, room_id, target)


## The material of stairs (pure), same rule as style_for(); an unknown id counts as "auto".
static func stairs_style_for(wanted: String, room_id: String, target: String, theme := Themes.DEFAULT_THEME) -> String:
	if wanted in STAIRS_STYLES:
		return wanted
	return pick_style(Themes.ids_of_theme(STAIRS_STYLES, theme), wanted, room_id, target)


static func pick_style(ids: Array, wanted: String, room_id: String, target: String) -> String:
	if ids.is_empty() or wanted in ids:
		return wanted
	ids.sort()
	var rooms := [room_id, target]
	rooms.sort()
	return ids[absi(hash("%s|%s" % rooms)) % ids.size()]


## Picture of a look, closed or open (null if missing; then the old rectangle is drawn).
static func door_texture(id: String, open: bool) -> Texture2D:
	var path := DOOR_PATH % [id, "_open" if open else ""]
	if not _door_textures.has(path):
		_door_textures[path] = load(path) if ResourceLoader.exists(path) else null
	return _door_textures[path]


## Picture of stairs going up or down (null if missing; then the old placeholder is drawn).
static func stairs_texture(id: String, up: bool) -> Texture2D:
	var path := STAIRS_PATH % [id, "up" if up else "down"]
	if not _stairs_textures.has(path):
		_stairs_textures[path] = load(path) if ResourceLoader.exists(path) else null
	return _stairs_textures[path]


func _room_id() -> String:
	var room := _room_node()
	return room.room_id if room != null else ""


## Theme of the room this door is in (castle outside a room).
func _theme() -> String:
	var room := _room_node()
	return str(room.theme) if room != null and "theme" in room else Themes.DEFAULT_THEME


func _room_node() -> Node:
	var n := get_parent()
	while n != null:
		if "room_id" in n:
			return n
		n = n.get_parent()
	return null


## The locked door on the other side of this passage: a door in the target room that leads back
## here and has a lock. With several, the one whose arrival spawn lies nearest to this door.
## Read once per door from an instance of the target room scene (not in the tree), then cached.
func _find_mirror() -> Dictionary:
	var here := _room_id()
	var cache_key := "%s/%s" % [here, name]
	if _mirror_cache.has(cache_key):
		return _mirror_cache[cache_key]
	var out := {}
	var path := "res://scenes/rooms/%s.tscn" % target_room
	if target_room != "" and here != "" and ResourceLoader.exists(path):
		var other: Node = (load(path) as PackedScene).instantiate()
		var holder := other.get_node_or_null("Doors")
		var room := _room_node()
		var best := INF
		for d in (holder.get_children() if holder != null else []):
			if d.get("kind") != "door" or d.target_room != here \
					or (d.required_key == "" and d.required_item == "" and not d.inside_only):
				continue
			var spawn: Node2D = room.get_node_or_null("Spawns/" + str(d.target_spawn))
			var dist: float = spawn.position.distance_to(position) if spawn != null else 0.0
			if dist < best:
				best = dist
				out = {"key": d.required_key, "item": d.required_item, "boarded": d.boarded,
						"id": "%s/%s" % [target_room, d.name]}
		other.free()
	_mirror_cache[cache_key] = out
	return out


## What the door shows: its own lock or the one of the door back ({key, item, boarded, locked}).
func _look() -> Dictionary:
	if not _mirror.is_empty():
		return {"key": _mirror["key"], "item": _mirror["item"], "boarded": _mirror["boarded"],
				"locked": not GameState.is_door_unlocked(_mirror["id"])}
	return {"key": required_key, "item": required_item, "boarded": boarded, "locked": _is_locked()}


func _process(_delta: float) -> void:
	if kind != "door":
		queue_redraw()   # the direction triangle bobs
	if _player_inside and Input.is_action_just_pressed(_trigger_action()):
		_try_open()


func _trigger_action() -> String:
	match kind:
		"stairs_up":
			return "move_up"
		"stairs_down":
			return "move_down"
	return "interact"


func _door_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _is_locked() -> bool:
	return (required_key != "" or required_item != "" or inside_only) and not GameState.is_door_unlocked(_door_id())


## What is still missing to open it: "" = nothing.
func _missing_text() -> String:
	if inside_only:
		return tr("Locked. It only opens from the inside.")
	if required_key != "" and not GameState.has_key(required_key):
		return tr("Locked. You need %s.") % GameState.key_phrase(required_key)
	if required_item != "" and not GameState.has_item(required_item):
		return GameState.item_missing_text(required_item)
	return ""


func _try_open() -> void:
	if target_room == "":
		return
	if _is_locked():
		var missing := _missing_text()
		if missing != "":
			AudioManager.play_sfx("door_locked")
			GameState.toast.emit(missing)
			return
		GameState.unlock_door(_door_id())
		if required_item == "":
			AudioManager.play_sfx("door_unlock")  # a tool sounds in use_item()
		if required_item != "":
			GameState.use_item(required_item, _door_id())
			GameState.toast.emit(GameState.item_fit_text(required_item))
		else:
			GameState.toast.emit(tr("Unlocked!"))
		queue_redraw()
	if not _mirror.is_empty():
		GameState.unlock_door(_mirror["id"])   # opened from the inside: open on both sides
	GameState.hint_changed.emit("")
	AudioManager.play_sfx("door_open" if kind == "door" else "stairs_step")
	GameState.room_change_requested.emit(target_room, target_spawn)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	var key_name := {"door": "E", "stairs_up": tr("Up"), "stairs_down": tr("Down")}[kind] as String
	if _is_locked():
		var verb := GameState.item_verb_text(required_item)
		var sealed := GameState.item_sealed_text(required_item)
		if _missing_text() == "":
			if verb == "":
				verb = tr("Pry open") if boarded else tr("Unlock")
			GameState.hint_changed.emit("%s: %s" % [key_name, verb])
		elif required_key != "" and not GameState.has_key(required_key):
			GameState.hint_changed.emit(tr("Locked – you need %s") % GameState.key_phrase(required_key))
		elif sealed != "":
			GameState.hint_changed.emit(sealed)
		else:
			GameState.hint_changed.emit(tr("Nailed shut") if boarded else tr("Locked"))
	else:
		var verb := {"door": "Open door", "stairs_up": "Go upstairs", "stairs_down": "Go downstairs"}[kind] as String
		GameState.hint_changed.emit("%s: %s" % [key_name, tr(verb)])


func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	GameState.hint_changed.emit("")


func _draw() -> void:
	var look := _look()
	var locked: bool = look["locked"]
	if kind == "door":
		_draw_door(look)
	else:
		_draw_stairs_picture(look)
	if locked and look["boarded"]:
		var plank := Color(0.55, 0.40, 0.24)
		for y in [-66.0, -40.0, -16.0]:
			draw_line(Vector2(-28, y - 6), Vector2(28, y + 6), plank, 7.0)
			draw_circle(Vector2(-22, y - 5), 1.5, Color(0.2, 0.2, 0.2))
			draw_circle(Vector2(22, y + 5), 1.5, Color(0.2, 0.2, 0.2))
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-100, -90), tr(label),
				HORIZONTAL_ALIGNMENT_CENTER, 200, 16, Color(0.9, 0.9, 0.9))


## The door picture, always closed: Arnold shuts every door behind him, an unlocked one too
## (Ralf 25.11.2026). A key door keeps its slight tint toward the key color; the plate in that
## color (or the medallion of a tool door) shows only while it is still locked.
## `look` = _look(): the door's own lock or the one of the door back.
func _draw_door(look: Dictionary) -> void:
	var key: String = look["key"]
	var locked: bool = look["locked"]
	var tex := door_texture(picture_style(), false)
	if tex == null:
		_draw_plain_door(locked)
		return
	var tint := Color.WHITE
	if key != "":
		tint = Color.WHITE.lerp(GameState.key_color(key), KEY_TINT)
	draw_texture_rect(tex, DOOR_RECT, false, tint)
	if not locked or unlocked_style != "":
		return   # the picture of a door with an unlocked look shows its own lock (the tape)
	var lock: Array = door_styles().get(_style, {}).get("lock", [36, 42])
	var at := DOOR_RECT.position + Vector2(lock[0], lock[1])
	if key != "":
		_draw_plate(at, GameState.key_color(key))
	elif look["item"] != "" and not look["boarded"]:
		draw_circle(at, 5.0, Color(0.85, 0.75, 0.35))   # medallion: needs a tool
		draw_circle(at, 3.0, Color(0.10, 0.08, 0.12))


## The look the door shows right now: unlocked_style once it (or its door back) is open, else the style.
func picture_style() -> String:
	return unlocked_style if unlocked_style != "" and not _look()["locked"] else _style


## Small rounded plate in the key color: dark rim, light edge top left.
func _draw_plate(center: Vector2, color: Color) -> void:
	var rect := Rect2(center - PLATE_SIZE / 2.0, PLATE_SIZE)
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(2)
	box.set_border_width_all(1)
	box.border_color = color.darkened(0.6)
	box.draw(get_canvas_item(), rect)
	var light := color.lightened(0.5)
	draw_line(rect.position + Vector2(1.5, 1.5), rect.position + Vector2(PLATE_SIZE.x - 2.0, 1.5), light, 1.0)
	draw_line(rect.position + Vector2(1.5, 1.5), rect.position + Vector2(1.5, PLATE_SIZE.y - 2.5), light, 1.0)


## Fallback without pictures: the old plain rectangle.
func _draw_plain_door(locked: bool) -> void:
	var body_color := Color(0.42, 0.28, 0.17)
	if required_key != "":
		body_color = GameState.key_color(required_key).darkened(0.35)
	draw_rect(DOOR_RECT, body_color)
	draw_rect(DOOR_RECT, body_color.lightened(0.35), false, 3.0)
	if locked and not boarded:
		draw_circle(Vector2(12, -38), 5.0, Color(0.95, 0.85, 0.4))


## The stairs picture (never mirrored or recolored): a key staircase is tinted slightly toward its
## color and shows the plate while locked, a tool staircase the medallion, like a door.
func _draw_stairs_picture(look: Dictionary) -> void:
	var key: String = look["key"]
	var tex := stairs_texture(_style, kind == "stairs_up")
	if tex == null:
		var color := Color(0.42, 0.28, 0.17)
		if key != "":
			color = GameState.key_color(key).darkened(0.35)
		_draw_stairs(color, kind == "stairs_up")
		return
	var tint := Color.WHITE
	if key != "":
		tint = Color.WHITE.lerp(GameState.key_color(key), KEY_TINT)
	draw_texture_rect(tex, STAIRS_RECT, false, tint)
	var up := kind == "stairs_up"
	_draw_stairs_arrow(up)
	if not look["locked"]:
		return
	var at := STAIRS_LOCK_AT_UP if up else STAIRS_LOCK_AT_DOWN
	if key != "":
		_draw_plate(at, GameState.key_color(key))
	elif look["item"] != "" and not look["boarded"]:
		draw_circle(at, 5.0, Color(0.85, 0.75, 0.35))
		draw_circle(at, 3.0, Color(0.10, 0.08, 0.12))


## Triangle pointing up or down, bobbing gently in its direction.
func _draw_stairs_arrow(up: bool) -> void:
	var dir := -1.0 if up else 1.0
	var c := (STAIRS_ARROW_AT_UP if up else STAIRS_ARROW_AT_DOWN) 			+ Vector2(0, dir * arrow_offset(Time.get_ticks_msec()))
	var half := STAIRS_ARROW_SIZE / 2.0
	var points := PackedVector2Array([
		c + Vector2(0, dir * half.y),            # tip
		c + Vector2(half.x, -dir * half.y),
		c + Vector2(-half.x, -dir * half.y),
	])
	draw_colored_polygon(points, STAIRS_ARROW_FILL)
	points.append(points[0])
	draw_polyline(points, STAIRS_ARROW_LINE, 1.2, true)


## Bob of the direction triangle at a time in ms (pure): a sine of ±STAIRS_ARROW_BOB px.
static func arrow_offset(msec: int) -> float:
	return STAIRS_ARROW_BOB * sin(TAU * (msec / 1000.0) / STAIRS_ARROW_PERIOD)


## Fallback without pictures: archway with steps and an arrow.
func _draw_stairs(color: Color, up: bool) -> void:
	draw_rect(Rect2(-32, -80, 64, 80), Color(0.08, 0.07, 0.10))
	var steps := 5
	for i in steps:
		var h := 80.0 * (i + 1) / steps if up else 80.0 * (steps - i) / steps
		var w := 64.0 / steps
		draw_rect(Rect2(-32 + i * w, -h * 0.6, w, h * 0.6), color.lightened(0.1 * i))
	draw_rect(Rect2(-32, -80, 64, 80), color.lightened(0.35), false, 3.0)
	var tip := Vector2(0, -72) if up else Vector2(0, -52)
	var dir := -1.0 if up else 1.0
	draw_colored_polygon(PackedVector2Array([
		tip, tip + Vector2(-10, -12 * dir), tip + Vector2(10, -12 * dir),
	]), Color(0.95, 0.9, 0.7))
