extends Control
## Credits: text blocks from assets/ui/credits.txt fade in and out one after another in the lower
## third of the screen, on a soft dark band. Reusable (title screen now; game over and a credits
## menu entry later). The credits are never translated.
##
## File format: blocks separated by an empty line, every line one piece of text.

signal finished

const PATH := "res://assets/ui/credits.txt"
const FADE_TIME := 1.0
const SHOW_TIME := 4.5
const BAND_COLOR := Color(0, 0, 0, 0.45)
const FONT_SIZE := 26
const LINE_SPACING := 6

var _blocks: Array = []
var _time: float = 0.0
var _running: bool = false
var _band: ColorRect
var _label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band = ColorRect.new()
	_band.color = BAND_COLOR
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.anchor_left = 0.0
	_band.anchor_right = 1.0
	_band.anchor_top = 0.66
	_band.anchor_bottom = 0.92
	add_child(_band)
	_label = Label.new()
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # names and roles stay as written
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_constant_override("line_spacing", LINE_SPACING)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_band.add_child(_label)
	visible = false


## Blocks of lines from the file text (pure). Empty lines at the edges or several in a row are ignored.
static func parse(text: String) -> Array:
	var blocks: Array = []
	var current := PackedStringArray()
	for raw in text.replace("\r", "").split("\n"):
		var line := raw.strip_edges()
		if line.is_empty():
			if not current.is_empty():
				blocks.append(current)
				current = PackedStringArray()
		else:
			current.append(line)
	if not current.is_empty():
		blocks.append(current)
	return blocks


## Which block shows at time t and how visible it is (pure): {index, alpha}; index -1 = done.
static func block_at(t: float, count: int) -> Dictionary:
	var length := FADE_TIME * 2.0 + SHOW_TIME
	var index := int(floor(t / length)) if t >= 0.0 else 0
	if index >= count:
		return {"index": -1, "alpha": 0.0}
	var local := t - index * length
	var alpha := 1.0
	if local < FADE_TIME:
		alpha = local / FADE_TIME
	elif local > FADE_TIME + SHOW_TIME:
		alpha = (length - local) / FADE_TIME
	return {"index": index, "alpha": clampf(alpha, 0.0, 1.0)}


## The blocks of the credits file (none if it is missing).
static func load_blocks() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	return parse(FileAccess.get_file_as_string(PATH))


func is_running() -> bool:
	return _running


## Shows the credits once; `finished` follows at the end (at once without a credits file).
func play() -> void:
	_blocks = load_blocks()
	_time = 0.0
	_running = true
	visible = true
	_update()


## Stops at once (no `finished`).
func stop() -> void:
	_running = false
	visible = false


func _process(delta: float) -> void:
	if not _running:
		return
	_time += delta
	_update()


func _update() -> void:
	var b := block_at(_time, _blocks.size())
	if b["index"] < 0:
		stop()
		finished.emit()
		return
	_label.text = "\n".join(_blocks[b["index"]])
	_band.modulate.a = b["alpha"]
