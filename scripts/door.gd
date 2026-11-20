extends Area2D
## Door or stairs. Origin = feet (bottom center).
## A door is opened with E (or X on a controller); stairs are taken with up or down.
## Both only know where they lead and whether they need a key.
## Once unlocked it stays open (stored in the save game).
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
## Nailed shut with boards (look only; the tool is required_item).
@export var boarded: bool = false
## Caption above the door (usually the room behind it; translated when drawn).
@export var label: String = ""
## Only in debug builds (editor, smoke test): in release exports the door removes itself.
@export var dev_only: bool = false
## Look of a door (assets/doors/doors.json): one of its ids, or "auto" = a stable pick from
## room id and node name (nothing is saved). Stairs ignore it.
@export var style: String = "auto"

const DOORS_JSON := "res://assets/doors/doors.json"
const DOOR_PATH := "res://assets/doors/door_%s%s_2x.png"   # 96 x 160, drawn at half size
const DOOR_RECT := Rect2(-24, -80, 48, 80)                 # the picture relative to the origin (feet)
const KEY_TINT := 0.15                                     # pull a key door this much toward its color
const PLATE_SIZE := Vector2(6, 8)                          # key color plate at the lock

static var _doors: Dictionary = {}       # id -> data from doors.json (loaded once)
static var _door_textures: Dictionary = {}

var _player_inside: bool = false
var _style: String = ""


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
		_style = style_for(style, _room_id(), name)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# Load the pictures here, not for the first time inside _draw() (see gate.gd).
		door_texture(_style, false)
		door_texture(_style, true)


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


## The look of a door (pure): an explicit id, or a stable pick from room and node name.
static func style_for(wanted: String, room_id: String, node_name: String) -> String:
	var ids := door_styles().keys()
	if ids.is_empty() or wanted in ids:
		return wanted
	ids.sort()
	return ids[absi(hash(room_id + "/" + node_name)) % ids.size()]


## Picture of a look, closed or open (null if missing; then the old rectangle is drawn).
static func door_texture(id: String, open: bool) -> Texture2D:
	var path := DOOR_PATH % [id, "_open" if open else ""]
	if not _door_textures.has(path):
		_door_textures[path] = load(path) if ResourceLoader.exists(path) else null
	return _door_textures[path]


func _room_id() -> String:
	var n := get_parent()
	while n != null:
		if "room_id" in n:
			return n.room_id
		n = n.get_parent()
	return ""


func _process(_delta: float) -> void:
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
	return (required_key != "" or required_item != "") and not GameState.is_door_unlocked(_door_id())


## What is still missing to open it: "" = nothing.
func _missing_text() -> String:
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
			GameState.toast.emit(missing)
			return
		GameState.unlock_door(_door_id())
		if required_item != "":
			GameState.use_item(required_item, _door_id())
			GameState.toast.emit(GameState.item_fit_text(required_item))
		else:
			GameState.toast.emit(tr("Unlocked!"))
		queue_redraw()
	GameState.hint_changed.emit("")
	GameState.room_change_requested.emit(target_room, target_spawn)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	var key_name := {"door": "E", "stairs_up": tr("Up"), "stairs_down": tr("Down")}[kind] as String
	if _is_locked():
		if _missing_text() == "":
			GameState.hint_changed.emit("%s: %s" % [key_name, tr("Pry open") if boarded else tr("Unlock")])
		elif required_key != "" and not GameState.has_key(required_key):
			GameState.hint_changed.emit(tr("Locked – you need %s") % GameState.key_phrase(required_key))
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
	var locked := _is_locked()
	if kind == "door":
		_draw_door(locked)
	else:
		var color := Color(0.42, 0.28, 0.17)
		if required_key != "":
			color = GameState.key_color(required_key).darkened(0.35)
		_draw_stairs(color, kind == "stairs_up")
	if locked and boarded:
		var plank := Color(0.55, 0.40, 0.24)
		for y in [-66.0, -40.0, -16.0]:
			draw_line(Vector2(-28, y - 6), Vector2(28, y + 6), plank, 7.0)
			draw_circle(Vector2(-22, y - 5), 1.5, Color(0.2, 0.2, 0.2))
			draw_circle(Vector2(22, y + 5), 1.5, Color(0.2, 0.2, 0.2))
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-60, -90), tr(label),
				HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(0.9, 0.9, 0.9))


## The door picture: open once a lock (key or tool) is undone, otherwise closed. A key door is
## tinted a little toward its color and carries a plate in that color at the lock.
func _draw_door(locked: bool) -> void:
	var had_lock := required_key != "" or required_item != ""
	var tex := door_texture(_style, had_lock and not locked)
	if tex == null:
		_draw_plain_door(locked)
		return
	var tint := Color.WHITE
	if required_key != "":
		tint = Color.WHITE.lerp(GameState.key_color(required_key), KEY_TINT)
	draw_texture_rect(tex, DOOR_RECT, false, tint)
	if not locked:
		return
	var lock: Array = door_styles().get(_style, {}).get("lock", [36, 42])
	var at := DOOR_RECT.position + Vector2(lock[0], lock[1])
	if required_key != "":
		_draw_plate(at, GameState.key_color(required_key))
	elif required_item != "" and not boarded:
		draw_circle(at, 5.0, Color(0.85, 0.75, 0.35))   # medallion: needs a tool
		draw_circle(at, 3.0, Color(0.10, 0.08, 0.12))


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
	if required_key != "" and not locked:
		body_color = Color(0.10, 0.08, 0.12)  # unlocked: dark doorway
	draw_rect(DOOR_RECT, body_color)
	draw_rect(DOOR_RECT, body_color.lightened(0.35), false, 3.0)
	if locked and not boarded:
		draw_circle(Vector2(12, -38), 5.0, Color(0.95, 0.85, 0.4))


## Archway with steps and an arrow (placeholder).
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
