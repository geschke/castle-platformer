extends Node2D
## Arnold's look. Child of the player (origin = feet). Only drawing, no game logic.
## The parent is used via duck typing: facing, climb_kind(), is_on_floor(), ROPE_HANG.
##   - On the ground / in the air: cut-out puppet from four parts (side view) with a walk cycle.
##   - Ladder and rope: single pictures (back view).
## The constants below are meant for tuning after play testing.

## Height of the figure in game pixels (hat to sole = 1215 source pixels).
const VISUAL_HEIGHT := 64.0
const SOURCE_HEIGHT := 1215.0

# --- Walk cycle (angles in degrees, distances in SOURCE pixels unless noted) ---
## One full walk cycle per this many game pixels walked.
const WALK_CYCLE_DISTANCE := 60.0
const WALK_LEG_DEGREES := 24.0    # legs swing +- this much (positive = forward)
const WALK_ARM_DEGREES := 16.0    # arm swings against the near leg
const WALK_LIFT := 18.0           # body and arm bob up by |sin| * this
## Time to blend from walking/jumping back into the rest pose (seconds).
const POSE_BLEND_TIME := 0.15
## Standing still: slow breathing of body and arm.
const BREATH_LIFT := 5.0
const BREATH_SPEED := 2.0         # radians per second
## In the air: legs slightly apart.
const AIR_LEG_NEAR_DEGREES := 14.0
const AIR_LEG_FAR_DEGREES := -8.0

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

## Puppet parts, drawn in this order (back to front). All share the 621 x 1226 canvas.
const PART_TEXTURES := {
	"leg_far": preload("res://assets/characters/parts/arnold_leg_far.png"),
	"leg_near": preload("res://assets/characters/parts/arnold_leg_near.png"),
	"body": preload("res://assets/characters/parts/arnold_body.png"),
	"arm": preload("res://assets/characters/parts/arnold_arm.png"),
}
## Joint pivots in source pixels (see assets/characters/parts/arnold_parts.md). The body only moves.
const PIVOTS := {
	"leg_far": Vector2(380, 925),
	"leg_near": Vector2(290, 925),
	"body": Vector2.ZERO,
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
var joints: Dictionary = {}    # part name -> joint Node2D (read by the smoke test)
var _sprite: Sprite2D
var _parts: Node2D
var _kind: String = ""         # "" / "ladder" / "rope" of the last frame
var _distance: float = 0.0     # climbing distance since grabbing (see frame_for)
var _last_pos: Vector2
var _sway_time: float = 0.0
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0  # 0 = rest pose, 1 = full walk swing
var _air_amount: float = 0.0   # 0 = on the ground, 1 = full air pose
var _breath_time: float = 0.0


## Pure picture choice for climbing.
## kind: "" (not climbing), "ladder" or "rope".
## distance: ladder = total vertical distance (always positive);
##           rope = signed distance, upwards positive, so climbing down runs backwards.
## moving: whether the player moved this frame (rope: standing still shows "rope_hang").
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


func _ready() -> void:
	# Shrinking by a factor of ~19 flickers without mipmaps. Children inherit the filter.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite = Sprite2D.new()
	_sprite.centered = false
	add_child(_sprite)
	_build_puppet()
	_last_pos = get_parent().global_position
	_show("side")


func _build_puppet() -> void:
	_parts = Node2D.new()
	_parts.name = "Parts"
	_parts.position = -ANCHORS["side"]  # feet of the source pictures on the player's origin
	add_child(_parts)
	for part in PART_TEXTURES:
		var joint := Node2D.new()
		joint.name = part
		joint.position = PIVOTS[part]
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture = PART_TEXTURES[part]
		sprite.position = -PIVOTS[part]  # rotate the joint around its pivot
		joint.add_child(sprite)
		_parts.add_child(joint)
		joints[part] = joint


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
	if move.length() > 64.0:
		move = Vector2.ZERO  # teleport (room change, respawn), not a step

	var s := VISUAL_HEIGHT / SOURCE_HEIGHT
	position = Vector2.ZERO
	rotation = 0.0
	if kind == "":
		scale = Vector2(player.facing * s, s)  # the pictures face right, mirror for left
		_update_puppet(delta, move.x, player.is_on_floor())
		_show("side")
		return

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


func _update_puppet(delta: float, dx: float, on_floor: bool) -> void:
	var walking := on_floor and absf(dx) > 0.01
	if walking:
		_walk_phase = fmod(_walk_phase + absf(dx) / WALK_CYCLE_DISTANCE * TAU, TAU)
	var step := delta / POSE_BLEND_TIME
	_walk_amount = move_toward(_walk_amount, 1.0 if walking else 0.0, step)
	_air_amount = move_toward(_air_amount, 0.0 if on_floor else 1.0, step)
	var idle := (1.0 - _walk_amount) * (1.0 - _air_amount)
	_breath_time += delta

	var pose := walk_pose(_walk_phase)
	var lift: float = pose["lift"] * _walk_amount + BREATH_LIFT * sin(_breath_time * BREATH_SPEED) * idle
	joints["leg_near"].rotation_degrees = pose["leg_near"] * _walk_amount + AIR_LEG_NEAR_DEGREES * _air_amount
	joints["leg_far"].rotation_degrees = pose["leg_far"] * _walk_amount + AIR_LEG_FAR_DEGREES * _air_amount
	joints["arm"].rotation_degrees = pose["arm"] * _walk_amount
	joints["arm"].position = PIVOTS["arm"] - Vector2(0, lift)
	joints["body"].position = PIVOTS["body"] - Vector2(0, lift)


func _show(frame: String) -> void:
	current = frame
	var puppet := frame == "side"
	_parts.visible = puppet
	_sprite.visible = not puppet
	if not puppet:
		_sprite.texture = TEXTURES[frame]
		_sprite.position = -anchor_for(frame)
