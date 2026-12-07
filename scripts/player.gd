extends CharacterBody2D
## Player character Arnold. Origin = feet. The picture is drawn by the child "Visual".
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
const FEATHER_FALL_FACTOR := 1.5    # with the feather Arnold survives deeper falls (not pits or enemies)
const HIT_INVULNERABLE_TIME := 1.5  # after an enemy hit: no further enemy hits for this long
const ENTRY_GRACE_TIME := 1.0       # after entering a room / respawning: enemies can't hurt yet
const KNOCKDOWN_GRACE_TIME := 0.5   # after getting up from a knockdown: enemies can't hurt yet
const STOMP_TOLERANCE := 4.0        # feet may be this far below an enemy's BOTTOM and it still counts as a stomp
const STOMP_GRACE_TIME := 0.1       # "falling" still counts this long after the fall ended (landing next to an enemy)
const STOMP_BOUNCE := -380.0        # bounce after jumping on an enemy (holding Space: a full jump)
# Friendly enemies (modes with enemies_hurt = false): a touch only bumps Arnold back.
const BUMP_TIME := 0.25             # seconds Arnold is pushed away from the enemy
const BUMP_SPEED := 140.0           # px/s of the push (about 35 px)
const BUMP_COOLDOWN := 1.2          # no further bump, line or sound for this long
const BUMP_LOOKAHEAD := 35.0        # px: only pushed when there is safe ground this far away
const BUMP_LINES := ["Oops!", "Whoops. Sorry!", "Excuse me!", "Pardon!", "Wrong delivery?"]

const CLIMB_SPEED := 140.0
const ROPE_GRAB_DISTANCE := 14.0    # horizontal distance player <-> rope at which the player grabs
const ROPE_REGRAB_TIME := 0.25      # no grabbing right after letting go, otherwise you stick again
const ROPE_JUMP := Vector2(220, -380)  # jump off a rope to the side
const ROPE_HANG := 65.0             # hands to feet while hanging: rope pictures 1231 px * 64/1215 (player_visual.gd)
const LADDER_STEP_OFF := 16.0       # at the top of a ladder: walk this far sideways to let go
# Posthorn (use key U): every enemy in the room gets a fright, no damage.
const POSTHORN_SCARE_TIME := 2.0    # seconds the enemies are scared
const POSTHORN_COOLDOWN := 6.0      # seconds until Arnold has breath again
const POSTHORN_BUBBLE := "Ta-ta-ta-taaa!"
const BUBBLE_TIME := 1.4            # seconds the speech bubble stays
# Ramps (stairs inside a room, ramp.gd): walking up and down a slope counts as walking.
const FLOOR_MAX_ANGLE_DEG := 50.0   # steeper than this is a wall (1:1 stairs = 45 degrees)
const FLOOR_SNAP := 16.0            # px: stick to the slope going down (not while jumping)
# Sounds (AudioManager, every file optional).
const LAND_SOUND_HEIGHT := 12.0     # px: smaller drops (curbs, ramps) land silently
const LAND_VOICE_HEIGHT := 128.0    # px (4 tiles): from here a heavy landing with a groan
const JUMP_VOICE_CHANCE := 0.3      # Arnold says "hup" on this share of the jumps
const LADDER_STEP_DISTANCE := 14.0  # px climbed per rung sound (= LADDER_FRAME_DISTANCE of the visual)
const ROPE_SOUND_DISTANCE := 40.0   # px climbed per rope sound (= ROPE_CYCLE_DISTANCE of the visual)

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
var _fall_top: float = 0.0           # highest point since the last ground/climb contact
var _airborne: bool = false
var _invulnerable: float = 0.0       # enemies only; hazards and falls still count
var _falling: float = 0.0            # > 0: falling now or a moment ago (stomping counts)
var _knockdown: float = -1.0         # time since being knocked down, -1 = standing
var _knockdown_stays_down: bool = false  # game over: no getting up
var _horn_cooldown: float = 0.0
var _bump: float = 0.0               # > 0: being pushed away from a friendly enemy
var _bump_dir: float = 0.0
var _bump_cooldown: float = 0.0
var _bump_line: int = -1             # last line said, the next one follows in turn
var _bubble: Label
var _climb_sound_distance: float = 0.0  # px climbed since the last rung/rope sound


func _ready() -> void:
	floor_max_angle = deg_to_rad(FLOOR_MAX_ANGLE_DEG)
	floor_snap_length = FLOOR_SNAP
	floor_stop_on_slope = true     # standing on a ramp: no sliding down
	floor_constant_speed = true    # same speed up and down


## Use key: uses the first usable item of the inventory (see GameState.usable_item()).
## The effect lives here, one branch per item.
func use_item() -> void:
	match GameState.usable_item():
		"posthorn":
			blow_posthorn()


## Ta-ta-ta-taaa: every enemy in the room is scared for a moment (no damage, no defeat).
func blow_posthorn() -> bool:
	if _horn_cooldown > 0.0:
		GameState.toast.emit(tr("Out of breath."))
		return false
	_horn_cooldown = POSTHORN_COOLDOWN
	AudioManager.play_sfx("posthorn")
	say(tr(POSTHORN_BUBBLE))
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy.has_method("scare") and not (enemy.has_method("is_defeated") and enemy.is_defeated()):
			enemy.scare(POSTHORN_SCARE_TIME)
	return true


## Speech bubble above Arnold's head for BUBBLE_TIME seconds.
func say(text: String) -> void:
	if _bubble == null:
		_bubble = Label.new()
		_bubble.name = "Bubble"
		_bubble.add_theme_font_size_override("font_size", 16)
		_bubble.add_theme_color_override("font_outline_color", Color.BLACK)
		_bubble.add_theme_constant_override("outline_size", 5)
		_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bubble.size = Vector2(160, 24)
		_bubble.position = Vector2(-80, -96)
		add_child(_bubble)
	_bubble.text = text
	# Longer lines grow the label; keep it centred above Arnold's head.
	_bubble.size = Vector2(maxf(160.0, _bubble.get_minimum_size().x), 24)
	_bubble.position.x = -_bubble.size.x / 2.0
	_bubble.modulate.a = 1.0
	var tween := _bubble.create_tween()
	tween.tween_interval(BUBBLE_TIME)
	tween.tween_property(_bubble, "modulate:a", 0.0, 0.3)


## Under a water spout: Arnold looks wet for a moment (water_spout.gd calls this every frame).
func soak() -> void:
	$Visual.soak()


## Falls deeper than this cost a life; the feather raises the limit.
func fall_damage_height() -> float:
	return FALL_DAMAGE_HEIGHT * (FEATHER_FALL_FACTOR if GameState.has_item("feather") else 1.0)


func is_climbing() -> bool:
	return _state == State.CLIMB


## "" when not climbing, otherwise the kind of the climbable held ("ladder"/"rope").
func climb_kind() -> String:
	if _state == State.CLIMB and is_instance_valid(_climb_target):
		return _climb_target.kind
	return ""


## Called by main after placing the player in a room (room change, loading).
func reset_motion() -> void:
	velocity = Vector2.ZERO
	_stop_climb()
	_climbables.clear()
	_jump_buffer = 0.0
	_fall_top = global_position.y
	_airborne = false
	_invulnerable = ENTRY_GRACE_TIME
	_knockdown = -1.0  # never arrive lying in a new room
	_bump = 0.0
	# The new room's areas report the player only after the next physics step,
	# so look for a ladder for a few frames before gravity takes over.
	_arrival_frames = 3


## The armor took damage instead of a life: short flash.
func armor_flash() -> void:
	$Visual.flash()


func is_invulnerable() -> bool:
	return _invulnerable > 0.0


## Called by enemies on contact. Costs a life or armor (via main) unless protected.
## heavy (spider): breaks the armor completely, otherwise it only wears it down.
## from_x: where the enemy is (NAN = unknown). In a mode with friendly enemies the touch
## only bumps Arnold away from it.
func hit_by_enemy(heavy: bool = false, from_x: float = NAN) -> void:
	if not controls_enabled:
		return
	if not GameState.enemies_hurt():
		_bumped(from_x)
		return
	if is_invulnerable():
		return
	_invulnerable = HIT_INVULNERABLE_TIME
	AudioManager.play_sfx("arnold_hit")
	GameState.player_hurt.emit(false, "heavy_enemy" if heavy else "enemy")


## The lines Arnold says when he bumps into a friendly enemy (English keys, see de.po).
static func bump_lines() -> Array:
	return BUMP_LINES


## Pure: which way a bump pushes. Away from the enemy; unknown or right on top: backwards.
static func bump_direction(x: float, from_x: float, look: int) -> float:
	if is_nan(from_x) or is_equal_approx(x, from_x):
		return float(-look)
	return signf(x - from_x)


func is_bumped() -> bool:
	return _bump > 0.0


## Friendly enemy touched: a line in turn, a soft sound, and a small push away from it,
## but never off a ledge or into a hazard and never off a ladder or rope.
func _bumped(from_x: float) -> void:
	if _bump_cooldown > 0.0:
		return
	_bump_cooldown = BUMP_COOLDOWN
	_bump_line = (_bump_line + 1) % BUMP_LINES.size()
	say(tr(BUMP_LINES[_bump_line]))
	AudioManager.play_sfx("arnold_bump")
	var dir := bump_direction(global_position.x, from_x, facing)
	if _state == State.NORMAL and _safe_to_push(dir):
		_bump = BUMP_TIME
		_bump_dir = dir


## Is there ground and no hazard BUMP_LOOKAHEAD px away in this direction?
func _safe_to_push(dir: float) -> bool:
	var target := global_position + Vector2(dir * BUMP_LOOKAHEAD, 0.0)
	# Deep enough for a 45 degree ramp going down (and a small step), never a real drop.
	var query := PhysicsRayQueryParameters2D.create(target + Vector2(0, -8), target + Vector2(0, BUMP_LOOKAHEAD + 16.0), 1)
	query.exclude = [get_rid()]
	if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		return false
	for hazard in get_tree().get_nodes_in_group("hazard"):
		if Rect2(hazard.global_position, hazard.size).has_point(target + Vector2(0, 4)):
			return false
	return true


## Fall damage that cost a life: Arnold falls on his back, lies there and gets up again
## (the timing lives in player_visual.gd). The controls are off meanwhile.
## stay_down (game over): he stays on the ground.
func knock_down(stay_down: bool) -> void:
	_stop_climb()
	velocity = Vector2.ZERO
	controls_enabled = false
	_knockdown = 0.0
	_knockdown_stays_down = stay_down
	AudioManager.play_sfx("arnold_fall_hurt")


## Seconds since being knocked down, -1 when standing (read by the visual).
func knockdown_time() -> float:
	return _knockdown


func knockdown_stays_down() -> bool:
	return _knockdown_stays_down


func is_knocked_down() -> bool:
	return _knockdown >= 0.0


## Pure stomp rule, kept generous on purpose (casual players): whoever comes down onto
## an enemy wins, also diagonally or from slightly beside it. Only walking into it on the
## ground or jumping up into it hurts.
static func is_stomp(falling: bool, feet_y: float, enemy_bottom_y: float) -> bool:
	return falling and feet_y <= enemy_bottom_y + STOMP_TOLERANCE


## Would touching something with this bottom edge count as jumping on it? Same rule as for
## enemies, but without the bounce (the squirrel: you don't jump on squirrels).
func is_stomping(bottom_y: float) -> bool:
	return controls_enabled and _state == State.NORMAL and is_stomp(_falling > 0.0, global_position.y, bottom_y)


## Contact with a DEFEATABLE enemy whose bottom edge is at bottom_y.
## Stomping defeats it (returns true, Arnold bounces off), any other touch is a normal
## enemy hit. Stomping works during the protection time too.
func touch_enemy(bottom_y: float, from_x: float = NAN) -> bool:
	if not controls_enabled:
		return false
	if _state == State.NORMAL and is_stomp(_falling > 0.0, global_position.y, bottom_y):
		_falling = 0.0
		AudioManager.play_sfx("enemy_stomp")
		AudioManager.play_sfx("arnold_stomp")
		velocity.y = JUMP_VELOCITY if Input.is_action_pressed("jump") else STOMP_BOUNCE
		_fall_top = global_position.y  # the bounce is not a fall
		_coyote = 0.0
		_jump_buffer = 0.0
		return true
	hit_by_enemy(false, from_x)
	return false


func _process(_delta: float) -> void:
	# Blink while protected, but not while lying on the ground.
	var blink := is_invulnerable() and not is_knocked_down() and int(Time.get_ticks_msec() / 100.0) % 2 == 0
	modulate.a = 0.35 if blink else 1.0


func climbable_entered(area: Node) -> void:
	if not _climbables.has(area):
		_climbables.append(area)


func climbable_exited(area: Node) -> void:
	_climbables.erase(area)


func _physics_process(delta: float) -> void:
	if is_knocked_down():
		_knockdown += delta
		if not _knockdown_stays_down and _knockdown >= $Visual.knockdown_total():
			_knockdown = -1.0
			controls_enabled = true
			_invulnerable = KNOCKDOWN_GRACE_TIME
			AudioManager.play_sfx("arnold_get_up")
		return
	if not controls_enabled:
		velocity = Vector2.ZERO
		return

	_regrab = maxf(_regrab - delta, 0.0)
	_horn_cooldown = maxf(_horn_cooldown - delta, 0.0)
	_bump_cooldown = maxf(_bump_cooldown - delta, 0.0)
	_bump = maxf(_bump - delta, 0.0)
	if Input.is_action_just_pressed("use"):
		use_item()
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


func _process_normal(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var accel := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	if _bump > 0.0:
		velocity.x = _bump_dir * BUMP_SPEED  # pushed away, left/right is ignored meanwhile
	elif dir != 0.0:
		velocity.x = move_toward(velocity.x, dir * SPEED * GameState.walk_factor(), accel * delta)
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
		AudioManager.play_sfx("jump")
		if AudioManager.rng.randf() < JUMP_VOICE_CHANCE:
			AudioManager.play_sfx("arnold_jump")

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= JUMP_CUT_FACTOR

	move_and_slide()

	# Check the state AFTER moving: on the frame of the jump the character was still on
	# the ground a moment ago but is already one step in the air. That is not a safe position.
	if is_on_floor() and _grounded_time >= SAFE_GROUND_TIME:
		GameState.set_safe_position(global_position)

	if not is_on_floor() and velocity.y > 0.0:
		_falling = STOMP_GRACE_TIME
	else:
		_falling = maxf(_falling - delta, 0.0)

	# Fall damage: measured from the highest point of the jump/fall to the landing spot.
	if is_on_floor():
		if _airborne:
			_land(global_position.y - _fall_top)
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

	velocity = Vector2(0.0, vertical * CLIMB_SPEED * GameState.climb_speed_factor())
	var before_y := global_position.y
	move_and_slide()
	global_position.y = clampf(global_position.y, top, bottom)
	_climb_sound(absf(global_position.y - before_y), is_rope)
	_fall_top = global_position.y  # letting go measures the fall from here
	if not is_rope and vertical > 0.0 and is_on_floor():
		_stop_climb()  # reached the floor at the bottom of the ladder


func _start_climb(c: Node) -> void:
	_state = State.CLIMB
	_climb_target = c
	_falling = 0.0
	_fall_top = global_position.y
	if c.kind == "ladder":
		add_collision_exception_with(c.top_platform())  # climb down through the ladder top
	velocity = Vector2.ZERO
	global_position.x = c.global_position.x
	_climb_sound_distance = 0.0
	if c.kind == "rope":
		AudioManager.play_sfx("rope_grab")
		AudioManager.play_sfx("arnold_rope_grab")
	_grounded_time = 0.0
	_coyote = 0.0
	_jump_buffer = 0.0


## Landing after a jump or fall of `height` px: sound, groan from LAND_VOICE_HEIGHT, and fall
## damage beyond fall_damage_height() (a knockdown brings its own groan).
func _land(height: float) -> void:
	if height >= LAND_VOICE_HEIGHT:
		AudioManager.play_sfx("land_heavy")
	elif height >= LAND_SOUND_HEIGHT:
		AudioManager.play_sfx("land_soft")
	if height > fall_damage_height():
		GameState.player_hurt.emit(false, "fall")
	if height >= LAND_VOICE_HEIGHT and not is_knocked_down():
		AudioManager.play_sfx("arnold_land_heavy")


## A rung sound every LADDER_STEP_DISTANCE px on a ladder, a rope sound every ROPE_SOUND_DISTANCE.
func _climb_sound(moved: float, is_rope: bool) -> void:
	_climb_sound_distance += moved
	var step := ROPE_SOUND_DISTANCE if is_rope else LADDER_STEP_DISTANCE
	if _climb_sound_distance >= step:
		_climb_sound_distance -= step
		AudioManager.play_sfx("rope_climb" if is_rope else "ladder_step")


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

