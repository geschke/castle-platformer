extends Node2D
## Three little stars circling above Arnold's head while he lies on the ground.
## Keeps running while the game is paused (game over menu). Drawn in game pixels,
## the parent's scale is undone by the visual. The values live in player_visual.gd.

var _time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var v := get_parent()
	for i in 3:
		var a: float = _time * v.STAR_SPEED + i * TAU / 3.0
		draw_circle(Vector2(cos(a) * v.STAR_ORBIT.x, sin(a) * v.STAR_ORBIT.y), v.STAR_RADIUS, v.STAR_COLOR)
