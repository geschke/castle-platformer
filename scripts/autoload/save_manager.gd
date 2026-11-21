extends Node
## Saving and loading.
##
## Everything lies in the active player's folder (PlayerProfiles.dir(), below called <dir>);
## without an active player nothing is saved and there is nothing to load.
## Every building has its own files, so playing one building never overwrites another:
## - Manual save: <dir><building>_manual.json (F5 or menu)
## - Autosave: 3 rotating files (<building>_autosave_0..2.json); the oldest slot is always
##   overwritten. That way you can go back one or two steps in an emergency.
## - <dir>progress.json: buildings cleared so far, over all games of this player (like the
##   settings, a new game does not touch it).
## - Files are written to a .tmp file first and then renamed, so a crash in the
##   middle of saving never leaves a half-written save behind.
## - The last SAFE position from GameState is saved, not the current one.
##   This makes "save anywhere" possible without ever loading mid-jump above
##   spikes or into a hopeless situation.

signal saved(kind: String)
signal loaded

const SAVE_VERSION := 1
const AUTOSAVE_SLOTS := 3
const AUTOSAVE_INTERVAL := 30.0
const PROGRESS_FILE := "progress.json"

## On/off lives in Settings (the player's settings.cfg), with the other settings.
var autosave_enabled: bool:
	get:
		return bool(Settings.get_value("autosave"))
## Ids of the buildings whose treasure was found (in any game of the active player).
var buildings_done: Array[String] = []
## Set by Main once a game is running. Nothing is saved before that.
var game_running: bool = false

var _timer: Timer


func _ready() -> void:
	load_progress()
	_timer = Timer.new()
	_timer.wait_time = AUTOSAVE_INTERVAL
	_timer.one_shot = false
	_timer.autostart = true
	_timer.timeout.connect(autosave)
	add_child(_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		autosave()
		PlayerProfiles.flush_play_time()


# --- Settings ----------------------------------------------------------------

func set_autosave_enabled(value: bool) -> void:
	Settings.set_value("autosave", value)


# --- Progress over all games -------------------------------------------------

func mark_building_done(id: String) -> void:
	if not buildings_done.has(id):
		buildings_done.append(id)
		if PlayerProfiles.has_active():
			_write_json(PlayerProfiles.dir() + PROGRESS_FILE, {"buildings_done": buildings_done})


func is_building_done(id: String) -> bool:
	return buildings_done.has(id)


## Reads the active player's progress (PlayerProfiles calls it after a player change).
func load_progress() -> void:
	buildings_done = []
	if PlayerProfiles.has_active():
		buildings_done = GameState._strings(_read_json(PlayerProfiles.dir() + PROGRESS_FILE).get("buildings_done", []))


# --- Saving ------------------------------------------------------------------

func manual_path(building: String = "") -> String:
	return PlayerProfiles.dir() + "%s_manual.json" % (GameState.building if building == "" else building)


func save_manual() -> bool:
	if not game_running or GameState.game_over or not PlayerProfiles.has_active():
		return false
	var ok := _write_json(manual_path(), _payload("manual"))
	if ok:
		PlayerProfiles.flush_play_time()
		saved.emit("manual")
	return ok


func autosave() -> bool:
	if not autosave_enabled or not game_running or GameState.game_over or not PlayerProfiles.has_active():
		return false
	var ok := _write_json(_autosave_path(_next_autosave_slot()), _payload("auto"))
	if ok:
		PlayerProfiles.flush_play_time()
		saved.emit("auto")
	return ok


func _payload(kind: String) -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"kind": kind,
		"saved_at": Time.get_unix_time_from_system(),
		"state": GameState.to_dict(),
	}


func _autosave_path(slot: int, building: String = "") -> String:
	return PlayerProfiles.dir() + "%s_autosave_%d.json" % [GameState.building if building == "" else building, slot]


## Use a free slot of the current building, otherwise its oldest one.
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


# --- Loading -----------------------------------------------------------------

## All existing saves of the active player (all buildings), newest first:
## [{path, kind, saved_at, room, mode, building}]
func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not PlayerProfiles.has_active():
		return out
	var paths: Array[String] = []
	for building in GameState.BUILDINGS:
		paths.append(manual_path(building))
		for slot in AUTOSAVE_SLOTS:
			paths.append(_autosave_path(slot, building))
	for path in paths:
		var data := _read_json(path)
		if _is_valid_save(data):
			out.append({
				"path": path,
				"building": GameState.building_title(str(data["state"].get("building", GameState.DEFAULT_BUILDING))),
				"kind": str(data.get("kind", "auto")),
				"saved_at": float(data["saved_at"]),
				"room": str(data["state"].get("current_room_title", data["state"].get("current_room", ""))),
				"mode": str(GameState.MODES.get(str(data["state"].get("mode", GameState.DEFAULT_MODE)),
						GameState.MODES[GameState.DEFAULT_MODE])["title"]),
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["saved_at"] > b["saved_at"])
	return out


func has_any_save() -> bool:
	return not list_saves().is_empty()


## Loads the newest save into GameState. Returns false if there is none.
func load_latest() -> bool:
	var saves := list_saves()
	if saves.is_empty():
		return false
	return load_path(saves[0]["path"], false)


## Loads a specific save. With notify=true `loaded` is emitted,
## and Main rebuilds the room in response.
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


# --- File access -------------------------------------------------------------

func _write_json(path: String, payload: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Saving failed (%s): %s" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_warning("Renaming failed (%s): %s" % [path, error_string(err)])
		return false
	return true


## Reads a JSON file. If it is missing or broken, the .tmp file is tried
## (crash between writing and renaming). Otherwise: empty dictionary.
func _read_json(path: String) -> Dictionary:
	for candidate in [path, path + ".tmp"]:
		if not FileAccess.file_exists(candidate):
			continue
		# JSON instance instead of JSON.parse_string: broken files don't spam the log with errors.
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
			return json.data
	return {}
