extends Area2D
## Schlüssel zum Einsammeln. Wurde er einmal genommen, erscheint er nicht mehr
## (auch nach Speichern und Laden).

## rot, blau, gruen oder gelb
@export var key_color: String = "rot"


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if GameState.is_collected(_item_id()):
		queue_free()
		return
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
	GameState.toast.emit("Du hast %s gefunden!" % GameState.key_phrase(key_color, true))
	queue_free()


func _draw() -> void:
	var c := GameState.key_color(key_color)
	draw_arc(Vector2(0, -8), 7.0, 0.0, TAU, 20, c, 3.0)
	draw_line(Vector2(0, -1), Vector2(0, 16), c, 3.0)
	draw_line(Vector2(0, 11), Vector2(6, 11), c, 3.0)
	draw_line(Vector2(0, 16), Vector2(6, 16), c, 3.0)
