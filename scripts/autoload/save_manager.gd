extends Node
## Speichern und Laden.
##
## - Manueller Stand: user://savegame_manual.json (F5 oder Menü)
## - Autosave: 3 rotierende Dateien (autosave_0..2.json), es wird immer der älteste Slot
##   überschrieben. So kann man im Notfall einen oder zwei Schritte zurückgehen.
## - Geschrieben wird erst in eine .tmp-Datei und dann umbenannt, damit bei einem
##   Absturz mitten im Speichern kein halber Spielstand übrig bleibt.
## - Gespeichert wird die letzte SICHERE Position aus GameState, nicht die aktuelle.
##   Dadurch ist "überall speichern" möglich, ohne dass man nach dem Laden im Sprung
##   über Stacheln oder in einer ausweglosen Lage landet.

signal saved(kind: String)
signal loaded

const SAVE_VERSION := 1
const MANUAL_PATH := "user://savegame_manual.json"
const AUTOSAVE_SLOTS := 3
const AUTOSAVE_INTERVAL := 30.0
const SETTINGS_PATH := "user://settings.json"

var autosave_enabled: bool = true
## Wird von Main gesetzt, sobald ein Spiel läuft. Davor wird nichts gespeichert.
var game_running: bool = false

var _timer: Timer


func _ready() -> void:
	_load_settings()
	_timer = Timer.new()
	_timer.wait_time = AUTOSAVE_INTERVAL
	_timer.one_shot = false
	_timer.autostart = true
	_timer.timeout.connect(autosave)
	add_child(_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		autosave()


# --- Einstellungen -----------------------------------------------------------

func set_autosave_enabled(value: bool) -> void:
	autosave_enabled = value
	_write_json(SETTINGS_PATH, {"autosave_enabled": value})


func _load_settings() -> void:
	var data := _read_json(SETTINGS_PATH)
	if data.has("autosave_enabled"):
		autosave_enabled = bool(data["autosave_enabled"])


# --- Speichern ---------------------------------------------------------------

func save_manual() -> bool:
	if not game_running:
		return false
	var ok := _write_json(MANUAL_PATH, _payload("manual"))
	if ok:
		saved.emit("manual")
	return ok


func autosave() -> bool:
	if not autosave_enabled or not game_running:
		return false
	var ok := _write_json(_autosave_path(_next_autosave_slot()), _payload("auto"))
	if ok:
		saved.emit("auto")
	return ok


func _payload(kind: String) -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"kind": kind,
		"saved_at": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
	}


func _autosave_path(slot: int) -> String:
	return "user://autosave_%d.json" % slot


## Freien Slot nehmen, sonst den ältesten.
func _next_autosave_slot() -> int:
	var oldest_slot := 0
	var oldest_time := INF
	for slot in AUTOSAVE_SLOTS:
		var data := _read_json(_autosave_path(slot))
		if not _is_valid_save(data):
			return slot
		var t := float(data["saved_at"])
		if t < oldest_time:
			oldest_time = t
			oldest_slot = slot
	return oldest_slot


# --- Laden -------------------------------------------------------------------

## Alle vorhandenen Stände, neueste zuerst: [{path, kind, saved_at, room}]
func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var paths: Array[String] = [MANUAL_PATH]
	for slot in AUTOSAVE_SLOTS:
		paths.append(_autosave_path(slot))
	for path in paths:
		var data := _read_json(path)
		if _is_valid_save(data):
			out.append({
				"path": path,
				"kind": str(data.get("kind", "auto")),
				"saved_at": float(data["saved_at"]),
				"room": str(data["state"].get("current_room_title", data["state"].get("current_room", ""))),
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["saved_at"] > b["saved_at"])
	return out


func has_any_save() -> bool:
	return not list_saves().is_empty()


## Lädt den neuesten Stand in GameState. Gibt false zurück, wenn es keinen gibt.
func load_latest() -> bool:
	var saves := list_saves()
	if saves.is_empty():
		return false
	return load_path(saves[0]["path"], false)


## Lädt einen bestimmten Stand. Mit notify=true wird `loaded` ausgelöst,
## worauf Main den Raum neu aufbaut.
func load_path(path: String, notify: bool = true) -> bool:
	var data := _read_json(path)
	if not _is_valid_save(data):
		return false
	GameState.from_dict(data["state"])
	if notify:
		loaded.emit()
	return true


func _is_valid_save(data: Dictionary) -> bool:
	return data.has("saved_at") and data.has("state") and data["state"] is Dictionary \
		and int(data.get("version", 0)) <= SAVE_VERSION


# --- Dateizugriff ------------------------------------------------------------

func _write_json(path: String, payload: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Speichern fehlgeschlagen (%s): %s" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_warning("Umbenennen fehlgeschlagen (%s): %s" % [path, error_string(err)])
		return false
	return true


## Liest eine JSON-Datei. Fehlt sie oder ist sie kaputt, wird die .tmp-Datei
## probiert (Absturz zwischen Schreiben und Umbenennen). Sonst: leeres Dictionary.
func _read_json(path: String) -> Dictionary:
	for candidate in [path, path + ".tmp"]:
		if not FileAccess.file_exists(candidate):
			continue
		# JSON-Instanz statt JSON.parse_string: kaputte Dateien erzeugen so keinen Fehler-Spam im Log.
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
			return json.data
	return {}
