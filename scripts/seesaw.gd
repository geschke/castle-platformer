extends Area2D
## Seesaw puzzle (castle ruin): a plank on a barrel lying on its side (seen end-on, round). Origin = floor under the pivot.
## `direction` = the side of the ledge. At rest the ledge end lies on the floor and the far end
## sticks up (no collision, just a picture, like a raised drawbridge). Arnold, carrying the
## medicine ball, presses E: GameState.use_item("medicine_ball", "<room_id>/<node name>") uses
## the ball up and remembers the place in `fitted`. The ball lands on the high end, the plank
## tips over in TIP_TIME and stays: now it is a slope from the floor up to the ledge (RISE px
## high, the high end flush with the ledge edge), collision layer 1 like a ramp.

const ITEM := "medicine_ball"
const RUN := 192.0               # horizontal length of the plank (px), 6 tiles
const RISE := 128.0              # height of the high end above the floor = ledge height, 4 tiles
const PIVOT_HEIGHT := RISE / 2.0 # top of the barrel
const THICKNESS := 12.0          # plank, measured vertically (like ramp.gd)
const EDGE_OVERLAP := 1.0        # px into the floor and the ledge at both ends
const TIP_TIME := 0.8
const AREA_MARGIN := 24.0        # the E area: whole plank width plus this on both sides
const AREA_HEIGHT := 64.0
const BALL_RADIUS := 14.0
const BARREL_SIZE := Vector2(PIVOT_HEIGHT - 10.0, PIVOT_HEIGHT - 10.0)   # round barrel end, the plank lies on top
const PLANK_PICTURE := "res://assets/props/seesaw_plank_2x.png"     # optional, drawn at half size
const BARREL_PICTURE := "res://assets/props/seesaw_barrel_2x.png"   # optional, drawn at half size
const BALL_PICTURE := "res://assets/items/medicine_ball_64.png"

@export_enum("right", "left") var direction: String = "right"

static var _pictures := {}

var _player_inside: bool = false
var _hint_shown: bool = false
var _tip: float = -1.0           # seconds since the ball was placed, -1 = no animation running
var _shape: CollisionPolygon2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for path in [PLANK_PICTURE, BARREL_PICTURE, BALL_PICTURE]:
		if not _pictures.has(path) and ResourceLoader.exists(path):
			_pictures[path] = load(path)   # never for the first time inside _draw()
	var area := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(RUN + 2.0 * AREA_MARGIN, AREA_HEIGHT)
	area.shape = box
	area.position = Vector2(0, -AREA_HEIGHT / 2.0)
	add_child(area)
	# The slope: on the world layer, only once the plank has tipped.
	var body := StaticBody2D.new()
	body.name = "Plank"
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionPolygon2D.new()
	_shape.polygon = polygon(_dir())
	body.add_child(_shape)
	add_child(body)
	_update_plank()


func _dir() -> float:
	return 1.0 if direction == "right" else -1.0


func place_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func is_tipped() -> bool:
	return GameState.is_fitted(place_id())


## What E does here (pure): "place" (ball carried, not tipped yet), "too_light" (no ball, not
## tipped yet: Arnold comments) or "" (tipped already).
static func action(tipped: bool, has_ball: bool) -> String:
	if tipped:
		return ""
	return "place" if has_ball else "too_light"


## Plank angle (pure, radians, Godot: positive = clockwise) at time t after placing the ball:
## from the rest angle (far end up) to the tipped angle (ledge end up), ease in (it starts slow,
## then falls), t < 0 = still at rest. d = 1 for a ledge on the right, -1 on the left.
static func plank_angle(t: float, d: float) -> float:
	var a := atan2(RISE, RUN)
	if t < 0.0:
		return a * d
	var k := clampf(t / TIP_TIME, 0.0, 1.0)
	return lerpf(a * d, -a * d, k * k)


## The collision polygon of the tipped plank (pure): a band under the slope from the far end on
## the floor to the ledge end, RISE px up, like ramp.gd.
static func polygon(d: float) -> PackedVector2Array:
	var h := RUN / 2.0
	var under := THICKNESS * RUN / RISE   # where the underside meets the floor, from the low end
	return PackedVector2Array([
		Vector2((-h - EDGE_OVERLAP) * d, 0),
		Vector2(h * d, -RISE),
		Vector2((h + EDGE_OVERLAP) * d, -RISE),
		Vector2((h + EDGE_OVERLAP) * d, -RISE + THICKNESS),
		Vector2((-h + under) * d, 0),
	])


## Height of the tipped plank's top above the floor at x (local, pure), -1 off the plank.
static func surface_height(x: float, d: float) -> float:
	var u := x * d + RUN / 2.0
	if u < 0.0 or u > RUN:
		return -1.0
	return RISE * u / RUN


func place_ball() -> void:
	var player := get_tree().get_first_node_in_group("player")
	match action(is_tipped(), GameState.has_item(ITEM)):
		"place":
			GameState.use_item(ITEM, place_id())
			AudioManager.play_sfx("seesaw_tip")
			if player and player.has_method("say"):
				player.say(GameState.item_fit_text(ITEM))
			_tip = 0.0
			_update_hint()
		"too_light":
			if player and player.has_method("say"):
				player.say(tr("Too light. Needs something heavy."))
	queue_redraw()


func _process(delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		place_ball()
	if _tip >= 0.0:
		_tip += delta
		if _tip >= TIP_TIME:
			_tip = -1.0
			_update_plank()
			_lift_player()
		queue_redraw()


## The slope only carries once the plank lies still (also right away after loading).
func _update_plank() -> void:
	if _shape != null:
		_shape.set_deferred("disabled", not is_tipped() or _tip >= 0.0)


## If Arnold stands where the plank comes down, put him on top of it instead of inside.
func _lift_player() -> void:
	var player: Node2D = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var local := to_local(player.global_position)
	var top := surface_height(local.x, _dir())
	if top > 0.0 and local.y > -top - 1.0 and local.y < 1.0:
		player.global_position = to_global(Vector2(local.x, -top))


## The hint only while the ball is carried; clears only a hint it showed itself.
func _update_hint() -> void:
	if not _player_inside:
		return
	if action(is_tipped(), GameState.has_item(ITEM)) == "place":
		GameState.hint_changed.emit(tr("E: Place medicine ball"))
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
	var d := _dir()
	var tipped := is_tipped()
	var angle := plank_angle(_tip if _tip >= 0.0 else (TIP_TIME if tipped else -1.0), d)
	var pivot := Vector2(0, -PIVOT_HEIGHT)
	# Barrel (pivot) first, the plank lies on it.
	var barrel := Rect2(-BARREL_SIZE.x / 2.0, -BARREL_SIZE.y, BARREL_SIZE.x, BARREL_SIZE.y)
	if _pictures.has(BARREL_PICTURE):
		draw_texture_rect(_pictures[BARREL_PICTURE], barrel, false)
	else:
		draw_rect(barrel, Color(0.42, 0.28, 0.16))
		for y in [0.2, 0.8]:
			draw_rect(Rect2(barrel.position.x, barrel.position.y + barrel.size.y * y - 2, barrel.size.x, 4),
					Color(0.25, 0.25, 0.27))
		draw_rect(barrel, Color(0.18, 0.12, 0.08), false, 1.5)
	# Plank: rotated around the pivot; its top edge is the slope (through the pivot), the board
	# hangs below it like the collision band.
	var length := Vector2(RUN, RISE).length()
	var thick := THICKNESS * RUN / length   # perpendicular thickness that matches the band
	draw_set_transform(pivot, angle, Vector2.ONE)
	var plank := Rect2(-length / 2.0, 0.0, length, thick)
	if _pictures.has(PLANK_PICTURE):
		draw_texture_rect(_pictures[PLANK_PICTURE], plank, false)
	else:
		draw_rect(plank, Color(0.62, 0.45, 0.27))
		draw_line(plank.position + Vector2(0, 2), plank.position + Vector2(length, 2), Color(0.78, 0.6, 0.38), 1.5)
		draw_rect(plank, Color(0.25, 0.17, 0.1), false, 1.5)
	# The ball sits on the end that went down (the far end, -d).
	if tipped or _tip >= 0.0:
		var c := Vector2((-length / 2.0 + BALL_RADIUS + 4.0) * d, -BALL_RADIUS)
		draw_set_transform(pivot + c.rotated(angle), 0.0, Vector2.ONE)
		if _pictures.has(BALL_PICTURE):
			var s := BALL_RADIUS * 2.0 * 64.0 / 46.0   # the ball fills about 46 of 64 px in the sprite
			draw_texture_rect(_pictures[BALL_PICTURE], Rect2(-s / 2.0, -s / 2.0 + 2.0, s, s), false)
		else:
			draw_circle(Vector2.ZERO, BALL_RADIUS, Color(0.48, 0.33, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
