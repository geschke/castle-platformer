extends Node
## Settings (not part of any save game): language, volumes, mute, autosave.
## Stored in user://settings.cfg (ConfigFile). A new game or a deleted save never touches it.
## The volumes are only stored for now; they take effect once the audio buses exist.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "settings"
## Before this file existed, autosave on/off lived here (read once, then left alone).
const OLD_PATH := "user://settings.json"
## Language id -> its name in its own language (never translated). A new language: a line
## here, translations/<id>.po copied from castle.pot, and the file in project.godot.
const LANGUAGES := {"en": "English", "de": "Deutsch"}
const DEFAULTS := {"music": 0.7, "sfx": 0.9, "voice": 0.9, "muted": false, "autosave": true}

## false: changes are not written to disk (the smoke test, so it never changes real settings).
var persist: bool = true

var _values := {}
var _language: String = ""


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	_values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	var found := cfg.load(PATH) == OK
	if found:
		for key in DEFAULTS:
			_values[key] = cfg.get_value(SECTION, key, DEFAULTS[key])
	else:
		_values["autosave"] = _old_autosave()
	var lang: String = cfg.get_value(SECTION, "language", "") if found else ""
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
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "language", _language)
	for key in DEFAULTS:
		cfg.set_value(SECTION, key, _values[key])
	cfg.save(PATH)


func _old_autosave() -> bool:
	if not FileAccess.file_exists(OLD_PATH):
		return DEFAULTS["autosave"]
	var data = JSON.parse_string(FileAccess.get_file_as_string(OLD_PATH))
	return bool(data.get("autosave_enabled", true)) if data is Dictionary else DEFAULTS["autosave"]
