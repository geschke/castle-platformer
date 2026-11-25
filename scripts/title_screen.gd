extends CanvasLayer
## Title screen, only at program start: full-screen picture (assets/ui/title.png, without text;
## without it a dark placeholder), the game name from project.godot drawn on top (top left, the sky
## of the picture) and a slowly pulsing "Press any key".
## Any key, mouse button or gamepad button (after INPUT_LOCK) fades over to the main menu:
## `finished` is emitted, then the node frees itself. Without input for TITLE_IDLE_TO_CREDITS
## the credits run once, then again after the same idle time, and so on.
## The title music (group "menu") comes with the AudioManager.

signal finished

const TITLE_PATH := "res://assets/ui/title.png"
const CreditsOverlay := preload("res://scripts/credits_overlay.gd")
const INPUT_LOCK := 0.5
const TITLE_IDLE_TO_CREDITS := 30.0
const FADE_IN_TIME := 1.0
const FADE_OUT_TIME := 0.5
## "Press any key": one sine cycle per PROMPT_CYCLE seconds between these opacities.
const PROMPT_CYCLE := 2.5
const PROMPT_MIN_ALPHA := 0.25
const PROMPT_MAX_ALPHA := 1.0
const PLACEHOLDER_COLOR := Color(0.06, 0.06, 0.09)
## Game name on top of the picture: top left corner of the text, it never reaches past TITLE_MAX_X
## (the right half of the picture is the castle). Too wide: the font gets smaller.
const TITLE_ANCHOR := Vector2(60, 70)
const TITLE_MAX_X := 560.0
const TITLE_FONT_SIZE := 96
const TITLE_MIN_FONT_SIZE := 40
const SUBTITLE := ""          # empty = no subtitle; neither name nor subtitle is translated
const SUBTITLE_FONT_SIZE := 32
const TITLE_FONT_PATH := ""   # later a free (OFL) font, e.g. "res://assets/ui/fonts/x.ttf"; empty = Godot default
const TITLE_COLOR := Color(1.0, 0.97, 0.9)
const TITLE_OUTLINE_COLOR := Color(0.1, 0.07, 0.05)
const TITLE_OUTLINE := 8

var credits: Control
var picture_path := TITLE_PATH   # the test points it elsewhere to check the placeholder
var title_label: Label
var _time: float = 0.0
var _idle: float = 0.0
var _leaving: bool = false
var _prompt: Label
var _fade: ColorRect


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.play_music("menu")  # goes on without a break in the main menu
	if ResourceLoader.exists(picture_path):
		var picture := TextureRect.new()
		picture.texture = load(picture_path)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(picture)
	else:
		var bg := ColorRect.new()
		bg.color = PLACEHOLDER_COLOR
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	_add_title()

	_prompt = Label.new()
	_prompt.text = "Press any key"
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.offset_top = -90
	_prompt.offset_bottom = -50
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 24)
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_prompt.add_theme_constant_override("shadow_offset_x", 2)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_prompt)

	credits = CreditsOverlay.new()
	add_child(credits)
	credits.finished.connect(func() -> void: _idle = 0.0)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, FADE_IN_TIME)
	_update_prompt()


## Name (and subtitle) top left. The black fade rect lies above, so they fade with the picture.
func _add_title() -> void:
	var font: Font = load(TITLE_FONT_PATH) if TITLE_FONT_PATH != "" else ThemeDB.fallback_font
	var max_width := TITLE_MAX_X - TITLE_ANCHOR.x
	var box := VBoxContainer.new()
	box.position = TITLE_ANCHOR
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	var text := display_name(str(ProjectSettings.get_setting("application/config/name", "")))
	title_label = _title_text(text, fit_font_size(font, text, max_width, TITLE_FONT_SIZE), font, max_width)
	box.add_child(title_label)
	if SUBTITLE != "":
		box.add_child(_title_text(SUBTITLE, SUBTITLE_FONT_SIZE, font, max_width))


func _title_text(text: String, size: int, font: Font, max_width: float) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.custom_minimum_size.x = max_width
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TITLE_COLOR)
	l.add_theme_color_override("font_outline_color", TITLE_OUTLINE_COLOR)
	l.add_theme_constant_override("outline_size", TITLE_OUTLINE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 4)
	return l


# --- Rules (pure) ------------------------------------------------------------

## The game name without a bracket note: "Castle Platformer (Arbeitstitel)" -> "Castle Platformer".
static func display_name(raw: String) -> String:
	var cut := raw.find("(")
	return (raw.substr(0, cut) if cut >= 0 else raw).strip_edges()


## Largest font size (from `size` down to TITLE_MIN_FONT_SIZE) at which the longest word fits into
## max_width, so the name wraps between words and never runs into the picture's castle.
static func fit_font_size(font: Font, text: String, max_width: float, size: int) -> int:
	var widest := ""
	for word in text.split(" ", false):
		if word.length() > widest.length():
			widest = word
	while size > TITLE_MIN_FONT_SIZE \
			and font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + TITLE_OUTLINE > max_width:
		size -= 4
	return size


## Input counts only after the lock time, so nobody skips the picture by accident.
static func accepts_input(time: float) -> bool:
	return time >= INPUT_LOCK


## Opacity of "Press any key" at time t.
static func prompt_alpha(t: float) -> float:
	var s := 0.5 + 0.5 * sin(TAU * t / PROMPT_CYCLE)
	return lerpf(PROMPT_MIN_ALPHA, PROMPT_MAX_ALPHA, s)


## Idle timer: counts while no credits run; at TITLE_IDLE_TO_CREDITS the credits start and it
## begins again at 0. Returns {idle, start_credits}.
static func idle_step(idle: float, delta: float, credits_running: bool) -> Dictionary:
	if credits_running:
		return {"idle": 0.0, "start_credits": false}
	idle += delta
	if idle >= TITLE_IDLE_TO_CREDITS:
		return {"idle": 0.0, "start_credits": true}
	return {"idle": idle, "start_credits": false}


# --- Running -----------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if not _leaving:
		var step := idle_step(_idle, delta, credits.is_running())
		_idle = step["idle"]
		if step["start_credits"]:
			credits.play()
	_update_prompt()


func _update_prompt() -> void:
	_prompt.visible = not credits.is_running()
	_prompt.modulate.a = prompt_alpha(_time)


## Any key, mouse button or gamepad button. Every input is swallowed while the title shows,
## so nothing reaches the menu or the game behind it.
func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed)
	if not (pressed or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if pressed or (event is InputEventAction and event.pressed):
		press()


## What a key press does: nothing during the lock, otherwise stop the credits and leave.
func press() -> void:
	_idle = 0.0
	if _leaving or not accepts_input(_time):
		return
	_leaving = true
	credits.stop()
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, FADE_OUT_TIME)
	await tween.finished
	finished.emit()
	queue_free()
