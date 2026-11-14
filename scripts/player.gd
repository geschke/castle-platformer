extends CharacterBody2D
## Player character (placeholder rectangle). Origin = feet.
## The constants below are meant for tuning; this is where the game feel is decided.

const SPEED := 230.0
const ACCELERATION := 1800.0
const AIR_ACCELERATION := 1200.0
const FRICTION := 2200.0
const JUMP_VELOCITY := -520.0       # about 108 px jump height
const GRAVITY := 1250.0
const FALL_GRAVITY_MULT := 1.25     # falls a bit faster than it rises, feels snappier
const MAX_FALL_SPEED := 760.0
const COYOTE_TIME := 0.10           # jumping is still allowed shortly after leaving a ledge
const JUMP_BUFFER_TIME := 0.12      # a jump pressed shortly before landing is remembered
const JUMP_CUT_FACTOR := 0.5        # releasing the button early = smaller jump
const SAFE_GROUND_TIME := 0.15      # standing still on the ground this long = "safe position"
const FALL_DAMAGE_HEIGHT := 224.0   # falling further than this (7 tiles) costs a life
const HIT_INVULNERABLE_TIME := 1.5  # after an enemy hit: no further enemy hits for this long
const ENTRY_GRACE_TIME := 1.0       # after entering a room / respawning: enemies can't hurt yet

const CLIMB_SPEED := 140.0
const ROPE_GRAB_DISTANCE := 14.0    # horizontal distance player <-> rope at which the player grabs
const ROPE_REGRAB_TIME := 0.25      # no grabbing right after letting go, otherwise you stick again
const ROPE_JUMP := Vector2(220, -380)  # jump off a rope to the side
const ROPE_HANG := 40.0             # feet hang this far below the rope's top end (hands at the top)
const LADDER_STEP_OFF := 16.0       # at the top of a ladder: walk this far sideways to let go

enum State { NORMAL, CLIMB }

var controls_enabled: bool = true
var facing: int = 1

var _state: State = State.NORMAL
var _climb_target: Node = null       # the ladder/rope currently held
var _climbables: Array[Node] = []    # all climbables the player is inside
var _regrab: float = 0.0
var _arrival_frames: int = 0         # after placing: grab a ladder if standing in one
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _grounded_time: float = 0.0
var _drawn: String = ""
var _fall_top: float = 0.0           # highest point since the last ground/climb contact
var _airborne: bool = false
var _invulnerable: float = 0.0       # enemies only; hazards and falls still count


func is_climbing() -> bool:
	return _state == State.CLIMB


## Called by main after placing the player in a room (room change, loading).
func reset_motion() -> void:
	velocity = Vector2.ZERO
	_stop_climb()
	_climbables.clear()
	_jump_buffer = 0.0
	_fall_top = global_position.y
	_airborne = false
	_invulnerable = ENTRY_GRACE_TIME
	# The new room's areas report the player only after the next physics step,
	# so look for a ladder for a few frames before gravity takes over.
	_arrival_frames = 3


func is_invulnerable() -> bool:
	return _invulnerable > 0.0


## Called by enemies on contact. Costs a life (via main) unless protected.
func hit_by_enemy() -> void:
	if not controls_enabled or is_invulnerable():
		return
	_invulnerable = HIT_INVULNERABLE_TIME
	GameState.player_hurt.emit(false)


func _process(_delta: float) -> void:
	# Blink while protected.
	var blink := is_invulnerable() and int(Time.get_ticks_msec() / 100.0) % 2 == 0
	modulate.a = 0.35 if blink else 1.0


func climbable_entered(area: Node) -> void:
	if not _climbables.has(area):
		_climbables.append(area)


func climbable_exited(area: Node) -> void:
	_climbables.erase(area)


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		velocity = Vector2.ZERO
		return

	_regrab = maxf(_regrab - delta, 0.0)
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	if _arrival_frames > 0:
		_arrival_frames -= 1
		var ladder := _find_ladder()
		if ladder:
			_arrival_frames = 0
			_start_climb(ladder)
		elif not is_on_floor():
			return  # wait before falling, the ladder may not be reported yet

	if _state == State.CLIMB:
		_process_climb(delta)
	else:
		_process_normal(delta)

	var look := "%d %d" % [facing, _state]
	if look != _drawn:
		queue_redraw()


func _process_normal(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var accel := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	if dir != 0.0:
		velocity.x = move_toward(velocity.x, dir * SPEED, accel * delta)
		facing = 1 if dir > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	# Ladder: only from the ground (no jumping onto ladders).
	if is_on_floor():
		var ladder := _find_ladder()
		if ladder:
			var y := global_position.y
			var up: bool = Input.is_action_pressed("move_up") and y > ladder.top_y() + 1.0
			var down: bool = Input.is_action_pressed("move_down") and y < ladder.bottom_y() - 1.0
			if up or down:
				_start_climb(ladder)
				return

	# Rope: grabbed automatically in the air when close enough.
	if not is_on_floor() and _regrab <= 0.0:
		var rope := _find_rope()
		if rope:
			_start_climb(rope)
			return

	if not is_on_floor():
		var g := GRAVITY * (FALL_GRAVITY_MULT if velocity.y > 0.0 else 1.0)
		velocity.y = minf(velocity.y + g * delta, MAX_FALL_SPEED)

	if is_on_floor():
		_coyote = COYOTE_TIME
		_grounded_time += delta
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		_grounded_time = 0.0

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER_TIME
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= JUMP_CUT_FACTOR

	move_and_slide()

	# Check the state AFTER moving: on the frame of the jump the character was still on
	# the ground a moment ago but is already one step in the air. That is not a safe position.
	if is_on_floor() and _grounded_time >= SAFE_GROUND_TIME:
		GameState.set_safe_position(global_position)

	# Fall damage: measured from the highest point of the jump/fall to the landing spot.
	if is_on_floor():
		if _airborne and global_position.y - _fall_top > FALL_DAMAGE_HEIGHT:
			GameState.player_hurt.emit(false)
		_airborne = false
		_fall_top = global_position.y
	else:
		_airborne = true
		_fall_top = minf(_fall_top, global_position.y)


func _process_climb(_delta: float) -> void:
	var c := _climb_target
	if not is_instance_valid(c) or not _climbables.has(c):
		_stop_climb()
		return
	var is_rope: bool = c.kind == "rope"
	var vertical := Input.get_axis("move_up", "move_down")
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1

	if Input.is_action_just_pressed("jump"):
		_stop_climb()
		if is_rope:
			velocity = Vector2(ROPE_JUMP.x * facing, ROPE_JUMP.y)
			_regrab = ROPE_REGRAB_TIME
		return  # ladder: just let go and fall

	var top: float = c.top_y() + (ROPE_HANG if is_rope else 0.0)
	var bottom: float = c.bottom_y()
	var y := global_position.y

	if not is_rope:
		# Ladder at the room edge: keep pushing past the end to change rooms.
		if vertical < 0.0 and y <= top + 0.5 and c.exit_up_room != "":
			GameState.room_change_requested.emit(c.exit_up_room, c.exit_up_spawn)
			return
		if vertical > 0.0 and y >= bottom - 0.5 and c.exit_down_room != "":
			GameState.room_change_requested.emit(c.exit_down_room, c.exit_down_spawn)
			return
		# At the top: left/right steps off onto the ledge.
		if dir != 0.0 and y <= top + 0.5:
			# Lift by 1 px: with the feet exactly at ledge height the ledge corner acts as a wall.
			global_position.y = top - 1.0
			velocity = Vector2(dir * SPEED, 0.0)
			move_and_slide()
			global_position.y = top - 1.0
			if absf(global_position.x - c.global_position.x) >= LADDER_STEP_OFF:
				_stop_climb()
			return

	velocity = Vector2(0.0, vertical * CLIMB_SPEED)
	move_and_slide()
	global_position.y = clampf(global_position.y, top, bottom)
	_fall_top = global_position.y  # letting go measures the fall from here
	if not is_rope and vertical > 0.0 and is_on_floor():
		_stop_climb()  # reached the floor at the bottom of the ladder


func _start_climb(c: Node) -> void:
	_state = State.CLIMB
	_climb_target = c
	_fall_top = global_position.y
	if c.kind == "ladder":
		add_collision_exception_with(c.top_platform())  # climb down through the ladder top
	velocity = Vector2.ZERO
	global_position.x = c.global_position.x
	_grounded_time = 0.0
	_coyote = 0.0
	_jump_buffer = 0.0


func _stop_climb() -> void:
	# Deep inside the one-way platform it is ignored anyway; near the top the player
	# simply ends up standing on it.
	if is_instance_valid(_climb_target) and _climb_target.kind == "ladder":
		remove_collision_exception_with(_climb_target.top_platform())
	_state = State.NORMAL
	_climb_target = null
	_coyote = 0.0


func _find_ladder() -> Node:
	for c in _climbables:
		if is_instance_valid(c) and c.kind == "ladder":
			return c
	return null


func _find_rope() -> Node:
	for c in _climbables:
		if not is_instance_valid(c) or c.kind != "rope":
			continue
		var y := global_position.y
		if absf(c.global_position.x - global_position.x) <= ROPE_GRAB_DISTANCE \
				and y >= c.top_y() + ROPE_HANG and y <= c.bottom_y():
			return c
	return null


func _draw() -> void:
	_drawn = "%d %d" % [facing, _state]
	var body := Color(0.86, 0.70, 0.35)
	draw_rect(Rect2(-12, -44, 24, 44), body)
	draw_rect(Rect2(-12, -44, 24, 44), Color(1.0, 0.9, 0.6), false, 2.0)
	if _state == State.CLIMB:
		# Arms up while climbing
		draw_rect(Rect2(-12, -54, 5, 12), body)
		draw_rect(Rect2(7, -54, 5, 12), body)
	else:
		# The eye shows the facing direction
		draw_rect(Rect2(2 * facing - 2, -36, 4, 6), Color(0.1, 0.08, 0.1))
