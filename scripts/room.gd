extends Node2D
## One room = one scene at res://scenes/rooms/<room_id>.tscn.
## The file name MUST match room_id; doors find rooms that way.
##
## Room scene layout:
##   Backdrop   - (only at runtime, outdoor rooms) sky and mountains behind everything
##   Background - TileMapLayer, background wall (no collision; outdoor rooms leave it empty)
##   Tiles      - TileMapLayer, stone and wood (collision layer 1)
##   Solids     - greybox blocks (rooms not yet converted to tiles)
##   Doors      - doors (target room, target spawn, optional key color)
##   Items      - keys, coins
##   Hazards    - pits, water, grates
##   Climbables - ladders, ropes
##   Props      - decoration (trees, well, fireplace, squirrel ...)
##   Enemies    - enemy SLOTS: every child is a fully configured enemy. The roll on the
##                first visit decides which of them stay; the others are removed.
##                Defeated enemies are removed too and leave their coin behind.
##   Spawns     - Marker2D, node name = spawn name ("start", "from_room_02", ...)

@export var room_id: String = ""
@export var room_title: String = ""
## Development number, shown bottom left (and on the map) in debug builds, e.g. "#03".
## Unique within a building (checked by the smoke test), test rooms from 90 on.
@export var room_number: int = 0
## Test rooms: occupy every enemy slot instead of rolling (none in a mode without enemies).
@export var all_enemies: bool = false
## Place on the automatic map: one cell per room, side view of the building
## (x to the right, y downwards: -1 = one floor higher). Unique within a building.
@export var map_cell: Vector2i = Vector2i.ZERO
## Building of a room that stores no value of its own (read by map_view.scene_building()).
const DEFAULT_BUILDING := "town_palace"
## The building this room belongs to (a key of GameState.BUILDINGS). The map only shows
## rooms of the building the player is in; every building has its own map coordinates.
@export var building: String = DEFAULT_BUILDING
## Dark room: only a circle of light around Arnold (bigger with the lantern), see main.gd.
@export var dark: bool = false
## Theme of the room (assets/tiles/themes.json): castle, school ... Decides the tiles and which
## door and stairs looks "auto" picks from. All rooms of a building share it (smoke test).
@export var theme: String = Themes.DEFAULT_THEME
## Variant within the theme: "default" for the castle; new, old, shell, cellar, sanitary, gym,
## outside, yard, site for the school (see themes.json).
@export var look: String = Themes.DEFAULT_LOOK
## Wall tone: light (upper floors), mid (ground floor), dark (cellars), outdoor (outside rooms).
## Theme, look and tone pick the TileSet tilesets/<theme>_<look>_<tone>.tres for all tile layers.
@export_enum("light", "mid", "dark", "outdoor") var tone: String = "light"
## Outdoor rooms: picture behind everything (assets/outdoor/backdrop_<id>.png), "" = none.
@export var backdrop: String = ""

## Every room is exactly one screen, always shown in full. There is no camera and no
## scrolling: (0, 0) is the top left corner of the screen.
const ROOM_SIZE := Vector2(1280, 720)
## Moving enemy slots closer than this (horizontally) to the entry point are not used in a roll.
const MIN_ENEMY_DISTANCE := 256.0
## Fixed enemies (spider) never come toward Arnold, so they only must not hang right above
## the entry point.
const MIN_FIXED_ENEMY_DISTANCE := 96.0
## Rule for room design (checked by the smoke test, not used in the game): keys, items, armor and
## the treasure lie at least this far (horizontally) from every entry point, unless they are clearly
## above or below Arnold's path (PICKUP_PATH_HEIGHT). Otherwise he runs in and has picked them up
## before he even saw them. Coins are exempt.
const MIN_PICKUP_DISTANCE := 192.0
const PICKUP_PATH_HEIGHT := 96.0
const COIN_SCENE := preload("res://scenes/coin.tscn")
const COIN_REST_HEIGHT := 14.0  # a dropped coin lies with its center this far above the ground
const BACKDROP_PATH := "res://assets/outdoor/backdrop_%s.png"
const TileShadow := preload("res://scripts/tile_shadow.gd")
const Themes := preload("res://scripts/themes.gd")


func _enter_tree() -> void:
	# _enter_tree runs before the children's _ready(), so doors, keys and
	# secret passages can reliably find their room.
	add_to_group("room")


func _ready() -> void:
	# Enemies walk in front of doors and stairs (hand-built test rooms list them before Doors).
	var enemies := get_node_or_null("Enemies")
	var doors := get_node_or_null("Doors")
	if enemies != null and doors != null and enemies.get_index() < doors.get_index():
		move_child(enemies, doors.get_index())
	if backdrop != "":
		_add_backdrop()
	var tiles := get_node_or_null("Tiles") as TileMapLayer
	if tiles == null:
		return  # greybox room
	# Theme, look and tone decide the TileSet (same atlas layout, other textures and edges), so
	# changing them in the inspector is enough.
	if not Themes.is_valid(theme, look, tone):
		push_warning("Room '%s': unknown theme/look/tone %s/%s/%s, using the castle." % [room_id, theme, look, tone])
	var tile_set: TileSet = load(tileset_path())
	for layer in find_children("*", "TileMapLayer", true, false):
		layer.tile_set = tile_set
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadow := TileShadow.new()
	shadow.name = "Shadow"
	add_child(shadow)
	move_child(shadow, tiles.get_index())  # between the background and the tiles
	shadow.build(tiles, get_node_or_null("Secrets"))


## The TileSet of this room; the castle (default look, same tone) for an unknown combination.
func tileset_path() -> String:
	if Themes.is_valid(theme, look, tone):
		return Themes.tileset_path(theme, look, tone)
	return Themes.tileset_path(Themes.DEFAULT_THEME, Themes.DEFAULT_LOOK, tone)


## Texture of one layer of this room's look ("stone" for ramps), same fallback as tileset_path().
func layer_texture(layer: String) -> String:
	if Themes.is_valid(theme, look, tone):
		return Themes.texture_path(theme, look, tone, layer)
	return Themes.texture_path(Themes.DEFAULT_THEME, Themes.DEFAULT_LOOK, tone, layer)


## The backdrop picture as the lowest layer (one screen, no scrolling).
func _add_backdrop() -> void:
	var path := BACKDROP_PATH % backdrop
	if not ResourceLoader.exists(path):
		push_warning("Room '%s': backdrop '%s' not found." % [room_id, backdrop])
		return
	var sprite := Sprite2D.new()
	sprite.name = "Backdrop"
	sprite.texture = load(path)
	sprite.centered = false
	add_child(sprite)
	move_child(sprite, 0)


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
	if not GameState.has_enemies():
		pass  # a mode without enemies
	elif all_enemies:
		for slot in holder.get_children():
			keep.append(str(slot.name))
	elif GameState.enemy_rolls.has(room_id) and not _stale_relaxed_roll(GameState.enemy_rolls[room_id]):
		keep.assign(GameState.enemy_rolls[room_id])
	else:
		keep = _roll(holder.get_children(), entry)
		GameState.enemy_rolls[room_id] = keep

	for slot in holder.get_children():
		var id := _enemy_id(slot)
		if not keep.has(str(slot.name)) or GameState.is_enemy_defeated(id):
			holder.remove_child(slot)
			slot.queue_free()
		if GameState.is_enemy_defeated(id):
			_drop_coin(slot, GameState.enemy_coin_position(id))  # removes itself if already taken

	# Walkers: a speed from their range, rolled once per enemy and then kept.
	for enemy in holder.get_children():
		if "speed_min" in enemy:
			var id := _enemy_id(enemy)
			if not GameState.enemy_speeds.has(id):
				GameState.enemy_speeds[id] = snappedf(GameState.rng.randf_range(enemy.speed_min, enemy.speed_max), 0.1)
			enemy.speed = GameState.enemy_speeds[id]

	# Spiders without a fixed phase get evenly spread start phases.
	var auto: Array[Node] = []
	for enemy in holder.get_children():
		if enemy.has_method("set_auto_phase") and enemy.phase < 0.0:
			auto.append(enemy)
	for i in auto.size():
		auto[i].set_auto_phase(i, auto.size())


## Called by a defeatable enemy when the player jumped on it: remember it and let a coin
## pop out of it onto the ground below (the landing spot is what gets stored).
func enemy_defeated(enemy: Node, coin_pos: Vector2) -> void:
	var landing := _coin_landing(coin_pos)
	GameState.defeat_enemy(_enemy_id(enemy), landing)
	_drop_coin(enemy, landing, coin_pos)


func _enemy_id(enemy: Node) -> String:
	return "%s/%s" % [room_id, enemy.name]


## Where a coin dropped at pos comes to rest: on the ground below, or right at pos if
## there is no ground below (over a pit it must not fall into nowhere).
func _coin_landing(pos: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(pos, Vector2(pos.x, ROOM_SIZE.y), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return pos
	return Vector2(pos.x, hit["position"].y - COIN_REST_HEIGHT)


## The coin is named after the enemy, so "taken" is stored like any other coin.
## from: pop out there first (just defeated); otherwise it simply lies at pos.
func _drop_coin(enemy: Node, pos: Vector2, from: Variant = null) -> void:
	var coin := COIN_SCENE.instantiate()
	coin.name = "%sCoin" % enemy.name
	if from is Vector2:
		coin.drop(to_local(from), to_local(pos))
	else:
		coin.position = to_local(pos)
	add_child.call_deferred(coin)  # may be called during a physics step


## May this slot be rolled for an entry at entry_x? Fixed enemies (method is_fixed) may be
## closer than moving ones.
static func slot_allowed(slot: Node, entry_x: float) -> bool:
	var fixed: bool = slot.has_method("is_fixed") and slot.is_fixed()
	var min_distance := MIN_FIXED_ENEMY_DISTANCE if fixed else MIN_ENEMY_DISTANCE
	return absf(slot.position.x - entry_x) >= min_distance


## Relaxed mode used to have no enemies: an empty roll there is rolled again (otherwise
## rooms visited before would stay empty). Harmless for a genuinely empty roll.
static func _stale_relaxed_roll(roll: Array) -> bool:
	return roll.is_empty() and not GameState.enemies_hurt()


## The tier of an enemy slot (beginner when the enemy has none).
static func slot_tier(slot: Node) -> String:
	var tier: Variant = slot.get("tier")
	return str(tier) if tier != null else "beginner"


## Rolls tier by tier, easiest first: each tier of the mode adds its own count of its own slots.
func _roll(slots: Array[Node], entry: Vector2) -> Array[String]:
	var ranges := GameState.enemy_ranges()
	var keep: Array[String] = []
	for tier in GameState.ENEMY_TIERS:
		if ranges.has(tier):
			keep.append_array(_roll_tier(slots, entry, tier, ranges[tier]))
	return keep


func _roll_tier(slots: Array[Node], entry: Vector2, tier: String, limits: Array) -> Array[String]:
	var candidates: Array[String] = []
	for slot in slots:
		if slot_tier(slot) == tier and slot_allowed(slot, entry.x):
			candidates.append(str(slot.name))
	# Shuffle with the game's own generator (seedable in tests).
	var rng: RandomNumberGenerator = GameState.rng
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	var count := mini(rng.randi_range(limits[0], limits[1]), candidates.size())
	return candidates.slice(0, count)
