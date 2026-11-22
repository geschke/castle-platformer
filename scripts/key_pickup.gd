extends Area2D
## Collectible key. Once taken it never reappears (also after saving and loading).

## One of GameState.KEY_COLORS.
@export var key_color: String = "red"

const KEY_PATH := "res://assets/items/key_%s_2x.png"   # 48 x 72, center = origin, drawn at half size
const KEY_SIZE := Vector2(24, 36)

static var _textures := {}   # color -> Texture2D or null (loaded once)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if not GameState.is_key_color(key_color):
		push_warning("%s: unknown key color '%s'" % [_item_id(), key_color])
	if GameState.is_collected(_item_id()):
		queue_free()
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	key_texture(key_color)   # load here, not for the first time inside _draw()
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	rotation = sin(Time.get_ticks_msec() / 1000.0 * 3.0) * 0.15


func _item_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	GameState.collect(_item_id())
	GameState.add_key(key_color)
	AudioManager.play_sfx("key_pickup")
	GameState.toast.emit(tr("You found %s!") % GameState.key_phrase(key_color))
	queue_free()


func _draw() -> void:
	draw_key(self, Vector2.ZERO, key_color, 1.0)


## Picture of a key color (null if there is none, e.g. a new color: then lines are drawn).
static func key_texture(color: String) -> Texture2D:
	if not _textures.has(color):
		var path := KEY_PATH % color
		_textures[color] = load(path) if ResourceLoader.exists(path) else null
	return _textures[color]


## The key symbol, also used by the HUD and the inventory (center at pos, k = scale).
## The canvas should use linear filtering (the picture is drawn at half size).
static func draw_key(canvas: CanvasItem, pos: Vector2, color: String, k: float) -> void:
	var tex := key_texture(color)
	if tex != null:
		canvas.draw_texture_rect(tex, Rect2(pos - KEY_SIZE * k / 2.0, KEY_SIZE * k), false)
		return
	var c := GameState.key_color(color)
	var w := 3.0 * k
	canvas.draw_arc(pos + Vector2(0, -8) * k, 7.0 * k, 0.0, TAU, 20, c, w)
	canvas.draw_line(pos + Vector2(0, -1) * k, pos + Vector2(0, 16) * k, c, w)
	canvas.draw_line(pos + Vector2(0, 11) * k, pos + Vector2(6, 11) * k, c, w)
	canvas.draw_line(pos + Vector2(0, 16) * k, pos + Vector2(6, 16) * k, c, w)
