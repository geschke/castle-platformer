extends Area2D
## Climbable area: ladder or rope. Origin = top center, the area extends `height` px downwards.
## The player keeps a list of the climbables it is inside and decides when to grab
## (ladder: standing + up/down, rope: in the air when close enough).
## A ladder at the room edge can lead to another room (exit_up_* / exit_down_*).

@export_enum("ladder", "rope") var kind: String = "ladder"
@export var height: float = 160.0
## Ladder only: climbing past the top end leads to this room (empty = no exit).
@export var exit_up_room: String = ""
@export var exit_up_spawn: String = ""
## Ladder only: climbing past the bottom end leads to this room (empty = no exit).
@export var exit_down_room: String = ""
@export var exit_down_spawn: String = ""

## Design rule: a ladder is at most this long (10 tiles, about half a room). Longer ways are built
## with levels (a ramp to a level, then a second ladder). The smoke test and the room builder
## warn about longer ladders in real rooms (test rooms are left out). Ropes may be longer: you
## jump at them from the ground.
const MAX_CLIMB_LENGTH := 320.0
const LADDER_WIDTH := 32.0
const ROPE_AREA_WIDTH := 64.0  # generous; the player checks the exact grab distance
const TOP_MARGIN := 8.0        # area reaches a bit above the top so a player standing there overlaps


func _ready() -> void:
	add_to_group("climbable")
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	var width := LADDER_WIDTH if kind == "ladder" else ROPE_AREA_WIDTH
	shape.size = Vector2(width, height + TOP_MARGIN)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, (height - TOP_MARGIN) / 2.0)
	add_child(cs)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if kind == "ladder":
		_add_top_platform()


## The top end of a ladder can be stood on (one-way: solid from above only), otherwise
## a ladder in a shaft would be a hole. The player ignores it while climbing.
func _add_top_platform() -> void:
	var body := StaticBody2D.new()
	body.name = "Top"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(LADDER_WIDTH, 8.0)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, 4.0)
	cs.one_way_collision = true
	body.add_child(cs)
	add_child(body)


## Ladder only: the one-way platform at the top (null for ropes).
func top_platform() -> PhysicsBody2D:
	return get_node_or_null("Top") as PhysicsBody2D


func top_y() -> float:
	return global_position.y


func bottom_y() -> float:
	return global_position.y + height


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		body.climbable_entered(self)
		if kind == "ladder":
			GameState.hint_changed.emit(tr("Up/Down: Climb"))


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		body.climbable_exited(self)
		if kind == "ladder":
			GameState.hint_changed.emit("")


func _draw() -> void:
	if kind == "ladder":
		var wood := Color(0.62, 0.42, 0.22)
		var dark := wood.darkened(0.4)
		var half := LADDER_WIDTH / 2.0 - 3.0
		for x: float in [-half, half]:
			draw_line(Vector2(x, 0), Vector2(x, height), dark, 6.0)
			draw_line(Vector2(x, 0), Vector2(x, height), wood, 4.0)
		var y := 12.0
		while y < height:
			draw_line(Vector2(-half, y), Vector2(half, y), wood, 4.0)
			y += 20.0
	else:
		var rope := Color(0.70, 0.55, 0.32)
		draw_line(Vector2.ZERO, Vector2(0, height), rope.darkened(0.4), 6.0)
		draw_line(Vector2.ZERO, Vector2(0, height), rope, 4.0)
		draw_circle(Vector2(0, height), 6.0, rope)  # knot at the end
