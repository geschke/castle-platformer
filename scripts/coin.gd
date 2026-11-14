extends Area2D
## Coin. Origin = center. Once taken it never reappears (also after saving and loading).

@export var value: int = 1


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if GameState.is_collected(_item_id()):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	# Spinning look: squeeze horizontally.
	scale.x = absf(cos(Time.get_ticks_msec() / 1000.0 * 3.0)) * 0.8 + 0.2


func _item_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	GameState.collect(_item_id())
	GameState.add_coins(value)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 9.0, Color(0.95, 0.78, 0.25))
	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 20, Color(0.6, 0.45, 0.1), 2.0)
	draw_line(Vector2(0, -4), Vector2(0, 4), Color(0.75, 0.55, 0.15), 2.0)
