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

var controls_enabled: bool = true
var facing: int = 1

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _grounded_time: float = 0.0
var _drawn_facing: int = 0


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		velocity = Vector2.ZERO
		return

	var dir := Input.get_axis("move_left", "move_right")
	var accel := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	if dir != 0.0:
		velocity.x = move_toward(velocity.x, dir * SPEED, accel * delta)
		facing = 1 if dir > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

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

	if facing != _drawn_facing:
		queue_redraw()


func _draw() -> void:
	_drawn_facing = facing
	draw_rect(Rect2(-12, -44, 24, 44), Color(0.86, 0.70, 0.35))
	draw_rect(Rect2(-12, -44, 24, 44), Color(1.0, 0.9, 0.6), false, 2.0)
	# The eye shows the facing direction
	draw_rect(Rect2(2 * facing - 2, -36, 4, 6), Color(0.1, 0.08, 0.1))
