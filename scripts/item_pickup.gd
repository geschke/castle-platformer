extends Area2D
## Inventory item lying in a room. Origin = center.
## Collected like a key: once taken it never reappears (also after saving and loading).
## Food is eaten on the spot (speed boost, GameState.eat()) and only then counts as collected;
## while Arnold is full it stays here (drinks count half, own messages). A first aid kit (kind heal) gives a life back when one
## is missing, otherwise it stays here; with infinite lives it is a normal item.
## Look: the item's picture from assets/items/ (draw_icon), otherwise a pouch whose outline
## is colored by the item kind.

## One of the ids in GameState.ITEMS.
@export var item_id: String = "test_item"

const KIND_COLORS := {
	"curiosity": Color(0.80, 0.55, 0.95),
	"part": Color(0.55, 0.80, 0.95),
	"tool": Color(0.75, 0.75, 0.80),
	"food": Color(0.95, 0.60, 0.35),
	"heal": Color(0.40, 0.85, 0.45),
}
const SAY_STUFFED := "Whoa. I'm stuffed."
const SAY_SLOSHING := "Whoa. I'm sloshing."
const SAY_REFUSED := "Nope. Not another bite."
const SAY_REFUSED_DRINK := "Nope. Not another drop."
const ICON_SIZE := 32.0   # px, picture size at scale 1
const SPRITE_PATH := "res://assets/items/%s_%d.png"
const BOB_HEIGHT := 3.0   # px up and down
const BOB_SPEED := 2.5    # rad/s


## Loaded item pictures: path -> Texture2D (null = no picture).
static var _sprites := {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pictures 1:1, no blur
	if not GameState.is_item(item_id):
		push_warning("%s: unknown item id '%s'" % [_pickup_id(), item_id])
	# Collected, or a curiosity the raffle left out of this game.
	if GameState.is_collected(_pickup_id()) or not GameState.curiosity_active(_pickup_id(), item_id):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	queue_redraw()


func _pickup_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or is_queued_for_deletion():
		return
	var data: Dictionary = GameState.ITEMS.get(item_id, {})
	if data.get("kind") == "food":
		var drink := GameState.is_drink(item_id)
		if not GameState.eat(GameState.item_portion(item_id)):
			_say(body, full_text(drink, true))
			return
		GameState.collect(_pickup_id())
		AudioManager.play_sfx("eat")
		GameState.toast.emit(GameState.item_eat_text(item_id))
		if GameState.is_stuffed():
			_say(body, full_text(drink, false))
			AudioManager.play_sfx("arnold_burp")
		queue_free()
		return
	if data.get("kind") == "heal" and not GameState.has_infinite_lives():
		if not GameState.gain_life():
			GameState.toast.emit(tr("Not hurt right now."))
			return
		GameState.collect(_pickup_id())
		AudioManager.play_sfx("item_pickup")
		GameState.toast.emit(tr("%s +1 life") % GameState.item_heal_text(item_id))
		queue_free()
		return
	GameState.collect(_pickup_id())
	AudioManager.play_sfx("item_pickup")
	# Message first: assembling (add_item) may replace it with "You assembled ...".
	GameState.toast.emit(tr("You found the %s!") % GameState.item_title(item_id))
	GameState.add_item(item_id)
	queue_free()


## Arnold's line when he gets full (refused = false) or is already full (pure).
static func full_text(drink: bool, refused: bool) -> String:
	if refused:
		return SAY_REFUSED_DRINK if drink else SAY_REFUSED
	return SAY_SLOSHING if drink else SAY_STUFFED


func _say(player: Node, text: String) -> void:
	if player.has_method("say"):
		player.say(tr(text))


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	draw_icon(self, Vector2(0, sin(t * BOB_SPEED) * BOB_HEIGHT), item_id, 1.0)
	# Sparkle
	var a := 0.5 + 0.5 * sin(t * 4.0)
	var s := Vector2(10, -14)
	var c := Color(1, 1, 0.85, a)
	draw_line(s + Vector2(-4, 0), s + Vector2(4, 0), c, 1.5)
	draw_line(s + Vector2(0, -4), s + Vector2(0, 4), c, 1.5)


## The item's picture, also used by the inventory (center at pos, k = scale, 1 = 32 px).
## Uses assets/items/<id>_32.png at 32 px and <id>_64.png when drawn bigger, so the picture is
## shown 1:1 or exactly scaled (the canvas item should use TEXTURE_FILTER_NEAREST). Items without
## a picture (e.g. test_item) are drawn as a pouch.
static func draw_icon(canvas: CanvasItem, pos: Vector2, id: String, k: float) -> void:
	var size := ICON_SIZE * k
	var texture := sprite(id, size)
	if texture != null:
		canvas.draw_texture_rect(texture, Rect2(pos - Vector2(size, size) / 2.0, Vector2(size, size)), false)
		return
	draw_pouch(canvas, pos, id, k)


## Picture of an item for a display size in px (null if there is none). Loaded once.
static func sprite(id: String, size: float) -> Texture2D:
	var path := SPRITE_PATH % [id, 64 if size > 32.0 else 32]
	if not _sprites.has(path):
		_sprites[path] = load(path) if ResourceLoader.exists(path) else null
	return _sprites[path]


## The pouch symbol: default look of an item.
static func draw_pouch(canvas: CanvasItem, pos: Vector2, id: String, k: float) -> void:
	var kind: String = GameState.ITEMS.get(id, {}).get("kind", "curiosity")
	var outline: Color = KIND_COLORS.get(kind, Color.WHITE)
	var body := Color(0.55, 0.40, 0.26)
	canvas.draw_circle(pos + Vector2(0, 3) * k, 10.0 * k, body)
	canvas.draw_rect(Rect2(pos + Vector2(-4, -10) * k, Vector2(8, 6) * k), body)
	canvas.draw_arc(pos + Vector2(0, 3) * k, 10.0 * k, 0.0, TAU, 24, outline, 2.0 * k)
	canvas.draw_line(pos + Vector2(-6, -4) * k, pos + Vector2(6, -4) * k, outline, 2.0 * k)
