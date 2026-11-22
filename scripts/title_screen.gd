extends CanvasLayer
## Title screen, only at program start: full-screen picture (assets/ui/title.png, the game name is
## part of it; without it a dark placeholder with the name) and a slowly pulsing "Press any key".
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

var credits: Control
var _time: float = 0.0
var _idle: float = 0.0
var _leaving: bool = false
var _prompt: Label
var _fade: ColorRect


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.play_music("menu")  # goes on without a break in the main menu
	if ResourceLoader.exists(TITLE_PATH):
		var picture := TextureRect.new()
		picture.texture = load(TITLE_PATH)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(picture)
	else:
		var bg := ColorRect.new()
		bg.color = PLACEHOLDER_COLOR
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var name_label := Label.new()
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_label.text = str(ProjectSettings.get_setting("application/config/name", ""))
		name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		name_label.offset_bottom = -160
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 56)
		add_child(name_label)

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


# --- Rules (pure) ------------------------------------------------------------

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
