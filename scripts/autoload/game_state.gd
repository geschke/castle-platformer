extends Node
## The complete game state as plain data.
## Everything that should be saved lives here and in to_dict()/from_dict().
## Enemies are deliberately NOT saved; they respawn whenever a room is entered.

signal keys_changed
signal hint_changed(text: String)
signal toast(text: String)
signal room_change_requested(room_id: String, spawn: String)

const DEFAULT_ROOM := "room_01"
const DEFAULT_SPAWN := "start"

## Key colors: id -> display color. The id doubles as the color word in messages.
const KEY_COLORS := {
	"red": Color(0.86, 0.26, 0.26),
	"blue": Color(0.30, 0.50, 0.90),
	"green": Color(0.30, 0.78, 0.40),
	"yellow": Color(0.93, 0.82, 0.28),
}

var current_room: String = DEFAULT_ROOM
var current_room_title: String = ""
## Last safe position (player stood steadily on the ground). Used when saving,
## so you never resume mid-jump or inside a hazard.
var player_position: Vector2 = Vector2.ZERO
var has_position: bool = false
var keys: Array[String] = []
var unlocked_doors: Array[String] = []
var collected_items: Array[String] = []
var discovered_secrets: Array[String] = []
var visited_rooms: Array[String] = []


func reset() -> void:
	current_room = DEFAULT_ROOM
	current_room_title = ""
	player_position = Vector2.ZERO
	has_position = false
	keys = []
	unlocked_doors = []
	collected_items = []
	discovered_secrets = []
	visited_rooms = []
	keys_changed.emit()


# --- Keys --------------------------------------------------------------------

func add_key(color: String) -> void:
	if not keys.has(color):
		keys.append(color)
		keys_changed.emit()


func has_key(color: String) -> bool:
	return keys.has(color)


func key_color(color: String) -> Color:
	return KEY_COLORS.get(color, Color.WHITE)


## "the red key"
func key_phrase(color: String) -> String:
	return "the %s key" % color


# --- Doors, items, secret passages -------------------------------------------

func unlock_door(id: String) -> void:
	if not unlocked_doors.has(id):
		unlocked_doors.append(id)


func is_door_unlocked(id: String) -> bool:
	return unlocked_doors.has(id)


func collect(id: String) -> void:
	if not collected_items.has(id):
		collected_items.append(id)


func is_collected(id: String) -> bool:
	return collected_items.has(id)


func discover_secret(id: String) -> void:
	if not discovered_secrets.has(id):
		discovered_secrets.append(id)


func is_secret_discovered(id: String) -> bool:
	return discovered_secrets.has(id)


func mark_visited(room_id: String) -> void:
	if not visited_rooms.has(room_id):
		visited_rooms.append(room_id)


func set_safe_position(pos: Vector2) -> void:
	player_position = pos
	has_position = true


# --- Serialization -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"current_room": current_room,
		"current_room_title": current_room_title,
		"player_position": [player_position.x, player_position.y],
		"has_position": has_position,
		"keys": keys,
		"unlocked_doors": unlocked_doors,
		"collected_items": collected_items,
		"discovered_secrets": discovered_secrets,
		"visited_rooms": visited_rooms,
	}


func from_dict(d: Dictionary) -> void:
	reset()
	current_room = str(d.get("current_room", DEFAULT_ROOM))
	current_room_title = str(d.get("current_room_title", ""))
	var p: Variant = d.get("player_position", null)
	if p is Array and p.size() == 2:
		player_position = Vector2(float(p[0]), float(p[1]))
		has_position = bool(d.get("has_position", true))
	keys = _strings(d.get("keys", []))
	unlocked_doors = _strings(d.get("unlocked_doors", []))
	collected_items = _strings(d.get("collected_items", []))
	discovered_secrets = _strings(d.get("discovered_secrets", []))
	visited_rooms = _strings(d.get("visited_rooms", []))
	keys_changed.emit()


## JSON yields untyped arrays; we need Array[String].
func _strings(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		for item in value:
			out.append(str(item))
	return out
