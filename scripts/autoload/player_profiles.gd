extends Node
## Player profiles: several people on one computer keep their own saves and settings.
## A profile is a name plus a folder user://players/<id>/ (order, not security: no password).
##
## - id = the first 16 hex characters of SHA-256 of the trimmed, lower-case name, so the same
##   name (however it is written) always gives the same folder.
## - In the folder: profile.cfg (display_name, created, last_played, play_time_total),
##   settings.cfg, progress.json and the save games (see SaveManager).
## - user://players.cfg only remembers the last active player (last_player = id).
## - Without an active player nothing is written: settings live in memory, there are no saves.
## Settings and SaveManager build their paths from dir().

signal changed

const ROOT := "user://players/"
const GLOBAL_PATH := "user://players.cfg"
const PROFILE_FILE := "profile.cfg"
const SECTION := "profile"
const MAX_NAME_LENGTH := 20

## false: players.cfg is never written (the smoke test, so it never changes the real last player).
var remember: bool = true
## The active player's id, "" = nobody.
var active: String = ""
## Play time since the last save; added to play_time_total whenever the game saves.
var unsaved_time: float = 0.0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GLOBAL_PATH) == OK:
		var id: String = str(cfg.get_value("players", "last_player", ""))
		if id != "" and FileAccess.file_exists(_profile_path(id)):
			active = id


# --- Names (pure) ------------------------------------------------------------

## Removes control characters and the spaces around the name.
static func clean_name(raw: String) -> String:
	var out := ""
	for i in raw.length():
		var c := raw.unicode_at(i)
		if c >= 32 and c != 127:
			out += char(c)
	return out.strip_edges()


## "" when the name is fine, otherwise "empty" or "too_long".
static func name_error(raw: String) -> String:
	var n := clean_name(raw)
	if n.is_empty():
		return "empty"
	if n.length() > MAX_NAME_LENGTH:
		return "too_long"
	return ""


static func id_for(player_name: String) -> String:
	return clean_name(player_name).to_lower().sha256_text().substr(0, 16)


# --- Profiles ----------------------------------------------------------------

## The active player's folder with a trailing slash, "" without an active player.
func dir() -> String:
	return "" if active == "" else ROOT + active + "/"


func has_active() -> bool:
	return active != ""


func display_name(id: String = "") -> String:
	return str(_read_profile(active if id == "" else id).get("display_name", ""))


## All players, most recently played first: [{id, name, last_played, play_time_total, buildings_done}]
func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(ROOT):
		return out
	for id in DirAccess.get_directories_at(ROOT):
		var p := _read_profile(id)
		if not p.has("display_name"):
			continue
		var done := 0
		var json := JSON.new()
		var progress := ROOT + id + "/progress.json"
		if FileAccess.file_exists(progress) and json.parse(FileAccess.get_file_as_string(progress)) == OK \
				and json.data is Dictionary:
			done = (json.data as Dictionary).get("buildings_done", []).size()
		out.append({"id": id, "name": str(p["display_name"]), "last_played": float(p.get("last_played", 0.0)),
				"play_time_total": float(p.get("play_time_total", 0.0)), "buildings_done": done})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["last_played"] > b["last_played"])
	return out


## The id of an existing player with this name, "" if there is none. A folder that belongs to a
## different name (a hash collision, practically never) gives "!".
func find(player_name: String) -> String:
	var id := id_for(player_name)
	var p := _read_profile(id)
	if not p.has("display_name"):
		return ""
	if id_for(str(p["display_name"])) != id or clean_name(str(p["display_name"])).to_lower() \
			!= clean_name(player_name).to_lower():
		push_error("player folder %s belongs to another name" % id)
		return "!"
	return id


## Creates a player and makes it active. The settings currently in use carry over.
## Returns the id, or "" if the name is not allowed or already taken.
func create(player_name: String) -> String:
	if name_error(player_name) != "" or find(player_name) != "":
		return ""
	var id := id_for(player_name)
	DirAccess.make_dir_recursive_absolute(ROOT + id)
	var now := Time.get_unix_time_from_system()
	_write_profile(id, {"display_name": clean_name(player_name), "created": now, "last_played": now,
			"play_time_total": 0.0})
	activate(id)
	return id


## Makes a player active and remembers it as the last one. Its settings and progress are loaded.
func activate(id: String) -> void:
	if not FileAccess.file_exists(_profile_path(id)):
		return
	active = id
	unsaved_time = 0.0
	var p := _read_profile(id)
	p["last_played"] = Time.get_unix_time_from_system()
	_write_profile(id, p)
	_remember()
	Settings.load_settings()
	SaveManager.load_progress()
	changed.emit()


## Deletes a player's folder with everything in it. Deleting the active player leaves nobody active.
func delete(id: String) -> void:
	if id == "" or not DirAccess.dir_exists_absolute(ROOT + id):
		return
	_remove_tree(ROOT + id)
	if id == active:
		active = ""
		_remember()
		SaveManager.load_progress()
		changed.emit()


## Adds the play time since the last call to the active player's total (called when saving).
func flush_play_time() -> void:
	if active == "":
		return
	var p := _read_profile(active)
	p["play_time_total"] = float(p.get("play_time_total", 0.0)) + unsaved_time
	p["last_played"] = Time.get_unix_time_from_system()
	unsaved_time = 0.0
	_write_profile(active, p)


# --- Files -------------------------------------------------------------------

func _profile_path(id: String) -> String:
	return ROOT + id + "/" + PROFILE_FILE


func _read_profile(id: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if id == "" or cfg.load(_profile_path(id)) != OK:
		return {}
	var out := {}
	for key in cfg.get_section_keys(SECTION):
		out[key] = cfg.get_value(SECTION, key)
	return out


func _write_profile(id: String, data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in data:
		cfg.set_value(SECTION, key, data[key])
	cfg.save(_profile_path(id))


func _remember() -> void:
	if not remember:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("players", "last_player", active)
	cfg.save(GLOBAL_PATH)


static func _remove_tree(path: String) -> void:
	for d in DirAccess.get_directories_at(path):
		_remove_tree(path + "/" + d)
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	DirAccess.remove_absolute(path)
