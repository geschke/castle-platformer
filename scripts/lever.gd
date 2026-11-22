extends Area2D
## Lever. Origin = feet (bottom center). Pulled with E / Enter.
## Its state (on/off) is stored in the save game; gates and drawbridges listen to it,
## also in other rooms (they name the lever as "<room_id>/<node name>").

## true: can be pulled only once, then it stays on.
@export var one_way: bool = false
## A tool the lever needs first (e.g. "crank": the lever has no handle). It is used on the
## first pull and remembered (GameState.fitted); a consumed tool leaves the inventory.
@export var required_item: String = ""

const HANDLE_LENGTH := 26.0
const HANDLE_ANGLE := 35.0   # degrees from vertical: off = left, on = right
const SWING_TIME := 0.15

var _player_inside: bool = false
var _angle: float = 0.0      # shown handle angle (degrees), animated


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_angle = _target_angle()


func _process(delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		pull()
	var target := _target_angle()
	if _angle != target:
		_angle = move_toward(_angle, target, 2.0 * HANDLE_ANGLE / SWING_TIME * delta)
		queue_redraw()


func lever_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func is_on() -> bool:
	return GameState.is_switch_on(lever_id())


## The required tool is still missing at this lever.
func is_broken() -> bool:
	return required_item != "" and not GameState.is_fitted(lever_id())


func pull() -> void:
	if is_broken():
		if not GameState.use_item(required_item, lever_id()):
			GameState.toast.emit(GameState.item_missing_text(required_item))
			return
		GameState.toast.emit(GameState.item_fit_text(required_item))
		queue_redraw()
	if one_way and is_on():
		GameState.toast.emit(tr("The lever is stuck."))
		return
	AudioManager.play_sfx("lever_pull")
	GameState.set_switch(lever_id(), not is_on())
	_update_hint()


func _target_angle() -> float:
	return HANDLE_ANGLE if is_on() else -HANDLE_ANGLE


func _update_hint() -> void:
	if not _player_inside:
		return
	if is_broken() and not GameState.has_item(required_item):
		GameState.hint_changed.emit(GameState.item_missing_text(required_item))
	elif is_broken():
		GameState.hint_changed.emit(tr("E: Use the %s") % GameState.item_in_sentence(required_item))
	else:
		GameState.hint_changed.emit(tr("The lever is stuck") if one_way and is_on() else tr("E: Pull lever"))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_update_hint()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		GameState.hint_changed.emit("")


func _draw() -> void:
	var pivot := Vector2(0, -10)
	if is_broken():
		# No handle: an empty socket.
		draw_rect(Rect2(-12, -12, 24, 12), Color(0.40, 0.40, 0.45))
		draw_rect(Rect2(-12, -12, 24, 12), Color(0.65, 0.65, 0.70), false, 2.0)
		draw_circle(pivot, 4.0, Color(0.10, 0.10, 0.12))
		return
	var dir := Vector2.UP.rotated(deg_to_rad(_angle))
	var tip := pivot + dir * HANDLE_LENGTH
	draw_line(pivot, tip, Color(0.55, 0.40, 0.25), 4.0)
	draw_circle(tip, 5.0, Color(0.35, 0.80, 0.35) if is_on() else Color(0.85, 0.30, 0.25))
	draw_rect(Rect2(-12, -12, 24, 12), Color(0.40, 0.40, 0.45))
	draw_rect(Rect2(-12, -12, 24, 12), Color(0.65, 0.65, 0.70), false, 2.0)
	draw_circle(pivot, 3.0, Color(0.25, 0.25, 0.28))
