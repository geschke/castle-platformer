extends CanvasLayer
## Pause menu (Esc): Resume, Save, Load, Autosave on/off, New Game, Quit.
## Keeps running while the game is paused (process_mode = Always in main.tscn).

signal new_game_requested

var _main_box: VBoxContainer
var _load_box: VBoxContainer
var _autosave_check: CheckButton
var _first_button: Button


func _ready() -> void:
	visible = false
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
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

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 10)
	stack.add_child(_main_box)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_main_box.add_child(title)

	_first_button = _add_button(_main_box, "Resume", _close)
	_add_button(_main_box, "Save (F5)", _on_save_pressed)
	_add_button(_main_box, "Load …", _show_load)

	_autosave_check = CheckButton.new()
	_autosave_check.text = "Autosave"
	_autosave_check.toggled.connect(func(on: bool) -> void: SaveManager.set_autosave_enabled(on))
	_main_box.add_child(_autosave_check)

	_add_button(_main_box, "New Game", _on_new_game_pressed)
	_add_button(_main_box, "Quit", _on_quit_pressed)

	_load_box = VBoxContainer.new()
	_load_box.add_theme_constant_override("separation", 10)
	_load_box.visible = false
	stack.add_child(_load_box)


func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _open() -> void:
	visible = true
	get_tree().paused = true
	_autosave_check.set_pressed_no_signal(SaveManager.autosave_enabled)
	_show_main()


func _close() -> void:
	visible = false
	get_tree().paused = false


func _show_main() -> void:
	_load_box.visible = false
	_main_box.visible = true
	_first_button.grab_focus()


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
		var text := "%s · %s · %s" % [kind, entry["room"], _format_time(entry["saved_at"])]
		var button := _add_button(_load_box, text, _on_load_pressed.bind(entry["path"]))
		if focus_target == null:
			focus_target = button

	if focus_target == null:
		var empty := Label.new()
		empty.text = "No saved games yet."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_load_box.add_child(empty)

	var back := _add_button(_load_box, "Back", _show_main)
	_main_box.visible = false
	_load_box.visible = true
	(focus_target if focus_target != null else back).grab_focus()


## Local time as ISO date (language-neutral until i18n arrives).
func _format_time(unix: float) -> String:
	var offset_seconds := int(Time.get_time_zone_from_system()["bias"]) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + offset_seconds)
	return "%04d-%02d-%02d %02d:%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"]]


func _on_load_pressed(path: String) -> void:
	_close()
	SaveManager.load_path(path)


func _on_save_pressed() -> void:
	SaveManager.save_manual()
	_close()


func _on_new_game_pressed() -> void:
	_close()
	new_game_requested.emit()


func _on_quit_pressed() -> void:
	SaveManager.autosave()
	get_tree().quit()
