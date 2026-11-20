extends CanvasLayer
## HUD: lives, coins, keys, room title, hints, messages, save indicator, screen fade.
## Built entirely in code so it doesn't need a separate scene.

const KeyPickup := preload("res://scripts/key_pickup.gd")
const COIN_ICON := preload("res://assets/items/coin_0_2x.png")
const COIN_ICON_SIZE := Vector2(16, 16)

var _keys_box: HBoxContainer
var _title: Label
var _hint: Label
var _toast: Label
var _save_label: Label
var _dev_label: Label   # room number bottom left, dev mode only
var _fade: ColorRect

var _title_tween: Tween
var _toast_tween: Tween
var _save_tween: Tween


func _ready() -> void:
	_build()
	GameState.stats_changed.connect(_refresh_stats)
	GameState.hint_changed.connect(func(text: String) -> void: _hint.text = text)
	GameState.toast.connect(show_toast)
	SaveManager.saved.connect(_on_saved)
	Settings.changed.connect(_refresh_stats)   # language
	_refresh_stats()


func _build() -> void:
	_keys_box = HBoxContainer.new()
	_keys_box.position = Vector2(20, 16)
	_keys_box.add_theme_constant_override("separation", 8)
	add_child(_keys_box)

	_title = _make_label(Vector2(0, 28), 36)
	_title.modulate.a = 0.0
	_hint = _make_label(Vector2(0, 668), 22)
	_toast = _make_label(Vector2(0, 612), 24)
	_toast.modulate.a = 0.0

	_save_label = _make_label(Vector2(0, 16), 16)
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_label.size.x = 1260
	_save_label.modulate.a = 0.0

	_dev_label = _make_label(Vector2(10, 694), 14)
	_dev_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dev_label.modulate.a = 0.8
	_dev_label.visible = GameState.dev_mode()

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.position = Vector2.ZERO
	_fade.size = Vector2(1280, 720)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func _make_label(pos: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = Vector2(1280, font_size + 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _refresh_stats() -> void:
	for child in _keys_box.get_children():
		child.queue_free()
	var lives := "∞" if GameState.has_infinite_lives() else str(GameState.lives)
	var stats := Label.new()
	stats.text = tr("Lives: %s") % lives + "    "
	_keys_box.add_child(stats)
	_keys_box.add_child(_coin_icon())
	var coins := Label.new()
	coins.text = "%d    " % GameState.coins
	if GameState.has_armor():
		coins.text += tr("Armor %d%%") % GameState.armor_percent() + "    "
	_keys_box.add_child(coins)
	var caption := Label.new()
	caption.text = tr("Keys:") if not GameState.keys.is_empty() else ""
	_keys_box.add_child(caption)
	for key in GameState.keys:
		_keys_box.add_child(key_icon(key))


## Small coin in front of the coin count.
func _coin_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = COIN_ICON
	icon.custom_minimum_size = COIN_ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return icon


## Small key symbol as a Control (HUD and inventory).
static func key_icon(key: String) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(18, 27)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	KeyPickup.key_texture(key)   # load before the first draw
	icon.draw.connect(func() -> void: KeyPickup.draw_key(icon, Vector2(9, 13.5), key, 0.75))
	return icon


# --- Messages ----------------------------------------------------------------

func show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func show_room_title(text: String) -> void:
	_title.text = text
	_title.modulate.a = 1.0
	if _title_tween:
		_title_tween.kill()
	_title_tween = create_tween()
	_title_tween.tween_interval(1.8)
	_title_tween.tween_property(_title, "modulate:a", 0.0, 0.8)


## Dev mode: "#14  test_hazards" bottom left, so a room can be named without mix-ups.
func show_room_number(number: int, room_id: String) -> void:
	_dev_label.text = "%s  %s" % [GameState.room_label(number), room_id]


func _on_saved(kind: String) -> void:
	_save_label.text = tr("Saved") if kind == "manual" else tr("Autosave")
	_save_label.modulate.a = 1.0
	if _save_tween:
		_save_tween.kill()
	_save_tween = create_tween()
	_save_tween.tween_interval(1.0)
	_save_tween.tween_property(_save_label, "modulate:a", 0.0, 0.5)


# --- Screen fade -------------------------------------------------------------

func set_black() -> void:
	_fade.color.a = 1.0


func fade_out() -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.2)
	await tween.finished


func fade_in() -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 0.0, 0.25)
	await tween.finished
