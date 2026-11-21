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
## Stone stairs, not a solid wedge: a slab THICKNESS px (vertically) under the slope carries the
## steps, below it is open (you can walk under free-standing stairs). Collision = the same band.
const THICKNESS := 20.0
## The drawn steps are finer than the slope steps, so the feet never seem to sink far in.
const DRAWN_STEPS_PER_STEP := 2
## Brightness factors on the stone texture of the room's tone (ramp_fill.gdshader).
const SHADE_BODY := Color(0.72, 0.72, 0.72)
const SHADE_TREAD := Color(1.08, 1.06, 1.03)    # lit top edge of each step
const SHADE_RISER := Color(0.42, 0.42, 0.44)    # front face of each step
const SHADE_UNDER := Color(0.40, 0.40, 0.42)    # underside of the slab
const FILL_PATH := "res://assets/tiles/src/stone_%s.png"
const OUTDOOR_FILL := "res://assets/outdoor/stone_out_game.png"   # tone "outdoor"
const SHADER := preload("res://assets/tiles/ramp_fill.gdshader")

var _shape: CollisionPolygon2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var tone := _tone()
	mat.set_shader_parameter("fill", load(OUTDOOR_FILL if tone == "outdoor" else FILL_PATH % tone))
	material = mat
	_rebuild()


## The tone of the room this ramp is in (light/mid/dark), "light" outside a room.
func _tone() -> String:
	var n: Node = get_parent()
	while n != null:
		if "tone" in n:
			return n.tone
		n = n.get_parent()
	return "light"


## Horizontal sign: +1 = up to the right.
func _dir() -> float:
	return 1.0 if direction == "right" else -1.0


func width() -> float:
	return steps * step_width


func height() -> float:
	return steps * step_height


## Height of the slope at distance u (px) from the low end, negative = up.
func _slope_y(u: float) -> float:
	return -height() * u / width()


## Underside of the slab at distance u: THICKNESS below the slope, never below the floor.
func _under_y(u: float) -> float:
	return minf(_slope_y(u) + THICKNESS, 0.0)


## Where the underside of the slab meets the floor (distance from the low end).
func _under_floor_u() -> float:
	return THICKNESS * width() / height()


## The collision polygon in local coordinates (pure): a band under the slope.
func polygon() -> PackedVector2Array:
	var d := _dir()
	var w := width()
	var h := height()
	var pts := PackedVector2Array([
		Vector2(-EDGE_OVERLAP * d, 0),
		Vector2(w * d, -h),
		Vector2((w + EDGE_OVERLAP) * d, -h),
		Vector2((w + EDGE_OVERLAP) * d, _under_y(w)),
	])
	if _under_floor_u() < w:
		pts.append(Vector2(_under_floor_u() * d, 0))
	return pts


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionPolygon2D.new()
		add_child(_shape)
	_shape.polygon = polygon()
	queue_redraw()


## Stone steps (finer than the slope) on a slab.
func _draw() -> void:
	var d := _dir()
	var n := steps * DRAWN_STEPS_PER_STEP
	var sw := step_width / DRAWN_STEPS_PER_STEP
	var sh := step_height / DRAWN_STEPS_PER_STEP
	var ub := _under_floor_u()
	for i in n:
		# Each drawn step sits with its top in the middle of the slope above it.
		var top := -(i + 0.5) * sh
		var u0 := i * sw
		var u1 := u0 + sw
		var pts := PackedVector2Array([Vector2(u0 * d, top), Vector2(u1 * d, top), Vector2(u1 * d, _under_y(u1))])
		if ub > u0 and ub < u1:
			pts.append(Vector2(ub * d, 0))
		pts.append(Vector2(u0 * d, _under_y(u0)))
		draw_colored_polygon(pts, SHADE_BODY)
		# Riser: front face down to the step below; tread: lit top edge; underside edge.
		var below := -(i - 0.5) * sh if i > 0 else 0.0
		draw_line(Vector2(u0 * d, top), Vector2(u0 * d, minf(below, _under_y(u0))), SHADE_RISER, 3.0)
		draw_line(Vector2(u0 * d, top + 1.0), Vector2(u1 * d, top + 1.0), SHADE_TREAD, 2.0)
		draw_line(Vector2(u0 * d, _under_y(u0)), Vector2(u1 * d, _under_y(u1)), SHADE_UNDER, 2.0)
