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
## Caption above the door (greybox helper only).
@export var label: String = ""
## Only in debug builds (editor, smoke test): in release exports the door removes itself.
@export var dev_only: bool = false

var _player_inside: bool = false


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
		return "Locked. You need %s." % GameState.key_phrase(required_key)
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
			GameState.toast.emit("Unlocked!")
		queue_redraw()
	GameState.hint_changed.emit("")
	GameState.room_change_requested.emit(target_room, target_spawn)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	var key_name := {"door": "E", "stairs_up": "Up", "stairs_down": "Down"}[kind] as String
	if _is_locked():
		if _missing_text() == "":
			GameState.hint_changed.emit("%s: %s" % [key_name, "Pry open" if boarded else "Unlock"])
		elif required_key != "" and not GameState.has_key(required_key):
			GameState.hint_changed.emit("Locked – you need %s" % GameState.key_phrase(required_key))
		else:
			GameState.hint_changed.emit("Nailed shut" if boarded else "Locked")
	else:
		var verb := {"door": "Open door", "stairs_up": "Go upstairs", "stairs_down": "Go downstairs"}[kind] as String
		GameState.hint_changed.emit("%s: %s" % [key_name, verb])


func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	GameState.hint_changed.emit("")


func _draw() -> void:
	var locked := _is_locked()
	var body_color := Color(0.42, 0.28, 0.17)
	if required_key != "":
		body_color = GameState.key_color(required_key).darkened(0.35)
	if required_key != "" and not locked:
		body_color = Color(0.10, 0.08, 0.12)  # unlocked: dark doorway
	if kind == "door":
		draw_rect(Rect2(-24, -80, 48, 80), body_color)
		draw_rect(Rect2(-24, -80, 48, 80), body_color.lightened(0.35), false, 3.0)
	else:
		_draw_stairs(body_color, kind == "stairs_up")
	if locked and boarded:
		var plank := Color(0.55, 0.40, 0.24)
		for y in [-66.0, -40.0, -16.0]:
			draw_line(Vector2(-28, y - 6), Vector2(28, y + 6), plank, 7.0)
			draw_circle(Vector2(-22, y - 5), 1.5, Color(0.2, 0.2, 0.2))
			draw_circle(Vector2(22, y + 5), 1.5, Color(0.2, 0.2, 0.2))
	elif locked and required_item != "":
		draw_circle(Vector2(0, -40), 9.0, Color(0.85, 0.75, 0.35))
		draw_circle(Vector2(0, -40), 6.0, Color(0.10, 0.08, 0.12))
	elif locked:
		draw_circle(Vector2(12, -38), 5.0, Color(0.95, 0.85, 0.4))
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-60, -90), label,
				HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(0.9, 0.9, 0.9))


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
