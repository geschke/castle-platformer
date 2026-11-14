@tool
extends StaticBody2D
## Solid surface (floor, wall, platform). Origin = top-left corner.
## `size` can be changed in the inspector; collision and visuals follow.
## Greybox only: tiled rooms use TileMapLayer instead.

@export var size: Vector2 = Vector2(64, 32):
	set(value):
		size = value
		_rebuild()

@export var color: Color = Color(0.32, 0.30, 0.36):
	set(value):
		color = value
		queue_redraw()

var _shape: CollisionShape2D


func _ready() -> void:
	_rebuild()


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
