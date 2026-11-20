extends Node2D
## Spider on a thread: a FIXED enemy, cannot be defeated, you dodge it by timing.
## Origin = anchor point at the ceiling. Cycle: wait at the top, drop, wait at the
## bottom, climb back up. The position is computed from time alone, so the
## movement is fully predictable. Only the body hurts, the thread is harmless.

## How far the spider drops (px).
@export var drop: float = 240.0
@export var wait_top: float = 2.0
@export var wait_bottom: float = 1.0
## Speed while dropping and climbing (px/s).
@export var speed: float = 260.0
## Start phase in seconds. -1 = automatic (spiders in a room get spread phases).
@export var phase: float = -1.0

const TOP_OFFSET := 24.0   # body hangs this far below the anchor when at the top
const BODY_RADIUS := 14.0
const SCARE_LIFT := 0.6        # posthorn: pulls itself up this share of its current drop
const SCARE_LIFT_TIME := 0.25  # seconds to pull up (and to come back)

var _time: float = 0.0
var _scared: float = 0.0   # > 0: scared (posthorn), seconds left
var _lift: float = 0.0     # 0..1, how far it has pulled itself up
var _body: Area2D


func _ready() -> void:
	add_to_group("enemy")
	_body = Area2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = BODY_RADIUS
	var cs := CollisionShape2D.new()
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)
	_update_body()


func cycle_time() -> float:
	return wait_top + wait_bottom + 2.0 * drop / speed


func set_auto_phase(index: int, count: int) -> void:
	phase = cycle_time() * index / count


## 0 = at the top, 1 = at the bottom.
func progress() -> float:
	var travel := drop / speed
	var t := fmod(_time + maxf(phase, 0.0), cycle_time())
	if t < wait_top:
		return 0.0
	t -= wait_top
	if t < travel:
		return t / travel
	t -= travel
	if t < wait_bottom:
		return 1.0
	t -= wait_bottom
	return 1.0 - t / travel


## Posthorn: pulls itself up part of the way (SCARE_LIFT) for a moment.
func scare(seconds: float) -> void:
	_scared = seconds


func is_scared() -> bool:
	return _scared > 0.0


## Body center relative to the anchor.
func body_offset() -> Vector2:
	return Vector2(0, TOP_OFFSET + drop * progress() * (1.0 - SCARE_LIFT * _lift))


func _physics_process(delta: float) -> void:
	_time += delta
	_scared = maxf(_scared - delta, 0.0)
	_lift = move_toward(_lift, 1.0 if _scared > 0.0 else 0.0, delta / SCARE_LIFT_TIME)
	_update_body()
	for b in _body.get_overlapping_bodies():
		if b.is_in_group("player"):
			b.hit_by_enemy(true)  # a spider breaks the armor completely


func _update_body() -> void:
	_body.position = body_offset()
	queue_redraw()


func _draw() -> void:
	var c := body_offset()
	draw_line(Vector2.ZERO, c, Color(0.85, 0.85, 0.9, 0.6), 1.5)
	var leg := Color(0.42, 0.30, 0.36)
	for side in [-1.0, 1.0]:
		for i in 4:
			var y := -6.0 + i * 4.0
			var knee := c + Vector2(side * 14.0, y - 6.0)
			draw_line(c + Vector2(side * 6.0, y * 0.5), knee, leg, 2.5)
			draw_line(knee, knee + Vector2(side * 5.0, 10.0), leg, 2.5)
	draw_circle(c, 11.0, Color(0.50, 0.32, 0.42))
	draw_circle(c + Vector2(0, -9), 7.0, Color(0.58, 0.38, 0.48))
	draw_circle(c + Vector2(-3, -10), 1.8, Color(1.0, 0.85, 0.3))
	draw_circle(c + Vector2(3, -10), 1.8, Color(1.0, 0.85, 0.3))
