extends Node2D
## Arnold's look. Child of the player (origin = feet). Only drawing, no game logic.
## The parent is used via duck typing: facing, climb_kind(), is_on_floor(), velocity,
## ROPE_HANG, FALL_DAMAGE_HEIGHT, knockdown_time(), knockdown_stays_down().
##   - On the ground / in the air: cut-out puppet from four parts (side view) with a walk
##     cycle, jump poses (squash and stretch) and the knockdown after fall damage.
##   - Ladder and rope: single pictures (back view).
## The constants below are meant for tuning after play testing.
##
## Angle signs: Godot rotates clockwise for positive angles. With the figure facing right,
## a hanging arm or leg swings BACKWARDS for positive angles, forwards/up is NEGATIVE.
## Distances inside the puppet are SOURCE pixels (the Visual node scales them down).

## Height of the figure in game pixels (hat to sole = 1215 source pixels).
const VISUAL_HEIGHT := 64.0
const SOURCE_HEIGHT := 1215.0

# --- Walk cycle (angles in degrees, distances in source pixels unless noted) ---
## One full walk cycle per this many game pixels walked.
const WALK_CYCLE_DISTANCE := 60.0
const WALK_LEG_DEGREES := 24.0    # legs swing +- this much, in opposite directions
const WALK_ARM_DEGREES := 16.0    # arm swings against the near leg
const WALK_LIFT := 18.0           # body and arm bob up by |sin| * this
## Time to blend from walking back into the rest pose, and from landing back to normal size (seconds).
const POSE_BLEND_TIME := 0.15
## Standing still: slow breathing of body and arm.
const BREATH_LIFT := 5.0
const BREATH_SPEED := 2.0         # radians per second

# --- Jump (squash and stretch) ---
## Blend time between the jump poses (seconds).
const JUMP_BLEND_TIME := 0.05
## |velocity.y| below this counts as the top of the jump (px/s).
const JUMP_APEX_SPEED := 120.0
## How long the landing squash lasts (seconds).
const LAND_SQUASH_TIME := 0.12
## Body height when landing: small hop .. fall from FALL_DAMAGE_HEIGHT or more.
const LAND_BODY_SY_SMALL := 0.92
const LAND_BODY_SY_HARD := 0.78
## Hip to sole in source pixels: squashed legs move everything down so the soles stay on the ground.
const LEG_LENGTH := 290.0
## Jump poses: bsx/bsy = body scale, lsx/lsy = leg scale, angles in degrees (Godot signs, see above).
const JUMP_POSES := {
	"": {"bsx": 1.0, "bsy": 1.0, "lsx": 1.0, "lsy": 1.0, "arm": 0.0, "leg_near": 0.0, "leg_far": 0.0},
	"rise": {"bsx": 0.96, "bsy": 1.06, "lsx": 1.0, "lsy": 1.0, "arm": -100.0, "leg_near": 15.0, "leg_far": -7.0},
	"apex": {"bsx": 1.0, "bsy": 1.0, "lsx": 1.0, "lsy": 1.0, "arm": -70.0, "leg_near": -10.0, "leg_far": 6.0},
	"fall": {"bsx": 0.98, "bsy": 1.03, "lsx": 1.0, "lsy": 1.0, "arm": -35.0, "leg_near": -21.0, "leg_far": 13.0},
	"land": {"bsx": 1.07, "bsy": 0.85, "lsx": 1.07, "lsy": 0.70, "arm": -12.0, "leg_near": 0.0, "leg_far": 0.0},
}

# --- Knockdown (fall damage that cost a life; times in seconds) ---
## Arnold tips over backwards (onto his backpack), lies there, gets up again.
const KNOCKDOWN_FALL_TIME := 0.20
const KNOCKDOWN_LIE_TIME := 0.9
const KNOCKDOWN_GETUP_TIME := 0.35
const KNOCKDOWN_ANGLE := -90.0    # whole puppet around the feet (negative = backwards)
const KNOCKDOWN_HOP := 14.0       # small hop while tipping over (game pixels)
const LIE_ARM := -100.0           # arm while lying, swinging +- LIE_ARM_SWING
const LIE_ARM_SWING := 6.0
const LIE_LEG_FAR := -12.0        # far leg while lying, twitching +- LIE_LEG_TWITCH
const LIE_LEG_TWITCH := 3.0
## Lying on the back, the backpack would stick into the floor: lift by 310 - min_x of the
## body part (min_x = 4, measured with alpha > 0.5), in source pixels.
const LIE_DROP := 306.0
## Point in front of the face (source pixels). Lying, it points up: the stars circle above it.
const STAR_ANCHOR := Vector2(560, 330)
const STAR_HEIGHT := 4.0          # stars this far above that point (game pixels)
const STAR_RADIUS := 2.0          # all star values in game pixels
const STAR_ORBIT := Vector2(4, 1) # half width / half height of the orbit (8 x 2 px)
const STAR_SPEED := 5.0           # radians per second
const STAR_COLOR := Color(1.0, 0.85, 0.2)

# --- Readability ---
## Light rim around the whole silhouette (assets/characters/rim_light.gdshader): keeps the dark
## trousers visible in front of dark walls. Alpha = strength, 0 = off. Width in screen pixels.
const RIM_COLOR := Color(0.92, 0.88, 0.75, 0.30)
const RIM_WIDTH := 1.0
const RIM_SHADER := preload("res://assets/characters/rim_light.gdshader")
## The rim is drawn into a buffer around the figure; this margin (source pixels) must cover it.
const RIM_MARGIN := 400.0

# --- Armor ---
## With armor the puppet and the climbing pictures switch to assets/characters/armor/
## (set_armored()). When the armor takes damage: short bright flash.
const ARMOR_FLASH_TIME := 0.2
const ARMOR_FLASH_COLOR := Color(2.2, 2.2, 2.2)  # values above 1 brighten
const WET_COLOR := Color(0.85, 0.9, 1.0)   # under a water spout: a little bluish and darker
const WET_FADE_TIME := 1.5                  # seconds back to normal after leaving the stream

# --- Ladder and rope ---
## Ladder: switch between climb_a and climb_b every this many pixels of vertical movement.
const LADDER_FRAME_DISTANCE := 14.0
## Rope: one full cycle of the four poses per this many pixels of climbing.
const ROPE_CYCLE_DISTANCE := 40.0
## Rope, standing still: gentle sway around the grip point (degrees, 0 = off).
const ROPE_SWAY_DEGREES := 2.0
const ROPE_SWAY_SPEED := 2.0      # radians per second

const ROPE_POSES := ["rope_hang", "rope_bent", "rope_bent_tuck", "rope_pull"]

const TEXTURES := {
	"climb_a": preload("res://assets/characters/arnold_climb_a.png"),
	"climb_b": preload("res://assets/characters/arnold_climb_b.png"),
	"rope_hang": preload("res://assets/characters/arnold_rope_hang.png"),
	"rope_bent": preload("res://assets/characters/arnold_rope_bent.png"),
	"rope_bent_tuck": preload("res://assets/characters/arnold_rope_bent_tuck.png"),
	"rope_pull": preload("res://assets/characters/arnold_rope_pull.png"),
}
## The same pictures with armor (same canvas, size and anchors as their jacket twins).
const TEXTURES_ARMOR := {
	"climb_a": preload("res://assets/characters/armor/arnold_climb_a.png"),
	"climb_b": preload("res://assets/characters/armor/arnold_climb_b.png"),
	"rope_hang": preload("res://assets/characters/armor/arnold_rope_hang.png"),
	"rope_bent": preload("res://assets/characters/armor/arnold_rope_bent.png"),
	"rope_bent_tuck": preload("res://assets/characters/armor/arnold_rope_bent_tuck.png"),
	"rope_pull": preload("res://assets/characters/armor/arnold_rope_pull.png"),
}

## Puppet parts, drawn in this order (back to front). All share the 621 x 1226 canvas.
const PART_TEXTURES := {
	"leg_far": preload("res://assets/characters/parts/arnold_leg_far.png"),
	"leg_near": preload("res://assets/characters/parts/arnold_leg_near.png"),
	"body": preload("res://assets/characters/parts/arnold_body.png"),
	"arm": preload("res://assets/characters/parts/arnold_arm.png"),
}
## Puppet parts with armor (same canvas and pivots).
const PART_TEXTURES_ARMOR := {
	"leg_far": preload("res://assets/characters/armor/parts/arnold_leg_far.png"),
	"leg_near": preload("res://assets/characters/armor/parts/arnold_leg_near.png"),
	"body": preload("res://assets/characters/armor/parts/arnold_body.png"),
	"arm": preload("res://assets/characters/armor/parts/arnold_arm.png"),
}
## Hip: the body squashes and stretches around this point.
const HIP := Vector2(330, 925)
## Joint pivots in source pixels (see assets/characters/parts/arnold_parts.md).
const PIVOTS := {
	"leg_far": Vector2(380, 925),
	"leg_near": Vector2(290, 925),
	"body": HIP,
	"arm": Vector2(225, 640),
}

## Anchor point in source pixels, placed on the player: side = feet (puppet),
## ladder = feet (bottom center), rope = grip point (hands on the rope).
const ANCHORS := {
	"side": Vector2(310, 1215),
	"climb": Vector2(320.5, 1196),
	"rope": Vector2(264, 0),
}

var current: String = "side"   # picture shown: "side" = puppet (read by the smoke test)
var _flash: float = 0.0
var _wet: float = 0.0   # 1 = soaked right now, fades to 0 over WET_FADE_TIME
var armored: bool = false      # armor pictures shown (read by the smoke test)
var jump_kind: String = ""     # current jump pose name, "" on the ground (read by the smoke test)
var joints: Dictionary = {}    # part name -> joint Node2D (read by the smoke test)
var _sprite: Sprite2D
var _group: CanvasGroup        # holds puppet and climb pictures, draws the rim around them
var _rig: Node2D               # rotates the puppet around the feet (knockdown)
var _parts: Node2D
var _stars: Node2D
var _was_knocked_down: bool = false
var _kind: String = ""         # "" / "ladder" / "rope" of the last frame
var _distance: float = 0.0     # climbing distance since grabbing (see frame_for)
var _last_pos: Vector2
var _sway_time: float = 0.0
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0  # 0 = rest pose, 1 = full walk swing
var _breath_time: float = 0.0
var _jump: Dictionary = JUMP_POSES[""].duplicate()  # blended jump pose currently shown
var _was_on_floor: bool = true
var _air_top: float = 0.0      # highest point (smallest y) since leaving the ground
var _land_left: float = 0.0    # remaining landing squash time
var _land_body_sy: float = LAND_BODY_SY_SMALL


## Pure picture choice for climbing.
## kind: "" (not climbing), "ladder" or "rope".
## distance: ladder = total vertical distance (always positive);
##           rope = signed distance, upwards positive, so climbing down runs backwards.
## moving: whether the player moved this frame (rope: standing still shows "rope_hang").
static func knockdown_total() -> float:
	return KNOCKDOWN_FALL_TIME + KNOCKDOWN_LIE_TIME + KNOCKDOWN_GETUP_TIME


## Pure knockdown pose at time t since the fall damage.
## Returns angle (degrees, whole puppet), hop (game pixels), arm, leg_far (degrees),
## stars (bool) and done (bool: standing again). stay_down: keeps lying forever (game over).
static func knockdown_pose(t: float, stay_down: bool) -> Dictionary:
	var pose := {"angle": 0.0, "hop": 0.0, "arm": 0.0, "leg_far": 0.0, "stars": false, "done": false}
	if stay_down and t > KNOCKDOWN_FALL_TIME + KNOCKDOWN_LIE_TIME:
		t = KNOCKDOWN_FALL_TIME + fmod(t - KNOCKDOWN_FALL_TIME, KNOCKDOWN_LIE_TIME)
	if t < KNOCKDOWN_FALL_TIME:
		var u := t / KNOCKDOWN_FALL_TIME
		# Ease-out: tips over right away and slows down just before the ground (an ease-in
		# looked like standing still for a moment first).
		pose["angle"] = KNOCKDOWN_ANGLE * (1.0 - (1.0 - u) * (1.0 - u))
		pose["hop"] = KNOCKDOWN_HOP * sin(u * TAU) if u < 0.5 else 0.0
		pose["arm"] = LIE_ARM * u
		pose["leg_far"] = LIE_LEG_FAR * u
	elif t < KNOCKDOWN_FALL_TIME + KNOCKDOWN_LIE_TIME:
		var lie := t - KNOCKDOWN_FALL_TIME
		pose["angle"] = KNOCKDOWN_ANGLE
		pose["arm"] = LIE_ARM + LIE_ARM_SWING * sin(lie * 6.0)
		pose["leg_far"] = LIE_LEG_FAR + LIE_LEG_TWITCH * sin(lie * 17.0)
		pose["stars"] = true
	elif t < knockdown_total():
		var u := (t - KNOCKDOWN_FALL_TIME - KNOCKDOWN_LIE_TIME) / KNOCKDOWN_GETUP_TIME
		var rest := (1.0 - u) * (1.0 - u)  # ease-out: 1 -> 0, fast at first
		pose["angle"] = KNOCKDOWN_ANGLE * rest
		pose["arm"] = LIE_ARM * rest
		pose["leg_far"] = LIE_LEG_FAR * rest
	else:
		pose["done"] = true
	return pose


static func frame_for(kind: String, distance: float, moving: bool) -> String:
	match kind:
		"ladder":
			return "climb_a" if posmod(int(floor(distance / LADDER_FRAME_DISTANCE)), 2) == 0 else "climb_b"
		"rope":
			if not moving:
				return "rope_hang"
			var step := ROPE_CYCLE_DISTANCE / ROPE_POSES.size()
			return ROPE_POSES[posmod(int(floor(distance / step)), ROPE_POSES.size())]
	return "side"


static func anchor_for(frame: String) -> Vector2:
	if frame.begins_with("climb"):
		return ANCHORS["climb"]
	if frame.begins_with("rope"):
		return ANCHORS["rope"]
	return ANCHORS["side"]


## Pure walk pose at phase ph (0 .. TAU): joint angles in degrees, lift in source pixels.
static func walk_pose(ph: float) -> Dictionary:
	var s := sin(ph)
	return {
		"leg_near": WALK_LEG_DEGREES * s,
		"leg_far": -WALK_LEG_DEGREES * s,
		"arm": -WALK_ARM_DEGREES * s,
		"lift": absf(s) * WALK_LIFT,
	}


## Pure choice of the jump pose: "rise", "apex", "fall", "land" or "" (normal on the ground).
static func jump_state(on_floor: bool, velocity_y: float, land_left: float) -> String:
	if on_floor:
		return "land" if land_left > 0.0 else ""
	if velocity_y < -JUMP_APEX_SPEED:
		return "rise"
	if velocity_y > JUMP_APEX_SPEED:
		return "fall"
	return "apex"


## Pure jump pose by name (a copy, safe to modify).
static func jump_pose(kind: String) -> Dictionary:
	return JUMP_POSES.get(kind, JUMP_POSES[""]).duplicate()


## Body height for the landing squash: the higher the fall, the flatter.
static func land_body_sy(fall_height: float, damage_height: float) -> float:
	var t := clampf(fall_height / damage_height, 0.0, 1.0)
	return lerpf(LAND_BODY_SY_SMALL, LAND_BODY_SY_HARD, t)


func _ready() -> void:
	# Shrinking by a factor of ~19 flickers without mipmaps. Children inherit the filter.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_group = CanvasGroup.new()
	_group.name = "Rim"
	_group.fit_margin = RIM_MARGIN
	_group.clear_margin = RIM_MARGIN
	var rim := ShaderMaterial.new()
	rim.shader = RIM_SHADER
	rim.set_shader_parameter("rim_color", RIM_COLOR)
	rim.set_shader_parameter("width", RIM_WIDTH)
	_group.material = rim
	add_child(_group)
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_group.add_child(_sprite)
	_build_puppet()
	_last_pos = get_parent().global_position
	_air_top = _last_pos.y
	_show("side")


func _build_puppet() -> void:
	_rig = Node2D.new()
	_rig.name = "Rig"  # origin = feet: the knockdown rotates around them
	_group.add_child(_rig)
	_parts = Node2D.new()
	_parts.name = "Parts"
	_parts.position = -ANCHORS["side"]  # feet of the source pictures on the player's origin
	_rig.add_child(_parts)
	for part in PART_TEXTURES:
		var joint := Node2D.new()
		joint.name = part
		joint.position = PIVOTS[part]
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture = PART_TEXTURES[part]
		sprite.position = -PIVOTS[part]  # rotate and scale the joint around its pivot
		joint.add_child(sprite)
		_parts.add_child(joint)
		joints[part] = joint
	_stars = Node2D.new()
	_stars.name = "Stars"
	_stars.set_script(preload("res://scripts/knockdown_stars.gd"))
	_stars.visible = false
	add_child(_stars)


# Physics tick, so "moving" matches the player's movement steps (no flicker at high frame rates).
func _physics_process(delta: float) -> void:
	var player := get_parent()
	var kind: String = player.climb_kind()
	var pos: Vector2 = player.global_position
	var move := pos - _last_pos
	_last_pos = pos
	if kind != _kind:
		_kind = kind
		_distance = 0.0
		move = Vector2.ZERO
	var teleported := move.length() > 64.0
	if teleported:
		move = Vector2.ZERO  # teleport (room change, respawn), not a step
		_air_top = pos.y
		_land_left = 0.0

	var s := VISUAL_HEIGHT / SOURCE_HEIGHT
	position = Vector2.ZERO
	rotation = 0.0
	var knocked: float = player.knockdown_time()
	if knocked >= 0.0:
		scale = Vector2(player.facing * s, s)
		_update_knockdown(knocked, player.knockdown_stays_down(), s)
		_show("side")
		return
	if _was_knocked_down:
		_end_knockdown(pos.y, not teleported)

	if kind == "":
		scale = Vector2(player.facing * s, s)  # the pictures face right, mirror for left
		_update_puppet(delta, move.x, pos.y, player.is_on_floor(), player.velocity.y,
				player.FALL_DAMAGE_HEIGHT)
		_show("side")
		return

	# Climbing: the fall height of a later jump-off is measured from where the player lets go.
	_was_on_floor = true
	_air_top = pos.y
	scale = Vector2(s, s)  # back view, no mirroring
	var moving := absf(move.y) > 0.01
	if kind == "ladder":
		_distance += absf(move.y)
	else:
		_distance -= move.y  # screen y grows downwards, upwards counts positive
		position = Vector2(0, -player.ROPE_HANG)  # hands on the rope
		if moving:
			_sway_time = 0.0
		else:
			_sway_time += delta
			rotation = deg_to_rad(ROPE_SWAY_DEGREES) * sin(_sway_time * ROPE_SWAY_SPEED)
	_show(frame_for(kind, _distance, moving))


func _update_puppet(delta: float, dx: float, y: float, on_floor: bool, velocity_y: float,
		damage_height: float) -> void:
	# Landing: squash, the harder the higher the fall.
	if not on_floor:
		if _was_on_floor:
			_air_top = y
		_air_top = minf(_air_top, y)
		_land_left = 0.0
	elif not _was_on_floor:
		_land_left = LAND_SQUASH_TIME
		_land_body_sy = land_body_sy(y - _air_top, damage_height)
	else:
		_land_left = maxf(_land_left - delta, 0.0)
	_was_on_floor = on_floor

	jump_kind = jump_state(on_floor, velocity_y, _land_left)
	var target := jump_pose(jump_kind)
	if jump_kind == "land":
		target["bsy"] = _land_body_sy
	var blend_time := POSE_BLEND_TIME if jump_kind == "" else JUMP_BLEND_TIME
	var f := minf(delta / blend_time, 1.0)
	for key in _jump:
		_jump[key] = lerpf(_jump[key], target[key], f)

	# Walking on the ground.
	var walking := on_floor and absf(dx) > 0.01
	if walking:
		_walk_phase = fmod(_walk_phase + absf(dx) / WALK_CYCLE_DISTANCE * TAU, TAU)
	_walk_amount = move_toward(_walk_amount, 1.0 if walking else 0.0, delta / POSE_BLEND_TIME)
	_breath_time += delta
	var idle := (1.0 - _walk_amount) if on_floor and jump_kind == "" else 0.0

	var pose := walk_pose(_walk_phase)
	var lift: float = pose["lift"] * _walk_amount + BREATH_LIFT * sin(_breath_time * BREATH_SPEED) * idle
	var j := _jump
	var drop: float = LEG_LENGTH * (1.0 - j["lsy"]) if j["lsy"] < 1.0 else 0.0
	var body_scale := Vector2(j["bsx"], j["bsy"])
	var leg_scale := Vector2(j["lsx"], j["lsy"])

	joints["leg_near"].position = PIVOTS["leg_near"] + Vector2(0, drop)
	joints["leg_near"].scale = leg_scale
	joints["leg_near"].rotation_degrees = pose["leg_near"] * _walk_amount + j["leg_near"]
	joints["leg_far"].position = PIVOTS["leg_far"] + Vector2(0, drop)
	joints["leg_far"].scale = leg_scale
	joints["leg_far"].rotation_degrees = pose["leg_far"] * _walk_amount + j["leg_far"]
	joints["body"].position = HIP + Vector2(0, drop - lift)
	joints["body"].scale = body_scale
	# The shoulder follows the squashed/stretched body.
	joints["arm"].position = HIP + (PIVOTS["arm"] - HIP) * body_scale + Vector2(0, drop - lift)
	joints["arm"].rotation_degrees = pose["arm"] * _walk_amount + j["arm"]


func _update_knockdown(t: float, stay_down: bool, s: float) -> void:
	_was_knocked_down = true
	var k := knockdown_pose(t, stay_down)
	_rig.rotation_degrees = k["angle"]
	# Lift the lying puppet so the backpack rests on the floor (exact at 0 and -90 degrees).
	var lift: float = LIE_DROP * absf(sin(deg_to_rad(k["angle"]))) + k["hop"] / s
	_rig.position = Vector2(0, -lift)
	# Rest pose of all parts, then the knockdown angles.
	_jump = JUMP_POSES[""].duplicate()
	_walk_amount = 0.0
	jump_kind = ""
	for part in joints:
		joints[part].position = PIVOTS[part]
		joints[part].scale = Vector2.ONE
		joints[part].rotation_degrees = 0.0
	joints["arm"].rotation_degrees = k["arm"]
	joints["leg_far"].rotation_degrees = k["leg_far"]
	_stars.visible = k["stars"]
	if k["stars"]:
		# Above the face, which points up while lying. Stars are drawn in game pixels.
		_stars.position = _rig.transform * (STAR_ANCHOR - ANCHORS["side"]) - Vector2(0, STAR_HEIGHT / s)
		_stars.scale = Vector2(1.0 / s, 1.0 / s)


## Standing again (or reset by a room change): back to normal, with a short landing squash.
func _end_knockdown(y: float, squash: bool) -> void:
	_was_knocked_down = false
	_rig.rotation = 0.0
	_rig.position = Vector2.ZERO
	_stars.visible = false
	_was_on_floor = true
	_air_top = y
	if squash:
		_land_left = LAND_SQUASH_TIME
		_land_body_sy = LAND_BODY_SY_SMALL


## The armor took damage.
func flash() -> void:
	_flash = ARMOR_FLASH_TIME


## Standing under a water spout (called every frame while there).
func soak() -> void:
	_wet = 1.0


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_wet = maxf(_wet - delta / WET_FADE_TIME, 0.0)
	modulate = Color.WHITE.lerp(ARMOR_FLASH_COLOR, _flash / ARMOR_FLASH_TIME) * Color.WHITE.lerp(WET_COLOR, _wet)
	if GameState.has_armor() != armored:
		set_armored(GameState.has_armor())


## Puts the armor on or takes it off: swaps the pictures (only when it changes).
func set_armored(on: bool) -> void:
	armored = on
	var parts := PART_TEXTURES_ARMOR if on else PART_TEXTURES
	for part in joints:
		(joints[part].get_child(0) as Sprite2D).texture = parts[part]
	if current != "side":
		_sprite.texture = textures()[current]


## The single pictures (ladder, rope) for the current armor state.
func textures() -> Dictionary:
	return TEXTURES_ARMOR if armored else TEXTURES


func _show(frame: String) -> void:
	current = frame
	var puppet := frame == "side"
	_parts.visible = puppet
	_sprite.visible = not puppet
	if not puppet:
		_sprite.texture = textures()[frame]
		_sprite.position = -anchor_for(frame)
