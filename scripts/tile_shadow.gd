extends Node2D
## Soft shadow behind walls and platforms (light from top left), drawn between the background
## and the tiles. A mask with one pixel per tile is stretched over the room with linear
## filtering: that gives a smooth ramp of about one tile around every solid tile. Shifted
## down-right by OFFSET. Secret walls cast a shadow too, otherwise they would stand out.
## Created by room.gd for tiled rooms; nothing of it is saved.

const OFFSET := Vector2(5, 8)   # px, down-right of the tiles
const STRENGTH := 0.5           # how much the background is darkened right behind a tile

var _texture: ImageTexture
var _size := Vector2.ZERO


func build(tiles: TileMapLayer, secrets: Node) -> void:
	var tile := Vector2(tiles.tile_set.tile_size) if tiles.tile_set else Vector2(32, 32)
	var cells := Vector2i((Vector2(1280, 720) / tile).ceil())
	var img := Image.create_empty(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for c in tiles.get_used_cells():
		if c.x >= 0 and c.y >= 0 and c.x < cells.x and c.y < cells.y:
			img.set_pixelv(c, Color.WHITE)
	if secrets != null:
		for wall in secrets.get_children():
			var r := Rect2i(Vector2i((wall.position / tile).floor()), Vector2i((wall.size / tile).ceil()))
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if x >= 0 and y >= 0 and x < cells.x and y < cells.y:
						img.set_pixel(x, y, Color.WHITE)
	_texture = ImageTexture.create_from_image(img)
	_size = Vector2(cells) * tile
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(OFFSET, _size), false, Color(0, 0, 0, STRENGTH))
