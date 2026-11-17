extends CanvasLayer
## Menu with five views:
##   pause     (Esc): Resume, Inventory, Save, Load, Autosave on/off, New Game, Quit
##   inventory (I or from the pause menu): lives, coins, armor, keys, items
##   load      list of save games
##   mode      choose the game mode for a new game (also shown on the very first start)
##   game_over New Game, Load, Quit (quitting does NOT autosave here)
## Keeps running while the game is paused (process_mode = Always in main.tscn).

signal new_game_requested(mode: String)

const ItemPickup := preload("res://scripts/item_pickup.gd")
const INVENTORY_WIDTH := 480.0
const INVENTORY_LIST_HEIGHT := 320.0  # the item list scrolls beyond this
const INVENTORY_ROW_HEIGHT := 52.0

var _pause_box: VBoxContainer
var _inventory_box: VBoxContainer
var _load_box: VBoxContainer
var _mode_box: VBoxContainer
var _over_box: VBoxContainer
var _autosave_check: CheckButton
var _mode_back: Button
## The view that "Back" returns to: "pause" or "game_over".
var _home: String = "pause"
## Game over or first start: Esc does not close the menu.
var _locked: bool = false
## The inventory was opened with I during the game: closing it resumes the game.
var _inventory_direct: bool = false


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
	elif event.is_action_pressed("inventory"):
		if visible:
			if _inventory_box.visible:
				_close()
		elif can_open_inventory():
			open_inventory()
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
	_add_button(_pause_box, "Inventory (I)", _show_inventory)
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

	_inventory_box = VBoxContainer.new()
	_inventory_box.add_theme_constant_override("separation", 10)
	stack.add_child(_inventory_box)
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
	for b in [_pause_box, _inventory_box, _load_box, _mode_box, _over_box]:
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
	_inventory_direct = false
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


## Inventory with I: not during a room change, on the map or in game over.
func can_open_inventory() -> bool:
	var main := get_parent()
	var map := main.get_node_or_null("Map")
	return main.room != null and not main._changing and not GameState.game_over \
			and not (map != null and map.visible)


## Opens the inventory directly (I); closing it resumes the game.
func open_inventory() -> void:
	_open()
	_inventory_direct = true
	_show_inventory()


func _close() -> void:
	visible = false
	_locked = false
	_inventory_direct = false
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
	for b in [_pause_box, _inventory_box, _mode_box, _over_box]:
		b.visible = false
	_load_box.visible = true
	(focus_target if focus_target != null else back).grab_focus()


## Rebuilt on every opening: lives, coins, armor, keys and items with their texts.
func _show_inventory() -> void:
	for child in _inventory_box.get_children():
		_inventory_box.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "Inventory"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_inventory_box.add_child(title)

	var lives := "∞" if GameState.has_infinite_lives() else str(GameState.lives)
	var armor := "%d%%" % GameState.armor_percent() if GameState.has_armor() else "none"
	_inventory_box.add_child(_inventory_label(
			"Lives: %s    Coins: %d    Armor: %s" % [lives, GameState.coins, armor], 18))

	var keys_row := HBoxContainer.new()
	keys_row.add_theme_constant_override("separation", 6)
	keys_row.add_child(_inventory_label("Keys:", 18))
	if GameState.keys.is_empty():
		keys_row.add_child(_inventory_label("none", 18))
	for key in GameState.keys:
		keys_row.add_child(get_parent().hud.key_icon(GameState.key_color(key)))
		keys_row.add_child(_inventory_label(key, 18))
	_inventory_box.add_child(keys_row)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	if GameState.items.is_empty():
		list.add_child(_inventory_label("Nothing else in your pockets yet.", 16))
	for id in GameState.items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(28, 32)
		icon.draw.connect(func() -> void: ItemPickup.draw_pouch(icon, Vector2(14, 16), id, 1.0))
		row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		texts.add_child(_inventory_label(GameState.item_title(id), 18))
		var text := _inventory_label(str(GameState.ITEMS[id]["text"]), 14)
		text.modulate = Color(0.8, 0.8, 0.8)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = INVENTORY_WIDTH - 60.0
		texts.add_child(text)
		row.add_child(texts)
		list.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Estimate (labels out of the tree don't know their wrapped height yet).
	var list_height := minf(maxf(GameState.items.size(), 1) * INVENTORY_ROW_HEIGHT, INVENTORY_LIST_HEIGHT)
	scroll.custom_minimum_size = Vector2(INVENTORY_WIDTH, list_height)
	scroll.add_child(list)
	_inventory_box.add_child(scroll)

	var back := _add_button(_inventory_box, "Close" if _inventory_direct else "Back",
			_close if _inventory_direct else _show_main)
	_show_only(_inventory_box)
	back.grab_focus()


func _inventory_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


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
