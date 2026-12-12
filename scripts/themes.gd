extends RefCounted
## Room themes: the look of a whole building family (castle, school, later e.g. factory).
## All data lives in assets/tiles/themes.json; this script only reads it (static, no state but a
## cache). Use it with preload("res://scripts/themes.gd"), no class_name (see CLAUDE.md).
##
## A room has three values (room.gd): theme (castle, school ...), look (a variant within the
## theme: "default" for the castle, "new", "old", "shell" ... for the school) and tone (light,
## mid, dark from the floor, or outdoor). Together they pick
##   assets/tiles/tilesets/<theme>_<look>_<tone>.tres   (built by tools/build_tiles.gd)
## A theme also owns its door and stairs looks: their ids start with "<theme>_" (school_glass).
## Ids without the prefix of another theme belong to the castle, so the eleven old castle doors
## keep their names.

const DATA := "res://assets/tiles/themes.json"
const ASSETS := "res://assets/"
const TILESET_PATH := "res://assets/tiles/tilesets/%s_%s_%s.tres"
const DEFAULT_THEME := "castle"
const DEFAULT_LOOK := "default"
## The layers of a look: solid tiles, platforms, background, and the optional floor surface
## (alternative tile FLOOR_ALT of every solid tile, "%" in a room sketch).
const LAYERS := ["stone", "wood", "background"]
const FLOOR := "floor"
const FLOOR_ALT := 1

static var _data: Dictionary = {}


## theme id -> {edges, looks}; the "_doc" entry is skipped.
static func all() -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if parsed is Dictionary:
			for key in parsed:
				if not str(key).begins_with("_"):
					_data[key] = parsed[key]
		else:
			push_error("themes.json could not be read")
	return _data


static func theme_ids() -> Array:
	return all().keys()


static func has_theme(theme: String) -> bool:
	return all().has(theme)


## Outline style of the theme's tiles: "rough" (castle stone) or "straight" (school).
static func edges(theme: String) -> String:
	return str(all().get(theme, {}).get("edges", "rough"))


static func looks(theme: String) -> Array:
	return all().get(theme, {}).get("looks", {}).keys()


static func tones(theme: String, look: String) -> Array:
	return _look(theme, look).get("tones", [])


## True if the combination exists (and so does its TileSet, once build_tiles.gd ran).
static func is_valid(theme: String, look: String, tone: String) -> bool:
	return tone in tones(theme, look)


static func tileset_path(theme: String, look: String, tone: String) -> String:
	return TILESET_PATH % [theme, look, tone]


## Resource path of a layer texture ("stone", "wood", "background", "floor"), "" if the look has
## no such layer (only "floor" is optional).
static func texture_path(theme: String, look: String, tone: String, layer: String) -> String:
	var look_data := _look(theme, look)
	var path = look_data.get(tone, {}).get(layer, look_data.get(layer, ""))
	if str(path) == "":
		return ""
	return ASSETS + (str(path) % tone if "%s" in str(path) else str(path))


static func has_floor(theme: String, look: String, tone: String) -> bool:
	return texture_path(theme, look, tone, FLOOR) != ""


## The theme a door or stairs look belongs to: the theme whose prefix it carries, else the castle.
static func theme_of_look(look_id: String) -> String:
	for theme in theme_ids():
		if theme != DEFAULT_THEME and look_id.begins_with(str(theme) + "_"):
			return theme
	return DEFAULT_THEME


## The ids of one theme out of a list of door or stairs looks. If the theme has none of its own
## (e.g. no school stairs yet), all ids are returned, so "auto" always finds a look.
static func ids_of_theme(ids: Array, theme: String) -> Array:
	var out := []
	for id in ids:
		if theme_of_look(str(id)) == theme:
			out.append(id)
	return out if not out.is_empty() else ids.duplicate()


static func _look(theme: String, look: String) -> Dictionary:
	return all().get(theme, {}).get("looks", {}).get(look, {})
