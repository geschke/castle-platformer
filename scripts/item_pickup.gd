extends Area2D
## Inventory item lying in a room. Origin = center.
## Collected like a key: once taken it never reappears (also after saving and loading).
## Placeholder look: a small pouch, outline colored by the item kind.

## One of the ids in GameState.ITEMS.
@export var item_id: String = "test_item"

const KIND_COLORS := {
	"curiosity": Color(0.80, 0.55, 0.95),
	"part": Color(0.55, 0.80, 0.95),
	"tool": Color(0.75, 0.75, 0.80),
	"food": Color(0.95, 0.60, 0.35),
}
const BOB_HEIGHT := 3.0   # px up and down
const BOB_SPEED := 2.5    # rad/s


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if not GameState.is_item(item_id):
		push_warning("%s: unknown item id '%s'" % [_pickup_id(), item_id])
	if GameState.is_collected(_pickup_id()):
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
	GameState.collect(_pickup_id())
	GameState.add_item(item_id)
	GameState.toast.emit("You found the %s!" % GameState.item_title(item_id))
	queue_free()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	draw_pouch(self, Vector2(0, sin(t * BOB_SPEED) * BOB_HEIGHT), item_id, 1.0)
	# Sparkle
	var a := 0.5 + 0.5 * sin(t * 4.0)
	var s := Vector2(10, -14)
	var c := Color(1, 1, 0.85, a)
	draw_line(s + Vector2(-4, 0), s + Vector2(4, 0), c, 1.5)
	draw_line(s + Vector2(0, -4), s + Vector2(0, 4), c, 1.5)


## The pouch symbol, also used by the inventory (center at pos, k = scale).
static func draw_pouch(canvas: CanvasItem, pos: Vector2, id: String, k: float) -> void:
	var kind: String = GameState.ITEMS.get(id, {}).get("kind", "curiosity")
	var outline: Color = KIND_COLORS.get(kind, Color.WHITE)
	var body := Color(0.55, 0.40, 0.26)
	canvas.draw_circle(pos + Vector2(0, 3) * k, 10.0 * k, body)
	canvas.draw_rect(Rect2(pos + Vector2(-4, -10) * k, Vector2(8, 6) * k), body)
	canvas.draw_arc(pos + Vector2(0, 3) * k, 10.0 * k, 0.0, TAU, 24, outline, 2.0 * k)
	canvas.draw_line(pos + Vector2(-6, -4) * k, pos + Vector2(6, -4) * k, outline, 2.0 * k)
