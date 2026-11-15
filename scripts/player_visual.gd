extends Node2D
## Arnold's look: picks the picture for the player's state and anchors it.
## Child of the player (origin = feet). Only drawing, no game logic.
## The parent is used via duck typing: facing, climb_kind(), ROPE_HANG.
## The constants below are meant for tuning after play testing.

## Height of the figure in game pixels (hat to sole = 1215 source pixels).
const VISUAL_HEIGHT := 64.0
const SOURCE_HEIGHT := 1215.0
## Ladder: switch between climb_a and climb_b every this many pixels of vertical movement.
const LADDER_FRAME_DISTANCE := 14.0
## Rope: one full cycle of the four poses per this many pixels of climbing.
const ROPE_CYCLE_DISTANCE := 40.0
## Rope, standing still: gentle sway around the grip point (degrees, 0 = off).
const ROPE_SWAY_DEGREES := 2.0
const ROPE_SWAY_SPEED := 2.0  # radians per second

const ROPE_POSES := ["rope_hang", "rope_bent", "rope_bent_tuck", "rope_pull"]

const TEXTURES := {
	"side": preload("res://assets/characters/arnold_side_full.png"),
	"climb_a": preload("res://assets/characters/arnold_climb_a.png"),
	"climb_b": preload("res://assets/characters/arnold_climb_b.png"),
	"rope_hang": preload("res://assets/characters/arnold_rope_hang.png"),
	"rope_bent": preload("res://assets/characters/arnold_rope_bent.png"),
	"rope_bent_tuck": preload("res://assets/characters/arnold_rope_bent_tuck.png"),
	"rope_pull": preload("res://assets/characters/arnold_rope_pull.png"),
}

## Anchor point in source pixels per picture group. It is placed on the anchor in the
## game: side = feet, ladder = feet (bottom center), rope = grip point (hands on the rope).
const ANCHORS := {
	"side": Vector2(310, 1215),
	"climb": Vector2(320.5, 1196),
	"rope": Vector2(264, 0),
}

var current: String = "side"   # name of the picture shown (read by the smoke test)
var _sprite: Sprite2D
var _kind: String = ""         # "" / "ladder" / "rope" of the last frame
var _distance: float = 0.0     # climbing distance since grabbing (see frame_for)
var _last_y: float = 0.0
var _sway_time: float = 0.0


## Pure picture choice.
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


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	# Shrinking by a factor of ~19 flickers without mipmaps.
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_sprite)
	_last_y = get_parent().global_position.y
	_show("side")


# Physics tick, so "moving" matches the player's movement steps (no flicker at high frame rates).
func _physics_process(delta: float) -> void:
	var player := get_parent()
	var kind: String = player.climb_kind()
	var y: float = player.global_position.y
	var dy := y - _last_y
	_last_y = y
	if kind != _kind:
		_kind = kind
		_distance = 0.0
		dy = 0.0
	var moving := absf(dy) > 0.01
	if kind == "ladder":
		_distance += absf(dy)
	elif kind == "rope":
		_distance -= dy  # screen y grows downwards, upwards counts positive

	var s := VISUAL_HEIGHT / SOURCE_HEIGHT
	position = Vector2.ZERO
	rotation = 0.0
	if kind == "":
		scale = Vector2(player.facing * s, s)  # the picture faces right, mirror for left
	else:
		scale = Vector2(s, s)  # back view, no mirroring
	if kind == "rope":
		position = Vector2(0, -player.ROPE_HANG)  # hands on the rope
		if moving:
			_sway_time = 0.0
		else:
			_sway_time += delta
			rotation = deg_to_rad(ROPE_SWAY_DEGREES) * sin(_sway_time * ROPE_SWAY_SPEED)
	_show(frame_for(kind, _distance, moving))


func _show(frame: String) -> void:
	current = frame
	_sprite.texture = TEXTURES[frame]
	_sprite.position = -anchor_for(frame)
