extends Node2D
## One room = one scene at res://scenes/rooms/<room_id>.tscn.
## The file name MUST match room_id; doors find rooms that way.
##
## Room scene layout:
##   Background - TileMapLayer, background wall (no collision)
##   Tiles      - TileMapLayer, stone and wood (collision layer 1)
##   Solids     - greybox blocks (rooms not yet converted to tiles)
##   Doors      - doors (target room, target spawn, optional key color)
##   Items      - keys, coins
##   Hazards    - pits, water, grates
##   Climbables - ladders, ropes
##   Enemies    - enemy SLOTS: every child is a fully configured enemy. The roll on the
##                first visit decides which of them stay; the others are removed.
##   Spawns     - Marker2D, node name = spawn name ("start", "from_room_02", ...)

@export var room_id: String = ""
@export var room_title: String = ""
## Test rooms: occupy every enemy slot instead of rolling (still none in relaxed mode).
@export var all_enemies: bool = false

## Every room is exactly one screen, always shown in full. There is no camera and no
## scrolling: (0, 0) is the top left corner of the screen.
const ROOM_SIZE := Vector2(1280, 720)
## Enemy slots closer than this (horizontally) to the entry point are not used in a roll.
const MIN_ENEMY_DISTANCE := 256.0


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


## Decides which enemy slots are occupied and removes the others.
## The roll happens once per room on the first visit and is stored in the save game.
func setup_enemies(entry: Vector2) -> void:
	var holder := get_node_or_null("Enemies")
	if holder == null:
		return
	var keep: Array[String] = []
	if GameState.enemy_range()[1] == 0:
		pass  # relaxed mode: never any enemies
	elif all_enemies:
		for slot in holder.get_children():
			keep.append(str(slot.name))
	elif GameState.enemy_rolls.has(room_id):
		keep.assign(GameState.enemy_rolls[room_id])
	else:
		keep = _roll(holder.get_children(), entry)
		GameState.enemy_rolls[room_id] = keep

	for slot in holder.get_children():
		if not keep.has(str(slot.name)):
			holder.remove_child(slot)
			slot.queue_free()

	# Spiders without a fixed phase get evenly spread start phases.
	var auto: Array[Node] = []
	for enemy in holder.get_children():
		if enemy.has_method("set_auto_phase") and enemy.phase < 0.0:
			auto.append(enemy)
	for i in auto.size():
		auto[i].set_auto_phase(i, auto.size())


func _roll(slots: Array[Node], entry: Vector2) -> Array[String]:
	var candidates: Array[String] = []
	for slot in slots:
		if absf(slot.position.x - entry.x) >= MIN_ENEMY_DISTANCE:
			candidates.append(str(slot.name))
	# Shuffle with the game's own generator (seedable in tests).
	var rng: RandomNumberGenerator = GameState.rng
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	var limits := GameState.enemy_range()
	var count := mini(rng.randi_range(limits[0], limits[1]), candidates.size())
	return candidates.slice(0, count)
