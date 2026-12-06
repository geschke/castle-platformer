extends Node2D
## Decoration without any effect (tree, bush, well, fence ...). Origin = bottom center (feet).
## Draws assets/outdoor/props/<kind>_2x.png at DRAW_SCALE: the outdoor pictures were drawn
## for Arnold = 96 px, in the game he is 64 px (2/3), and the _2x files are twice that size.
## No collision; props sit in the room, so Arnold walks in front of them.

## The picture (file name without _2x.png). See KINDS.
@export_enum("well", "fence_iron", "grass_top", "spruce", "thuja", "plane", "plane_autumn",
		"bush", "boulder", "armor_stand", "mask_helm", "woodpile", "lindwurm_lying", "lindwurm_lying_left",
		"lindwurm_coiled", "lindwurm_coiled_left", "lindwurm_rearing", "lindwurm_rearing_left") var kind: String = "bush"
## > 0: repeat the picture side by side over this width in px (grass edge, fence), centered.
@export var width: float = 0.0
## Mirror the picture.
@export var flip: bool = false

const PATH := "res://assets/outdoor/props/%s_2x.png"
const KINDS := ["well", "fence_iron", "grass_top", "spruce", "thuja", "plane", "plane_autumn",
		"bush", "boulder", "armor_stand", "mask_helm", "woodpile", "lindwurm_lying", "lindwurm_lying_left",
		"lindwurm_coiled", "lindwurm_coiled_left", "lindwurm_rearing", "lindwurm_rearing_left"]
const DRAW_SCALE := 1.0 / 3.0   # _2x picture (2 x 96-px scale) -> 64-px game scale
## Pictures drawn for the 64-px game scale already: their _2x file is shown at half size.
const HALF_SIZE_PREFIX := "lindwurm_"

static var _textures := {}

var _texture: Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_texture = texture(kind)  # loaded here, never for the first time inside _draw()
	queue_redraw()


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var path := PATH % id
		_textures[id] = load(path) if ResourceLoader.exists(path) else null
	return _textures[id]


## Size in the game (px) of one picture of this kind (pure apart from the texture lookup).
static func draw_size(id: String) -> Vector2:
	var tex := texture(id)
	return tex.get_size() * scale_of(id) if tex else Vector2.ZERO


## Drawing scale of a kind (pure): 1/3 for the outdoor props, 1/2 for the statues.
static func scale_of(id: String) -> float:
	return 0.5 if id.begins_with(HALF_SIZE_PREFIX) else DRAW_SCALE


func _draw() -> void:
	if _texture == null:
		draw_rect(Rect2(-8, -16, 16, 16), Color(0.3, 0.5, 0.3))  # fallback: a green block
		return
	var size := _texture.get_size() * scale_of(kind)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1 if flip else 1, 1))
	if width <= 0.0:
		draw_texture_rect(_texture, Rect2(-size.x / 2.0, -size.y, size.x, size.y), false)
	else:
		var x := -width / 2.0
		while x < width / 2.0 - 0.5:
			var w := minf(size.x, width / 2.0 - x)
			var src := Rect2(0, 0, w / scale_of(kind), _texture.get_height())
			draw_texture_rect_region(_texture, Rect2(x, -size.y, w, size.y), src)
			x += size.x
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
