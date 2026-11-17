extends Node
## The complete game state as plain data.
## Everything that should be saved lives here and in to_dict()/from_dict().

## Lives, coins, keys or items changed (the HUD listens).
signal stats_changed
## The player touched a hazard or fell too far. reset = back to the safe position.
## cause: "fall", "hazard", "enemy" (walker, flyer) or "heavy_enemy" (spider).
signal player_hurt(reset: bool, cause: String)
signal hint_changed(text: String)
signal toast(text: String)
signal room_change_requested(room_id: String, spawn: String)
## A lever was pulled (gates and drawbridges listen).
signal switch_changed(id: String, on: bool)

const DEFAULT_ROOM := "room_01"
const DEFAULT_SPAWN := "start"
const DEFAULT_MODE := "beginner"

## Game modes. The ONLY place where these numbers live.
##   lives:             starting lives, -1 = infinite
##   hazards_cost_life: pits, water, grates and falls cost a life
##   enemies:           [min, max] occupied enemy slots per room (used from step 3 on)
const MODES := {
	"relaxed": {"title": "Relaxed", "lives": -1, "hazards_cost_life": false, "enemies": [0, 0]},
	"beginner": {"title": "Beginner", "lives": 5, "hazards_cost_life": true, "enemies": [0, 4]},
}

## Key colors: id -> display color. The id doubles as the color word in messages.
## The ONLY list of key colors: doors, stairs and key pickups check against it. A new color
## is one line here.
const KEY_COLORS := {
	"red": Color(0.86, 0.26, 0.26),
	"blue": Color(0.30, 0.50, 0.90),
	"green": Color(0.30, 0.78, 0.40),
	"yellow": Color(0.93, 0.82, 0.28),
}

## Inventory items: id -> {title, text, kind}. Texts in English, one dry sentence.
## kind: curiosity (collectible only), part (assembles into something), tool (used at a
## fixed place), food (gives a life back). Effects live where they act, e.g.
## `if GameState.has_item("crank")` in the lever.
const ITEM_KINDS := ["curiosity", "part", "tool", "food"]
const ITEMS := {
	"test_item": {"title": "Test Item", "text": "Proves that pockets work.", "kind": "curiosity"},
}

var current_room: String = DEFAULT_ROOM
var current_room_title: String = ""
## Last safe position (player stood steadily on the ground). Used when saving,
## so you never resume mid-jump or inside a hazard.
var player_position: Vector2 = Vector2.ZERO
var has_position: bool = false
var keys: Array[String] = []
## Inventory: item ids from ITEMS, each at most once, in the order they were found.
var items: Array[String] = []
var unlocked_doors: Array[String] = []
var collected_items: Array[String] = []
var discovered_secrets: Array[String] = []
## Levers: "<room_id>/<node name>" -> on (true) / off. Missing = off.
var switches: Dictionary = {}
var visited_rooms: Array[String] = []
var mode: String = DEFAULT_MODE
var lives: int = 5
var coins: int = 0
## Armor: enemy hits left (0 = no armor) and how many the worn armor had when new.
var armor_hits: int = 0
var armor_max: int = 0
## Enemy roll per room, made once on the first visit: room_id -> occupied slot names.
var enemy_rolls: Dictionary = {}
## Rolled enemy speeds (walkers): "<room_id>/<node name>" -> px/s. Rolled once, then kept.
var enemy_speeds: Dictionary = {}
## Defeated enemies: "<room_id>/<node name>" -> [x, y] where it left its coin.
var defeated_enemies: Dictionary = {}
## Own random generator for the enemy rolls, so tests can seed it.
var rng := RandomNumberGenerator.new()
## Not saved: while true nothing is saved at all (otherwise the way back via
## the last autosave would be destroyed).
var game_over: bool = false


func reset(new_mode: String = DEFAULT_MODE) -> void:
	mode = new_mode if MODES.has(new_mode) else DEFAULT_MODE
	lives = MODES[mode]["lives"]
	coins = 0
	armor_hits = 0
	armor_max = 0
	enemy_rolls = {}
	defeated_enemies = {}
	enemy_speeds = {}
	game_over = false
	current_room = DEFAULT_ROOM
	current_room_title = ""
	player_position = Vector2.ZERO
	has_position = false
	keys = []
	items = []
	unlocked_doors = []
	collected_items = []
	discovered_secrets = []
	switches = {}
	visited_rooms = []
	stats_changed.emit()


# --- Mode, lives, coins ------------------------------------------------------

func mode_title() -> String:
	return MODES[mode]["title"]


func has_infinite_lives() -> bool:
	return lives < 0


func hazards_cost_life() -> bool:
	return MODES[mode]["hazards_cost_life"]


## Takes a life (unless infinite). Returns true when the game is over.
func lose_life() -> bool:
	if has_infinite_lives():
		return false
	lives = maxi(lives - 1, 0)
	stats_changed.emit()
	if lives == 0:
		game_over = true
	return game_over


## [min, max] occupied enemy slots per room in the current mode.
func enemy_range() -> Array:
	return MODES[mode]["enemies"]


# --- Armor -------------------------------------------------------------------

func has_armor() -> bool:
	return armor_hits > 0


## 100 = new, 0 = none.
func armor_percent() -> int:
	return roundi(100.0 * armor_hits / armor_max) if armor_max > 0 else 0


func put_on_armor(hits: int) -> void:
	armor_hits = hits
	armor_max = hits
	stats_changed.emit()


## A light hit (walker, flyer): one hit less. Returns true when the armor is used up.
func wear_armor() -> bool:
	armor_hits = maxi(armor_hits - 1, 0)
	if armor_hits == 0:
		armor_max = 0
	stats_changed.emit()
	return armor_hits == 0


## Heavy damage (spider, hazard, fall): the armor is gone completely.
func break_armor() -> void:
	armor_hits = 0
	armor_max = 0
	stats_changed.emit()


## A defeated enemy stays defeated; pos = where its coin lies.
func defeat_enemy(id: String, pos: Vector2) -> void:
	defeated_enemies[id] = [pos.x, pos.y]


func is_enemy_defeated(id: String) -> bool:
	return defeated_enemies.has(id)


func enemy_coin_position(id: String) -> Vector2:
	var p: Array = defeated_enemies.get(id, [0.0, 0.0])
	return Vector2(float(p[0]), float(p[1]))


func add_coins(amount: int) -> void:
	coins += amount
	stats_changed.emit()


# --- Keys --------------------------------------------------------------------

func add_key(color: String) -> void:
	if not keys.has(color):
		keys.append(color)
		stats_changed.emit()


func has_key(color: String) -> bool:
	return keys.has(color)


func key_color(color: String) -> Color:
	return KEY_COLORS.get(color, Color.WHITE)


## "the red key"
func key_phrase(color: String) -> String:
	return "the %s key" % color


func is_key_color(color: String) -> bool:
	return KEY_COLORS.has(color)


# --- Items -------------------------------------------------------------------

func is_item(id: String) -> bool:
	return ITEMS.has(id)


## Adds an item to the inventory. Unknown ids are ignored (with a warning).
func add_item(id: String) -> void:
	if not is_item(id):
		push_warning("unknown item id: '%s'" % id)
		return
	if not items.has(id):
		items.append(id)
		stats_changed.emit()


func has_item(id: String) -> bool:
	return items.has(id)


func item_title(id: String) -> String:
	return str(ITEMS.get(id, {}).get("title", id))


# --- Doors, items, secret passages -------------------------------------------

func unlock_door(id: String) -> void:
	if not unlocked_doors.has(id):
		unlocked_doors.append(id)


func is_door_unlocked(id: String) -> bool:
	return unlocked_doors.has(id)


func collect(id: String) -> void:
	if not collected_items.has(id):
		collected_items.append(id)


func is_collected(id: String) -> bool:
	return collected_items.has(id)


func discover_secret(id: String) -> void:
	if not discovered_secrets.has(id):
		discovered_secrets.append(id)


func is_secret_discovered(id: String) -> bool:
	return discovered_secrets.has(id)


func set_switch(id: String, on: bool) -> void:
	switches[id] = on
	switch_changed.emit(id, on)


func is_switch_on(id: String) -> bool:
	return bool(switches.get(id, false))


## Dev mode: room numbers on screen and on the map. On in debug builds (editor, smoke test),
## off in release exports.
func dev_mode() -> bool:
	return OS.is_debug_build()


func room_label(number: int) -> String:
	return "#%02d" % number


func mark_visited(room_id: String) -> void:
	if not visited_rooms.has(room_id):
		visited_rooms.append(room_id)


func set_safe_position(pos: Vector2) -> void:
	player_position = pos
	has_position = true


# --- Serialization -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"current_room": current_room,
		"current_room_title": current_room_title,
		"player_position": [player_position.x, player_position.y],
		"has_position": has_position,
		"keys": keys,
		"items": items,
		"unlocked_doors": unlocked_doors,
		"collected_items": collected_items,
		"discovered_secrets": discovered_secrets,
		"switches": switches,
		"visited_rooms": visited_rooms,
		"mode": mode,
		"lives": lives,
		"coins": coins,
		"armor_hits": armor_hits,
		"armor_max": armor_max,
		"enemy_rolls": enemy_rolls,
		"defeated_enemies": defeated_enemies,
		"enemy_speeds": enemy_speeds,
	}


func from_dict(d: Dictionary) -> void:
	# Old saves without mode/lives/coins load as beginner with full lives.
	reset(str(d.get("mode", DEFAULT_MODE)))
	lives = int(d.get("lives", lives))
	coins = int(d.get("coins", 0))
	armor_hits = maxi(int(d.get("armor_hits", 0)), 0)
	armor_max = maxi(int(d.get("armor_max", armor_hits)), armor_hits)
	var rolls: Variant = d.get("enemy_rolls", {})
	if rolls is Dictionary:
		for room_id in rolls:
			enemy_rolls[str(room_id)] = _strings(rolls[room_id])
	var speeds: Variant = d.get("enemy_speeds", {})
	if speeds is Dictionary:
		for id in speeds:
			enemy_speeds[str(id)] = float(speeds[id])
	var defeated: Variant = d.get("defeated_enemies", {})
	if defeated is Dictionary:
		for id in defeated:
			var p: Variant = defeated[id]
			if p is Array and p.size() == 2:
				defeated_enemies[str(id)] = [float(p[0]), float(p[1])]
	current_room = str(d.get("current_room", DEFAULT_ROOM))
	current_room_title = str(d.get("current_room_title", ""))
	var p: Variant = d.get("player_position", null)
	if p is Array and p.size() == 2:
		player_position = Vector2(float(p[0]), float(p[1]))
		has_position = bool(d.get("has_position", true))
	keys = _strings(d.get("keys", []))
	# Items that no longer exist in ITEMS are dropped silently.
	for id in _strings(d.get("items", [])):
		if is_item(id) and not items.has(id):
			items.append(id)
	unlocked_doors = _strings(d.get("unlocked_doors", []))
	collected_items = _strings(d.get("collected_items", []))
	discovered_secrets = _strings(d.get("discovered_secrets", []))
	var sw: Variant = d.get("switches", {})
	if sw is Dictionary:
		for id in sw:
			switches[str(id)] = bool(sw[id])
	visited_rooms = _strings(d.get("visited_rooms", []))
	stats_changed.emit()


## JSON yields untyped arrays; we need Array[String].
func _strings(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		for item in value:
			out.append(str(item))
	return out
