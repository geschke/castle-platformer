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
static func stat_lines(stats: Dictionary) -> Array:
	var out := []
	if stats.has("play_time"):
		out.append(TranslationServer.translate("Time: %s") % GameState.format_play_time(stats["play_time"]))
	if stats.has("coins"):
		out.append(TranslationServer.translate("Coins: %d") % int(stats["coins"]))
	if stats.has("enemies"):
		out.append(TranslationServer.translate("Enemies defeated: %d") % int(stats["enemies"]))
	if stats.has("rooms"):
		out.append(TranslationServer.translate("Rooms visited: %d") % int(stats["rooms"]))
	if stats.has("buildings"):
		out.append(TranslationServer.translate("Buildings cleared: %d") % int(stats["buildings"]))
	return out


## The numbers of the running game and the active player.
static func current_stats() -> Dictionary:
	return {
		"play_time": GameState.play_time,
		"coins": GameState.coins,
		"enemies": GameState.defeated_enemies.size(),
		"rooms": GameState.visited_rooms.size(),
		"buildings": SaveManager.buildings_done.size(),
	}
