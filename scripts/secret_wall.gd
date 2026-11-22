@tool
extends Area2D
## Secret passage: looks like a wall (same look as Block) but has no collision.
## When the player walks into it, the "wall" turns transparent. This is saved.
## Origin = top-left corner, `size` adjustable in the inspector.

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
	z_index = 10  # drawn above the player until the passage is discovered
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
		AudioManager.play_sfx("secret_wall")
		GameState.toast.emit(tr("A secret passage!"))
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
	# In a tiled room the wall carries its own copy of the stone tiles (child layer "Look",
	# made by the room builder, no collision), so it looks exactly like the wall around it.
	# Greybox rooms keep the plain rectangle.
	if get_node_or_null("Look") is TileMapLayer:
		return
	draw_rect(Rect2(Vector2.ZERO, size), color)
	draw_rect(Rect2(Vector2.ZERO, size), color.lightened(0.25), false, 2.0)
