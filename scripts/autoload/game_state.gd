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
## The treasure of the current building was taken (Main shows the end view).
signal building_cleared
## The debug overlay (room number, version, position, FPS) was switched on or off.
signal debug_overlay_changed

## Fallback spawn name when a spawn is missing.
const DEFAULT_SPAWN := "start"
const DEFAULT_MODE := "beginner"
const DEFAULT_BUILDING := "town_palace"

## Buildings, chosen in the main menu. Every room names its building (room.gd `building`).
## Each building has its own save files and its own map coordinates.
##   dev_only: only listed in debug builds
const BUILDINGS := {
	"town_palace": {"title": "Town Palace", "start_room": "room_01", "start_spawn": "start"},
	"ruin": {"title": "Castle Ruin", "start_room": "ruin_breach", "start_spawn": "start"},
	# Under construction (tasks 37 to 41): only in debug builds until the school is finished.
	"school": {"title": "Old School", "start_room": "school_forecourt", "start_spawn": "start", "dev_only": true},
	"test": {"title": "Test Rooms", "start_room": "test_climb_upper", "start_spawn": "start", "dev_only": true},
}

## Game modes. The ONLY place where these numbers live.
##   lives:             starting lives, -1 = infinite
##   hazards_cost_life: pits, water, grates and falls cost a life
##   enemies_hurt:      touching an enemy costs a life or armor; false = Arnold is only
##                      bumped back and apologises (stomping defeats them all the same)
##   enemies:           tier -> [min, max] occupied slots of that tier per room. Every enemy
##                      slot has a tier (ENEMY_TIERS); a mode only uses the tiers it lists, so
##                      harder modes get the beginner enemies plus enemies of their own.
const MODES := {
	"relaxed": {"title": "Relaxed", "lives": -1, "hazards_cost_life": false, "enemies_hurt": false,
			"enemies": {"beginner": [1, 4]}},
	"beginner": {"title": "Beginner", "lives": 5, "hazards_cost_life": true, "enemies_hurt": true,
			"enemies": {"beginner": [1, 4]}},
	"advanced": {"title": "Advanced", "lives": 3, "hazards_cost_life": true, "enemies_hurt": true,
			"enemies": {"beginner": [1, 4], "advanced": [1, 3]}},
	"expert": {"title": "Expert", "lives": 3, "hazards_cost_life": true, "enemies_hurt": true,
			"enemies": {"beginner": [2, 4], "advanced": [1, 3], "expert": [1, 3]}},
}

## Tiers of enemy slots, easiest first (export `tier` on walker, flyer and spider).
const ENEMY_TIERS := ["beginner", "advanced", "expert"]

## Key colors: id -> display color. The id doubles as the color word in messages.
## The ONLY list of key colors: doors, stairs and key pickups check against it. A new color
## is one line here.
const KEY_COLORS := {
	"red": Color(0.86, 0.26, 0.26),
	"blue": Color(0.30, 0.50, 0.90),
	"green": Color(0.30, 0.78, 0.40),
	"yellow": Color(0.93, 0.82, 0.28),
}
## The key with its article, for "You found %s!" (translated when read: key_phrase()).
## A new key color needs a line here too (and in the .pot/.po files).
const KEY_PHRASES := {
	"red": "the red key",
	"blue": "the blue key",
	"green": "the green key",
	"yellow": "the yellow key",
}

## Inventory items: id -> {title, text, kind, ...}. Texts in English, one dry sentence.
## kind: curiosity (collectible only), part (assembles into something), tool (used at a
## fixed place), food (eaten on the spot: speed boost, see eat()), heal (gives a life back).
## Effects live where they act, e.g.
## `if GameState.has_item("crank")` in the lever.
## Optional fields:
##   eat:      food only, message when eaten
##   drink:    food only, true = a drink (half the boost, own messages)
##   portion:  food only, boost points (default PORTION_FOOD, drinks PORTION_DRINK)
##   heal:     heal only, message when used ("+1 life" is added)
##   missing:  tool, message at the place that needs it while you don't have it
##   fit:      tool, message when it is used there
##   consumed: tool, it stays at that place (leaves the inventory); otherwise you keep it
##   verb:     tool, the hint at a door it opens (default "Unlock"; "Pry open" at a boarded door)
##   sealed:   tool, the hint at a door it opens while you don't have it (default "Locked")
##   sound:    tool, the effect when it is used (default "item_place")
##   use:      can be used anywhere with the use key (U), the word shown in the inventory
##   always:   curiosity only, true = never left out by the curiosity raffle (see draw_curiosities())
const ITEM_KINDS := ["curiosity", "part", "tool", "food", "heal"]
const ITEMS := {
	"test_item": {"title": "Test Item", "text": "Proves that pockets work.", "kind": "curiosity"},
	# Food: eaten on the spot, a speed boost (eat()); while stuffed it stays where it is.
	"pie": {"title": "Pie", "text": "Still warm. Don't ask from what.", "kind": "food",
			"eat": "You eat the pie."},
	"chicken_leg": {"title": "Chicken Leg", "text": "The rest of the chicken is not your business.",
			"kind": "food", "eat": "You eat the chicken leg."},
	"cola_bottle": {"title": "Cola", "text": "Fizzy, brown and suspiciously modern.", "kind": "food",
			"eat": "You drink the cola.", "drink": true},
	"chips_bag": {"title": "Crisps", "text": "Still crunchy. Somehow.", "kind": "food",
			"eat": "You eat the crisps."},
	"gummy_bears": {"title": "Gummy Bears", "text": "Chewy. Vaguely bear-shaped.", "kind": "food",
			"eat": "You eat the gummy bears."},
	"herb_lemonade": {"title": "Herbal Lemonade", "text": "Tastes like a meadow. A fizzy one.", "kind": "food",
			"eat": "You drink the herbal lemonade.", "drink": true},
	# Heal: a life back when one is missing, otherwise it stays where it is.
	"first_aid_kit": {"title": "First Aid Kit", "text": "Plasters, a bandage and a note saying: be more careful.",
			"kind": "heal", "heal": "You patch yourself up."},
	# Tools: used at a fixed place (lever.gd, door.gd, gate.gd: required_item).
	"crank": {"title": "Crank", "text": "A handle without a lever. Yet.", "kind": "tool",
			"missing": "The lever has no handle.", "fit": "You fit the crank.", "consumed": true},
	"gear": {"title": "Gear", "text": "Teeth, but no bite.", "kind": "tool",
			"missing": "The mechanism is missing a gear.", "fit": "You fit the gear.", "consumed": true},
	"meat_hook": {"title": "Meat Hook", "text": "For meat. And for everything that is nailed shut.", "kind": "tool",
			"missing": "Stuck. Something hooked might pry it open.", "fit": "You pry it open with the meat hook."},
	"lantern": {"title": "Lantern", "text": "Makes dark rooms less dark. Physics.", "kind": "tool"},
	"feather": {"title": "Feather", "text": "Light as a feather. Your landings, too. Mostly.", "kind": "tool"},
	# Fireplace gag (fireplace.gd): wood, lighter and fuel make a fire that does nothing.
	"firewood": {"title": "Firewood", "text": "Damp. It has been lying in a castle, after all.", "kind": "tool",
			"missing": "A fireplace without wood. Cosy, in theory.", "fit": "You stack the firewood.", "consumed": true},
	"lighter": {"title": "Lighter", "text": "Still works. Unlike most things here.", "kind": "tool"},
	"fuel_can": {"title": "Fuel Can", "text": "Smells like a bad idea.", "kind": "tool", "consumed": true},
	# Folding chair puzzle (chair_spot.gd): unfolded for good at a fixed spot, a step up to a ledge.
	"folding_chair": {"title": "Folding Chair", "text": "Currently a stick. Potentially a chair.", "kind": "tool",
			"fit": "You unfold the chair. Somebody had to.", "consumed": true},
	# Seesaw puzzle (seesaw.gd): the ball tips the plank into a slope up to a ledge, for good.
	"medicine_ball": {"title": "Medicine Ball", "text": "Gym class flashback. Smells like it.", "kind": "tool",
			"fit": "You heave the ball onto the plank. Physics does the rest.", "consumed": true},
	# Box cutter (school): cuts the barrier tape off a door (door.gd: required_item, unlocked_style).
	"cutter": {"title": "Box Cutter", "text": "Retractable. Like my enthusiasm.", "kind": "tool",
			"missing": "Keep out. Says the tape.", "fit": "The tape started it.",
			"verb": "Cut the tape", "sealed": "Taped off", "sound": "tape_cut"},
	# Parts: assemble by themselves once all are found (RECIPES).
	"crest_a": {"title": "Crest Piece (Lion)", "text": "A lion's head. The rest of the lion is elsewhere.", "kind": "part"},
	"crest_b": {"title": "Crest Piece (Tower)", "text": "Half a tower. Very heraldic.", "kind": "part"},
	"crest_c": {"title": "Crest Piece (Motto)", "text": "Says 'NON'. Not very encouraging.", "kind": "part"},
	"crest": {"title": "Family Crest", "text": "Lion, tower, 'NON SINE LABORE'. Very pleased with itself.",
			"kind": "tool", "missing": "A crest-shaped hollow. Something proud and round belongs here.",
			"fit": "The crest fits. Something clicks."},
	# Curiosities: no use at all, counted per building ("Curiosities 3/12").
	"rubber_duck": {"title": "Rubber Duck", "text": "Squeaks. Nobody will explain this.", "kind": "curiosity"},
	"moldy_sandwich": {"title": "Moldy Sandwich", "text": "Older than the castle's plumbing.", "kind": "curiosity"},
	"dented_crown": {"title": "Dented Crown", "text": "Somebody sat on it. Somebody heavy.", "kind": "curiosity"},
	"left_gauntlet": {"title": "Left Gauntlet", "text": "Where is the right one? Not my problem.", "kind": "curiosity"},
	"stern_portrait": {"title": "Stern Portrait", "text": "Its eyes follow you. Rude.", "kind": "curiosity"},
	"single_sock": {"title": "Single Sock", "text": "Royal, probably.", "kind": "curiosity"},
	"usb_cable": {"title": "USB Cable", "text": "Nobody here has anything to plug it into.", "kind": "curiosity"},
	"energy_drink_can": {"title": "Energy Drink Can", "text": "Empty. Somebody needed wings. Didn't help.",
			"kind": "curiosity"},
	"coffee_cup": {"title": "Coffee Cup", "text": "Still lukewarm. That's the scary part.", "kind": "curiosity"},
	"visitor_badge": {"title": "Visitor Badge", "text": "Visitor. Escorted at all times. Clearly not.",
			"kind": "curiosity"},
	"salt_shaker": {"title": "Salt Shaker", "text": "For seasoning. Or for slugs.", "kind": "curiosity"},
	"pewter_mug": {"title": "Pewter Mug", "text": "Smells faintly of last century.", "kind": "curiosity"},
	# Castle ruin, archive: a hint at the secret wall in the cave.
	"crumpled_note": {"title": "Crumpled Note",
			"text": "Day 7. The east wall of the cave sounds hollow. Didn't check. Spiders.", "kind": "curiosity",
			"always": true},
	# Castle ruin, guardroom: a German pun (Wachs-Tube / Wachstube).
	"wax_tube": {"title": "Moustache Wax", "text": "Wax. For the guard's moustache, presumably.", "kind": "curiosity"},
	"stone_pig": {"title": "Stone Pig", "text": "Heavy for its size. Smug, too.", "kind": "curiosity"},
	"pumpkin_cushion": {"title": "Pumpkin Cushion", "text": "Too comfy to be a vegetable.", "kind": "curiosity"},
	# An invented TV series; castle ruin, keep roof (next to the first aid kit).
	"dvd_case": {"title": "DVD: Alpine Clinic Dr. Leitner",
			"text": "Season 14. Good thing I don't need a doctor right now.", "kind": "curiosity"},
	# Exactly one in the whole game, lying somewhere it makes no sense. Gets an effect later.
	"posthorn": {"title": "Posthorn", "text": "Somebody left a horn here. Naturally, you take it.", "kind": "curiosity",
			"use": "Blow", "always": true},
}

var building: String = DEFAULT_BUILDING
## Assembling: result id -> part ids. Once all parts are in the inventory they turn into the
## result by themselves (no crafting menu).
const RECIPES := {
	"crest": ["crest_a", "crest_b", "crest_c"],
}

var current_room: String = BUILDINGS[DEFAULT_BUILDING]["start_room"]
var current_room_title: String = ""
## Last safe position (player stood steadily on the ground). Used when saving,
## so you never resume mid-jump or inside a hazard.
var player_position: Vector2 = Vector2.ZERO
var has_position: bool = false
var keys: Array[String] = []
## Inventory: item ids from ITEMS, each at most once, in the order they were found.
var items: Array[String] = []
var unlocked_doors: Array[String] = []
## Places where a tool was used: "<room_id>/<node name>" (crank fitted, door pried open ...).
var fitted: Array[String] = []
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
## Seconds actually played (counted by Main only while the game runs).
var play_time: float = 0.0
## Own random generator for the enemy rolls, so tests can seed it.
var rng := RandomNumberGenerator.new()
## Curiosity raffle: every new game leaves out some curiosities (only kind curiosity without
## "always"). Of the N raffled ones in a building, between N * MIN and N * MAX lie in this game.
const CURIOSITY_MIN_FACTOR := 0.5
const CURIOSITY_MAX_FACTOR := 1.0
## Buildings without a raffle (everything always lies there).
const NO_RAFFLE_BUILDINGS := ["test"]
## Pickup ids ("<room_id>/<node name>") of the raffled curiosities that lie in this game.
var active_curiosities: Array[String] = []
## false = no raffle in this game (old saves, test rooms): every curiosity lies.
var curiosities_drawn: bool = false
## Own random generator for the raffle, so tests can seed it (randomized at start).
var curiosity_rng := _random_rng()
## Not saved: while true nothing is saved at all (otherwise the way back via
## the last autosave would be destroyed).
var game_over: bool = false


func reset(new_mode: String = DEFAULT_MODE, new_building: String = DEFAULT_BUILDING) -> void:
	mode = new_mode if MODES.has(new_mode) else DEFAULT_MODE
	building = new_building if BUILDINGS.has(new_building) else DEFAULT_BUILDING
	play_time = 0.0
	lives = MODES[mode]["lives"]
	coins = 0
	armor_hits = 0
	armor_max = 0
	enemy_rolls = {}
	defeated_enemies = {}
	enemy_speeds = {}
	game_over = false
	current_room = start_room()
	current_room_title = ""
	player_position = Vector2.ZERO
	has_position = false
	keys = []
	items = []
	unlocked_doors = []
	fitted = []
	collected_items = []
	active_curiosities = []
	curiosities_drawn = false
	discovered_secrets = []
	switches = {}
	visited_rooms = []
	reset_boost()
	stats_changed.emit()


# --- Buildings ---------------------------------------------------------------

func start_room() -> String:
	return BUILDINGS[building]["start_room"]


func start_spawn() -> String:
	return BUILDINGS[building]["start_spawn"]


## Texts in BUILDINGS, MODES and ITEMS stay English (they are the translation keys) and are
## translated only when read, so a language switch takes effect at once.
func building_title(id: String = "") -> String:
	return tr(str(BUILDINGS.get(building if id == "" else id, {}).get("title", id)))


## Buildings shown in the menu: dev_only ones only in debug builds.
func menu_buildings() -> Array[String]:
	var out: Array[String] = []
	for id in BUILDINGS:
		if dev_mode() or not BUILDINGS[id].get("dev_only", false):
			out.append(id)
	return out


## "1:02:03" or "2:03"
@warning_ignore("integer_division")
static func format_play_time(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


# --- Mode, lives, coins ------------------------------------------------------

func mode_title(id: String = "") -> String:
	return tr(str(MODES.get(mode if id == "" else id, {}).get("title", id)))


func has_infinite_lives() -> bool:
	return lives < 0


func hazards_cost_life() -> bool:
	return MODES[mode]["hazards_cost_life"]


## Does touching an enemy hurt (life, armor)? Otherwise it is only a bump.
func enemies_hurt() -> bool:
	return MODES[mode].get("enemies_hurt", true)


## Takes a life (unless infinite). Returns true when the game is over.
func lose_life() -> bool:
	if has_infinite_lives():
		return false
	lives = maxi(lives - 1, 0)
	stats_changed.emit()
	if lives == 0:
		game_over = true
	return game_over


## Starting lives of the mode: the most you can have (-1 = infinite).
func max_lives() -> int:
	return MODES[mode]["lives"]


## Gives a life back (first aid kit). False when lives are infinite or already full.
func gain_life() -> bool:
	if has_infinite_lives() or lives >= max_lives():
		return false
	lives += 1
	stats_changed.emit()
	return true


# --- Boost (food) -------------------------------------------------------------
# Eating makes Arnold faster for a while. Counted in boost points: food gives PORTION_FOOD (2),
# a drink PORTION_DRINK (1). Stage = points / 2 (at most 2); at BOOST_FULL points he is full
# ("stuffed": normal speed, no more food or drink for STUFFED_TIME). Each bite or sip fills the
# timer; when it runs out he drops one stage (2 points).
# Only walking and climbing get faster, never slower than normal; jumps and fall damage stay.
# Not part of the save game: after loading he is normal.

const BOOST_SPEED_FACTORS := [1.0, 1.1, 1.2]   # walking speed per stage (0 = normal)
const BOOST_CLIMB_FACTORS := [1.0, 1.1, 1.2]   # ladder and rope speed per stage
const BOOST_STAGE_TIME := 60.0   # seconds per boost stage
const STUFFED_TIME := 30.0       # seconds full
const BOOST_STUFFED := 3         # the stage value for "full"
const PORTION_FOOD := 2          # boost points of a bite
const PORTION_DRINK := 1         # boost points of a drink
const POINTS_PER_STAGE := 2
const BOOST_FULL := 6            # points: full

var boost_points: int = 0        # 0 .. BOOST_FULL
var boost_time: float = 0.0      # seconds left in this stage
## 0 normal, 1 and 2 boost, BOOST_STUFFED (derived from boost_points).
var boost_stage: int:
	get:
		return stage_of(boost_points)


## The stage of some boost points (pure): points / 2, at most 2; BOOST_STUFFED when full.
static func stage_of(points: int) -> int:
	if points >= BOOST_FULL:
		return BOOST_STUFFED
	return clampi(floori(points / float(POINTS_PER_STAGE)), 0, 2)


## The points after a bite or sip of `portion` points (pure); full at BOOST_FULL (also when it
## would go beyond); -1 = refused (already full).
static func eat_step(points: int, portion: int = PORTION_FOOD) -> int:
	if points >= BOOST_FULL:
		return -1
	return mini(points + maxi(portion, 0), BOOST_FULL)


## The points when the timer runs out (pure): one stage (2 points) down, full -> 0.
static func boost_decay(points: int) -> int:
	return 0 if points >= BOOST_FULL else maxi(points - POINTS_PER_STAGE, 0)


## Seconds the boost lasts at these points (pure); a single sip (1 point) runs too.
static func boost_duration(points: int) -> float:
	if points >= BOOST_FULL:
		return STUFFED_TIME
	return BOOST_STAGE_TIME if points > 0 else 0.0


## Walking speed factor of a stage (pure), never below 1.0; full is normal.
static func speed_factor(stage: int) -> float:
	return maxf(BOOST_SPEED_FACTORS[stage], 1.0) if stage >= 0 and stage < BOOST_SPEED_FACTORS.size() else 1.0


## Climbing speed factor of a stage (pure), never below 1.0.
static func climb_factor(stage: int) -> float:
	return maxf(BOOST_CLIMB_FACTORS[stage], 1.0) if stage >= 0 and stage < BOOST_CLIMB_FACTORS.size() else 1.0


func walk_factor() -> float:
	return speed_factor(boost_stage)


func climb_speed_factor() -> float:
	return climb_factor(boost_stage)


func is_stuffed() -> bool:
	return boost_points >= BOOST_FULL


## True for a drink (food with "drink": true).
func is_drink(id: String) -> bool:
	return bool(ITEMS.get(id, {}).get("drink", false))


## Boost points of a food or drink.
func item_portion(id: String) -> int:
	return int(ITEMS.get(id, {}).get("portion", PORTION_DRINK if is_drink(id) else PORTION_FOOD))


## A bite or sip. False while full (the food stays where it is).
func eat(portion: int = PORTION_FOOD) -> bool:
	var next := eat_step(boost_points, portion)
	if next < 0:
		return false
	boost_points = next
	boost_time = boost_duration(next)
	return true


## Runs the boost timer (main, only while the game runs).
func tick_boost(delta: float) -> void:
	if boost_points == 0:
		return
	boost_time -= delta
	if boost_time <= 0.0:
		boost_points = boost_decay(boost_points)
		boost_time = boost_duration(boost_points)


## Share of the stage time left, 1.0 = just eaten (HUD bar).
func boost_share() -> float:
	var d := boost_duration(boost_points)
	return clampf(boost_time / d, 0.0, 1.0) if d > 0.0 else 0.0


func reset_boost() -> void:
	boost_points = 0
	boost_time = 0.0


## Tier -> [min, max] occupied enemy slots per room in the current mode.
func enemy_ranges() -> Dictionary:
	return MODES[mode]["enemies"]


## Does the current mode have enemies at all?
func has_enemies() -> bool:
	for tier in enemy_ranges():
		if enemy_ranges()[tier][1] > 0:
			return true
	return false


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


## Enemies met so far: all occupied slots of the rooms entered (rolled on the first visit).
func enemies_met() -> int:
	var n := 0
	for room_id in enemy_rolls:
		n += (enemy_rolls[room_id] as Array).size()
	return n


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


## "the red key" (translated; German in the accusative: "den roten Schlüssel")
func key_phrase(color: String) -> String:
	return tr(KEY_PHRASES[color]) if KEY_PHRASES.has(color) else "the %s key" % color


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
		_assemble()
		stats_changed.emit()


## Turns complete sets of parts into their result (only once per result).
func _assemble() -> void:
	for result in RECIPES:
		if has_item(result):
			continue
		var parts: Array = RECIPES[result]
		if parts.all(func(part: String) -> bool: return has_item(part)):
			for part in parts:
				items.erase(part)
			items.append(result)
			toast.emit(tr("You assembled the %s!") % item_in_sentence(result))


func has_item(id: String) -> bool:
	return items.has(id)


## Uses a tool at a place (place_id = "<room_id>/<node name>"). A consumed tool leaves the
## inventory. Returns false if the tool is not in the inventory.
func use_item(id: String, place_id: String) -> bool:
	if not has_item(id):
		return false
	AudioManager.play_sfx(str(ITEMS[id].get("sound", "item_place")))
	if ITEMS[id].get("consumed", false):
		items.erase(id)
	if not fitted.has(place_id):
		fitted.append(place_id)
	stats_changed.emit()
	return true


func is_fitted(place_id: String) -> bool:
	return fitted.has(place_id)


## Message at a place that needs this tool while it is missing.
func item_missing_text(id: String) -> String:
	if ITEMS.get(id, {}).has("missing"):
		return tr(ITEMS[id]["missing"])
	return tr("You need the %s.") % item_in_sentence(id)


## Hint at a door this tool opens: what E does ("" = the door's default).
func item_verb_text(id: String) -> String:
	return tr(str(ITEMS[id]["verb"])) if ITEMS.get(id, {}).has("verb") else ""


## Hint at a door this tool opens while it is missing ("" = the door's default).
func item_sealed_text(id: String) -> String:
	return tr(str(ITEMS[id]["sealed"])) if ITEMS.get(id, {}).has("sealed") else ""


func item_fit_text(id: String) -> String:
	if ITEMS.get(id, {}).has("fit"):
		return tr(ITEMS[id]["fit"])
	return tr("You use the %s.") % item_in_sentence(id)


static func _random_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r


## True for curiosities the raffle may leave out (kind curiosity without "always").
static func is_raffled(id: String) -> bool:
	var data: Dictionary = ITEMS.get(id, {})
	return data.get("kind") == "curiosity" and not data.get("always", false)


## How many of n raffled curiosities lie in a game: Vector2i(min, max), at least one if n > 0.
static func curiosity_draw_range(n: int) -> Vector2i:
	if n <= 0:
		return Vector2i.ZERO
	var lo := clampi(ceili(n * CURIOSITY_MIN_FACTOR), 1, n)
	var hi := clampi(floori(n * CURIOSITY_MAX_FACTOR), lo, n)
	return Vector2i(lo, hi)


## Raffle for a new game: pool = pickup ids of the raffled curiosities of the building
## (map_view.curiosity_pool()). Called once by Main.new_game(), never after a reload or restart.
func draw_curiosities(pool: Array) -> void:
	active_curiosities = []
	curiosities_drawn = not NO_RAFFLE_BUILDINGS.has(building)
	if not curiosities_drawn:
		return
	var bag: Array = pool.duplicate()
	for i in range(bag.size() - 1, 0, -1):  # Fisher-Yates
		var j := curiosity_rng.randi_range(0, i)
		var t: Variant = bag[i]
		bag[i] = bag[j]
		bag[j] = t
	var r := curiosity_draw_range(bag.size())
	for id in bag.slice(0, curiosity_rng.randi_range(r.x, r.y)):
		active_curiosities.append(str(id))


## Whether an item pickup lies in this game (false only for a curiosity the raffle left out).
func curiosity_active(pickup_id: String, item_id: String) -> bool:
	return not curiosities_drawn or not is_raffled(item_id) or active_curiosities.has(pickup_id)


## Curiosities found in this game (the save game belongs to one building).
func curiosities_found() -> int:
	var n := 0
	for id in items:
		if ITEMS[id]["kind"] == "curiosity":
			n += 1
	return n


## The first item in the inventory that can be used with the use key ("" = none).
## (Later, with several usable items, the inventory can offer a choice.)
func usable_item() -> String:
	for id in items:
		if ITEMS[id].has("use"):
			return id
	return ""


func item_title(id: String) -> String:
	return tr(str(ITEMS.get(id, {}).get("title", id)))


## The item title inside a sentence ("Use the crank"): lower case in English, as it is in
## other languages (German nouns keep their capital letter: "Kurbel benutzen").
func item_in_sentence(id: String) -> String:
	var title := item_title(id)
	return title.to_lower() if TranslationServer.get_locale().begins_with("en") else title


func item_text(id: String) -> String:
	return tr(str(ITEMS.get(id, {}).get("text", "")))


## Message when using a first aid kit ("You patch yourself up.").
func item_heal_text(id: String) -> String:
	return tr(str(ITEMS.get(id, {}).get("heal", "You patch yourself up.")))


## Message when eating food ("You eat the pie.").
func item_eat_text(id: String) -> String:
	return tr(str(ITEMS.get(id, {}).get("eat", "Delicious.")))


## The verb in the inventory for an item that can be used with U ("Blow"), "" if none.
func item_use_text(id: String) -> String:
	return tr(str(ITEMS[id]["use"])) if ITEMS.get(id, {}).has("use") else ""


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


## Dev mode: debug builds (editor, smoke test). Decides about content that only exists there
## (test building, dev_only doors). Off in release exports.
func dev_mode() -> bool:
	return OS.is_debug_build() and not fake_release


## Only for the smoke test: behave like a release export.
var fake_release := false

## Debug overlay switched on in the running game (F3 held DEBUG_HOLD_TIME s). Not saved:
## off after every start. Lets testers of the release name the room in their reports.
var debug_overlay_on := false
const DEBUG_HOLD_TIME := 2.0


## The debug displays (room number bottom left, numbers on the map): always in dev mode,
## in a release only while switched on. Never changes what is in the game.
func debug_overlay() -> bool:
	return dev_mode() or debug_overlay_on


func set_debug_overlay(on: bool) -> void:
	if on == debug_overlay_on:
		return
	debug_overlay_on = on
	debug_overlay_changed.emit()


## Pure: one frame of holding the debug key. Returns the new held time and whether to toggle
## now: exactly once after DEBUG_HOLD_TIME, again only after letting go (time resets to 0).
## While fired, the time stays above the limit so it does not toggle a second time.
static func debug_hold_step(held: bool, time: float, delta: float) -> Dictionary:
	if not held:
		return {"time": 0.0, "toggle": false}
	var t := time + delta
	return {"time": t, "toggle": time < DEBUG_HOLD_TIME and t >= DEBUG_HOLD_TIME}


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
	var d := {
		"current_room": current_room,
		"current_room_title": current_room_title,
		"player_position": [player_position.x, player_position.y],
		"has_position": has_position,
		"keys": keys,
		"items": items,
		"unlocked_doors": unlocked_doors,
		"fitted": fitted,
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
		"building": building,
		"play_time": play_time,
	}
	if curiosities_drawn:
		d["active_curiosities"] = active_curiosities
	return d


func from_dict(d: Dictionary) -> void:
	reset_boost()  # the boost is not saved: after loading Arnold is normal
	# Old saves without mode/lives/coins load as beginner with full lives,
	# without a building as the town palace.
	reset(str(d.get("mode", DEFAULT_MODE)), str(d.get("building", DEFAULT_BUILDING)))
	play_time = maxf(float(d.get("play_time", 0.0)), 0.0)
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
	current_room = str(d.get("current_room", start_room()))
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
	fitted = _strings(d.get("fitted", []))
	collected_items = _strings(d.get("collected_items", []))
	# Old saves without a raffle: every curiosity lies.
	var drawn: Variant = d.get("active_curiosities", null)
	curiosities_drawn = drawn is Array
	if curiosities_drawn:
		active_curiosities = _strings(drawn)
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
