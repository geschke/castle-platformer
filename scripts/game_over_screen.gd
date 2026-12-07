extends CanvasLayer
## Game over picture (assets/ui/game_over.png, without text; without it a dark placeholder),
## "GAME OVER" on top, a dry quip and a few numbers of this game (on a dark gradient at the bottom,
## the picture is bright). Fades in; main opens the small menu on top after
## MENU_DELAY (Load last save, New Game, Main menu). Removed by main when a game starts.

const PICTURE_PATH := "res://assets/ui/game_over.png"
const PLACEHOLDER_COLOR := Color(0.07, 0.06, 0.09)
const SHADE_TOP := 470.0      # dark gradient behind the numbers: clear here ...
const SHADE_ALPHA := 0.65     # ... black with this opacity at the bottom edge
const OUTLINE := 8
const FADE_IN := 1.0       # seconds
const MENU_DELAY := 1.5    # seconds until the menu appears (nobody presses the picture away)
## Translation keys are the English sentences (German in de.po). Tired and dry, never mean.
const QUIPS := [
	"Arnold needs a coffee first.",
	"Arnold sits down. Just for a minute.",
	"The castle wins this round.",
	"Arnold files a complaint. Nobody reads it.",
]

static var _last_quip: int = -1   # never the same quip twice in a row

var picture_path := PICTURE_PATH   # the test points it elsewhere to check the placeholder
var title_label: Label
var _root: Control


func _ready() -> void:
	layer = 9  # above HUD and map, below the menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	if ResourceLoader.exists(picture_path):
		var picture := TextureRect.new()
		picture.texture = load(picture_path)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_root.add_child(picture)
		_root.add_child(_shade())
	else:
		var bg := ColorRect.new()
		bg.color = PLACEHOLDER_COLOR
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.add_child(bg)
	title_label = _label("GAME OVER", 72, 70, false)
	_root.add_child(title_label)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, FADE_IN)


## Fills in the quip and the numbers (lines from stat_lines()).
func show_text(quip: String, lines: Array) -> void:
	_root.add_child(_label(quip, 26, 190, true))
	var y := 520.0
	for line in lines:
		_root.add_child(_label(line, 20, y, true))
		y += 30.0


func _label(text: String, size: int, y: float, translated: bool) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if not translated else Node.AUTO_TRANSLATE_MODE_INHERIT
	l.text = text
	l.position = Vector2(0, y)
	l.size = Vector2(1280, size * 1.6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", OUTLINE)
	return l


## Clear at SHADE_TOP, black with SHADE_ALPHA at the bottom: keeps the numbers readable.
func _shade() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0, 0, 0, SHADE_ALPHA))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.position = Vector2(0, SHADE_TOP)
	rect.size = Vector2(1280, 720 - SHADE_TOP)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A quip (translated), never the same as the last one.
static func next_quip(random: RandomNumberGenerator) -> String:
	_last_quip = AudioManager.pick_variant(QUIPS.size(), _last_quip, random)
	return TranslationServer.translate(QUIPS[_last_quip])


## Pure: the number lines for the stats that are there (a missing key = no line).
## Keys: play_time (seconds), coins, enemies, rooms, buildings.
## A value with "<key>_total" in stats is shown as "12 / 20". The end view adds curiosities.
static func stat_lines(stats: Dictionary) -> Array:
	var out := []
	if stats.has("play_time"):
		out.append(TranslationServer.translate("Time: %s") % GameState.format_play_time(stats["play_time"]))
	_add_line(out, stats, "coins", "Coins: %d", "Coins: %d / %d")
	if stats.has("curiosities") and stats.has("curiosities_total"):
		out.append(TranslationServer.translate("Curiosities %d/%d") % [int(stats["curiosities"]), int(stats["curiosities_total"])])
	_add_line(out, stats, "enemies", "Enemies defeated: %d", "Enemies defeated: %d / %d")
	_add_line(out, stats, "rooms", "Rooms visited: %d", "Rooms visited: %d / %d")
	_add_line(out, stats, "buildings", "Buildings cleared: %d", "Buildings cleared: %d / %d")
	return out


static func _add_line(out: Array, stats: Dictionary, key: String, single: String, with_total: String) -> void:
	if not stats.has(key):
		return
	if stats.has(key + "_total"):
		out.append(TranslationServer.translate(with_total) % [int(stats[key]), int(stats[key + "_total"])])
	else:
		out.append(TranslationServer.translate(single) % int(stats[key]))


## The numbers of the running game and the active player. With the map (map_view.gd) also
## the totals: coins lying in the building plus one per enemy met, enemies met (the rolls
## happen on the first visit, so the total grows while exploring), rooms of the building,
## buildings in the menu. Without any enemy met in this game the enemy line is left out.
static func current_stats(map: Node = null) -> Dictionary:
	var stats := {
		"play_time": GameState.play_time,
		"coins": GameState.coins,
		"enemies": GameState.defeated_enemies.size(),
		"rooms": GameState.visited_rooms.size(),
		"buildings": SaveManager.buildings_done.size(),
	}
	if map == null:
		return stats
	var met: int = GameState.enemies_met()
	stats["coins_total"] = int(map.coin_total(GameState.building)) + met
	if met > 0 or GameState.defeated_enemies.size() > 0:
		stats["enemies_total"] = maxi(met, GameState.defeated_enemies.size())
	else:
		stats.erase("enemies")
	stats["rooms_total"] = int(map.room_counts().get(GameState.building, 0))
	stats["buildings_total"] = GameState.menu_buildings().size()
	return stats
