extends Node2D
## Decoration: a water spout (gargoyle) on a wall, water runs out of its mouth all the time and
## splashes on the ground `fall` px below the outlet. Origin = top left corner of the picture.
## Draws assets/props/water_spout_<kind>_2x.png at half size; the water is drawn here.
## No collision, no effect on the game; nothing is saved. Walking under the stream makes
## Arnold wet for a moment (tint, drops, a dry remark); the nearest spout trickles as a loop.

@export_enum("beard", "lion", "pipe") var kind: String = "beard"
## Height of the stream from the outlet down to the ground (px).
@export var fall: float = 160.0
@export var flip: bool = false
## Which remarks Arnold makes: indoors it is rain in the house, outdoors a fountain.
## auto = outdoor when the room's tone is outdoor.
@export_enum("auto", "indoor", "outdoor") var setting: String = "auto"

const PATH := "res://assets/props/water_spout_%s_2x.png"
## Outlet in the _2x picture (px from its top left corner), halved when drawn.
const OUTLETS := {"beard": Vector2(60, 101), "lion": Vector2(65, 97), "pipe": Vector2(112, 80)}
const STREAM_WIDTH := 5.0
const STREAM_COLOR := Color(0.62, 0.80, 0.95, 0.75)
const HIGHLIGHT_COLOR := Color(0.92, 0.97, 1.0, 0.85)
const DASH := 10.0               # highlight dash length
const DASH_GAP := 22.0
const FLOW_SPEED := 160.0        # px/s the highlights move down
const SPLASH_COLOR := Color(0.78, 0.90, 1.0, 0.8)
const WET_HALF_WIDTH := 14.0     # px left and right of the stream that still get Arnold wet
const BODY_MIDDLE := 32.0        # Arnold's middle above his feet (the point that gets wet)
const SAY_COOLDOWN := 8.0        # seconds between two remarks of the same spout
const TRICKLE := "water_trickle"
const TRICKLE_RANGE := 250.0     # px from the stream where the trickle fades out
const TRICKLE_FADE := 0.4        # seconds for the volume to follow (no clicks)
const INDOOR_LINES := ["Seriously? Rain indoors?", "Great. Now I'm damp.", "I washed yesterday!",
		"Of course. Indoors, too.", "Quick, before I rust."]
const OUTDOOR_LINES := ["Who put a fountain here?", "Free shower. No soap.", "At least it's not rain.",
		"Not that thirsty, thanks.", "My own fault."]

static var _textures := {}

var _texture: Texture2D
var _time: float = 0.0
var _under: bool = false         # Arnold stands in the stream right now
var _line: int = -1              # remark said last (-1 = none yet)
var _said_at: float = -1.0       # _time of the last remark (-1 = never)
var _trickle: float = 0.0        # current trickle volume 0..1
var _drops: Node2D               # drops bouncing off Arnold, drawn in front of him
var _head: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("water_spout")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var path := PATH % kind
	if not _textures.has(path):
		_textures[path] = load(path) if ResourceLoader.exists(path) else null
	_texture = _textures[path]   # never for the first time inside _draw()
	_line = randi() % INDOOR_LINES.size() - 1   # each spout starts somewhere else in the round
	_drops = Node2D.new()
	_drops.z_index = 10
	_drops.draw.connect(_draw_drops)
	add_child(_drops)


func _exit_tree() -> void:
	AudioManager.stop_loop(TRICKLE)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var o := outlet(kind, _size(), flip)
	var was_under := _under
	_under = is_under_stream(global_position, o, fall, player.global_position)
	if _under:
		player.soak()
		_head = to_local(player.global_position) + Vector2(0, -60)
		if not was_under and may_speak(_time, _said_at):
			_line = next_line(_line, INDOOR_LINES.size())
			_said_at = _time
			player.say(tr(lines_for(is_indoor())[_line]))
	if _under or was_under:
		_drops.queue_redraw()
	_update_trickle(player.global_position, o, delta)


## The nearest spout of the room plays the trickle, louder the closer Arnold is.
func _update_trickle(player_pos: Vector2, o: Vector2, delta: float) -> void:
	var dist := stream_distance(global_position, o, fall, player_pos)
	for other in get_tree().get_nodes_in_group("water_spout"):
		if other != self and other.stream_distance(other.global_position, outlet(other.kind, other._size(), other.flip),
				other.fall, player_pos) < dist:
			return
	_trickle = move_toward(_trickle, trickle_volume(dist), delta / TRICKLE_FADE)
	if _trickle > 0.0 and not AudioManager.is_looping(TRICKLE):
		AudioManager.play_loop(TRICKLE)
	AudioManager.set_loop_volume(TRICKLE, _trickle)


func _size() -> Vector2:
	return _texture.get_size() / 2.0 if _texture else Vector2(60, 75)


## true when Arnold (feet at player_pos) stands in the stream of a spout at spout_pos (pure).
static func is_under_stream(spout_pos: Vector2, outlet_local: Vector2, length: float, player_pos: Vector2) -> bool:
	var top := spout_pos + outlet_local
	var middle := player_pos.y - BODY_MIDDLE
	return absf(player_pos.x - top.x) <= WET_HALF_WIDTH and middle >= top.y and middle <= top.y + length


## Distance from Arnold's middle to the stream (0 inside it) (pure).
static func stream_distance(spout_pos: Vector2, outlet_local: Vector2, length: float, player_pos: Vector2) -> float:
	var top := spout_pos + outlet_local
	var p := player_pos - Vector2(0, BODY_MIDDLE)
	var nearest := Vector2(top.x, clampf(p.y, top.y, top.y + length))
	return maxf(p.distance_to(nearest) - WET_HALF_WIDTH, 0.0)


## Trickle volume 0..1 for a distance to the stream: full under it, silent from TRICKLE_RANGE (pure).
static func trickle_volume(distance: float) -> float:
	return clampf(1.0 - distance / TRICKLE_RANGE, 0.0, 1.0)


## The remarks for indoors (rain in the house) or outdoors (a fountain), English keys (pure).
static func lines_for(indoor: bool) -> Array:
	return INDOOR_LINES if indoor else OUTDOOR_LINES


## The next remark: one after the last, never the same twice in a row (pure).
static func next_line(last: int, count: int) -> int:
	return (last + 1) % count


## At most one remark per SAY_COOLDOWN seconds; last < 0 = never said anything (pure).
static func may_speak(now: float, last: float) -> bool:
	return last < 0.0 or now - last >= SAY_COOLDOWN


## indoor for a setting and the room's tone (pure).
static func indoor_for(which: String, tone: String) -> bool:
	if which == "auto":
		return tone != "outdoor"
	return which == "indoor"


func is_indoor() -> bool:
	var n := get_parent()
	while n != null and not n.is_in_group("room"):
		n = n.get_parent()
	return indoor_for(setting, n.tone if n != null else "")


## A few drops hopping off Arnold's hat and shoulders while he stands in the stream.
func _draw_drops() -> void:
	if not _under:
		return
	for i in 5:
		var ph := _time * 9.0 + i * 1.3
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * (6.0 + (i % 3) * 5.0 + absf(sin(ph)) * 3.0)
		var h := absf(sin(ph)) * 9.0
		_drops.draw_circle(_head + Vector2(x, -h + (i % 3) * 6.0), 1.6, SPLASH_COLOR)


## Where the water leaves the spout, in local coordinates (pure).
static func outlet(id: String, size: Vector2, mirrored: bool) -> Vector2:
	var o: Vector2 = OUTLETS.get(id, Vector2.ZERO) / 2.0
	return Vector2(size.x - o.x, o.y) if mirrored else o


## Offsets (from the outlet down) of the highlight dashes at time t (pure).
static func dash_offsets(t: float, length: float) -> Array:
	var out := []
	var y := fposmod(t * FLOW_SPEED, DASH + DASH_GAP) - DASH - DASH_GAP
	while y < length:
		if y + DASH > 0.0:
			out.append(maxf(y, 0.0))
		y += DASH + DASH_GAP
	return out


func _draw() -> void:
	var size := _size()
	var o := outlet(kind, size, flip)
	# Stream first: it starts inside the mouth, the picture covers its top.
	var bottom := o + Vector2(0, fall)
	draw_line(o, bottom, STREAM_COLOR, STREAM_WIDTH)
	for y in dash_offsets(_time, fall):
		draw_line(o + Vector2(0, y), o + Vector2(0, minf(y + DASH, fall)), HIGHLIGHT_COLOR, 2.0)
	# Splash: a flat puddle and a few drops hopping up and down.
	draw_set_transform(bottom, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 9.0, SPLASH_COLOR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 4:
		var ph := _time * 7.0 + i * 1.7
		var h := absf(sin(ph)) * 7.0
		var x := (i - 1.5) * 4.5
		draw_circle(bottom + Vector2(x, -h - 1.0), 1.4, SPLASH_COLOR)
	if _texture != null:
		draw_set_transform(Vector2(size.x, 0) if flip else Vector2.ZERO, 0.0, Vector2(-1 if flip else 1, 1))
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.5, 0.5))
