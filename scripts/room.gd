extends Node2D
## One room = one scene at res://scenes/rooms/<room_id>.tscn.
## The file name MUST match room_id; doors find rooms that way.
##
## Room scene layout:
##   Background - TileMapLayer, background wall (no collision)
##   Tiles      - TileMapLayer, stone and wood (collision layer 1)
##   Solids     - greybox blocks (rooms not yet converted to tiles)
##   Doors      - doors (target room, target spawn, optional key color)
##   Items      - keys etc.
##   Spawns     - Marker2D, node name = spawn name ("start", "from_room_02", ...)

@export var room_id: String = ""
@export var room_title: String = ""

## Every room is exactly one screen, always shown in full. There is no camera and no
## scrolling: (0, 0) is the top left corner of the screen.
const ROOM_SIZE := Vector2(1280, 720)


func _enter_tree() -> void:
	# _enter_tree runs before the children's _ready(), so doors, keys and
	# secret passages can reliably find their room.
	add_to_group("room")


func get_spawn_position(spawn_name: String) -> Vector2:
	var spawns := get_node_or_null("Spawns")
	if spawns:
		var marker: Node2D = null
		if spawn_name != "":
			marker = spawns.get_node_or_null(spawn_name) as Node2D
		if marker == null:
			marker = spawns.get_node_or_null(GameState.DEFAULT_SPAWN) as Node2D
		if marker:
			return marker.global_position
	push_warning("Room '%s': spawn '%s' not found." % [room_id, spawn_name])
	return Vector2(100, 100)
