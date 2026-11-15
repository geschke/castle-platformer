@tool
extends Area2D
## Hazard: pit, water hole or grate. Origin = top-left corner, like Block.
## Touching it costs a life (not in relaxed mode) and puts the player back
## at the last safe position. Readability rule: a hazard looks like a dark
## nothing and never has a ladder or stairs.

@export_enum("pit", "water", "grate") var kind: String = "pit":
	set(value):
		kind = value
		queue_redraw()

@export var size: Vector2 = Vector2(128, 80):
	set(value):
		size = value
		_rebuild()

var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rebuild()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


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


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		GameState.player_hurt.emit(true, "hazard")


func _draw() -> void:
	match kind:
		"pit":
			# Dark nothing, getting darker towards the bottom.
			var steps := 8
			for i in steps:
				var h := size.y / steps
				draw_rect(Rect2(0, i * h, size.x, h + 1), Color(0.05, 0.04, 0.07).darkened(float(i) / steps))
		"water":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.12, 0.22))
			draw_rect(Rect2(0, 0, size.x, 6), Color(0.20, 0.35, 0.55))
			var x := 8.0
			while x < size.x:
				draw_line(Vector2(x, 14), Vector2(x + 14, 14), Color(0.25, 0.4, 0.6, 0.6), 2.0)
				x += 36.0
		"grate":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.07))
			var bx := 4.0
			while bx < size.x:
				draw_rect(Rect2(bx, 0, 5, size.y), Color(0.45, 0.45, 0.5))
				bx += 16.0
			draw_rect(Rect2(0, 0, size.x, 5), Color(0.45, 0.45, 0.5))
