extends Area2D
## Armor lying in a room. Origin = center. Once taken it never reappears.
## Arnold puts it on unless he already wears an undamaged armor (then it stays here).

## Enemy hits (walkers, flyers) this armor takes before it is used up.
@export var hits: int = 5

var _hinting: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if GameState.is_collected(_item_id()):
		queue_free()


func _item_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


# Checked every frame instead of body_entered: an armor that was full when Arnold stepped
# here may get damaged while he still stands on this one.
func _physics_process(_delta: float) -> void:
	var touching := false
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			touching = true
	var full := GameState.has_armor() and GameState.armor_hits >= GameState.armor_max
	if touching and not full:
		_set_hint(false)
		GameState.collect(_item_id())
		GameState.put_on_armor(hits)
		AudioManager.play_sfx("armor_pickup")
		GameState.toast.emit(tr("You put on the armor!"))
		queue_free()
		return
	_set_hint(touching and full)
	queue_redraw()


func _set_hint(on: bool) -> void:
	if on == _hinting:
		return
	_hinting = on
	GameState.hint_changed.emit(tr("Your armor is still intact") if on else "")


func _exit_tree() -> void:
	_set_hint(false)


func _draw() -> void:
	var y := sin(Time.get_ticks_msec() / 1000.0 * 2.5) * 3.0  # hovers gently
	var steel := Color(0.70, 0.74, 0.80)
	var dark := Color(0.38, 0.42, 0.50)
	# Breastplate with shoulder pieces and a highlight.
	var plate := PackedVector2Array([
		Vector2(-14, -14 + y), Vector2(-6, -16 + y), Vector2(0, -12 + y), Vector2(6, -16 + y),
		Vector2(14, -14 + y), Vector2(12, 4 + y), Vector2(0, 14 + y), Vector2(-12, 4 + y)])
	draw_colored_polygon(plate, steel)
	draw_polyline(plate + PackedVector2Array([plate[0]]), dark, 2.0)
	draw_line(Vector2(0, -12 + y), Vector2(0, 12 + y), dark, 1.5)
	draw_line(Vector2(-8, -9 + y), Vector2(-6, 2 + y), Color(1, 1, 1, 0.8), 2.0)
