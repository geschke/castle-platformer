extends CanvasLayer
## Menu with these views:
##   pause     (Esc): Resume, Inventory, Save, Load, Options, New Game, Main menu, Quit
##   options   language, autosave, reset to defaults (from pause and main menu)
##   inventory (I or from the pause menu): lives, coins, armor, keys, items
##   load      list of save games (all buildings)
##   buildings choose the building for a new game (also shown on the very first start)
##   mode      then choose the game mode
##   game_over New Game, Load, Quit (quitting does NOT autosave here)
##   main      main menu: New Game, Load, Options, Quit (nothing is saved while it is open)
##   cleared   end view after taking a building's treasure: Keep exploring, Main menu
## Keeps running while the game is paused (process_mode = Always in main.tscn).

signal new_game_requested(building: String, mode: String)

const ItemPickup := preload("res://scripts/item_pickup.gd")
const INVENTORY_WIDTH := 480.0
const INVENTORY_LIST_HEIGHT := 320.0  # the item list scrolls beyond this
const INVENTORY_ROW_HEIGHT := 52.0
const INVENTORY_SCROLL_STEP := 40.0   # px per Up/Down press (repeats while held)

var _pause_box: VBoxContainer
var _inventory_box: VBoxContainer
var _load_box: VBoxContainer
var _building_box: VBoxContainer
var _mode_box: VBoxContainer
var _mode_title: Label
var _over_box: VBoxContainer
var _main_box: VBoxContainer
var _cleared_box: VBoxContainer
var _options_box: VBoxContainer
var _language_select: OptionButton
## The view that "Back" returns to: "pause", "game_over", "main" or "" (first start: none).
var _home: String = "pause"
## Game over, first start, main menu, end view: Esc does not close the menu.
var _locked: bool = false
## Building chosen for the next new game.
var _chosen_building: String = GameState.DEFAULT_BUILDING
## The inventory was opened with I during the game: closing it resumes the game.
var _inventory_direct: bool = false
## The item list of the inventory view (scrolled with Up/Down).
var _inventory_scroll: ScrollContainer


func _ready() -> void:
	visible = false
	_build()
	Settings.changed.connect(_on_settings_changed)


## Up/Down scrolls the inventory list. In _input, before the buttons use the keys to move
## the focus (the list itself has nothing focusable, so the keys would never reach it).
func _input(event: InputEvent) -> void:
	if not visible or not _inventory_box.visible or _inventory_scroll == null:
		return
	var step := 0.0
	if event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
		step = INVENTORY_SCROLL_STEP
	elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
		step = -INVENTORY_SCROLL_STEP
	if step != 0.0:
		_inventory_scroll.scroll_vertical += int(step)
		get_viewport().set_input_as_handled()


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
	_add_button(_pause_box, "Options", _show_options)
	_add_button(_pause_box, "New Game", _show_buildings)
	_add_button(_pause_box, "Main menu", _on_main_menu_pressed)
	_add_button(_pause_box, "Quit", _on_quit_pressed)

	_mode_box = _make_box(stack, "New Game")
	_mode_title = _mode_box.get_child(0)
	for mode in GameState.MODES:
		var text: String = {
			"relaxed": "Relaxed – no enemies, infinite lives",
			"beginner": "Beginner – 5 lives",
		}.get(mode, GameState.MODES[mode]["title"])
		_add_button(_mode_box, text, _on_mode_chosen.bind(mode))
	_add_button(_mode_box, "Back", _show_buildings)

	_over_box = _make_box(stack, "Game Over")
	_add_button(_over_box, "New Game", _show_buildings)
	_add_button(_over_box, "Load …", _show_load)
	_add_button(_over_box, "Quit", func() -> void: get_tree().quit())  # no autosave in game over

	_main_box = _make_box(stack, "Main Menu")
	_add_button(_main_box, "New Game", _show_buildings)
	_add_button(_main_box, "Load …", _show_load)
	_add_button(_main_box, "Options", _show_options)
	_add_button(_main_box, "Quit", func() -> void: get_tree().quit())  # saved when it opened

	# Rebuilt every time they are shown:
	_load_box = _make_box(stack, "")
	_inventory_box = _make_box(stack, "")
	_building_box = _make_box(stack, "")
	_cleared_box = _make_box(stack, "")
	_options_box = _make_box(stack, "")
	_show_only(null)


## A view: a box with a big title (an empty title_text gives an empty box to fill later).
func _make_box(parent: Control, title_text: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	if title_text != "":
		_add_title(box, title_text)
	return box


func _add_title(box: VBoxContainer, title_text: String) -> Label:
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)
	return title


func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _show_only(box: VBoxContainer) -> void:
	for b in [_pause_box, _inventory_box, _load_box, _building_box, _mode_box, _over_box, _main_box, _cleared_box,
			_options_box]:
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
	_show_main()


## Very first start without any save game: choose building and mode, no way back.
func open_first_start() -> void:
	visible = true
	get_tree().paused = true
	_home = ""
	_locked = true
	_show_buildings()


## Main menu (from the pause menu or the end view). Nothing is saved while it is open,
## not even when quitting: the game was saved when it opened.
func open_main_menu() -> void:
	visible = true
	get_tree().paused = true
	_home = "main"
	_locked = true
	_show_only(_main_box)


## End view after taking the treasure: Keep exploring or Main menu.
func open_cleared() -> void:
	visible = true
	get_tree().paused = true
	_home = "pause"
	_locked = true
	_clear(_cleared_box)
	_add_title(_cleared_box, tr("You cleared %s") % GameState.building_title())
	for line in [tr("Coins: %d") % GameState.coins, _curiosity_line(),
			tr("Time: %s") % GameState.format_play_time(GameState.play_time)]:
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 20)
		_cleared_box.add_child(label)
	_add_button(_cleared_box, "Keep exploring", _close)
	_add_button(_cleared_box, "Main menu", _on_main_menu_pressed)
	_show_only(_cleared_box)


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
	match _home:
		"game_over":
			_show_only(_over_box)
		"main":
			_show_only(_main_box)
		_:
			_show_main()


## New game, step 1: the building (title, number of rooms, check mark when cleared).
## Options (pause menu and main menu): language, autosave, reset. Rebuilt on every opening and
## after a language change. The volume sliders come with the audio buses.
func _show_options() -> void:
	_clear(_options_box)
	_add_title(_options_box, "Options")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption := Label.new()
	caption.text = "Language"
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	_language_select = OptionButton.new()
	_language_select.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # names in their own language
	_language_select.custom_minimum_size.x = 160
	var ids := Settings.LANGUAGES.keys()
	for i in ids.size():
		_language_select.add_item(Settings.LANGUAGES[ids[i]], i)
		if ids[i] == Settings.language():
			_language_select.select(i)
	_language_select.item_selected.connect(func(i: int) -> void: _choose_language(ids[i]))
	# Left/Right switches the language directly (keyboard and gamepad), Enter opens the list.
	_language_select.gui_input.connect(func(event: InputEvent) -> void:
		var step := 0
		if event.is_action_pressed("ui_right"):
			step = 1
		elif event.is_action_pressed("ui_left"):
			step = -1
		if step != 0:
			_language_select.accept_event()
			_choose_language(ids[posmod(_language_select.selected + step, ids.size())]))
	row.add_child(_language_select)
	_options_box.add_child(row)

	var autosave := CheckButton.new()
	autosave.text = "Autosave"
	autosave.button_pressed = SaveManager.autosave_enabled
	autosave.toggled.connect(func(on: bool) -> void: SaveManager.set_autosave_enabled(on))
	_options_box.add_child(autosave)
	_add_button(_options_box, "Reset to defaults", func() -> void:
		Settings.reset_to_defaults()
		_show_options())
	_add_button(_options_box, "Back", _show_home)
	_show_only(_options_box)
	_language_select.grab_focus()


func _choose_language(id: String) -> void:
	if id == Settings.language():
		return
	Settings.set_language(id)   # Settings.changed rebuilds what shows formatted texts
	_show_options()


## After a language change: views with formatted texts are built again.
func _on_settings_changed() -> void:
	if not visible:
		return
	if _inventory_box.visible:
		_show_inventory()
	elif _building_box.visible:
		_show_buildings()


func _show_buildings() -> void:
	_clear(_building_box)
	_add_title(_building_box, "New Game")
	var counts: Dictionary = get_parent().get_node("Map").room_counts()
	for id in GameState.menu_buildings():
		var text := tr("%s  ·  %d rooms") % [GameState.building_title(id), counts.get(id, 0)]
		if SaveManager.is_building_done(id):
			text += "  ✓"
		_add_button(_building_box, text, _on_building_chosen.bind(id))
	if _home != "":
		_add_button(_building_box, "Back", _show_home)
	_show_only(_building_box)


## New game, step 2: the mode.
func _show_mode() -> void:
	_mode_title.text = tr("New Game: %s") % GameState.building_title(_chosen_building)
	_show_only(_mode_box)


func _show_load() -> void:
	_clear(_load_box)
	var title := _add_title(_load_box, "Load Game")
	title.add_theme_font_size_override("font_size", 28)
	var has_saves := false
	for entry in SaveManager.list_saves():
		var kind := tr("Manual") if entry["kind"] == "manual" else tr("Autosave")
		var text := "%s · %s · %s · %s · %s" % [entry["building"], kind, tr(entry["room"]), tr(entry["mode"]),
				_format_time(entry["saved_at"])]
		_add_button(_load_box, text, _on_load_pressed.bind(entry["path"]))
		has_saves = true
	if not has_saves:
		var empty := Label.new()
		empty.text = "No saved games yet."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_load_box.add_child(empty)
	_add_button(_load_box, "Back", _show_home)
	_show_only(_load_box)


## Rebuilt on every opening: lives, coins, armor, keys and items with their texts.
func _show_inventory() -> void:
	_clear(_inventory_box)
	_add_title(_inventory_box, "Inventory")

	var lives := "∞" if GameState.has_infinite_lives() else str(GameState.lives)
	var armor := "%d%%" % GameState.armor_percent() if GameState.has_armor() else tr("none")
	var stats := [tr("Lives: %s") % lives, tr("Coins: %d") % GameState.coins, tr("Armor: %s") % armor]
	_inventory_box.add_child(_inventory_label("    ".join(stats), 18))

	var keys_row := HBoxContainer.new()
	keys_row.add_theme_constant_override("separation", 6)
	keys_row.add_child(_inventory_label(tr("Keys:"), 18))
	if GameState.keys.is_empty():
		keys_row.add_child(_inventory_label(tr("none"), 18))
	for key in GameState.keys:
		keys_row.add_child(get_parent().hud.key_icon(key))   # color and shape say which key
	_inventory_box.add_child(keys_row)

	# Things (tools, parts, food) first, then the curiosities with their counter.
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	var things: Array[String] = []
	var curiosities: Array[String] = []
	for id in GameState.items:
		if GameState.ITEMS[id]["kind"] == "curiosity":
			curiosities.append(id)
		else:
			things.append(id)
	if things.is_empty() and curiosities.is_empty():
		list.add_child(_inventory_label(tr("Nothing else in your pockets yet."), 16))
	for id in things:
		list.add_child(_item_row(id))
	if not curiosities.is_empty():
		var header := _inventory_label(_curiosity_line(), 18)
		header.modulate = Color(0.85, 0.7, 1.0)
		list.add_child(header)
	for id in curiosities:
		list.add_child(_item_row(id))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Estimate (labels out of the tree don't know their wrapped height yet).
	var rows := maxi(GameState.items.size() + (1 if not curiosities.is_empty() else 0), 1)
	var list_height := minf(rows * INVENTORY_ROW_HEIGHT, INVENTORY_LIST_HEIGHT)
	scroll.custom_minimum_size = Vector2(INVENTORY_WIDTH, list_height)
	scroll.add_child(list)
	_inventory_box.add_child(scroll)
	_inventory_scroll = scroll
	if rows * INVENTORY_ROW_HEIGHT > INVENTORY_LIST_HEIGHT:
		var hint := _inventory_label(tr("Up / Down: scroll"), 14)
		hint.modulate = Color(0.7, 0.7, 0.7)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_inventory_box.add_child(hint)

	var back := _add_button(_inventory_box, "Close" if _inventory_direct else "Back",
			_close if _inventory_direct else _show_main)
	_show_only(_inventory_box)
	back.grab_focus()


## "Curiosities 3/12" for the current building.
func _curiosity_line() -> String:
	var total: int = get_parent().get_node("Map").curiosity_total(GameState.building)
	return tr("Curiosities %d/%d") % [GameState.curiosities_found(), total]


## One inventory line: icon, title and text.
func _item_row(id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(36, 36)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # item pictures 1:1
	icon.draw.connect(func() -> void: ItemPickup.draw_icon(icon, Vector2(18, 18), id, 1.0))
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	var title := GameState.item_title(id)
	if GameState.item_use_text(id) != "":
		title += "   (U: %s)" % GameState.item_use_text(id)
	texts.add_child(_inventory_label(title, 18))
	var text := _inventory_label(GameState.item_text(id), 14)
	text.modulate = Color(0.8, 0.8, 0.8)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = INVENTORY_WIDTH - 60.0
	texts.add_child(text)
	row.add_child(texts)
	return row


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


func _on_building_chosen(id: String) -> void:
	_chosen_building = id
	_show_mode()


func _on_mode_chosen(mode: String) -> void:
	_close()
	new_game_requested.emit(_chosen_building, mode)


## Saves, then opens the main menu (to switch buildings).
func _on_main_menu_pressed() -> void:
	SaveManager.autosave()
	SaveManager.game_running = false
	open_main_menu()


func _on_quit_pressed() -> void:
	SaveManager.autosave()
	get_tree().quit()
