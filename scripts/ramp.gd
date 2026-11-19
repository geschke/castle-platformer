@tool
extends StaticBody2D
## Stairs inside a room: walk up and down without jumping. Collision layer 1 like the world.
## The collision is ONE smooth slope (like most platformers), the drawing shows steps.
## Origin = bottom corner of the LOW end. direction "right": the stairs go up to the right.
## The high end should lie flush with the top of the neighbouring platform, the low end on
## the floor. The polygon reaches EDGE_OVERLAP px into both, so there is no gap.

@export_range(1, 20) var steps: int = 4:
	set(value):
		steps = value
		_rebuild()
## Width and height of one step in px: 64 x 32 = about 27 degrees, 32 x 32 = 45 degrees.
@export var step_width: float = 64.0:
	set(value):
		step_width = value
		_rebuild()
@export var step_height: float = 32.0:
	set(value):
		step_height = value
		_rebuild()
@export_enum("right", "left") var direction: String = "right":
	set(value):
		direction = value
		_rebuild()

const EDGE_OVERLAP := 1.0      # px into the floor and the platform at both ends
## The drawn steps are finer than the slope steps, so the feet never seem to sink far in.
const DRAWN_STEPS_PER_STEP := 2
const COLOR_STONE := Color(0.36, 0.34, 0.38)
const COLOR_EDGE := Color(0.55, 0.53, 0.58)

var _shape: CollisionPolygon2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild()


## Horizontal sign: +1 = up to the right.
func _dir() -> float:
	return 1.0 if direction == "right" else -1.0


func width() -> float:
	return steps * step_width


func height() -> float:
	return steps * step_height


## The collision polygon in local coordinates (pure, also used by the map).
func polygon() -> PackedVector2Array:
	var d := _dir()
	var w := width()
	var h := height()
	return PackedVector2Array([
		Vector2(-EDGE_OVERLAP * d, 0),
		Vector2(w * d, -h),
		Vector2((w + EDGE_OVERLAP) * d, -h),
		Vector2((w + EDGE_OVERLAP) * d, 0),
	])


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionPolygon2D.new()
		add_child(_shape)
	_shape.polygon = polygon()
	queue_redraw()


## Placeholder look: stone steps (finer than the slope).
func _draw() -> void:
	var d := _dir()
	var n := steps * DRAWN_STEPS_PER_STEP
	var sw := step_width / DRAWN_STEPS_PER_STEP
	var sh := step_height / DRAWN_STEPS_PER_STEP
	for i in n:
		# Each drawn step sits with its top in the middle of the slope above it.
		var top := -(i + 0.5) * sh
		var x0 := i * sw * d
		var rect := Rect2(minf(x0, x0 + sw * d), top, sw, -top).abs()
		draw_rect(rect, COLOR_STONE)
		draw_line(Vector2(x0, top), Vector2(x0 + sw * d, top), COLOR_EDGE, 2.0)
