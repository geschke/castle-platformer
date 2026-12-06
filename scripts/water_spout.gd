extends Node2D
## Decoration: a water spout (gargoyle) on a wall, water runs out of its mouth all the time and
## splashes on the ground `fall` px below the outlet. Origin = top left corner of the picture.
## Draws assets/props/water_spout_<kind>_2x.png at half size; the water is drawn here.
## No collision, no effect on the game; nothing is saved.

@export_enum("beard", "lion", "pipe") var kind: String = "beard"
## Height of the stream from the outlet down to the ground (px).
@export var fall: float = 160.0
@export var flip: bool = false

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

static var _textures := {}

var _texture: Texture2D
var _time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var path := PATH % kind
	if not _textures.has(path):
		_textures[path] = load(path) if ResourceLoader.exists(path) else null
	_texture = _textures[path]   # never for the first time inside _draw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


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
	var size := _texture.get_size() / 2.0 if _texture else Vector2(60, 75)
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
