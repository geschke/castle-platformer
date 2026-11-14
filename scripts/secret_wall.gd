@tool
extends Area2D
## Geheimgang: sieht aus wie eine Wand (gleiche Optik wie Block), hat aber keine Kollision.
## Läuft die Figur hinein, wird die "Wand" durchsichtig. Das bleibt gespeichert.
## Ursprung = obere linke Ecke, `size` im Inspector einstellbar.

@export var size: Vector2 = Vector2(32, 96):
	set(value):
		size = value
		_rebuild()

@export var color: Color = Color(0.32, 0.30, 0.36):
	set(value):
		color = value
		queue_redraw()

const DISCOVERED_ALPHA := 0.3

var _shape: CollisionShape2D


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	z_index = 10  # liegt über der Figur, bis sie den Gang entdeckt hat
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	if GameState.is_secret_discovered(_secret_id()):
		modulate.a = DISCOVERED_ALPHA


func _secret_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if not GameState.is_secret_discovered(_secret_id()):
		GameState.discover_secret(_secret_id())
		GameState.toast.emit("Ein Geheimgang!")
	create_tween().tween_property(self, "modulate:a", DISCOVERED_ALPHA, 0.4)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = size / 2.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color)
	draw_rect(Rect2(Vector2.ZERO, size), color.lightened(0.25), false, 2.0)
