@tool
extends Area2D
## Secret passage: looks like a wall (same look as Block) but has no collision.
## When the player walks into it, the "wall" turns transparent. This is saved.
## Origin = top-left corner, `size` adjustable in the inspector.

@export var size: Vector2 = Vector2(32, 96):
	set(value):
		size = value
		_rebuild()

@export var color: Color = Color(0.32, 0.30, 0.36):
	set(value):
		color = value
		queue_redraw()

const DISCOVERED_ALPHA := 0.3
## Stone tile with stone on all four sides (atlas: mask 15 = all neighbours, tools/build_tiles.gd).
const STONE_TILE := Vector2i(3, 3)
const STONE_TILE_SIZE := 32.0

var _shape: CollisionShape2D


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	z_index = 10  # drawn above the player until the passage is discovered
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	if GameState.is_secret_discovered(_secret_id()):
		modulate.a = DISCOVERED_ALPHA


func _secret_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if not GameState.is_secret_discovered(_secret_id()):
		GameState.discover_secret(_secret_id())
		GameState.toast.emit("A secret passage!")
	create_tween().tween_property(self, "modulate:a", DISCOVERED_ALPHA, 0.4)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = size / 2.0
	queue_redraw()


func _draw() -> void:
	# In a tiled room it looks exactly like the stone around it, otherwise it would give
	# itself away. Greybox rooms (no "Tiles" layer) keep the plain rectangle.
	var texture := _stone_texture()
	if texture != null:
		var tile := Vector2(STONE_TILE_SIZE, STONE_TILE_SIZE)
		var x := 0.0
		while x < size.x:
			var y := 0.0
			while y < size.y:
				var part := Vector2(minf(tile.x, size.x - x), minf(tile.y, size.y - y))
				draw_texture_rect_region(texture, Rect2(Vector2(x, y), part),
						Rect2(Vector2(STONE_TILE) * tile, part))
				y += tile.y
			x += tile.x
		return
	draw_rect(Rect2(Vector2.ZERO, size), color)
	draw_rect(Rect2(Vector2.ZERO, size), color.lightened(0.25), false, 2.0)


## Atlas texture of the room's Tiles layer, null in greybox rooms.
func _stone_texture() -> Texture2D:
	var room := owner if owner != null else get_parent()
	while room != null and room.get_node_or_null("Tiles") == null:
		room = room.get_parent()
	if room == null:
		return null
	var tiles := room.get_node("Tiles") as TileMapLayer
	if tiles == null or tiles.tile_set == null or tiles.tile_set.get_source_count() == 0:
		return null
	var source := tiles.tile_set.get_source(tiles.tile_set.get_source_id(0)) as TileSetAtlasSource
	return source.texture if source else null
