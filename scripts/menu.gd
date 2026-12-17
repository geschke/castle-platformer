extends CanvasLayer
## Menu with these views:
##   pause     (Esc): Resume, Inventory, Save, Load, Options, New Game, Main menu, Quit
##   options   language, autosave, reset to defaults, delete player (from pause and main menu)
##   inventory (I or from the pause menu): lives, coins, armor, keys, items
##   load      list of save games (all buildings)
##   buildings choose the building for a new game (also shown on the very first start)
##   mode      then choose the game mode
##   game_over New Game, Load, Quit (quitting does NOT autosave here)
##   main      main menu with the active player: Continue, New Game, Load, Switch player, Options, About, Quit
##   about     about this game: text from assets/ui/about_<language>.txt and the names (main menu only)
##             (the game starts here; nothing is saved while it is open)
##   players   choose a player or type a new name (before the first game, or Switch player)
##   confirm   a question with Yes/No (existing name, delete player)
##   cleared   end view after taking a building's treasure: Keep exploring, Main menu
## Keeps running while the game is paused (process_mode = Always in main.tscn).

signal new_game_requested(building: String, mode: String)

const ItemPickup := preload("res://scripts/item_pickup.gd")
const CREDITS := preload("res://scripts/credits_overlay.gd")   # parse() for the about text
const GAME_OVER_SCRIPT := preload("res://scripts/game_over_screen.gd")   # stat_lines() for the end view
const INVENTORY_WIDTH := 480.0
# Main menu (and its sub-views): the title picture blurred and dimmed behind it.
const BACKDROP_PATH := "res://assets/ui/title.png"
const BACKDROP_BLUR := 16         # shrink by this factor: the larger, the softer
const BACKDROP_DIM := 0.5         # black on top of the picture (pause menu: DIM)
const DIM := 0.65
const INVENTORY_LIST_HEIGHT := 320.0  # the item list scrolls beyond this
const INVENTORY_ROW_HEIGHT := 52.0
const INVENTORY_SCROLL_STEP := 40.0   # px per Up/Down press (repeats while held)
# About page: text per language in a file (Ralf writes it, no code change needed), names below it.
const ABOUT_PATH := "res://assets/ui/about_%s.txt"
const ABOUT_FALLBACK := "en"
const ABOUT_WIDTH := 640.0
const ABOUT_TEXT_HEIGHT := 300.0      # the text scrolls beyond this
const ABOUT_NAMES := ["Game design: Ralf Geschke", "Music: Ralf Geschke, made with Suno AI",
		"Visuals: Gemini and scripts", "Code: Claude Code", "Engine: Godot"]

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
var _players_box: VBoxContainer
var _confirm_box: VBoxContainer
var _help_box: VBoxContainer
var _about_box: VBoxContainer
## The text of the about page (scrolled with Up/Down).
var _about_scroll: ScrollContainer
## Where the about text is read from (the smoke test points it at missing files).
var about_path: String = ABOUT_PATH
## Name input and its error line in the players view.
var _name_edit: LineEdit
var _name_error: Label
var _language_select: OptionButton
## The view that "Back" returns to: "pause", "game_over" or "main".
var _home: String = "pause"
## Game over, main menu, end view: Esc does not close the menu.
var _locked: bool = false
## Building chosen for the next new game.
var _chosen_building: String = GameState.DEFAULT_BUILDING
## The inventory was opened with I during the game: closing it resumes the game.
var _inventory_direct: bool = false
## The item list of the inventory view (scrolled with Up/Down).
var _inventory_scroll: ScrollContainer
## The dark layer behind the menu (off in game over: the picture stays visible).
var _dim: ColorRect
var _backdrop: TextureRect   # main menu only, null without a title picture
var _version_label: Label    # bottom right, main menu only
## true while a view sets its first focus (no "move" sound for that).
var _quiet_focus: bool = false


func _ready() -> void:
	visible = false
	_build()
	Settings.changed.connect(_on_settings_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _on_focus_changed(_control: Control) -> void:
	if visible and not _quiet_focus:
		AudioManager.play_sfx("ui_move")


## Up/Down scrolls the inventory list. In _input, before the buttons use the keys to move
## the focus (the list itself has nothing focusable, so the keys would never reach it).
func _input(event: InputEvent) -> void:
	var scroll: ScrollContainer = null
	if visible and _inventory_box.visible:
		scroll = _inventory_scroll
	elif visible and _about_box.visible:
		scroll = _about_scroll
	if scroll == null:
		return
	var step := 0.0
	if event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
		step = INVENTORY_SCROLL_STEP
	elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
		step = -INVENTORY_SCROLL_STEP
	if step != 0.0:
		scroll.scroll_vertical += int(step)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible and _about_box.visible:   # Esc leaves the about page (the main menu itself stays)
			AudioManager.play_sfx("ui_back")
			_show_main_menu()
		elif visible:
			if not _locked:
				AudioManager.play_sfx("ui_back")
				_close()
		elif not get_parent()._changing and not GameState.game_over:  # not during a fade or game over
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
	var picture := blurred_picture(BACKDROP_PATH, BACKDROP_BLUR)
	if picture != null:
		_backdrop = TextureRect.new()
		_backdrop.texture = picture
		_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
		_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_backdrop.visible = false
		add_child(_backdrop)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, DIM)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	# Game version for testers' reports (never translated).
	_version_label = Label.new()
	_version_label.text = version_text(ProjectSettings.get_setting("application/config/version", ""))
	_version_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version_label.modulate.a = 0.5
	_version_label.add_theme_font_size_override("font_size", 14)
	_version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_version_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_version_label.position -= Vector2(12, 8)
	_version_label.visible = false
	add_child(_version_label)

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
	_add_button(_pause_box, "Help (H)", _show_help)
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
			"relaxed": "Relaxed – friendly enemies, infinite lives",
			"beginner": "Beginner – 5 lives",
			"advanced": "Advanced – 3 lives, more enemies",
			"expert": "Expert – 3 lives, many enemies",
		}.get(mode, GameState.MODES[mode]["title"])
		_add_button(_mode_box, text, _on_mode_chosen.bind(mode))
	_add_button(_mode_box, "Back", _show_buildings)

	# Rebuilt every time they are shown:
	_over_box = _make_box(stack, "")
	_main_box = _make_box(stack, "")
	_players_box = _make_box(stack, "")
	_confirm_box = _make_box(stack, "")
	_load_box = _make_box(stack, "")
	_inventory_box = _make_box(stack, "")
	_building_box = _make_box(stack, "")
	_cleared_box = _make_box(stack, "")
	_options_box = _make_box(stack, "")
	_help_box = _make_box(stack, "")
	_about_box = _make_box(stack, "")
	_show_only(null)


## "v0.1.0-beta1" for the main menu, "" without a version.
static func version_text(version: String) -> String:
	return "" if version.strip_edges() == "" else "v" + version.strip_edges()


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
	button.pressed.connect(func() -> void: AudioManager.play_sfx("ui_back" if text in ["Back", "Close", "No"] else "ui_select"))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _show_only(box: VBoxContainer) -> void:
	for b in [_pause_box, _inventory_box, _load_box, _building_box, _mode_box, _over_box, _main_box, _cleared_box,
			_options_box, _players_box, _confirm_box, _help_box, _about_box]:
		b.visible = b == box
	_dim.visible = box != _over_box
	var backdrop := _home == "main" and box != null
	if _backdrop != null:
		_backdrop.visible = backdrop
	_dim.color.a = BACKDROP_DIM if backdrop and _backdrop != null else DIM
	_version_label.visible = box == _main_box and _version_label.text != ""
	if box != null:
		_quiet_focus = true
		for child in box.get_children():
			if child is Button and child.visible:
				child.grab_focus()
				break
		_quiet_focus = false


## A picture, softened: shrunk by `factor`; drawn full screen with linear filtering it looks blurred. Null when the file is
## missing, so the menu stays as it was (dimmed black).
static func blurred_picture(path: String, factor: int) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var image := (load(path) as Texture2D).get_image()
	if image == null:
		return null
	if image.is_compressed():
		image.decompress()
	var full := image.get_size()
	image.resize(maxi(1, full.x / factor), maxi(1, full.y / factor), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)   # small: the TextureRect scales it up smoothly


# --- Opening -----------------------------------------------------------------

func _open() -> void:
	visible = true
	get_tree().paused = true
	_home = "pause"
	_locked = false
	_inventory_direct = false
	_show_main()


## Main menu (at the start, from the pause menu or the end view). Nothing is saved while it is
## open, not even when quitting: the game was saved when it opened.
func open_main_menu() -> void:
	visible = true
	get_tree().paused = true
	_home = "main"
	_locked = true
	get_parent().clear_game_over()
	AudioManager.play_music("menu")
	_show_main_menu()


## End view after taking the treasure: Keep exploring or Main menu.
func open_cleared() -> void:
	visible = true
	get_tree().paused = true
	_home = "pause"
	_locked = true
	_clear(_cleared_box)
	_add_title(_cleared_box, tr("You cleared %s") % GameState.building_title())
	var map: Node = get_parent().get_node("Map")
	var stats: Dictionary = GAME_OVER_SCRIPT.current_stats(map)
	stats["curiosities"] = GameState.curiosities_found()
	stats["curiosities_total"] = map.curiosity_total(GameState.building)
	for line in GAME_OVER_SCRIPT.stat_lines(stats):
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 20)
		_cleared_box.add_child(label)
	_add_button(_cleared_box, "Keep exploring", _close)
	_add_button(_cleared_box, "Main menu", _on_main_menu_pressed)
	_show_only(_cleared_box)


## Game over menu on top of the game over picture (main.gd). Esc does not close it, nothing
## is saved (also not when going to the main menu).
func open_game_over() -> void:
	visible = true
	get_tree().paused = true
	_home = "game_over"
	_locked = true
	_clear(_over_box)
	if not SaveManager.list_saves().is_empty():
		_add_button(_over_box, "Load last save", _on_continue_pressed)
	_add_button(_over_box, "New Game", _show_buildings)
	_add_button(_over_box, "Main menu", _on_main_menu_pressed)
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

## Pause menu: the key overview (the same grid as the HUD shows on H).
func _show_help() -> void:
	_clear(_help_box)
	_add_title(_help_box, "Help")
	_help_box.add_child(get_parent().hud.help_grid(20))
	_add_button(_help_box, "Back", _show_home)
	_show_only(_help_box)

func _show_main() -> void:
	_show_only(_pause_box)


## Main menu: about this game. Name and subtitle, the text of the current language, the names.
## A plain static page (the credits animation is for the title screen).
func _show_about() -> void:
	_clear(_about_box)
	var title := _add_title(_about_box, "Castles and Things")
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var subtitle := _about_label("Arnold Takes a Walk", 20)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_about_box.add_child(subtitle)
	_about_scroll = null
	var paragraphs := about_paragraphs(TranslationServer.get_locale(), about_path)
	if not paragraphs.is_empty():
		_about_scroll = ScrollContainer.new()
		_about_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_about_scroll.custom_minimum_size = Vector2(ABOUT_WIDTH, 0)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 12)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for paragraph in paragraphs:
			text.add_child(_about_label(paragraph, 18))
		_about_scroll.add_child(text)
		_about_box.add_child(_about_scroll)
		# Short text: as high as it is; long text: ABOUT_TEXT_HEIGHT and it scrolls.
		_about_scroll.custom_minimum_size.y = minf(ABOUT_TEXT_HEIGHT, text.get_combined_minimum_size().y)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 2)
	for line in ABOUT_NAMES:
		var label := _about_label(line, 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.modulate.a = 0.8
		names.add_child(label)
	_about_box.add_child(names)
	_add_button(_about_box, "Back", _show_main_menu)
	_show_only(_about_box)


func _about_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # the file is per language already
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(ABOUT_WIDTH, 0)
	label.add_theme_font_size_override("font_size", font_size)
	return label


## Paragraphs of the about text for a locale ("de", "de_AT", ...): about_<language>.txt, else the
## English one, else none. Missing or empty files are no error.
static func about_paragraphs(locale: String, pattern: String = ABOUT_PATH) -> Array:
	var language := locale.get_slice("_", 0)
	for lang in [language, ABOUT_FALLBACK]:
		var path := pattern % lang
		if FileAccess.file_exists(path):
			var paragraphs := parse_about(FileAccess.get_file_as_string(path))
			if not paragraphs.is_empty():
				return paragraphs
	return []


## Paragraphs of a text (pure): separated by empty lines, the lines of a paragraph joined with spaces.
static func parse_about(text: String) -> Array:
	var paragraphs: Array = []
	for block in CREDITS.parse(text):
		paragraphs.append(" ".join(block))
	return paragraphs


func _show_home() -> void:
	match _home:
		"game_over":
			_show_only(_over_box)
		"main":
			_show_main_menu()
		_:
			_show_main()


## New game, step 1: the building (title, number of rooms, check mark when cleared).
## Options (pause menu and main menu): language, volumes, mute, autosave, reset. Rebuilt on every
## opening and after a language change.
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

	for entry in [["Music", "music", ""], ["Sound effects", "sfx", "coin"], ["Voice", "voice", "arnold_hit"]]:
		_options_box.add_child(_volume_row(entry[0], entry[1], entry[2]))
	var mute := CheckButton.new()
	mute.text = "Mute all"
	mute.button_pressed = bool(Settings.get_value("muted"))
	mute.toggled.connect(func(on: bool) -> void: Settings.set_value("muted", on))
	_options_box.add_child(mute)

	var autosave := CheckButton.new()
	autosave.text = "Autosave"
	autosave.button_pressed = SaveManager.autosave_enabled
	autosave.toggled.connect(func(on: bool) -> void: SaveManager.set_autosave_enabled(on))
	_options_box.add_child(autosave)
	_add_button(_options_box, "Reset to defaults", func() -> void:
		Settings.reset_to_defaults()
		_show_options())
	# Only from the main menu: never pull the folder away under a running game.
	if _home == "main" and not PlayerProfiles.list().is_empty():
		_add_button(_options_box, "Delete player …", _show_delete_players)
	var privacy := Label.new()
	privacy.text = "Everything stays on this computer. Nothing is sent."
	privacy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	privacy.add_theme_font_size_override("font_size", 14)
	privacy.modulate = Color(1, 1, 1, 0.7)
	_options_box.add_child(privacy)
	_add_button(_options_box, "Back", _show_home)
	_show_only(_options_box)
	_quiet_focus = true
	_language_select.grab_focus()
	_quiet_focus = false


## A volume slider 0..100 in steps of 5 for the setting `key` (0..1). Left/Right moves it.
## `sample`: effect played after a change (not while dragging with the mouse).
func _volume_row(caption_text: String, key: String, sample: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption := Label.new()
	caption.text = caption_text
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.custom_minimum_size = Vector2(160, 24)
	slider.value = roundf(float(Settings.get_value(key)) * 100.0)
	var dragging := [false]  # an array, so the lambdas share it
	slider.drag_started.connect(func() -> void: dragging[0] = true)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		dragging[0] = false
		if sample != "":
			AudioManager.play_sfx(sample))
	slider.value_changed.connect(func(v: float) -> void:
		Settings.set_value(key, v / 100.0)
		if sample != "" and not dragging[0]:
			AudioManager.play_sfx(sample))
	row.add_child(slider)
	return row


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


# --- Players -----------------------------------------------------------------

## Main menu: the active player on top, Continue only with a save of this player.
func _show_main_menu() -> void:
	_clear(_main_box)
	_add_title(_main_box, "Main Menu")
	var who := Label.new()
	who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # contains the player's name
	var player_name: String = PlayerProfiles.display_name() if PlayerProfiles.has_active() else "-"
	who.text = tr("Player: %s") % player_name
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.add_theme_font_size_override("font_size", 20)
	_main_box.add_child(who)
	if SaveManager.has_any_save():
		_add_button(_main_box, "Continue", _on_continue_pressed)
	_add_button(_main_box, "New Game", _require_player.bind(_show_buildings))
	_add_button(_main_box, "Load …", _require_player.bind(_show_load))
	_add_button(_main_box, "Switch player", _show_players.bind(_show_main_menu))
	_add_button(_main_box, "Options", _show_options)
	_add_button(_main_box, "About", _show_about)
	_add_button(_main_box, "Quit", func() -> void: get_tree().quit())  # saved when it opened
	_show_only(_main_box)


## Runs `next` right away when a player is active, otherwise asks for the player first.
func _require_player(next: Callable) -> void:
	if PlayerProfiles.has_active():
		next.call()
	else:
		_show_players(next)


## Players: existing ones to choose from (newest first) and a name input for a new one.
## After choosing, `next` runs.
func _show_players(next: Callable) -> void:
	_clear(_players_box)
	var players := PlayerProfiles.list()
	_add_title(_players_box, "Please choose your player name" if players.is_empty() else "Who is playing?")
	for p in players:
		var text := "%s  ·  %s  ·  %s  ·  %d ✓" % [p["name"], _format_time(p["last_played"]).substr(0, 10),
				GameState.format_play_time(p["play_time_total"]), p["buildings_done"]]
		var b := _add_button(_players_box, text, _on_player_chosen.bind(p["id"], next))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # names are never translated
	var caption := Label.new()
	caption.text = "New player:" if not players.is_empty() else "Your name:"
	_players_box.add_child(caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_name_edit = LineEdit.new()
	_name_edit.max_length = PlayerProfiles.MAX_NAME_LENGTH
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_name_entered(next))
	row.add_child(_name_edit)
	_add_button(row, "OK", _on_name_entered.bind(next))
	_players_box.add_child(row)
	_name_error = Label.new()
	_name_error.modulate = Color(1.0, 0.6, 0.5)
	_name_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_players_box.add_child(_name_error)
	_add_button(_players_box, "Back", _show_home)
	_show_only(_players_box)
	if players.is_empty():
		_name_edit.grab_focus()


func _on_player_chosen(id: String, next: Callable) -> void:
	PlayerProfiles.activate(id)
	next.call()


## A typed name: new player, or the question whether to play as the existing one.
func _on_name_entered(next: Callable) -> void:
	var raw := _name_edit.text
	match PlayerProfiles.name_error(raw):
		"empty":
			_name_error.text = tr("Please enter a name.")
			return
		"too_long":
			_name_error.text = tr("At most %d characters.") % PlayerProfiles.MAX_NAME_LENGTH
			return
	var id := PlayerProfiles.find(raw)
	if id == "!":
		_name_error.text = tr("This name cannot be used. Please choose another one.")
	elif id != "":
		_show_confirm(tr("There is already a player '%s'. Play as this player?") % PlayerProfiles.display_name(id),
				_on_player_chosen.bind(id, next), _show_players.bind(next))
	else:
		PlayerProfiles.create(raw)
		next.call()


## Options: Delete player, step 1: which one.
func _show_delete_players() -> void:
	_clear(_players_box)
	_add_title(_players_box, "Delete player")
	for p in PlayerProfiles.list():
		var b := _add_button(_players_box, p["name"], func() -> void:
			_show_confirm(tr("Really delete? All saves of '%s' will be lost.") % p["name"],
					_on_delete_confirmed.bind(p["id"]), _show_delete_players))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_add_button(_players_box, "Back", _show_options)
	_show_only(_players_box)


func _on_delete_confirmed(id: String) -> void:
	PlayerProfiles.delete(id)
	_show_options()


## A question with Yes and No (No is focused, so Enter never deletes by accident).
func _show_confirm(question: String, yes: Callable, no: Callable) -> void:
	_clear(_confirm_box)
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # already translated, contains a name
	label.text = question
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 380
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_box.add_child(label)
	_add_button(_confirm_box, "Yes", yes)
	var no_button := _add_button(_confirm_box, "No", no)
	_show_only(_confirm_box)
	no_button.grab_focus()


# --- Actions -----------------------------------------------------------------

## Loads the active player's newest save.
func _on_continue_pressed() -> void:
	var saves := SaveManager.list_saves()
	if not saves.is_empty():
		_on_load_pressed(saves[0]["path"])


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
