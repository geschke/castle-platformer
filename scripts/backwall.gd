extends Node2D
## Back wall: a plain wall surface behind a facade (origin = top left corner, `size` in px).
## Outdoor rooms have no background tiles, so the sky shows wherever the facade has a gap
## (ladder shafts, the edges of wooden decks). A back wall closes those gaps with a texture of
## assets/tiles/src/, laid out in world coordinates like the tiles, without edges or collision.
## It lies above the room's background layer and below the facade, the tiles and everything else.
## Room generator: object line `backwall`.

const SHADER := preload("res://assets/tiles/ramp_fill.gdshader")
const TEXTURE_PATH := "res://assets/tiles/src/%s_%s.png"
const TONES := ["light", "mid", "dark"]

@export var size: Vector2 = Vector2(64, 64)
## Texture name in assets/tiles/src/ without the tone, e.g. "school_brick".
@export var texture: String = "school_brick"
@export_enum("light", "mid", "dark") var tone: String = "mid"
## Brightness factor on top of the tone (1 = as the texture is).
@export var shade: float = 1.0


func _ready() -> void:
	var path := texture_path(texture, tone)
	if not ResourceLoader.exists(path):
		push_warning("Back wall %s: texture %s not found." % [name, path])
		return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("fill", load(path))
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	if material == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(shade, shade, shade))


static func texture_path(texture_name: String, tone_name: String) -> String:
	return TEXTURE_PATH % [texture_name, tone_name]
