extends CanvasLayer
## HUD: lives, coins, keys, room title, hints, messages, save indicator, screen fade.
## Built entirely in code so it doesn't need a separate scene.

const KeyPickup := preload("res://scripts/key_pickup.gd")
const COIN_ICON := preload("res://assets/items/coin_0_2x.png")
const COIN_ICON_SIZE := Vector2(16, 16)
# Boost display below the stats: "Boost" with two pips and a bar, "Full" with an orange bar.
const BOOST_COLOR := Color(0.45, 0.85, 0.35)
const STUFFED_COLOR := Color(1.0, 0.6, 0.2)
const BOOST_BAR := Vector2(96, 8)
const BOOST_PIP_RADIUS := 5.0

var _keys_box: HBoxContainer
var _title: Label
var _hint: Label
var _toast: Label
var _save_label: Label
var _dev_label: Label   # debug overlay bottom left: room, version, position, FPS
var _boost_box: HBoxContainer
var _boost_label: Label
var _boost_meter: Control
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

	_boost_box = HBoxContainer.new()
	_boost_box.position = Vector2(20, 50)
	_boost_box.add_theme_constant_override("separation", 8)
	_boost_box.visible = false
	add_child(_boost_box)
	_boost_label = Label.new()
	_boost_label.add_theme_font_size_override("font_size", 16)
	_boost_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_boost_label.add_theme_constant_override("outline_size", 4)
	_boost_box.add_child(_boost_label)
	_boost_meter = Control.new()
	_boost_meter.custom_minimum_size = Vector2(4.0 * BOOST_PIP_RADIUS + 8.0 + BOOST_BAR.x, 20)
	_boost_meter.draw.connect(_draw_boost)
	_boost_box.add_child(_boost_meter)

	_title = _make_label(Vector2(0, 28), 36)
	_title.modulate.a = 0.0
	_hint = _make_label(Vector2(0, 668), 22)
	_toast = _make_label(Vector2(0, 612), 24)
	_toast.modulate.a = 0.0

	_save_label = _make_label(Vector2(0, 16), 16)
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_label.size.x = 1260
	_save_label.modulate.a = 0.0

	_dev_label = _make_label(Vector2(10, 676), 14)
	_dev_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dev_label.modulate.a = 0.8
	_dev_label.visible = GameState.debug_overlay()
	GameState.debug_overlay_changed.connect(func() -> void: _dev_label.visible = GameState.debug_overlay())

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


func _process(_delta: float) -> void:
	if _dev_label.visible:
		_dev_label.text = debug_text(_room_line, ProjectSettings.get_setting("application/config/version", ""),
				_player_position(), Engine.get_frames_per_second())
	var points: int = GameState.boost_points
	_boost_box.visible = points != 0   # a single drink (no stage yet) shows the bar, too
	if points != 0:
		_boost_label.text = tr("Full") if GameState.is_stuffed() else tr("Boost")
		_boost_meter.queue_redraw()


## Pips (boost stages) and the bar of the time left; full: only an orange bar.
func _draw_boost() -> void:
	var stuffed: bool = GameState.is_stuffed()
	var color := STUFFED_COLOR if stuffed else BOOST_COLOR
	var y := _boost_meter.size.y / 2.0
	var x := BOOST_PIP_RADIUS + 1.0
	if not stuffed:
		for i in 2:
			var center := Vector2(x + i * (2.0 * BOOST_PIP_RADIUS + 4.0), y)
			_boost_meter.draw_circle(center, BOOST_PIP_RADIUS + 1.0, Color(0, 0, 0, 0.7))
			_boost_meter.draw_circle(center, BOOST_PIP_RADIUS, color if i < GameState.boost_stage else Color(0.25, 0.25, 0.25))
	var bar := Rect2(Vector2(4.0 * BOOST_PIP_RADIUS + 8.0, y - BOOST_BAR.y / 2.0), BOOST_BAR)
	_boost_meter.draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.7))
	_boost_meter.draw_rect(Rect2(bar.position, Vector2(bar.size.x * GameState.boost_share(), bar.size.y)), color)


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


## Debug overlay: "#14  test_hazards" bottom left, so a room can be named without mix-ups.
var _room_line := ""


func show_room_number(number: int, room_id: String) -> void:
	_room_line = "%s  %s" % [GameState.room_label(number), room_id]
	_dev_label.text = _room_line


## Pure: the two lines of the debug overlay. Never translated.
## "#14  palace_cellar" / "v0.1.0-beta1   x 512 y 640 (tile 16,20)   60 FPS"
static func debug_text(room_line: String, version: String, pos: Variant, fps: float) -> String:
	var parts := PackedStringArray()
	if version != "":
		parts.append("v" + version)
	if pos is Vector2:
		var p: Vector2 = pos
		parts.append("x %d y %d (tile %d,%d)" % [roundi(p.x), roundi(p.y), floori(p.x / 32.0), floori(p.y / 32.0)])
	parts.append("%d FPS" % roundi(fps))
	return room_line + "
" + "   ".join(parts)


func _player_position() -> Variant:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position if player != null else null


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
