extends Node
## Der komplette Spielstand als reine Daten.
## Alles, was gespeichert werden soll, steht hier und in to_dict()/from_dict().
## Gegner werden bewusst NICHT gespeichert, sie starten beim Betreten eines Raums neu.

signal keys_changed
signal hint_changed(text: String)
signal toast(text: String)
signal room_change_requested(room_id: String, spawn: String)

const DEFAULT_ROOM := "room_01"
const DEFAULT_SPAWN := "start"

## Schlüsselfarben: Id -> Anzeigefarbe und Wortstamm für Meldungen ("rot" -> "roten").
const KEY_COLORS := {
	"rot": Color(0.86, 0.26, 0.26),
	"blau": Color(0.30, 0.50, 0.90),
	"gruen": Color(0.30, 0.78, 0.40),
	"gelb": Color(0.93, 0.82, 0.28),
}
const KEY_STEMS := {"rot": "rot", "blau": "blau", "gruen": "grün", "gelb": "gelb"}

var current_room: String = DEFAULT_ROOM
var current_room_title: String = ""
## Letzte sichere Position (Figur stand stabil am Boden). Wird beim Speichern verwendet,
## damit man nie mitten im Sprung oder in einer Gefahrenzone wieder einsteigt.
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


# --- Schlüssel ---------------------------------------------------------------

func add_key(color: String) -> void:
	if not keys.has(color):
		keys.append(color)
		keys_changed.emit()


func has_key(color: String) -> bool:
	return keys.has(color)


func key_color(color: String) -> Color:
	return KEY_COLORS.get(color, Color.WHITE)


## "der rote Schlüssel" bzw. mit accusative=true "den roten Schlüssel".
func key_phrase(color: String, accusative: bool = false) -> String:
	var stem: String = KEY_STEMS.get(color, color)
	return ("den %sen Schlüssel" if accusative else "der %se Schlüssel") % stem


# --- Türen, Fundstücke, Geheimgänge ------------------------------------------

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


# --- Serialisierung ----------------------------------------------------------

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


## JSON liefert untypisierte Arrays, wir brauchen Array[String].
func _strings(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		for item in value:
			out.append(str(item))
	return out
