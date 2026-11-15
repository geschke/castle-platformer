extends Area2D
## Coin. Origin = center. Once taken it never reappears (also after saving and loading).
## A coin left by a defeated enemy pops out first (drop()) and can only be taken after landing.

@export var value: int = 1

const DROP_TIME := 0.5    # flight from the enemy to the ground (seconds)
const DROP_HOP := 40.0    # how high it pops up on the way (px)

var _drop_from: Vector2
var _drop_to: Vector2
var _drop_time: float = -1.0  # -1 = lying still


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if GameState.is_collected(_item_id()):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


## Pop out of a defeated enemy at from and land at to (room coordinates). Call before adding.
func drop(from: Vector2, to: Vector2) -> void:
	_drop_from = from
	_drop_to = to
	_drop_time = 0.0
	position = from


func is_dropping() -> bool:
	return _drop_time >= 0.0


func _process(_delta: float) -> void:
	# Spinning look: squeeze horizontally.
	scale.x = absf(cos(Time.get_ticks_msec() / 1000.0 * 3.0)) * 0.8 + 0.2


func _physics_process(delta: float) -> void:
	if not is_dropping():
		return
	_drop_time += delta
	var u := minf(_drop_time / DROP_TIME, 1.0)
	position = _drop_from.lerp(_drop_to, u) + Vector2(0, -DROP_HOP * 4.0 * u * (1.0 - u))
	if u >= 1.0:
		_drop_time = -1.0
		# Arnold may already stand where it lands: body_entered won't fire again.
		for body in get_overlapping_bodies():
			_on_body_entered(body)


func _item_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or is_dropping() or is_queued_for_deletion():
		return
	GameState.collect(_item_id())
	GameState.add_coins(value)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 9.0, Color(0.95, 0.78, 0.25))
	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 20, Color(0.6, 0.45, 0.1), 2.0)
	draw_line(Vector2(0, -4), Vector2(0, 4), Color(0.75, 0.55, 0.15), 2.0)
