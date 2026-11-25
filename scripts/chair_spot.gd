extends Area2D
## Fixed spot for the folding chair (a small puzzle). Origin = floor, middle of the chair.
## Invisible and without effect until Arnold carries the chair; then E unfolds it here for
## good: GameState.use_item("folding_chair", "<room_id>/<node name>") uses the chair up and
## remembers the place in `fitted`. The open chair has a one-way seat SEAT_HEIGHT above the
## floor that Arnold can jump on (from below he jumps through it), so a ledge just above his
## jump height becomes reachable. Every spot needs its own chair.

const ITEM := "folding_chair"
const PICTURE := "res://assets/props/folding_chair_open_2x.png"   # 96 x 144, drawn at half size
const DRAW_RECT := Rect2(-24, -72, 48, 72)                         # feet = origin
const SEAT_HEIGHT := 40.0        # top of the seat above the floor (game px)
const SEAT_WIDTH := 44.0
const SEAT_THICKNESS := 4.0
const AREA_MARGIN := 24.0        # the E area reaches this far beyond spot_width on both sides
const AREA_HEIGHT := 64.0
const POP_TIME := 0.25           # unfold effect: scale 0.6 -> 1.0 with a little overshoot
const POP_START := 0.6

@export var spot_width: float = 64.0

static var _picture: Texture2D

var _player_inside: bool = false
var _hint_shown: bool = false
var _pop: float = -1.0           # seconds since unfolding, -1 = no effect running
var _seat: CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _picture == null and ResourceLoader.exists(PICTURE):
		_picture = load(PICTURE)   # never for the first time inside _draw()
	var area := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(spot_width + 2.0 * AREA_MARGIN, AREA_HEIGHT)
	area.shape = box
	area.position = Vector2(0, -AREA_HEIGHT / 2.0)
	add_child(area)
	# The seat: a one-way platform on the world layer, only while the chair stands here.
	var body := StaticBody2D.new()
	body.name = "Seat"
	body.collision_layer = 1
	body.collision_mask = 0
	_seat = CollisionShape2D.new()
	var seat := RectangleShape2D.new()
	seat.size = Vector2(SEAT_WIDTH, SEAT_THICKNESS)
	_seat.shape = seat
	_seat.position = Vector2(0, -SEAT_HEIGHT + SEAT_THICKNESS / 2.0)
	_seat.one_way_collision = true
	body.add_child(_seat)
	add_child(body)
	_update_seat()


func place_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func is_set_up() -> bool:
	return GameState.is_fitted(place_id())


## What E does here (pure): "unfold", or "" (nothing: no chair carried or it stands already).
static func action(set_up: bool, has_chair: bool) -> String:
	return "unfold" if has_chair and not set_up else ""


## Scale of the unfold effect at time t (pure): POP_START -> a little over 1 -> 1 (ease out back).
static func pop_scale(t: float) -> float:
	if t < 0.0 or t >= POP_TIME:
		return 1.0
	var k := t / POP_TIME - 1.0
	var back := 1.70158
	return lerpf(POP_START, 1.0, 1.0 + (back + 1.0) * k * k * k + back * k * k)


func unfold() -> void:
	if action(is_set_up(), GameState.has_item(ITEM)) != "unfold":
		return
	GameState.use_item(ITEM, place_id())
	AudioManager.play_sfx("chair_unfold")
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("say"):
		player.say(GameState.item_fit_text(ITEM))
	_pop = 0.0
	_update_seat()
	_update_hint()
	queue_redraw()


func _process(delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		unfold()
	if _pop >= 0.0:
		_pop += delta
		if _pop >= POP_TIME:
			_pop = -1.0
		queue_redraw()


func _update_seat() -> void:
	if _seat != null:
		_seat.set_deferred("disabled", not is_set_up())


## Shows the hint only while E does something; clears only a hint it showed itself (another
## object nearby, e.g. a door, keeps its own).
func _update_hint() -> void:
	if not _player_inside:
		return
	if action(is_set_up(), GameState.has_item(ITEM)) == "unfold":
		GameState.hint_changed.emit(tr("E: Unfold chair"))
		_hint_shown = true
	elif _hint_shown:
		GameState.hint_changed.emit("")
		_hint_shown = false


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_update_hint()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		if _hint_shown:
			GameState.hint_changed.emit("")
			_hint_shown = false


func _draw() -> void:
	if not is_set_up():
		return
	var s := pop_scale(_pop)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))   # feet stay on the floor
	if _picture != null:
		draw_texture_rect(_picture, DRAW_RECT, false)
	else:
		draw_rect(Rect2(-SEAT_WIDTH / 2.0, -SEAT_HEIGHT, SEAT_WIDTH, SEAT_THICKNESS), Color(0.55, 0.40, 0.24))
		draw_line(Vector2(-18, -SEAT_HEIGHT), Vector2(-20, 0), Color(0.45, 0.32, 0.2), 3.0)
		draw_line(Vector2(18, -SEAT_HEIGHT), Vector2(20, 0), Color(0.45, 0.32, 0.2), 3.0)
