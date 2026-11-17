extends Area2D
## Inventory item lying in a room. Origin = center.
## Collected like a key: once taken it never reappears (also after saving and loading).
## Food is eaten on the spot when a life is missing (+1 life) and only then counts as
## collected; with full lives it stays here. With infinite lives it is a normal item.
## Placeholder look: a drawn symbol per item (draw_icon), otherwise a pouch whose outline
## is colored by the item kind.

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
	var data: Dictionary = GameState.ITEMS.get(item_id, {})
	if data.get("kind") == "food" and not GameState.has_infinite_lives():
		if not GameState.gain_life():
			GameState.toast.emit("Not hungry right now.")
			return
		GameState.collect(_pickup_id())
		GameState.toast.emit("%s +1 life" % data.get("eat", "Delicious."))
		queue_free()
		return
	GameState.collect(_pickup_id())
	# Message first: assembling (add_item) may replace it with "You assembled ...".
	GameState.toast.emit("You found the %s!" % GameState.item_title(item_id))
	GameState.add_item(item_id)
	queue_free()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	draw_icon(self, Vector2(0, sin(t * BOB_SPEED) * BOB_HEIGHT), item_id, 1.0)
	# Sparkle
	var a := 0.5 + 0.5 * sin(t * 4.0)
	var s := Vector2(10, -14)
	var c := Color(1, 1, 0.85, a)
	draw_line(s + Vector2(-4, 0), s + Vector2(4, 0), c, 1.5)
	draw_line(s + Vector2(0, -4), s + Vector2(0, 4), c, 1.5)


## The item's symbol, also used by the inventory (center at pos, k = scale).
## Items without an own symbol are drawn as a pouch.
static func draw_icon(canvas: CanvasItem, pos: Vector2, id: String, k: float) -> void:
	match id:
		"pie":
			canvas.draw_rect(Rect2(pos + Vector2(-11, 0) * k, Vector2(22, 7) * k), Color(0.75, 0.50, 0.25))
			canvas.draw_circle(pos + Vector2(0, 1) * k, 11.0 * k, Color(0.90, 0.68, 0.35))
			canvas.draw_rect(Rect2(pos + Vector2(-12, 1) * k, Vector2(24, 8) * k), Color(0.70, 0.45, 0.22))
			canvas.draw_line(pos + Vector2(-5, -6) * k, pos + Vector2(-2, -3) * k, Color(0.6, 0.35, 0.15), 2.0 * k)
			canvas.draw_line(pos + Vector2(3, -6) * k, pos + Vector2(6, -3) * k, Color(0.6, 0.35, 0.15), 2.0 * k)
			return
		"rubber_duck":
			canvas.draw_circle(pos + Vector2(-2, 4) * k, 9.0 * k, Color(0.98, 0.85, 0.20))
			canvas.draw_circle(pos + Vector2(5, -5) * k, 6.0 * k, Color(0.98, 0.85, 0.20))
			canvas.draw_rect(Rect2(pos + Vector2(10, -6) * k, Vector2(5, 3) * k), Color(0.95, 0.50, 0.15))
			canvas.draw_circle(pos + Vector2(6, -7) * k, 1.3 * k, Color.BLACK)
			return
		"crank":
			canvas.draw_line(pos + Vector2(-9, 8) * k, pos + Vector2(-9, -6) * k, Color(0.6, 0.6, 0.65), 4.0 * k)
			canvas.draw_line(pos + Vector2(-9, -6) * k, pos + Vector2(8, -6) * k, Color(0.6, 0.6, 0.65), 4.0 * k)
			canvas.draw_line(pos + Vector2(8, -6) * k, pos + Vector2(8, 4) * k, Color(0.55, 0.40, 0.25), 6.0 * k)
			return
		"gear":
			for i in 8:
				var a := TAU * i / 8.0
				canvas.draw_line(pos + Vector2.from_angle(a) * 7.0 * k, pos + Vector2.from_angle(a) * 12.0 * k,
						Color(0.65, 0.62, 0.55), 4.0 * k)
			canvas.draw_circle(pos, 8.0 * k, Color(0.65, 0.62, 0.55))
			canvas.draw_circle(pos, 3.0 * k, Color(0.15, 0.15, 0.18))
			return
		"meat_hook":
			canvas.draw_line(pos + Vector2(0, -12) * k, pos + Vector2(0, 2) * k, Color(0.70, 0.70, 0.75), 3.0 * k)
			canvas.draw_arc(pos + Vector2(-5, 2) * k, 5.0 * k, 0.0, PI, 12, Color(0.70, 0.70, 0.75), 3.0 * k)
			canvas.draw_circle(pos + Vector2(0, -12) * k, 3.0 * k, Color(0.70, 0.70, 0.75))
			return
		"crest_a", "crest_b", "crest_c", "crest":
			var gold := Color(0.90, 0.75, 0.30)
			var shield := PackedVector2Array([Vector2(-10, -11), Vector2(10, -11), Vector2(10, 1), Vector2(0, 12),
					Vector2(-10, 1)])
			for i in shield.size():
				shield[i] = pos + shield[i] * k
			if id == "crest":
				canvas.draw_colored_polygon(shield, Color(0.55, 0.15, 0.20))
				canvas.draw_polyline(shield + PackedVector2Array([shield[0]]), gold, 2.0 * k)
				canvas.draw_circle(pos + Vector2(0, -2) * k, 4.0 * k, gold)
				return
			# One third of the shield, the rest as an outline.
			canvas.draw_polyline(shield + PackedVector2Array([shield[0]]), Color(gold, 0.4), 1.5 * k)
			var third := {"crest_a": Rect2(-10, -11, 7, 18), "crest_b": Rect2(-3, -11, 6, 22), "crest_c": Rect2(3, -11, 7, 18)}
			var r: Rect2 = third[id]
			canvas.draw_rect(Rect2(pos + r.position * k, r.size * k), gold)
			return
		"lantern":
			canvas.draw_circle(pos + Vector2(0, 2) * k, 12.0 * k, Color(1.0, 0.85, 0.4, 0.25))
			canvas.draw_rect(Rect2(pos + Vector2(-6, -6) * k, Vector2(12, 14) * k), Color(1.0, 0.85, 0.45))
			canvas.draw_rect(Rect2(pos + Vector2(-6, -6) * k, Vector2(12, 14) * k), Color(0.35, 0.30, 0.25), false, 2.0 * k)
			canvas.draw_arc(pos + Vector2(0, -7) * k, 5.0 * k, PI, TAU, 10, Color(0.35, 0.30, 0.25), 2.0 * k)
			return
		"feather":
			canvas.draw_line(pos + Vector2(-8, 10) * k, pos + Vector2(8, -10) * k, Color(0.85, 0.85, 0.80), 2.0 * k)
			for i in 5:
				var t := 0.2 + 0.15 * i
				var c := pos + Vector2(-8, 10).lerp(Vector2(8, -10), t) * k
				canvas.draw_line(c, c + Vector2(-7, -2) * k, Color(0.95, 0.95, 0.92), 3.0 * k)
				canvas.draw_line(c, c + Vector2(2, 7) * k, Color(0.95, 0.95, 0.92), 3.0 * k)
			return
		"chicken_leg":
			canvas.draw_line(pos + Vector2(2, -2) * k, pos + Vector2(11, 7) * k, Color(0.95, 0.92, 0.85), 4.0 * k)
			canvas.draw_circle(pos + Vector2(12, 8) * k, 3.0 * k, Color(0.95, 0.92, 0.85))
			canvas.draw_circle(pos + Vector2(-3, -4) * k, 9.0 * k, Color(0.72, 0.42, 0.18))
			return
	draw_pouch(canvas, pos, id, k)


## The pouch symbol: default look of an item.
static func draw_pouch(canvas: CanvasItem, pos: Vector2, id: String, k: float) -> void:
	var kind: String = GameState.ITEMS.get(id, {}).get("kind", "curiosity")
	var outline: Color = KIND_COLORS.get(kind, Color.WHITE)
	var body := Color(0.55, 0.40, 0.26)
	canvas.draw_circle(pos + Vector2(0, 3) * k, 10.0 * k, body)
	canvas.draw_rect(Rect2(pos + Vector2(-4, -10) * k, Vector2(8, 6) * k), body)
	canvas.draw_arc(pos + Vector2(0, 3) * k, 10.0 * k, 0.0, TAU, 24, outline, 2.0 * k)
	canvas.draw_line(pos + Vector2(-6, -4) * k, pos + Vector2(6, -4) * k, outline, 2.0 * k)
