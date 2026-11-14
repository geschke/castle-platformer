extends CanvasLayer
## Menu with four views:
##   pause     (Esc): Resume, Save, Load, Autosave on/off, New Game, Quit
##   load      list of save games
##   mode      choose the game mode for a new game (also shown on the very first start)
##   game_over New Game, Load, Quit (quitting does NOT autosave here)
## Keeps running while the game is paused (process_mode = Always in main.tscn).

signal new_game_requested(mode: String)

var _pause_box: VBoxContainer
var _load_box: VBoxContainer
var _mode_box: VBoxContainer
var _over_box: VBoxContainer
var _autosave_check: CheckButton
var _mode_back: Button
## The view that "Back" returns to: "pause" or "game_over".
var _home: String = "pause"
## Game over or first start: Esc does not close the menu.
var _locked: bool = false


func _ready() -> void:
	visible = false
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			if not _locked:
				_close()
		elif not get_parent()._changing:  # don't pause in the middle of a screen fade
			_open()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var stack := VBoxContainer.new()
	margin.add_child(stack)

	_pause_box = _make_box(stack, "Paused")
	_add_button(_pause_box, "Resume", _close)
	_add_button(_pause_box, "Save (F5)", _on_save_pressed)
	_add_button(_pause_box, "Load …", _show_load)
	_autosave_check = CheckButton.new()
	_autosave_check.text = "Autosave"
	_autosave_check.toggled.connect(func(on: bool) -> void: SaveManager.set_autosave_enabled(on))
	_pause_box.add_child(_autosave_check)
	_add_button(_pause_box, "New Game", _show_mode)
	_add_button(_pause_box, "Quit", _on_quit_pressed)

	_mode_box = _make_box(stack, "New Game")
	for mode in GameState.MODES:
		var text: String = {
			"relaxed": "Relaxed – no enemies, infinite lives",
			"beginner": "Beginner – 5 lives",
		}.get(mode, GameState.MODES[mode]["title"])
		_add_button(_mode_box, text, _on_mode_chosen.bind(mode))
	_mode_back = _add_button(_mode_box, "Back", _show_home)

	_over_box = _make_box(stack, "Game Over")
	_add_button(_over_box, "New Game", _show_mode)
	_add_button(_over_box, "Load …", _show_load)
	_add_button(_over_box, "Quit", func() -> void: get_tree().quit())  # no autosave in game over

	_load_box = VBoxContainer.new()
	_load_box.add_theme_constant_override("separation", 10)
	stack.add_child(_load_box)
	_show_only(null)


func _make_box(parent: Control, title_text: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)
	return box


func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _show_only(box: VBoxContainer) -> void:
	for b in [_pause_box, _load_box, _mode_box, _over_box]:
		b.visible = b == box
	if box != null:
		for child in box.get_children():
			if child is Button and child.visible:
				child.grab_focus()
				break


# --- Opening -----------------------------------------------------------------

func _open() -> void:
	visible = true
	get_tree().paused = true
	_home = "pause"
	_locked = false
	_autosave_check.set_pressed_no_signal(SaveManager.autosave_enabled)
	_show_main()


## Very first start without any save game: choose a mode, no way back.
func open_first_start() -> void:
	visible = true
	get_tree().paused = true
	_locked = true
	_show_mode()
	_mode_back.visible = false


func open_game_over() -> void:
	visible = true
	get_tree().paused = true
	_home = "game_over"
	_locked = true
	_show_only(_over_box)


func _close() -> void:
	visible = false
	_locked = false
	get_tree().paused = false


# --- Views -------------------------------------------------------------------

func _show_main() -> void:
	_show_only(_pause_box)


func _show_home() -> void:
	if _home == "game_over":
		_show_only(_over_box)
	else:
		_show_main()


func _show_mode() -> void:
	_mode_back.visible = true
	_show_only(_mode_box)


func _show_load() -> void:
	for child in _load_box.get_children():
		child.queue_free()

	var title := Label.new()
	title.text = "Load Game"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	_load_box.add_child(title)

	var focus_target: Button = null
	for entry in SaveManager.list_saves():
		var kind := "Manual" if entry["kind"] == "manual" else "Autosave"
		var text := "%s · %s · %s · %s" % [kind, entry["room"], entry["mode"], _format_time(entry["saved_at"])]
		var button := _add_button(_load_box, text, _on_load_pressed.bind(entry["path"]))
		if focus_target == null:
			focus_target = button

	if focus_target == null:
		var empty := Label.new()
		empty.text = "No saved games yet."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_load_box.add_child(empty)

	var back := _add_button(_load_box, "Back", _show_home)
	for b in [_pause_box, _mode_box, _over_box]:
		b.visible = false
	_load_box.visible = true
	(focus_target if focus_target != null else back).grab_focus()


## Local time as ISO date (language-neutral until i18n arrives).
func _format_time(unix: float) -> String:
	var offset_seconds := int(Time.get_time_zone_from_system()["bias"]) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + offset_seconds)
	return "%04d-%02d-%02d %02d:%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"]]


# --- Actions -----------------------------------------------------------------

func _on_load_pressed(path: String) -> void:
	_close()
	SaveManager.load_path(path)


func _on_save_pressed() -> void:
	SaveManager.save_manual()
	_close()


func _on_mode_chosen(mode: String) -> void:
	_close()
	new_game_requested.emit(mode)


func _on_quit_pressed() -> void:
	SaveManager.autosave()
	get_tree().quit()
