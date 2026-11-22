extends Node
## Settings (not part of any save game): language, volumes, mute, autosave.
## Every player has their own: <player folder>/settings.cfg (ConfigFile, see PlayerProfiles).
## Without an active player the values only live in memory; a new player takes them over.
## The volumes and mute act on the audio buses (AudioManager.apply_volumes() on `changed`).

signal changed

const FILE := "settings.cfg"
const SECTION := "settings"
## Language id -> its name in its own language (never translated). A new language: a line
## here, translations/<id>.po copied from castle.pot, and the file in project.godot.
const LANGUAGES := {"en": "English", "de": "Deutsch"}
const DEFAULTS := {"music": 0.7, "sfx": 0.9, "voice": 0.9, "muted": false, "autosave": true}

## false: changes are not written to disk (screenshot scripts and other tools).
var persist: bool = true

var _values := DEFAULTS.duplicate()
var _language: String = ""


func _ready() -> void:
	set_language(system_language(OS.get_locale_language()), false)
	load_settings()


## The active player's settings file, "" without an active player.
func path() -> String:
	var d: String = PlayerProfiles.dir()
	return "" if d == "" else d + FILE


## Reads the active player's settings. Without a file (a new player) the values in use stay
## and are written to the new file.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if path() == "" or cfg.load(path()) != OK:
		_save()
		changed.emit()
		return
	_values = DEFAULTS.duplicate()
	for key in DEFAULTS:
		_values[key] = cfg.get_value(SECTION, key, DEFAULTS[key])
	var lang: String = cfg.get_value(SECTION, "language", "")
	set_language(lang if LANGUAGES.has(lang) else system_language(OS.get_locale_language()), false)


## The language when none is chosen yet (pure): German systems get German, all others English.
static func system_language(locale: String) -> String:
	return "de" if locale.begins_with("de") else "en"


func language() -> String:
	return _language


func set_language(id: String, save := true) -> void:
	if not LANGUAGES.has(id):
		return
	_language = id
	TranslationServer.set_locale(id)
	if save:
		_save()
	changed.emit()


func get_value(key: String) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_warning("unknown setting '%s'" % key)
		return
	_values[key] = value
	_save()
	changed.emit()


## Everything back to the defaults except the language (that would be a surprise).
func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate()
	_save()
	changed.emit()


func _save() -> void:
	if not persist or path() == "":
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "language", _language)
	for key in DEFAULTS:
		cfg.set_value(SECTION, key, _values[key])
	cfg.save(path())
