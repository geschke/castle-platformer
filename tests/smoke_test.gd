extends SceneTree
## Headless smoke test:
##   godot --headless --path . -s tests/smoke_test.gd
## Exits with code 0 (all good) or 1 (at least one check failed).
## Plays as the test players __test__ and __test_b__ and only ever deletes their folders;
## real player profiles and user://players.cfg stay untouched (checked at the end).

var failures: int = 0
var main: Node
var game_state: Node
var save_manager: Node
var profiles: Node
var error_log := ErrorLog.new()

## A normal run takes about 100 s. A script error directly in _run() aborts it before quit(),
## then the watchdog ends the test as failed instead of hanging forever.
const WATCHDOG_SECONDS := 300.0


## Collects every engine and script error (SCRIPT ERROR, push_error, failed calls) while the
## test runs. A script error makes the called function return null instead of stopping the
## test, so without this the run could end with "ALL TESTS PASSED" despite a broken script.
## Warnings (push_warning) are not counted. Needs Godot 4.5+ (Logger).
class ErrorLog extends Logger:
	var errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file, line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	OS.add_logger(error_log)
	create_timer(WATCHDOG_SECONDS).timeout.connect(_on_watchdog)  # runs while paused, too
	_run.call_deferred()


func _on_watchdog() -> void:
	print()
	print("TIMEOUT after %d s: the test did not finish (script error in the test itself?)" % WATCHDOG_SECONDS)
	for e in error_log.errors:
		print("        ", e)
	print("TESTS FAILED")
	quit(1)


func check(condition: bool, label: String) -> void:
	if condition:
		print("  ok    ", label)
	else:
		print("  FAIL  ", label)
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func hold(action: String, frame_count: int) -> void:
	Input.action_press(action)
	await frames(frame_count)
	Input.action_release(action)
	await frames(2)


func tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	var ev_up := InputEventAction.new()
	ev_up.action = action
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await frames(2)


const TEST_PLAYERS := ["__test__", "__test_b__"]


## Deletes the test players' folders (saves, settings, progress), nothing else.
func wipe_saves() -> void:
	for n in TEST_PLAYERS:
		profiles.delete(profiles.id_for(n))


## The active (test) player's folder.
func ud() -> String:
	return profiles.dir()


## Every file of the real player profiles with its modification time (to prove the test leaves them alone).
func real_profiles_snapshot() -> Dictionary:
	var out := {}
	var test_ids: Array = TEST_PLAYERS.map(func(n: String) -> String: return profiles.id_for(n))
	if not DirAccess.dir_exists_absolute(profiles.ROOT):
		return out
	for id in DirAccess.get_directories_at(profiles.ROOT):
		if test_ids.has(id):
			continue
		for f in DirAccess.get_files_at(profiles.ROOT + id):
			out[id + "/" + f] = FileAccess.get_modified_time(profiles.ROOT + id + "/" + f)
	return out


func wait_idle() -> void:
	# waits until the room change / screen fade is done
	var guard := 0
	while main._changing and guard < 600:
		await physics_frame
		guard += 1
	await frames(5)


## Checks that tiles, blocks, doors and spawns of a room lie inside one screen.
func check_room_fits(file: String) -> void:
	var r: Node = (load("res://scenes/rooms/" + file) as PackedScene).instantiate()
	var screen := Rect2(Vector2.ZERO, r.ROOM_SIZE)
	var ok := true
	for layer_name in ["Background", "Tiles"]:
		var layer := r.get_node_or_null(layer_name) as TileMapLayer
		if layer:
			# 720 px = 22.5 rows, so the bottom row may be cut in half.
			var cells := Rect2i(0, 0, ceili(screen.size.x / 32.0), ceili(screen.size.y / 32.0))
			ok = ok and cells.encloses(layer.get_used_rect())
	for group in ["Solids", "Doors", "Spawns", "Climbables", "Items", "Hazards", "Enemies", "Mechanics"]:
		var parent := r.get_node_or_null(group)
		if parent:
			for n in parent.get_children():
				var p: Vector2 = n.position
				var size: Vector2 = n.get("size") if n.get("size") != null else Vector2.ZERO
				ok = ok and screen.grow(1).encloses(Rect2(p, size))
	check(ok, "room '%s' fits into %dx%d" % [file.get_basename(), r.ROOM_SIZE.x, r.ROOM_SIZE.y])
	r.free()


## Teleports the player and lets the areas notice it.
func place(player: CharacterBody2D, pos: Vector2) -> void:
	player._stop_climb()
	player._arrival_frames = 0  # no "arrived on a ladder" grab after a teleport
	player.global_position = pos
	player.velocity = Vector2.ZERO
	player._fall_top = pos.y  # a teleport is not a fall
	await frames(10)


## Holds an action until the room changes (or the guard runs out), then waits for the fade.
func hold_until_room_change(action: String, max_frames: int) -> void:
	var start_room: String = main.room.room_id
	Input.action_press(action)
	var guard := 0
	while main.room.room_id == start_room and guard < max_frames:
		await physics_frame
		guard += 1
	Input.action_release(action)
	await wait_idle()


func test_controls(player: CharacterBody2D) -> void:
	# Relaxed mode: letting go of the rope high up must not cost a life here.
	game_state.reset("relaxed")
	print("== Input bindings")
	var jump_keys: Array = []
	for ev in InputMap.action_get_events("jump"):
		if ev is InputEventKey:
			jump_keys.append(ev.physical_keycode)
	check(jump_keys == [KEY_SPACE], "jump is bound to Space only")
	check(InputMap.has_action("move_up") and InputMap.has_action("move_down"), "move_up/move_down exist")
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	check(InputMap.event_is_action(w, "move_up") and not InputMap.event_is_action(w, "jump"),
			"W climbs instead of jumping")

	print("== Ladder")
	await main._transition("test_climb", "start", false, false)
	check(main.room.room_id == "test_climb", "test room loaded")
	await place(player, Vector2(304, 640))
	check(player.is_on_floor() and not player.is_climbing(), "player stands in front of the ladder")
	await hold("move_up", 30)
	check(player.is_climbing(), "up at a ladder grabs it")
	var ly := player.global_position.y
	check(ly < 620.0, "player climbs upwards (y=%.0f)" % ly)
	await frames(30)
	check(absf(player.global_position.y - ly) < 1.0, "player stays put on the ladder (no gravity)")
	await hold("move_up", 120)
	check(absf(player.global_position.y - 400.0) < 1.0, "climbing stops at the top (y=%.0f)" % player.global_position.y)
	await hold("move_right", 15)
	await frames(10)
	check(not player.is_climbing() and player.is_on_floor() and absf(player.global_position.y - 400.0) < 1.0,
			"right at the top steps off onto the ledge")

	print("== Ladder down")
	await place(player, Vector2(328, 400))
	check(player.is_on_floor(), "player stands on the ledge next to the ladder top")
	await hold("move_down", 10)
	check(player.is_climbing(), "down at the top grabs the ladder")
	await hold("move_down", 150)
	await frames(5)
	check(not player.is_climbing() and player.is_on_floor() and absf(player.global_position.y - 640.0) < 1.0,
			"player climbs down to the floor and lets go")

	print("== No jumping onto ladders")
	await place(player, Vector2(304, 640))
	Input.action_press("jump")
	await frames(8)
	Input.action_press("move_up")
	await frames(8)
	check(not player.is_on_floor() and not player.is_climbing(), "up in the air does not grab the ladder")
	Input.action_release("move_up")
	Input.action_release("jump")
	await frames(60)

	print("== Letting go of a ladder")
	await place(player, Vector2(304, 640))
	await hold("move_up", 40)
	check(player.is_climbing(), "player is on the ladder")
	await tap("jump")
	check(not player.is_climbing(), "Space lets go")
	await frames(60)
	check(player.is_on_floor() and absf(player.global_position.y - 640.0) < 1.0, "player falls back to the floor")

	print("== Ladder across rooms")
	await place(player, Vector2(656, 640))
	await hold_until_room_change("move_up", 400)
	check(main.room.room_id == "test_climb_upper", "climbing up leads to the upper room")
	await frames(5)
	check(player.is_climbing(), "player arrives on the ladder")
	var uy := player.global_position.y
	await frames(30)
	check(absf(player.global_position.y - uy) < 1.0, "player does not fall after arriving")
	await hold_until_room_change("move_down", 400)
	check(main.room.room_id == "test_climb", "climbing down leads back")
	await frames(5)
	check(player.is_climbing() and absf(player.global_position.y - 40.0) < 2.0, "player arrives at the top of the ladder")

	print("== Ladder top over a shaft")
	await main._transition("test_climb_upper", "from_below", false, false)
	await place(player, Vector2(610, 400))
	await hold("move_right", 12)
	await frames(30)
	check(absf(player.global_position.x - 656.0) < 16.0 and player.is_on_floor()
			and absf(player.global_position.y - 400.0) < 1.0,
			"player can stand on the ladder top above the shaft (x=%.0f y=%.0f)" % [player.global_position.x, player.global_position.y])
	await hold("move_down", 20)
	check(player.is_climbing() and player.global_position.y > 420.0, "down climbs through the ladder top")

	print("== Falling out of the room")
	await tap("jump")  # let go inside the shaft
	await frames(120)
	# The safe position is the ladder top, so the player may be holding the ladder again.
	check(absf(player.global_position.y - 400.0) < 1.0 and (player.is_on_floor() or player.is_climbing()),
			"player is reset to the safe position (y=%.0f)" % player.global_position.y)

	print("== Stairs")
	await main._transition("test_mechanics", "from_stomp", false, false)
	await place(player, Vector2(1180, 640))  # stairs down to test_stomp
	await tap("move_left")
	await tap("move_up")
	await frames(10)
	check(main.room.room_id == "test_mechanics" and not main._changing, "left/right and up do not take stairs down")
	await tap("move_down")
	await wait_idle()
	check(main.room.room_id == "test_stomp", "down takes the stairs to the stomp room")
	check(player.global_position.distance_to(main.room.get_spawn_position("from_mechanics")) < 2.0,
			"player appears at spawn 'from_mechanics'")
	await place(player, Vector2(1180, 640))
	await tap("move_up")
	await wait_idle()
	check(main.room.room_id == "test_mechanics", "up takes the stairs back")
	check(player.global_position.distance_to(main.room.get_spawn_position("from_stomp")) < 2.0,
			"player appears at spawn 'from_stomp'")

	print("== Rope")
	await main._transition("test_climb", "start", false, false)
	await place(player, Vector2(950, 300))
	Input.action_press("move_right")
	var guard := 0
	while not player.is_climbing() and guard < 30:
		await physics_frame
		guard += 1
	Input.action_release("move_right")
	check(player.is_climbing() and absf(player.global_position.x - 980.0) < 0.5, "player grabs the rope in the air")
	var ry := player.global_position.y
	await frames(30)
	check(player.is_climbing() and absf(player.global_position.y - ry) < 1.0, "player holds on to the rope")
	Input.action_press("move_right")
	await tap("jump")
	check(not player.is_climbing(), "Space lets go of the rope")
	await frames(10)
	check(not player.is_climbing() and player.global_position.x > 1000.0,
			"player jumps off to the right without grabbing again (x=%.0f)" % player.global_position.x)
	Input.action_release("move_right")
	await frames(90)


## Waits for a hurt/respawn to finish.
func settle() -> void:
	await frames(5)
	await wait_idle()


## The HUD stats line: all labels in a row (the coin count follows the coin icon).
func stats_text() -> String:
	var text := ""
	for child in main.hud._keys_box.get_children():
		if child is Label and not child.is_queued_for_deletion():
			text += child.text
	return text


func test_rules(player: CharacterBody2D) -> void:
	print("== Coins")
	game_state.reset("beginner")
	await main._transition("test_hazards", "from_upper", false, false)
	await frames(20)
	await place(player, Vector2(275, 640))
	check(game_state.coins == 2, "two coins collected (%d)" % game_state.coins)
	check(game_state.is_collected("test_hazards/Coin1"), "coin is marked as collected")
	await frames(2)
	check(stats_text().begins_with("Lives: 5    2    "), "HUD shows lives and coins ('%s')" % stats_text())
	await main._transition("test_hazards", "from_upper", false, false)
	var coin: Node = main.room.get_node_or_null("Items/Coin1")
	check(coin == null or coin.is_queued_for_deletion(), "collected coin does not reappear")
	check(save_manager.save_manual(), "manual save with coins")
	game_state.reset()
	save_manager.load_path(save_manager.manual_path())
	await wait_idle()
	check(game_state.coins == 2 and game_state.mode == "beginner" and game_state.lives == 5,
			"mode, lives and coins survive saving and loading")
	await frames(20)

	print("== Hazards (beginner)")
	var safe := Vector2(150, 640)
	await place(player, safe)
	await frames(20)
	await place(player, Vector2(384, 680))  # inside the pit
	await settle()
	check(game_state.lives == 4, "pit costs a life (%d)" % game_state.lives)
	check(player.global_position.distance_to(safe) < 2.0, "player is back at the safe position")
	await place(player, Vector2(704, 700))
	await settle()
	check(game_state.lives == 3, "water costs a life")
	await place(player, Vector2(1008, 680))
	await settle()
	check(game_state.lives == 2, "grate costs a life")

	print("== Fall damage")
	await place(player, Vector2(544, 480))  # 160 px above the floor
	await frames(60)
	check(game_state.lives == 2 and player.is_on_floor(), "a short fall is harmless")
	await hold("jump", 30)
	await frames(60)
	check(game_state.lives == 2, "a normal jump is harmless")
	await place(player, Vector2(544, 300))  # 340 px above the floor
	await frames(60)
	await settle()
	check(game_state.lives == 1, "a long fall costs a life")
	check(absf(player.global_position.x - 544.0) < 2.0 and player.is_on_floor(), "after a fall the player stays where it landed")
	check(player.is_knocked_down() and not player.controls_enabled, "fall damage knocks Arnold down, controls off")
	var waited := 0
	while player.is_knocked_down() and waited < 200:
		await physics_frame
		waited += 1
	check(waited > 0 and waited < 200, "Arnold lies for a while (%d frames)" % waited)
	await physics_frame
	check(not player.is_knocked_down() and player.controls_enabled, "Arnold gets up again, controls on")
	check(player.is_invulnerable(), "short protection after getting up")
	await frames(40)

	print("== Game over")
	await place(player, Vector2(384, 680))
	await frames(10)
	check(game_state.lives == 0 and game_state.game_over, "0 lives = game over")
	check(main.game_over_screen != null and not main.menu.visible, "the game over picture comes first, no menu yet")
	main.menu._unhandled_input(_pause_event())
	check(not main.menu.visible, "Esc does not open the pause menu in game over")
	await create_timer(main.GAME_OVER_SCRIPT.MENU_DELAY + 0.2).timeout
	check(main.menu.visible and main.menu._over_box.visible and paused, "game over menu after the delay")
	var over_texts: Array = main.menu._over_box.get_children().filter(func(c: Node) -> bool: return c is Button).map(
			func(c: Button) -> String: return c.text)
	check(over_texts == ["Load last save", "New Game", "Main menu"], "game over menu: %s" % [over_texts])
	check(not main.menu._dim.visible, "the game over picture is not dimmed behind the menu")
	check(root.get_node("AudioManager").music_group() == "gameover", "the game over music group plays")
	check(not save_manager.autosave() and not save_manager.save_manual(), "nothing is saved in game over")
	main.menu._unhandled_input(_pause_event())
	check(main.menu.visible, "Esc does not close the game over screen")
	main.menu._on_load_pressed(save_manager.manual_path())
	await wait_idle()
	check(not game_state.game_over and not paused and game_state.lives == 5, "loading ends the game over")
	check(main.game_over_screen == null and root.get_node("AudioManager").music_group() == "castle",
			"the picture is gone and the castle music is back")
	await frames(20)

	game_state.lives = 1
	await place(player, Vector2(384, 680))
	await frames(10)
	check(game_state.game_over, "game over again")
	main.menu._show_mode()
	main.menu._on_mode_chosen("relaxed")
	await wait_idle()
	check(not game_state.game_over and not paused and main.room.room_id == "room_01", "new game from game over")
	check(game_state.mode == "relaxed" and game_state.has_infinite_lives() and game_state.coins == 0,
			"relaxed mode has infinite lives and no coins yet")
	await frames(2)
	check(stats_text().begins_with("Lives: ∞"), "HUD shows infinite lives")

	print("== Four modes")
	var expected_modes := {
		"relaxed": [-1, false, false, ["beginner"]], "beginner": [5, true, true, ["beginner"]],
		"advanced": [3, true, true, ["beginner", "advanced"]], "expert": [3, true, true, ["beginner", "advanced", "expert"]],
	}
	check(game_state.MODES.keys() == ["relaxed", "beginner", "advanced", "expert"], "modes in menu order %s" % [game_state.MODES.keys()])
	var mode_buttons := []
	for child in main.menu._mode_box.get_children():
		if child is Button:
			mode_buttons.append(child.text)
	check(mode_buttons.size() == 5 and mode_buttons[2] == "Advanced – 3 lives, more enemies"
			and mode_buttons[3] == "Expert – 3 lives, many enemies", "the menu offers all four modes and Back %s" % [mode_buttons])
	var modes_ok := true
	for mode_id in expected_modes:
		var want: Array = expected_modes[mode_id]
		main.menu._show_mode()
		main.menu._on_mode_chosen(mode_id)
		await wait_idle()
		var round_trip: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
		var lives_now: int = game_state.lives
		game_state.reset("beginner")
		game_state.from_dict(round_trip)
		if (game_state.mode != mode_id or lives_now != want[0] or game_state.lives != want[0]
				or game_state.hazards_cost_life() != want[1] or game_state.enemies_hurt() != want[2]
				or game_state.enemy_ranges().keys() != want[3] or main.room.room_id != "room_01"):
			modes_ok = false
			print("    mode %s: lives %d, ranges %s" % [mode_id, game_state.lives, game_state.enemy_ranges()])
	check(modes_ok, "each mode starts from the menu with its lives and enemies and survives saving and loading")
	check(game_state.mode_title("advanced") == "Advanced" and game_state.mode_title("expert") == "Expert", "mode titles")
	main.menu._show_mode()
	main.menu._on_mode_chosen("relaxed")  # back to where the tests below expect to be
	await wait_idle()

	print("== Hazards (relaxed)")
	await main._transition("test_hazards", "from_upper", false, false)
	await frames(20)
	await place(player, safe)
	await frames(20)
	await place(player, Vector2(384, 680))
	await settle()
	check(game_state.has_infinite_lives() and player.global_position.distance_to(safe) < 2.0,
			"pit only resets the player")
	await place(player, Vector2(544, 300))
	await frames(60)
	check(not main._changing and absf(player.global_position.x - 544.0) < 2.0 and player.is_on_floor(),
			"a long fall has no effect")
	check(not player.is_knocked_down() and player.controls_enabled, "no knockdown in relaxed mode")

	print("== Old save game without mode")
	var f := FileAccess.open(ud() + "old_save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "saved_at": 1.0,
			"state": {"current_room": "room_01", "keys": ["red"]}}))
	f.close()
	check(save_manager.load_path(ud() + "old_save.json", false), "old save loads")
	check(game_state.mode == "beginner" and game_state.lives == 5 and game_state.coins == 0,
			"old save becomes beginner with 5 lives")
	await wait_idle()

	print("== Knockdown on the last life")
	await main._transition("test_hazards", "from_upper", false, false)
	game_state.lives = 1
	await place(player, Vector2(544, 300))
	await frames(60)
	check(game_state.game_over and player.is_knocked_down() and not player.controls_enabled,
			"last life lost by falling: Arnold lies on the ground")
	await create_timer(0.3 + main.GAME_OVER_SCRIPT.MENU_DELAY).timeout
	check(main.menu.visible and main.menu._over_box.visible, "game over screen opens after the fall")
	await create_timer(2.0).timeout
	check(player.is_knocked_down() and not player.controls_enabled, "Arnold stays down in game over")
	main.menu._on_mode_chosen("beginner")
	await wait_idle()
	await frames(5)
	check(not player.is_knocked_down() and player.controls_enabled and not game_state.game_over,
			"new game: Arnold stands again")


## Rolls the enemy slots of test_enemies (with rolling switched on) for an entry at x=150.
func roll_enemies() -> Array[String]:
	var r: Node = (load("res://scenes/rooms/test_enemies.tscn") as PackedScene).instantiate()
	r.all_enemies = false
	r.setup_enemies(Vector2(150, 640))
	var names: Array[String] = []
	for enemy in r.get_node("Enemies").get_children():
		names.append(str(enemy.name))
	r.free()
	return names


func test_enemies(player: CharacterBody2D) -> void:
	print("== Enemy roll (beginner)")
	var counts := {}
	var in_range := true
	var far_enough := true
	var stored := true
	for seed_value in 12:
		game_state.reset("beginner")
		game_state.rng.seed = seed_value
		var names := roll_enemies()
		counts[names.size()] = true
		in_range = in_range and names.size() >= 1 and names.size() <= 4
		far_enough = far_enough and not names.has("SpiderEntrance")
		var rolled: Array = game_state.enemy_rolls.get("test_enemies", []).duplicate()
		rolled.sort()
		names.sort()
		stored = stored and rolled == names
	check(in_range, "beginner: 1 to 4 enemies")
	check(far_enough, "no enemy next to the entrance")

	print("== Enemy tiers: harder modes add their own slots")
	var tier_of := {"Spider1": "beginner", "Spider2": "beginner", "Spider3": "advanced", "Spider4": "expert", "Spider5": "expert"}
	var tiers_ok := {"beginner": true, "advanced": true, "expert": true}
	for mode_id in tiers_ok:
		for seed_value in 12:
			game_state.reset(mode_id)
			game_state.rng.seed = seed_value
			var tiered: Node = (load("res://scenes/rooms/test_enemies.tscn") as PackedScene).instantiate()
			tiered.all_enemies = false
			for slot_name in tier_of:
				tiered.get_node("Enemies/" + slot_name).tier = tier_of[slot_name]
			tiered.setup_enemies(Vector2(150, 640))
			var got := {"beginner": 0, "advanced": 0, "expert": 0}
			for enemy in tiered.get_node("Enemies").get_children():
				got[tier_of.get(str(enemy.name), "beginner")] += 1
			tiered.free()
			var ok: bool
			match mode_id:
				"beginner": ok = got["beginner"] >= 1 and got["advanced"] == 0 and got["expert"] == 0
				"advanced": ok = got["beginner"] >= 1 and got["advanced"] == 1 and got["expert"] == 0
				_: ok = got["beginner"] == 2 and got["advanced"] == 1 and got["expert"] >= 1
			if not ok:
				tiers_ok[mode_id] = false
				print("    %s seed %d: %s" % [mode_id, seed_value, got])
	check(tiers_ok["beginner"], "beginner: only beginner slots")
	check(tiers_ok["advanced"], "advanced: beginner slots plus advanced slots, no expert slots")
	check(tiers_ok["expert"], "expert: beginner, advanced and expert slots")

	print("== Entry distance: spiders may hang closer than moving enemies")
	var room_script: Script = load("res://scripts/room.gd")
	var near_spider: Node = (load("res://scenes/spider.tscn") as PackedScene).instantiate()
	var near_walker: Node = (load("res://scenes/walker.tscn") as PackedScene).instantiate()
	near_spider.position = Vector2(160, 32)
	near_walker.position = Vector2(160, 640)
	check(room_script.slot_allowed(near_spider, 0.0), "a spider 160 px from the entry can be rolled")
	check(not room_script.slot_allowed(near_walker, 0.0), "a walker 160 px from the entry cannot")
	near_spider.position.x = 80
	check(not room_script.slot_allowed(near_spider, 0.0), "a spider right above the entry cannot")
	near_spider.free()
	near_walker.free()
	var cellar: Node = (load("res://scenes/rooms/palace_cellar.tscn") as PackedScene).instantiate()
	var cellar_spider: Node = cellar.get_node("Enemies/CellarSpider")
	check(room_script.slot_allowed(cellar_spider, cellar.get_node("Spawns/from_wine_cellar").position.x),
			"cellar: the spider can be rolled when coming from the wine cellar")
	check(room_script.slot_allowed(cellar_spider, cellar.get_node("Spawns/from_kitchen").position.x),
			"cellar: the spider can be rolled when coming from the kitchen")
	cellar.free()
	check(stored, "the roll is stored per room")
	check(counts.size() >= 3, "the number of enemies varies (%s)" % str(counts.keys()))

	game_state.reset("beginner")
	game_state.rng.seed = 3
	var first := roll_enemies()
	game_state.rng.seed = 99
	check(roll_enemies() == first, "entering again keeps the same enemies")
	var data: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset("beginner")
	check(game_state.enemy_rolls.is_empty(), "a new game clears the rolls")
	game_state.from_dict(data)
	check(roll_enemies() == first, "the roll survives saving and loading")

	print("== Friendly enemies in relaxed mode")
	game_state.reset("relaxed")
	check(not game_state.enemies_hurt() and game_state.enemy_ranges() == game_state.MODES["beginner"]["enemies"], "relaxed: friendly enemies, as many as beginner")
	await main._transition("test_enemies", "from_test_climb", false, false)
	check(main.room.get_node("Enemies").get_child_count() == 6, "relaxed: the test room has all its enemies")
	var relaxed_room: GDScript = main.room.get_script()
	check(relaxed_room._stale_relaxed_roll([]) and not relaxed_room._stale_relaxed_roll(["Walker1"]),
			"relaxed: an empty old roll is rolled again, a real one is kept")
	var rng_state: int = game_state.rng.state  # later tests rely on the rolls that follow
	game_state.enemy_rolls["palace_courtyard"] = []  # an old relaxed save: the room was empty
	await main._transition("palace_courtyard", "from_hall", false, false)
	check(main.room.get_node("Enemies").get_child_count() > 0 and not game_state.enemy_rolls["palace_courtyard"].is_empty(),
			"relaxed: a room visited in an old save gets its enemies")
	game_state.rng.state = rng_state
	game_state.reset("beginner")
	check(game_state.enemies_hurt() and not relaxed_room._stale_relaxed_roll([]), "beginner: enemies hurt, an empty roll stays empty")

	print("== Spider")
	game_state.reset("beginner")
	await main._transition("test_enemies", "from_test_climb", false, false)
	var enemies: Node = main.room.get_node("Enemies")
	check(enemies.get_child_count() == 6, "test room: all slots occupied")
	check(enemies.get_index() > main.room.get_node("Doors").get_index(), "enemies are drawn in front of doors")
	var phases := {}
	for enemy in enemies.get_children():
		phases[snappedf(enemy.phase, 0.01)] = true
	check(phases.size() == 6, "spiders get different start phases")
	var spider: Node = enemies.get_node("Spider3")
	var travel: float = spider.drop / spider.speed
	var lively_cycle: float = spider.cycle_time()
	spider.steady = true  # the old even speed: the timing below relies on it
	check(spider.cycle_time() == lively_cycle, "the cycle time is the same with and without changing speed")
	spider.phase = 0.0
	spider._time = 0.0
	check(spider.progress() == 0.0, "spider starts at the top")
	spider._time = spider.wait_top + travel + 0.1
	check(spider.progress() == 1.0, "after waiting and dropping it is at the bottom")

	print("== Spider speed changes")
	var spider_code: Script = spider.get_script()
	var profiles_ok := true
	var change_counts := {}
	var bad_profile := []
	for seed_value in 200:
		var profile: Array = spider_code.make_profile(seed_value, seed_value % 7)
		var sum := 0.0
		var moving := 0.0
		for k in profile.size():
			sum += profile[k][0]
			moving += profile[k][0] / profile[k][1]
			if k > 0 and profile[k][1] == profile[k - 1][1]:
				profiles_ok = false
		for section in profile:
			var real: float = section[1] * moving / 2.0
			if real < 0.5 - 0.001 or real > 1.6 + 0.001 or section[0] < 0.3 - 0.001:
				profiles_ok = false
		if profile.size() < 1 or profile.size() > 3 or absf(sum - 2.0) > 0.0001:
			profiles_ok = false
		if not profiles_ok and bad_profile.is_empty():
			bad_profile = profile
		change_counts[profile.size() - 1] = true
	check(profiles_ok, "200 profiles: 1 to 3 sections, path 2, neighbours differ, speed 0.5..1.6 %s" % [bad_profile])
	check(change_counts.size() == 3, "no change, one change and two changes all occur %s" % [change_counts.keys()])
	check(spider_code.make_profile(42, 3) == spider_code.make_profile(42, 3)
			and spider_code.path_at([[2.0, 1.0]], 0.25) == 0.5
			and absf(spider_code.time_share([[1.0, 0.6], [1.0, 1.5]], 1.0) - (1.0 / 0.6) / (1.0 / 0.6 + 1.0 / 1.5)) < 0.0001,
			"the same seed gives the same profile; path and time agree")
	var lively: Node = (load("res://scenes/spider.tscn") as PackedScene).instantiate()
	lively.phase = 0.0
	main.room.add_child(lively)
	var smooth := true
	var reached_top := false
	var reached_bottom := false
	var shapes := {}
	var last: float = lively.progress()
	var step := 1.0 / 60.0
	var limit: float = 1.6 * lively.speed * step / lively.drop + 0.0001
	for seed_value in 12:
		lively._seed = seed_value
		lively._profile_cycle = -1
		lively._time = 0.0
		last = lively.progress()
		var half_way := -1.0
		while lively._time < lively.cycle_time() * 3.0:
			lively._time += step
			var p: float = lively.progress()
			smooth = smooth and absf(p - last) <= limit
			reached_top = reached_top or p == 0.0
			reached_bottom = reached_bottom or p == 1.0
			if half_way < 0.0 and p >= 0.5:
				half_way = snappedf(lively._time, 0.05)
			last = p
		shapes[half_way] = true
	var again_seed: int = 5
	lively._seed = again_seed
	lively._profile_cycle = -1
	lively._time = 7.3
	var first_value: float = lively.progress()
	lively._profile_cycle = -1
	check(lively.progress() == first_value, "the same time and seed give the same position")
	check(smooth and reached_top and reached_bottom,
			"the spider moves without jumps, never faster than 1.6 x, and reaches the top and the bottom")
	check(shapes.size() > 3, "the speed differs from spider to spider (%d different timings)" % shapes.size())
	lively.queue_free()
	var phases_kept := {}
	for enemy in enemies.get_children():
		if enemy != spider:  # its phase was set to 0 above
			phases_kept[snappedf(enemy.phase, 0.01)] = true
	check(phases_kept.size() == 5, "several spiders keep their spread phases")

	print("== Spider look: cross, widow, cave")
	var spider_script: Script = spider.get_script()
	var spider_frames_ok := true
	for look in spider_script.VARIANTS:
		var list: Array = spider_script.frames_of(look)
		spider_frames_ok = spider_frames_ok and list.size() == 4
		for tex in list:
			spider_frames_ok = spider_frames_ok and tex.get_size() == Vector2(112, 100)
	check(spider_frames_ok, "all spider frames load (3 looks, 4 frames, 112 x 100 drawn at half size)")
	var room_looks := {}
	for enemy in enemies.get_children():
		room_looks[enemy._look] = true
	check(room_looks.size() >= 2 and spider_script.look_for("widow", "a", "b") == "widow"
			and spider_script.look_for("auto", "a", "b") == spider_script.look_for("auto", "a", "b"),
			"auto picks are stable and the spiders of a room differ %s" % [room_looks.keys()])
	check(spider_script.frame_for(0.0, 0.0) == 0 and spider_script.frame_for(0.125, 0.0) == 1
			and spider_script.frame_for(0.0, 1.0) == 3, "legs wriggle 8 frames per second, shifted by the phase")
	check(spider.TOP_OFFSET >= spider.ANCHOR.y, "at the top the picture does not poke into the ceiling")

	print("== Grace time after entering")
	check(player.is_invulnerable(), "player is protected right after entering")
	player.hit_by_enemy()
	check(game_state.lives == 5, "an enemy hit during the grace time costs nothing")
	await frames(70)
	check(not player.is_invulnerable(), "protection ends after the grace time")

	print("== Spider hit")
	await place(player, Vector2(880, 640))
	spider._time = spider.wait_top + travel + 0.05  # at the bottom, right above the player
	await frames(3)
	check(game_state.lives == 4, "touching the spider costs a life (%d)" % game_state.lives)
	check(player.is_invulnerable(), "player is protected after a hit")
	spider._time = spider.wait_top + travel + 0.05
	await frames(20)
	check(game_state.lives == 4, "no second hit while protected")
	await frames(80)
	spider._time = spider.wait_top + travel + 0.05
	await frames(3)
	check(game_state.lives == 3, "after the protection ends a hit counts again")
	await place(player, Vector2(150, 640))


## Teleports the player above a point and lets it fall; returns the lowest velocity.y seen (bounce < 0).
func drop_onto(player: CharacterBody2D, pos: Vector2, frame_count: int) -> float:
	player._stop_climb()
	player._arrival_frames = 0
	player.global_position = pos
	player.velocity = Vector2.ZERO
	player._fall_top = pos.y
	var lowest := 0.0
	for i in frame_count:
		await physics_frame
		lowest = minf(lowest, player.velocity.y)
	return lowest


func test_stomp(player: CharacterBody2D) -> void:
	print("== Walkers and flyers")
	game_state.reset("beginner")
	await main._transition("test_stomp", "from_enemies", false, false)
	var enemies: Node = main.room.get_node("Enemies")
	check(enemies.get_child_count() == 4, "stomp room: all slots occupied")
	var ledge_walker: Node2D = enemies.get_node("WalkerLedge")
	var floor_walker: Node2D = enemies.get_node("WalkerFloor")
	var min_x := 9999.0
	var max_x := -9999.0
	var floor_min := 9999.0
	var floor_max := -9999.0
	for i in 600:  # 10 s
		await physics_frame
		min_x = minf(min_x, ledge_walker.global_position.x)
		max_x = maxf(max_x, ledge_walker.global_position.x)
		floor_min = minf(floor_min, floor_walker.global_position.x)
		floor_max = maxf(floor_max, floor_walker.global_position.x)
	check(absf(ledge_walker.global_position.y - 480.0) < 1.0 and min_x >= 480.0 and max_x <= 800.0
			and max_x - min_x > 200.0,
			"walker turns at the ledge edges and stays up there (%.0f..%.0f)" % [min_x, max_x])
	check(floor_min >= 864.0 and floor_max <= 1248.0 and floor_max - floor_min > 300.0,
			"walker turns at walls (%.0f..%.0f)" % [floor_min, floor_max])

	print("== Walker look: frog and toad")
	var walker_script: Script = ledge_walker.get_script()
	var looks_ok := true
	for look in walker_script.VARIANTS:
		for tex in walker_script.frames_of(look):
			looks_ok = looks_ok and tex is Texture2D and tex.get_size() == Vector2(43, 36)
	check(looks_ok, "all walker frames load (frog, toad, 4 frames, 43 x 36)")
	check(walker_script.look_for("toad", "x", "y") == "toad", "an explicit variant is kept")
	var picks := {}
	var stable := true
	for i in 20:
		var pick: String = walker_script.look_for("auto", "test_enemies", "Walker%d" % i)
		stable = stable and pick == walker_script.look_for("auto", "test_enemies", "Walker%d" % i)
		picks[pick] = true
	check(stable and picks.size() == 2, "auto picks are stable and both looks occur")
	check(ledge_walker._look in walker_script.VARIANTS, "a walker in a room has a look (%s)" % ledge_walker._look)
	check(walker_script.frame_for(0.0) == 0 and walker_script.frame_for(8.0) == 1
			and walker_script.frame_for(31.9) == 3 and walker_script.frame_for(32.0) == 0,
			"one frame per 8 px walked, 4 frames")
	check(ledge_walker._walked > 100.0, "the walked distance drives the legs (%.0f px)" % ledge_walker._walked)

	var flyer: Node2D = enemies.get_node("FlyerV")
	var leg: float = flyer.travel.length() / flyer.speed
	var saved_phase: float = flyer.phase
	flyer.phase = 0.0
	check(flyer.offset_at(0.0) == Vector2.ZERO, "flyer starts at its start point")
	check(flyer.offset_at(leg).distance_to(flyer.travel) < 0.5, "flyer reaches the end of its path")
	check(flyer.offset_at(leg + flyer.wait * 0.5).distance_to(flyer.travel) < 0.5, "flyer waits at the end")
	check(flyer.offset_at(leg + flyer.wait + leg * 0.5).distance_to(flyer.travel * 0.5) < 0.5,
			"flyer flies back")
	check(flyer.offset_at(flyer.cycle_time() + 0.1).distance_to(flyer.offset_at(0.1)) < 0.5,
			"flyer repeats its path")
	flyer.phase = saved_phase

	print("== Flyer look: two moths and a hornet")
	var flyer_script: Script = flyer.get_script()
	var flyer_frames_ok := true
	for look in flyer_script.VARIANTS:
		var list: Array = flyer_script.frames_of(look)
		flyer_frames_ok = flyer_frames_ok and list.size() == 4
		for tex in list:
			flyer_frames_ok = flyer_frames_ok and tex.get_size() == Vector2(96, 88)
	check(flyer_frames_ok, "all flyer frames load (3 looks, 4 frames, 96 x 88 drawn at half size)")
	var flyer_picks := {}
	for i in 30:
		flyer_picks[flyer_script.look_for("auto", "test_stomp", "Flyer%d" % i)] = true
	check(flyer_picks.size() == 3 and flyer_script.look_for("auto", "a", "b") == flyer_script.look_for("auto", "a", "b")
			and flyer_script.look_for("hornet", "a", "b") == "hornet", "auto picks are stable, all three looks occur")
	check(flyer_script.frame_for("moth_cave", 0.0, 0.0) == 0 and flyer_script.frame_for("moth_cave", 0.15, 0.0) == 1
			and flyer_script.frame_for("hornet", 0.15, 0.0) == 2 and flyer_script.frame_for("moth_cave", -0.05, 0.0) == 3,
			"wing frames: 10 per second, the hornet faster, also with the clock going back")
	var look_flyers: Array[Node2D] = []
	for look in flyer_script.VARIANTS:
		var f: Node2D = (load("res://scenes/flyer.tscn") as PackedScene).instantiate()
		f.variant = look
		f.position = Vector2(200 + 120 * look_flyers.size(), 200)
		f.travel = Vector2(64, 0)
		main.room.add_child(f)
		look_flyers.append(f)
	await frames(10)
	check(look_flyers.all(func(f: Node2D) -> bool: return f._facing == 1.0), "flyers face where they fly")
	look_flyers[2].scare(0.5)
	await frames(5)
	check(look_flyers[2]._facing == -1.0, "a scared hornet flies back and turns around")
	look_flyers[0]._defeat()
	await frames(5)
	check(look_flyers[0].is_defeated(), "a moth can be defeated (frozen frame, squashed)")
	await frames(30)
	for f in look_flyers:
		if is_instance_valid(f):
			f.queue_free()

	print("== Walker speeds")
	var speed_a: float = ledge_walker.speed
	var speed_b: float = floor_walker.speed
	check(speed_a >= ledge_walker.speed_min and speed_a <= ledge_walker.speed_max
			and speed_b >= floor_walker.speed_min and speed_b <= floor_walker.speed_max,
			"walker speeds are rolled within their range (%.1f, %.1f)" % [speed_a, speed_b])
	check(game_state.enemy_speeds.get("test_stomp/WalkerLedge") == speed_a, "the speed is stored")
	var speeds_differ := false
	for seed_value in 6:
		game_state.enemy_speeds.clear()
		game_state.rng.seed = seed_value
		main.room.setup_enemies(Vector2(150, 640))
		speeds_differ = speeds_differ or absf(ledge_walker.speed - speed_a) > 1.0
	game_state.enemy_speeds = {"test_stomp/WalkerLedge": speed_a, "test_stomp/WalkerFloor": speed_b}
	main.room.setup_enemies(Vector2(150, 640))
	check(speeds_differ, "other rolls give other speeds")
	check(ledge_walker.speed == speed_a and floor_walker.speed == speed_b, "a stored speed is kept")

	print("== Stomping")
	check(player.is_stomp(true, 640.0, 640.0) and player.is_stomp(true, 620.0, 640.0),
			"falling onto an enemy is a stomp, also low at its side")
	check(not player.is_stomp(false, 600.0, 640.0), "jumping up into an enemy is no stomp")
	check(not player.is_stomp(true, 660.0, 640.0), "falling past below an enemy is no stomp")
	await frames(70)  # grace time is over
	floor_walker.speed = 0.0
	var coins_before: int = game_state.coins
	var w_pos := floor_walker.global_position
	# The hard case: diagonally from the side, touching the walker low at its edge.
	Input.action_press("move_right")
	# A real fall: first in the air (otherwise the floor snap of the ramps pulls him down the
	# 12 px at once), then low at the walker's side, falling.
	await drop_onto(player, w_pos + Vector2(-30, -80), 2)
	player.global_position = w_pos + Vector2(-30, -12)
	player.velocity.y = 200.0
	await physics_frame
	var bounce: float = player.velocity.y
	var guard := 0
	while not floor_walker.is_defeated() and guard < 40:
		await physics_frame
		guard += 1
	Input.action_release("move_right")
	await frames(3)
	bounce = minf(bounce, player.velocity.y)
	check(bounce < -200.0, "falling diagonally onto a walker's side bounces Arnold up (%.0f)" % bounce)
	check(not is_instance_valid(floor_walker) or floor_walker.is_defeated(), "walker is defeated")
	check(game_state.lives == 5, "stomping costs no life")
	check(game_state.is_enemy_defeated("test_stomp/WalkerFloor"), "defeat is stored in the game state")
	var drop_coin: Node2D = main.room.get_node_or_null("WalkerFloorCoin")
	check(drop_coin != null and drop_coin.is_dropping() and game_state.coins == coins_before,
			"a coin pops out of the walker and is not taken right away")
	var landed_y := 0.0
	for i in 60:
		await physics_frame
		if drop_coin.is_dropping():
			continue
		landed_y = drop_coin.global_position.y
		break
	check(absf(landed_y - (640.0 - main.room.COIN_REST_HEIGHT)) < 0.5, "the coin lands on the ground (y=%.0f)" % landed_y)
	check(game_state.enemy_coin_position("test_stomp/WalkerFloor").y == landed_y, "the landing spot is stored")
	if is_instance_valid(drop_coin) and not drop_coin.is_queued_for_deletion():
		await place(player, drop_coin.global_position + Vector2(0, 14))
	await frames(2)
	check(game_state.coins == coins_before + 1, "Arnold picks up the landed coin")

	print("== Touching from the side")
	ledge_walker.speed = 0.0
	await place(player, ledge_walker.global_position + Vector2(-20, 0))
	check(game_state.lives == 4, "touching a walker from the side costs a life (%d)" % game_state.lives)
	check(not ledge_walker.is_defeated(), "the walker survives a side touch")

	print("== Stomping a flyer (also while protected)")
	flyer.travel = Vector2.ZERO  # keep it still at its start
	check(player.is_invulnerable(), "player is protected after the hit")
	bounce = await drop_onto(player, flyer.global_position + Vector2(0, -50), 30)
	check(bounce < -200.0 and (not is_instance_valid(flyer) or flyer.is_defeated()), "flyer is defeated")
	check(game_state.lives == 4, "no life lost")

	print("== Defeated enemies stay defeated")
	game_state.defeat_enemy("test_stomp/WalkerLedge", Vector2(600, 456))  # coin not taken yet
	var data: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	await main._transition("test_stomp", "from_enemies", false, false)
	enemies = main.room.get_node("Enemies")
	check(enemies.get_child_count() == 1 and enemies.has_node("FlyerH"), "only the undefeated flyer is back")
	var coin: Node2D = main.room.get_node_or_null("WalkerLedgeCoin")
	check(coin != null and coin.global_position.distance_to(Vector2(600, 456)) < 0.5,
			"a coin that was not taken lies where the enemy was defeated")
	var taken: Node = main.room.get_node_or_null("WalkerFloorCoin")
	check(taken == null or taken.is_queued_for_deletion(), "a taken coin does not come back")
	game_state.reset("beginner")
	game_state.from_dict(data)
	check(game_state.is_enemy_defeated("test_stomp/WalkerFloor") and game_state.is_enemy_defeated("test_stomp/FlyerV")
			and game_state.enemy_coin_position("test_stomp/WalkerLedge") == Vector2(600, 456),
			"defeated enemies survive saving and loading")
	game_state.reset("beginner")
	check(game_state.defeated_enemies.is_empty(), "a new game brings the enemies back")

	print("== Friendly walkers and flyers in relaxed mode")
	var lines: Array = player.bump_lines()
	var distinct := {}
	var de_text := FileAccess.get_file_as_string("res://translations/de.po")
	var lines_translated := true
	for line in lines:
		distinct[line] = true
		lines_translated = lines_translated and de_text.contains('msgid "%s"' % line)
	check(lines.size() == 5 and distinct.size() == 5 and lines_translated, "five different bump lines, all in de.po")
	check(player.bump_direction(100.0, 120.0, 1) == -1.0 and player.bump_direction(100.0, 80.0, -1) == 1.0
			and player.bump_direction(100.0, NAN, 1) == -1.0, "a bump pushes away from the enemy, unknown: backwards")
	game_state.reset("relaxed")
	game_state.armor_hits = 3
	game_state.armor_max = 5
	await main._transition("test_stomp", "from_enemies", false, false)
	enemies = main.room.get_node("Enemies")
	check(enemies.get_child_count() == 4, "relaxed: the stomp room has its enemies")
	var hurts := [0]
	var count_hurts := func(_reset: bool, _cause: String) -> void: hurts[0] += 1
	game_state.player_hurt.connect(count_hurts)
	await frames(70)  # entry grace is over (it does not matter for bumps, but for a fair test)
	var calm: Node2D = enemies.get_node("WalkerFloor")
	enemies.get_node("WalkerLedge").speed = 0.0  # stays in the middle of the ledge
	calm.speed = 0.0
	await place(player, calm.global_position + Vector2(-20, 0))
	await frames(15)
	check(player.global_position.x < calm.global_position.x - 45.0,
			"touching a walker from the left pushes Arnold left (x=%.0f)" % player.global_position.x)
	check(hurts[0] == 0 and game_state.lives == -1 and game_state.armor_hits == 3, "a friendly touch costs nothing")
	check(player._bubble != null and player._bubble.visible and lines.has(player._bubble.text), "Arnold apologises")
	var first_line: int = player._bump_line
	player.hit_by_enemy(false, player.global_position.x + 10.0)
	check(player._bump_line == first_line and not player.is_bumped(), "no second bump within the cooldown")
	await frames(80)
	await place(player, calm.global_position + Vector2(20, 0))
	await frames(15)
	check(player.global_position.x > calm.global_position.x + 45.0,
			"touching a walker from the right pushes Arnold right (x=%.0f)" % player.global_position.x)
	check(player._bump_line == (first_line + 1) % lines.size() and player._bubble.text != lines[first_line],
			"after the cooldown the next line, never the same twice")
	await frames(80)
	player.hit_by_enemy(true, player.global_position.x - 10.0)  # what a spider does
	check(hurts[0] == 0 and game_state.armor_hits == 3, "a friendly spider breaks no armor and costs no life")
	await frames(80)
	await place(player, Vector2(790, 480))  # right end of the ledge, the floor is far below
	player.hit_by_enemy(false, 770.0)
	await frames(10)
	check(not player.is_bumped() and absf(player.global_position.x - 790.0) < 2.0 and player.is_on_floor(),
			"a bump never pushes Arnold off a ledge (x=%.0f)" % player.global_position.x)
	game_state.player_hurt.disconnect(count_hurts)
	await frames(80)
	var calm_flyer: Node2D = enemies.get_node("FlyerH")
	calm_flyer.travel = Vector2.ZERO
	var friendly_bounce: float = await drop_onto(player, calm_flyer.global_position + Vector2(0, -50), 30)
	check(friendly_bounce < -200.0 and (not is_instance_valid(calm_flyer) or calm_flyer.is_defeated()),
			"relaxed: stomping still defeats a flyer")
	game_state.reset("beginner")


## An enemy hit that ignores the protection time (for counting armor hits).
func enemy_hit(player: CharacterBody2D, heavy: bool) -> void:
	player._invulnerable = 0.0
	player.hit_by_enemy(heavy)


func test_armor(player: CharacterBody2D) -> void:
	print("== Armor: putting it on")
	game_state.reset("beginner")
	await main._transition("test_stomp", "from_enemies", false, false)
	await frames(70)
	await place(player, Vector2(220, 640))
	check(game_state.has_armor() and game_state.armor_hits == 5 and game_state.armor_percent() == 100,
			"picking up the armor: 5 of 5 hits")
	var pickup: Node = main.room.get_node_or_null("Items/Armor")
	check(pickup == null or pickup.is_queued_for_deletion(), "the armor is gone from the room")
	check(game_state.is_collected("test_stomp/Armor"), "the armor is stored as taken")
	await frames(2)
	check(stats_text().contains("Armor 100%"), "HUD shows the armor ('%s')" % stats_text())
	var visual: Node = player.get_node("Visual")
	var body_sprite: Sprite2D = visual.joints["body"].get_child(0)
	check(visual.armored and body_sprite.texture == visual.PART_TEXTURES_ARMOR["body"]
			and visual.modulate == Color.WHITE, "Arnold wears the armor pictures (no tint)")
	var shown: String = visual.current
	visual._show("climb_b")
	visual.set_armored(false)
	check(visual.current == "climb_b" and visual._sprite.texture == visual.TEXTURES["climb_b"],
			"taking it off swaps the climbing picture too, the frame stays")
	visual.set_armored(true)
	check(visual.current == "climb_b" and visual._sprite.texture == visual.TEXTURES_ARMOR["climb_b"], "and back")
	visual._show(shown)

	print("== Armor: light hits wear it down")
	var lives: int = game_state.lives
	await enemy_hit(player, false)
	check(game_state.armor_hits == 4 and game_state.armor_percent() == 80 and game_state.lives == lives,
			"a walker/flyer hit takes 20 %, no life")
	check(player.is_invulnerable(), "short protection after an armor hit")
	for i in 4:
		await enemy_hit(player, false)
	check(not game_state.has_armor() and game_state.lives == lives, "after 5 hits the armor is used up")
	await frames(2)
	check(not stats_text().contains("Armor"), "HUD no longer shows the armor")
	check(not visual.armored and body_sprite.texture == visual.PART_TEXTURES["body"], "Arnold is back in his jacket")
	await enemy_hit(player, false)
	check(game_state.lives == lives - 1, "without armor a hit costs a life again")

	print("== Armor: a spider breaks it")
	game_state.put_on_armor(5)
	lives = game_state.lives
	await enemy_hit(player, true)
	check(not game_state.has_armor() and game_state.lives == lives, "spider: armor gone, life kept")

	print("== Armor: hazards and falls break it")
	await main._transition("test_hazards", "from_upper", false, false)
	var safe := Vector2(150, 640)
	await place(player, safe)
	await frames(20)
	game_state.put_on_armor(5)
	lives = game_state.lives
	await place(player, Vector2(384, 680))  # inside the pit
	await settle()
	check(not game_state.has_armor() and game_state.lives == lives
			and player.global_position.distance_to(safe) < 2.0,
			"pit: armor gone, life kept, back at the safe position")
	game_state.put_on_armor(5)
	await place(player, Vector2(544, 300))  # 340 px above the floor
	await frames(60)
	check(not game_state.has_armor() and game_state.lives == lives and not player.is_knocked_down()
			and player.controls_enabled, "long fall: armor gone, life kept, no knockdown")

	print("== Armor: a second armor")
	game_state.put_on_armor(5)
	await place(player, Vector2(150, 320))  # on the high ledge, at the armor
	await frames(5)
	check(main.room.get_node_or_null("Items/Armor") != null and not game_state.is_collected("test_hazards/Armor"),
			"with an intact armor the new one stays where it is")
	game_state.wear_armor()
	await frames(5)
	check(game_state.armor_hits == 5 and game_state.is_collected("test_hazards/Armor"),
			"with a damaged armor Arnold takes the new one (full again)")
	await place(player, safe)

	print("== Armor: saving and loading")
	game_state.wear_armor()
	var data: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset("beginner")
	check(not game_state.has_armor(), "a new game has no armor")
	game_state.from_dict(data)
	check(game_state.armor_hits == 4 and game_state.armor_max == 5, "the armor survives saving and loading")
	game_state.from_dict({"mode": "beginner"})
	check(not game_state.has_armor(), "an old save has no armor")

	print("== Armor: relaxed mode")
	game_state.reset("relaxed")
	await main._transition("test_hazards", "from_upper", false, false)
	await place(player, safe)
	await frames(20)
	game_state.put_on_armor(5)
	await place(player, Vector2(384, 680))
	await settle()
	check(game_state.armor_hits == 5, "relaxed: the armor never wears")


func test_mechanics(player: CharacterBody2D) -> void:
	print("== Levers and gates")
	game_state.reset("relaxed")  # falling into the pit only resets the player here
	await main._transition("test_mechanics", "from_hazards", false, false)
	var mech: Node = main.room.get_node("Mechanics")
	var lever_a: Node = mech.get_node("LeverA")
	var gate_a: Node = mech.get_node("GateA")
	var lever_b: Node = mech.get_node("LeverB")
	var bridge: Node = mech.get_node("Drawbridge")
	var lever_c: Node = mech.get_node("LeverC")
	var gate_c: Node = mech.get_node("GateC")
	var gate_d: Node = mech.get_node("GateD")
	check(gate_a.is_closed() and not bridge.is_down(), "new game: gate closed, drawbridge up")
	await place(player, Vector2(330, 640))
	await hold("move_right", 40)
	check(player.global_position.x < 384.0, "a closed gate blocks the way (x=%.0f)" % player.global_position.x)
	await place(player, Vector2(250, 640))
	await tap("interact")
	check(game_state.is_switch_on("test_mechanics/LeverA"), "E at the lever switches it on")
	await frames(5)
	check(gate_a.is_open(), "the gate opens")
	await place(player, Vector2(330, 640))
	await hold("move_right", 40)
	check(player.global_position.x > 420.0, "Arnold walks through the open gate (x=%.0f)" % player.global_position.x)

	print("== A closing gate waits for Arnold")
	await place(player, Vector2(400, 640))  # right below the gate
	lever_a.pull()
	await frames(20)
	check(not gate_a.is_closed(), "the gate does not close on Arnold")
	await place(player, Vector2(330, 640))
	await frames(40)
	check(gate_a.is_closed(), "it closes once he has stepped away")
	lever_a.pull()
	await frames(5)
	check(gate_a.is_open(), "pulling again opens it again")

	print("== Drawbridge")
	await place(player, Vector2(460, 640))
	await frames(20)  # safe position next to the pit
	await place(player, Vector2(600, 600))
	await frames(30)
	await settle()
	check(player.global_position.x < 512.0, "with the bridge up Arnold falls into the pit (x=%.0f)" % player.global_position.x)
	lever_b.pull()
	await frames(5)
	check(not bridge.is_down(), "the bridge is not walkable while it comes down")
	await frames(60)
	check(bridge.is_down(), "the drawbridge is down")
	await place(player, Vector2(600, 630))
	await frames(10)
	check(player.is_on_floor() and absf(player.global_position.y - 640.0) < 1.0, "Arnold stands on the bridge")
	# Regression: walking over the bridge must never touch the pit below (it lies right at its top).
	game_state.mode = "beginner"
	game_state.lives = 5
	for start_x in [470.0, 750.0]:
		await place(player, Vector2(start_x, 640))
		await frames(20)
		await hold("move_right" if start_x < 600.0 else "move_left", 80)
		await frames(10)
	check(game_state.lives == 5 and not main._changing, "walking across the bridge both ways is safe (lives %d)" % game_state.lives)
	game_state.mode = "relaxed"
	game_state.lives = -1
	await place(player, Vector2(600, 640))
	await frames(10)
	lever_b.pull()
	await frames(5)
	check(not bridge.is_down() and not player.is_on_floor(), "raising the bridge lets Arnold fall")
	await settle()
	lever_b.pull()
	await frames(60)

	print("== One-way lever")
	check(gate_d.is_open() and gate_c.is_closed(), "gate D open, gate C closed")
	lever_c.pull()
	await frames(40)
	check(gate_c.is_open() and gate_d.is_closed(), "lever C opens one gate and closes the other")
	lever_c.pull()
	check(game_state.is_switch_on("test_mechanics/LeverC"), "a one-way lever stays on")
	await place(player, Vector2(1180, 640))
	await tap("move_down")
	await wait_idle()
	check(main.room.room_id == "test_stomp", "behind gate C the stairs lead down to test_stomp (no dead end)")
	await place(player, Vector2(1180, 640))
	await tap("move_up")
	await wait_idle()
	check(main.room.room_id == "test_mechanics" and absf(player.global_position.x - 1180.0) < 2.0,
			"and back up into test_mechanics")

	print("== Lever states are kept")
	await main._transition("test_mechanics", "from_hazards", false, false)
	mech = main.room.get_node("Mechanics")
	check(mech.get_node("GateA").is_open() and mech.get_node("GateA")._open_amount == 1.0
			and mech.get_node("Drawbridge").is_down() and mech.get_node("GateC").is_open()
			and mech.get_node("GateD").is_closed(), "after a room change all states are back, without animation")
	var data: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset("relaxed")
	check(game_state.switches.is_empty(), "a new game resets all levers")
	game_state.from_dict(data)
	check(game_state.is_switch_on("test_mechanics/LeverA") and game_state.is_switch_on("test_mechanics/LeverB"),
			"lever states survive saving and loading")
	game_state.from_dict({"mode": "beginner"})
	check(game_state.switches.is_empty(), "an old save has all levers off")

	print("== Lever in another room")
	game_state.set_switch("room_02/CellarLever", true)
	var gate: Node = (load("res://scenes/gate.tscn") as PackedScene).instantiate()
	gate.lever = "room_02/CellarLever"
	gate.position = Vector2(600, 300)
	main.room.add_child(gate)
	await frames(2)
	check(gate.is_open(), "a gate can listen to a lever in another room")
	game_state.set_switch("room_02/CellarLever", false)
	await frames(40)
	check(gate.is_closed(), "and follows it")
	gate.queue_free()


func test_visual(player: CharacterBody2D) -> void:
	print("== Arnold visual")
	var pv: GDScript = load("res://scripts/player_visual.gd")
	var armor_ok := true
	for name in pv.TEXTURES:
		var tex: Texture2D = pv.TEXTURES_ARMOR.get(name)
		armor_ok = armor_ok and tex != null and tex.get_size() == pv.TEXTURES[name].get_size()
	for name in pv.PART_TEXTURES:
		var tex: Texture2D = pv.PART_TEXTURES_ARMOR.get(name)
		armor_ok = armor_ok and tex != null and tex.get_size() == Vector2(621, 1226)
	check(armor_ok and pv.TEXTURES_ARMOR["climb_a"].get_size() == Vector2(641, 1196)
			and pv.TEXTURES_ARMOR["rope_hang"].get_size() == Vector2(501, 1236),
			"every picture has an armor twin of the same size")
	for name in ["climb_a", "climb_b", "rope_hang", "rope_bent", "rope_bent_tuck", "rope_pull"]:
		var tex: Texture2D = pv.TEXTURES.get(name)
		check(tex != null and tex.get_height() > 1000, "texture '%s' loads" % name)
	for name in ["leg_far", "leg_near", "body", "arm"]:
		var tex: Texture2D = pv.PART_TEXTURES.get(name)
		check(tex != null and tex.get_size() == Vector2(621, 1226), "part '%s' loads" % name)
	var p0: Dictionary = pv.walk_pose(0.0)
	check(is_zero_approx(p0["leg_near"]) and is_zero_approx(p0["arm"]) and is_zero_approx(p0["lift"]),
			"walk pose at phase 0 is the rest pose")
	var p1: Dictionary = pv.walk_pose(PI / 2.0)
	check(is_equal_approx(p1["leg_near"], pv.WALK_LEG_DEGREES) and is_equal_approx(p1["leg_far"], -pv.WALK_LEG_DEGREES)
			and is_equal_approx(p1["arm"], -pv.WALK_ARM_DEGREES) and is_equal_approx(p1["lift"], pv.WALK_LIFT),
			"quarter phase: near leg forward, far leg and arm back, body up")
	var p2: Dictionary = pv.walk_pose(PI * 1.5)
	check(is_equal_approx(p2["leg_near"], -pv.WALK_LEG_DEGREES) and is_equal_approx(p2["lift"], pv.WALK_LIFT),
			"three quarters: near leg back, body up again")
	check(pv.frame_for("", 0.0, false) == "side" and pv.frame_for("", 123.0, true) == "side",
			"not climbing: side view")
	var ladder := [pv.frame_for("ladder", 0.0, true), pv.frame_for("ladder", 13.9, true),
			pv.frame_for("ladder", 14.0, true), pv.frame_for("ladder", 28.0, true)]
	check(ladder == ["climb_a", "climb_a", "climb_b", "climb_a"], "ladder alternates every 14 px %s" % [ladder])
	check(pv.frame_for("ladder", 14.0, false) == "climb_b", "ladder: standing still keeps the last picture")
	var up: Array = []
	var down: Array = []
	for i in 5:
		up.append(pv.frame_for("rope", i * 10.0 + 1.0, true))
		down.append(pv.frame_for("rope", -i * 10.0 - 1.0, true))
	check(up == ["rope_hang", "rope_bent", "rope_bent_tuck", "rope_pull", "rope_hang"],
			"rope cycle upwards %s" % [up])
	check(down == ["rope_pull", "rope_bent_tuck", "rope_bent", "rope_hang", "rope_pull"],
			"rope cycle runs backwards downwards %s" % [down])
	check(pv.frame_for("rope", 25.0, false) == "rope_hang", "rope: standing still shows rope_hang")

	var states := [pv.jump_state(false, -400.0, 0.0), pv.jump_state(false, 50.0, 0.0),
			pv.jump_state(false, 400.0, 0.0), pv.jump_state(true, 0.0, 0.05), pv.jump_state(true, 0.0, 0.0)]
	check(states == ["rise", "apex", "fall", "land", ""], "jump state from velocity and ground %s" % [states])
	var rise: Dictionary = pv.jump_pose("rise")
	var land: Dictionary = pv.jump_pose("land")
	check(rise["arm"] < -90.0 and rise["bsy"] > 1.0 and land["lsy"] < 1.0 and land["bsy"] < 1.0,
			"rise stretches with the arm up, land squashes")
	check(pv.jump_pose("")["bsy"] == 1.0 and pv.jump_pose("")["arm"] == 0.0, "no jump pose on the ground")
	check(is_equal_approx(pv.land_body_sy(0.0, 224.0), pv.LAND_BODY_SY_SMALL)
			and is_equal_approx(pv.land_body_sy(500.0, 224.0), pv.LAND_BODY_SY_HARD)
			and pv.land_body_sy(112.0, 224.0) < pv.LAND_BODY_SY_SMALL,
			"landing squashes harder after higher falls")

	var k0: Dictionary = pv.knockdown_pose(0.0, false)
	var k1: Dictionary = pv.knockdown_pose(pv.KNOCKDOWN_FALL_TIME, false)
	var k2: Dictionary = pv.knockdown_pose(0.5, false)
	var k3: Dictionary = pv.knockdown_pose(pv.knockdown_total(), false)
	check(k0["angle"] == 0.0 and not k0["stars"] and not k0["done"], "knockdown starts upright")
	check(is_equal_approx(k1["angle"], -90.0) and k1["stars"], "after tipping over: on the back, stars")
	check(is_equal_approx(k2["angle"], -90.0) and k2["stars"] and k2["arm"] < -90.0, "lying at 0.5 s, arm up")
	check(is_zero_approx(k3["angle"]) and not k3["stars"] and k3["done"], "standing again at the end")
	var mid: Dictionary = pv.knockdown_pose(pv.KNOCKDOWN_FALL_TIME + pv.KNOCKDOWN_LIE_TIME + 0.1, false)
	check(mid["angle"] > -90.0 and mid["angle"] < 0.0 and not mid["stars"], "getting up in between")
	var forever: Dictionary = pv.knockdown_pose(30.0, true)
	check(is_equal_approx(forever["angle"], -90.0) and forever["stars"] and not forever["done"],
			"game over: stays down with stars")
	check(pv.knockdown_pose(0.05, false)["hop"] > 5.0, "small hop while tipping over")
	check(pv.knockdown_pose(pv.KNOCKDOWN_FALL_TIME * 0.25, false)["angle"] < -30.0,
			"tips over right away, no standing still first")

	var visual: Node2D = player.get_node("Visual")
	await main._transition("test_climb", "start", false, false)
	await place(player, Vector2(200, 640))
	await hold("move_left", 5)
	await frames(2)
	check(visual.current == "side" and visual.scale.x < 0.0, "walking left: side view, mirrored")
	Input.action_press("move_right")
	var max_leg := 0.0
	for i in 30:
		await physics_frame
		max_leg = maxf(max_leg, absf(visual.joints["leg_near"].rotation_degrees))
	Input.action_release("move_right")
	check(visual.current == "side" and visual.scale.x > 0.0, "walking right: side view, not mirrored")
	check(max_leg > 10.0, "legs swing while walking (%.0f degrees)" % max_leg)
	await frames(30)
	check(absf(visual.joints["leg_near"].rotation_degrees) < 0.5 and absf(visual.joints["arm"].rotation_degrees) < 0.5,
			"standing still returns to the rest pose")
	Input.action_press("jump")
	await frames(4)
	check(visual.jump_kind == "rise" and visual.joints["arm"].rotation_degrees < -40.0,
			"jumping: rise pose, arm goes up (%s)" % visual.jump_kind)
	var seen_land := false
	for i in 90:
		await physics_frame
		if visual.jump_kind == "land":
			seen_land = true
			break
	Input.action_release("jump")
	check(seen_land and player.is_on_floor(), "landing shows the squash")
	check(visual.joints["leg_near"].scale.y < 1.0 and visual.joints["body"].position.y > pv.HIP.y,
			"squash: legs shorter, body moves down")
	await frames(30)
	check(visual.jump_kind == "" and absf(visual.joints["body"].scale.y - 1.0) < 0.01,
			"after landing back to normal size")
	await place(player, Vector2(304, 640))
	await hold("move_up", 30)
	check(player.is_climbing() and visual.current.begins_with("climb_"), "ladder shows a climbing picture")
	var first: String = visual.current
	Input.action_press("move_up")
	var changed := false
	for i in 20:
		await physics_frame
		changed = changed or visual.current != first
	Input.action_release("move_up")
	check(changed, "ladder picture changes while climbing")
	await place(player, Vector2(950, 300))
	Input.action_press("move_right")
	var guard := 0
	while not player.is_climbing() and guard < 30:
		await physics_frame
		guard += 1
	Input.action_release("move_right")
	await frames(3)
	check(player.is_climbing() and visual.current == "rope_hang", "rope: hanging still shows rope_hang")
	check(absf(visual.position.y + player.ROPE_HANG) < 0.1, "rope picture hangs from the hands")
	await hold("move_up", 10)
	check(visual.current.begins_with("rope_"), "rope shows a rope pose while climbing (%s)" % visual.current)
	player._stop_climb()
	await frames(60)


func test_map(_player: CharacterBody2D) -> void:
	var map: CanvasLayer = main.get_node("Map")
	var script: Script = map.get_script()

	print("== Map: every room has its own cell")
	var used := {}
	var unique := true
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() != "tscn":
			continue
		var info: Dictionary = map.read_room(file.get_basename())
		var key := "%s %s" % [info["building"], info["cell"]]
		if used.has(key):
			unique = false
			print("        %s and %s share %s" % [used[key], file.get_basename(), key])
		used[key] = file.get_basename()
	check(unique, "no two rooms of a building share a cell")
	var numbers := {}
	var numbers_ok := true
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() == "tscn":
			var info: Dictionary = map.read_room(file.get_basename())
			var key := "%s %d" % [info["building"], info["number"]]
			if info["number"] <= 0 or numbers.has(key):
				numbers_ok = false
				print("        room number %s of %s is missing or used twice" % [key, file.get_basename()])
			numbers[key] = true
			if not game_state.BUILDINGS.has(info["building"]):
				numbers_ok = false
				print("        %s belongs to the unknown building '%s'" % [file.get_basename(), info["building"]])
			if info["building"] == "test" and info["number"] < 90:
				numbers_ok = false
				print("        test room %s has number %d (test rooms from 90 on)" % [file.get_basename(), info["number"]])
	check(numbers_ok, "every room belongs to a known building and has its own dev number there")

	# The building list counts rooms from the scene data alone (no room is built); same result.
	var full_counts := {}
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() == "tscn":
			var b: String = map.read_room(file.get_basename())["building"]
			full_counts[b] = full_counts.get(b, 0) + 1
	check(map.room_counts() == full_counts, "room_counts() from the scene data matches the built rooms %s" % [full_counts])
	check(map.scene_building(PackedScene.new()) == "town_palace", "a scene without a building value belongs to the default building")
	check(map._pending.is_empty() and map._scenes.size() == full_counts.values().reduce(func(x: int, y: int) -> int: return x + y),
			"every room scene came from the background load or was loaded once")
	check(main.hud._dev_label.text.begins_with("#") and main.hud._dev_label.visible,
			"the dev label shows the room number (debug build)")

	print("== Debug overlay in a release (F3 held for 2 s)")
	var step: Dictionary = game_state.debug_hold_step(true, 0.0, 1.0)
	check(not step["toggle"] and step["time"] == 1.0, "holding F3 for 1 s does nothing yet")
	step = game_state.debug_hold_step(true, 1.9, 0.2)
	check(step["toggle"], "after 2 s it switches once")
	step = game_state.debug_hold_step(true, step["time"], 0.5)
	check(not step["toggle"], "holding on does not switch again")
	step = game_state.debug_hold_step(false, step["time"], 0.1)
	check(not step["toggle"] and step["time"] == 0.0, "letting go starts over")
	var hud_script: Script = main.hud.get_script()
	var line: String = hud_script.debug_text("#10  palace_wine_cellar", "0.1.0-beta1", Vector2(512.4, 640.0), 59.6)
	check(line == "#10  palace_wine_cellar\nv0.1.0-beta1   x 512 y 640 (tile 16,20)   60 FPS",
			"the overlay shows room, version, position with tile and FPS ('%s')" % line)
	check(not hud_script.debug_text("#01  room_01", "", null, 60.0).contains("v"),
			"no version line part without a version")
	game_state.fake_release = true
	game_state.set_debug_overlay(false)
	main.hud._dev_label.visible = game_state.debug_overlay()
	check(not game_state.debug_overlay() and not main.hud._dev_label.visible, "a release hides the overlay")
	game_state.set_debug_overlay(true)
	await frames(2)
	check(not game_state.menu_buildings().has("test"), "switched on, a release still has no test building")
	check(game_state.debug_overlay() and main.hud._dev_label.visible and main.hud._dev_label.text.contains("FPS"),
			"switched on, the release shows the overlay")
	check(not game_state.dev_mode(), "the switch changes only the displays, not dev mode")
	game_state.set_debug_overlay(false)
	game_state.fake_release = false
	main.hud._dev_label.visible = game_state.debug_overlay()
	var r01: Dictionary = map.read_room("room_01")
	check(r01["building"] == "town_palace" and r01["cell"] == Vector2i.ZERO and r01["title"] == "Entrance Hall",
			"room_01 is read from its scene (building, cell, title)")
	check(r01["exits"].has("room_02") and r01["exits"].has("palace_gallery"), "exits are read from doors and stairs")
	check(map.read_room("test_climb")["exits"].has("test_climb_upper"), "ladder exits count as exits")
	check(map.read_room("does_not_exist").is_empty(), "a missing room gives no map data")

	print("== Map: layout (pure)")
	var lay: Dictionary = script.layout({"a": Vector2i(0, 0), "b": Vector2i(1, 0), "c": Vector2i(1, -1)},
			Rect2(0, 0, 1000, 500))
	var ra: Rect2 = lay["rects"]["a"]
	var rb: Rect2 = lay["rects"]["b"]
	var rc: Rect2 = lay["rects"]["c"]
	check(is_equal_approx(ra.size.x / ra.size.y, 16.0 / 9.0), "boxes are 16:9")
	check(ra.size.x <= script.MAX_CELL_WIDTH + 0.01, "boxes are not wider than MAX_CELL_WIDTH")
	check(rb.position.x > ra.end.x and is_equal_approx(ra.position.y, rb.position.y), "x + 1 is to the right")
	check(rc.end.y < rb.position.y and is_equal_approx(rc.position.x, rb.position.x), "y - 1 is above")
	var all_rect := ra.merge(rb).merge(rc)
	check(Rect2(0, 0, 1000, 500).encloses(all_rect), "the map fits into its area")
	check(absf(all_rect.get_center().x - 500.0) < 0.5 and absf(all_rect.get_center().y - 250.0) < 0.5,
			"the map is centered")
	var tiny: Dictionary = script.layout({"a": Vector2i(0, 0), "b": Vector2i(30, 0)}, Rect2(0, 0, 1000, 500))
	check(tiny["rects"]["b"].end.x <= 1000.01, "a wide castle is scaled down to fit")
	var end: Vector2 = script.stub_end(Rect2(0, 0, 100, 50), Vector2(300, 25), 20.0)
	check(end.x > 100.0 and end.x < 120.0 and is_equal_approx(end.y, 25.0), "a stub ends in the gap")

	print("== Map: rooms, links and stubs")
	var m1: Dictionary = map.build(["room_01"], "room_01")
	check(m1["rooms"] == ["room_01"], "only visited rooms are shown")
	check(m1["stubs"].has(["room_01", "room_02"]) and m1["stubs"].has(["room_01", "palace_kitchen"]),
			"doors into unvisited rooms are stubs")
	var other: Dictionary = script.connections({
		"a": {"building": "x", "cell": Vector2i(0, 0), "exits": ["b"]},
		"b": {"building": "y", "cell": Vector2i(0, 1), "exits": ["a"]}}, ["a", "b"], "x")
	check(other["rooms"] == ["a"] and other["stubs"].is_empty() and other["links"].is_empty(),
			"exits into another building are left out")
	var m2: Dictionary = map.build(["room_01", "room_02"], "room_02")
	check(m2["links"] == [["room_01", "room_02"]], "two visited rooms are linked once")
	check(not m2["stubs"].has(["room_01", "room_02"]) and m2["stubs"].has(["room_01", "palace_gallery"]),
			"a visited room is no stub any more")
	var m3: Dictionary = map.build(["room_01", "test_climb_upper", "test_hazards"], "test_hazards")
	check(m3["rooms"] == ["test_climb_upper", "test_hazards"] and m3["building"] == "test",
			"the map only shows rooms of the current building")
	check(m3["links"].has(["test_climb_upper", "test_hazards"]), "rooms of the test building are linked")
	var m4: Dictionary = map.build(["room_01", "test_climb_upper"], "room_01")
	check(m4["rooms"] == ["room_01"], "back in the town palace the test rooms are not on its map")
	var twice: Dictionary = script.connections({
		"a": {"building": "x", "cell": Vector2i(0, 0), "exits": ["b", "b"]},
		"b": {"building": "x", "cell": Vector2i(1, 0), "exits": ["a"]}}, ["a"], "x")
	check(twice["stubs"] == [["a", "b"]], "two doors into the same room give one stub")
	var doors_to_hazards := 0
	for item in map.read_room("test_mechanics")["sketch"]:
		if item["t"] == "door" and item["id"] == "test_mechanics/ToHazards":
			doors_to_hazards += 1
	check(doors_to_hazards == 1, "test_mechanics has only one door back to test_hazards")

	print("== Map: room sketches")
	var kinds := func(room_id: String) -> Dictionary:
		var out := {}
		for item in map.read_room(room_id)["sketch"]:
			out[item["t"]] = out.get(item["t"], 0) + 1
		return out
	var upper: Dictionary = kinds.call("test_climb_upper")
	check(upper.get("ladder", 0) >= 1 and upper.get("wall", 0) >= 1 and upper.get("door", 0) >= 1,
			"test_climb_upper shows walls, its ladder and its door")
	var hall: Dictionary = kinds.call("room_01")
	check(hall.get("wall", 0) >= 5 and hall.get("stairs", 0) == 1, "tiles of room_01 become walls, stairs are shown")
	var hz: Dictionary = kinds.call("test_hazards")
	check(hz.get("pit", 0) >= 1 and hz.get("water", 0) >= 1 and hz.get("grate", 0) >= 1, "hazards are shown")
	check(kinds.call("test_climb").get("rope", 0) >= 1, "ropes are shown")
	var box: Rect2 = script.to_box(Rect2(640, 360, 64, 32), Rect2(100, 100, 256, 144))
	check(box.position.is_equal_approx(Vector2(228, 172)) and box.size.is_equal_approx(Vector2(12.8, 6.4)),
			"room pixels are scaled into the box")

	var find := func(room_id: String, t: String) -> Dictionary:
		for item in map.read_room(room_id)["sketch"]:
			if item["t"] == t:
				return item
		return {}
	var gate: Dictionary = find.call("test_mechanics", "gate")
	var was: bool = game_state.is_switch_on(gate["lever"])
	game_state.set_switch(gate["lever"], gate["open_when_on"])
	check(map.item_color(gate).a == 0.0, "an open gate is not drawn")
	game_state.set_switch(gate["lever"], not gate["open_when_on"])
	check(map.item_color(gate).a > 0.0, "a closed gate is drawn")
	game_state.set_switch(gate["lever"], was)
	var bridge: Dictionary = find.call("test_mechanics", "bridge")
	check(not bridge.is_empty() and bridge["r"].size.x > 100.0, "the drawbridge is in the sketch")
	var secret: Dictionary = find.call("room_02", "secret")
	if not secret.is_empty():
		var found: bool = game_state.is_secret_discovered(secret["id"])
		check(found or map.item_color(secret).a > 0.0, "an undiscovered secret wall looks like a wall")
		game_state.discover_secret(secret["id"])
		check(map.item_color(secret).a == 0.0, "a discovered secret wall is open on the map")
	else:
		check(false, "room_02 has a secret wall in its sketch")

	print("== Map: visited rooms survive saving")
	game_state.visited_rooms.assign(["room_01", "room_03"])
	var saved := JSON.stringify(game_state.to_dict())  # to_dict() shares the arrays
	game_state.visited_rooms.assign([])
	game_state.from_dict(JSON.parse_string(saved))
	check(map.build(game_state.visited_rooms, "room_01")["rooms"] == ["room_01", "room_03"],
			"the map is the same after saving and loading")

	print("== Map: open and close")
	await wait_idle()
	check(map.can_open(), "map can be opened while playing")
	await tap("map")
	check(map.visible and paused, "Tab opens the map and pauses the game")
	check(not main.hud.visible, "the HUD is hidden behind the map")
	await tap("map")
	check(not map.visible and not paused and main.hud.visible, "Tab closes the map again (HUD is back)")
	await tap("map")
	await tap("pause")
	check(not map.visible and not paused and not main.menu.visible, "Esc closes the map, not into the menu")
	main.menu._open()
	check(main.menu._backdrop == null or not main.menu._backdrop.visible, "the pause menu shows the game, not the title picture")
	await tap("map")
	check(not map.visible, "no map while the menu is open")
	main.menu._close()
	await frames(2)


## All nodes below node (inclusive) whose script file is named file.
func nodes_with_script(node: Node, file: String) -> Array:
	var out := []
	var script: Script = node.get_script()
	if script != null and script.resource_path.get_file() == file:
		out.append(node)
	for child in node.get_children():
		out.append_array(nodes_with_script(child, file))
	return out


func _labels_text(node: Node) -> String:
	var text := ""
	if node is Label:
		text += node.text + "\n"
	for child in node.get_children():
		text += _labels_text(child)
	return text


func test_inventory(player: CharacterBody2D) -> void:
	print("== Key colors: one list, every door and key uses it")
	var bad := []
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() != "tscn":
			continue
		var r: Node = (load("res://scenes/rooms/" + file) as PackedScene).instantiate()
		for door in nodes_with_script(r, "door.gd"):
			if door.required_key != "" and not game_state.is_key_color(door.required_key):
				bad.append("%s/%s: %s" % [file, door.name, door.required_key])
		for key in nodes_with_script(r, "key_pickup.gd"):
			if not game_state.is_key_color(key.key_color):
				bad.append("%s/%s: %s" % [file, key.name, key.key_color])
		for item in nodes_with_script(r, "item_pickup.gd"):
			if not game_state.is_item(item.item_id):
				bad.append("%s/%s: %s" % [file, item.name, item.item_id])
		r.free()
	check(bad.is_empty(), "all key colors and item ids in the rooms are known %s" % [bad])

	print("== Every key color opens its door")
	game_state.reset("relaxed")
	await main._transition("test_mechanics", "from_hazards", false, false)
	var door_scene := load("res://scenes/door.tscn") as PackedScene
	for color in game_state.KEY_COLORS:
		var door: Node = door_scene.instantiate()
		door.name = "TestDoor_" + color
		door.required_key = color
		door.target_room = "test_mechanics"
		door.target_spawn = "from_hazards"
		main.room.add_child(door)
		door._try_open()
		check(not game_state.is_door_unlocked("test_mechanics/" + door.name), "%s door stays locked without the key" % color)
		game_state.add_key(color)
		check(game_state.has_key(color), "%s key collected" % color)
		door._try_open()
		check(game_state.is_door_unlocked("test_mechanics/" + door.name), "%s door opens with the %s key" % [color, color])
		await wait_idle()
	await frames(5)
	var icons := 0
	for child in main.hud._keys_box.get_children():
		if child.get_class() == "Control":   # key symbols (not the labels or the coin icon)
			icons += 1
	check(icons == game_state.KEY_COLORS.size(), "the HUD shows one key symbol per key (%d)" % icons)

	print("== Item pictures")
	var ItemPickup: Script = load("res://scripts/item_pickup.gd")
	var missing := []
	for id in game_state.ITEMS:
		if id != "test_item" and (ItemPickup.sprite(id, 32) == null or ItemPickup.sprite(id, 64) == null):
			missing.append(id)
	check(missing.is_empty(), "every item has a 32 and a 64 px picture %s" % [missing])
	check(ItemPickup.sprite("test_item", 32) == null, "the test item has none (drawn as a pouch)")
	check(game_state.ITEMS.has("posthorn"), "the posthorn is an item")

	print("== Items: data and save game")
	check(game_state.items.is_empty() and not game_state.has_item("test_item"), "a new game has no items")
	for id in game_state.ITEMS:
		var data: Dictionary = game_state.ITEMS[id]
		check(data.has("title") and data.has("text") and game_state.ITEM_KINDS.has(data.get("kind")),
				"item '%s' has title, text and a known kind" % id)
	game_state.add_item("does_not_exist")
	check(game_state.items.is_empty(), "an unknown item id is ignored")
	game_state.add_item("test_item")
	game_state.add_item("test_item")
	check(Array(game_state.items) == ["test_item"], "an item is only added once")
	var d: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset("relaxed")
	game_state.from_dict(d)
	check(game_state.has_item("test_item"), "items survive saving and loading")
	d["items"] = ["test_item", "gone_from_the_game"]
	game_state.from_dict(d)
	check(Array(game_state.items) == ["test_item"], "unknown item ids are dropped when loading")
	d.erase("items")
	game_state.from_dict(d)
	check(game_state.items.is_empty(), "an old save game without items loads with an empty inventory")

	print("== Picking up an item")
	game_state.reset("relaxed")
	await main._transition("test_mechanics", "from_hazards", false, false)
	var pickup: Node = main.room.get_node("Items/TestItem")
	await place(player, Vector2(pickup.position.x - 60.0, 640))
	check(not game_state.has_item("test_item"), "not collected before touching it")
	await place(player, Vector2(pickup.position.x, 640))
	check(game_state.has_item("test_item"), "touching the item puts it into the inventory")
	check(game_state.is_collected("test_mechanics/TestItem"), "the item is marked as collected")
	check(main.hud._toast.text == "You found the Test Item!", "message: %s" % main.hud._toast.text)
	await main._transition("test_mechanics", "from_hazards", false, false)
	var again: Node = main.room.get_node_or_null("Items/TestItem")
	check(again == null or again.is_queued_for_deletion(), "the item does not come back after leaving the room")
	check(save_manager.save_manual(), "save with an item")
	game_state.reset("relaxed")
	check(save_manager.load_path(save_manager.manual_path()), "load it again")
	await wait_idle()
	again = main.room.get_node_or_null("Items/TestItem")
	check(game_state.has_item("test_item") and (again == null or again.is_queued_for_deletion()),
			"after loading: item in the inventory, not in the room")

	print("== Inventory view")
	var menu: CanvasLayer = main.menu
	check(menu.can_open_inventory(), "the inventory can be opened while playing")
	await tap("inventory")
	check(menu.visible and paused and menu._inventory_box.visible, "I opens the inventory and pauses the game")
	var shown := _labels_text(menu._inventory_box)
	check(shown.contains("Test Item") and shown.contains("Proves that pockets work."), "it shows the item with its text")
	await tap("inventory")
	check(not menu.visible and not paused, "I closes it again and the game goes on")
	await tap("inventory")
	await tap("pause")
	check(not menu.visible and not paused, "Esc closes it as well")
	menu._open()
	menu._show_inventory()
	check(menu._inventory_box.visible, "the pause menu has an inventory view")
	menu._show_main()
	check(menu._pause_box.visible and menu.visible, "Back leads to the pause menu")
	menu._close()
	await tap("map")
	await tap("inventory")
	check(not menu.visible and main.get_node("Map").visible, "no inventory while the map is open")
	await tap("map")
	game_state.game_over = true
	await tap("inventory")
	check(not menu.visible, "no inventory in game over")
	game_state.game_over = false
	await frames(2)
	for id in ["rubber_duck", "moldy_sandwich", "dented_crown", "left_gauntlet", "stern_portrait", "single_sock",
			"usb_cable", "coffee_cup", "salt_shaker", "pewter_mug"]:
		game_state.add_item(id)
	await tap("inventory")
	await frames(3)
	var list_scroll: ScrollContainer = menu._inventory_scroll
	check(list_scroll.scroll_vertical == 0 and _labels_text(menu._inventory_box).contains("Up / Down: scroll"),
			"a long list starts at the top and says how to scroll")
	await tap("move_down")
	await tap("move_down")
	check(list_scroll.scroll_vertical > 0 and menu._inventory_box.visible, "Down scrolls the list (%d)" % list_scroll.scroll_vertical)
	await tap("move_up")
	await tap("move_up")
	check(list_scroll.scroll_vertical == 0, "Up scrolls back")
	await tap("inventory")
	check(not menu.visible, "I still closes it")


func test_buildings(player: CharacterBody2D) -> void:
	var menu: CanvasLayer = main.menu
	save_manager.buildings_done.clear()
	DirAccess.remove_absolute(ud() + "progress.json")

	print("== Buildings: data")
	for id in game_state.BUILDINGS:
		var data: Dictionary = game_state.BUILDINGS[id]
		var path := "res://scenes/rooms/%s.tscn" % data.get("start_room", "")
		var ok := data.has("title") and ResourceLoader.exists(path)
		if ok:
			var r: Node = (load(path) as PackedScene).instantiate()
			ok = r.building == id and r.get_node_or_null("Spawns/" + str(data.get("start_spawn", ""))) != null
			r.free()
		check(ok, "building '%s': title, start room and start spawn exist" % id)
	check(game_state.menu_buildings().has("town_palace") and game_state.menu_buildings().has("test"),
			"the menu lists the town palace and (debug build) the test rooms")
	check(game_state.format_play_time(75.0) == "1:15" and game_state.format_play_time(3725.0) == "1:02:05",
			"play time is formatted as m:ss or h:mm:ss")

	print("== Buildings: save game")
	game_state.reset("relaxed", "test")
	check(game_state.building == "test" and game_state.current_room == "test_climb_upper",
			"a new game starts in the start room of its building")
	game_state.play_time = 123.5
	var d: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset()
	game_state.from_dict(d)
	check(game_state.building == "test" and is_equal_approx(game_state.play_time, 123.5),
			"building and play time survive saving and loading")
	d.erase("building")
	d.erase("play_time")
	game_state.from_dict(d)
	check(game_state.building == "town_palace" and game_state.play_time == 0.0,
			"an old save game without building loads as the town palace")
	game_state.reset("relaxed", "nowhere")
	check(game_state.building == "town_palace", "an unknown building becomes the town palace")

	print("== Room change: nothing is picked up where Arnold stood in the old room")
	game_state.reset("relaxed", "town_palace")
	await main._transition("palace_cellar", "from_wine_cellar", false, false)
	main.player.global_position = Vector2(1230, 640)  # cellar door; the posthorn lies here next door
	for i in 5:
		await physics_frame
	await main._transition("palace_wine_cellar", "from_cellar", false, false)
	for i in 10:
		await physics_frame
	check(not game_state.has_item("posthorn"), "entering the wine cellar does not pick up the posthorn")

	print("== Buildings: separate save files")
	game_state.reset("relaxed", "town_palace")
	await main._transition("room_01", "start", false, false)
	check(save_manager.save_manual() and FileAccess.file_exists(ud() + "town_palace_manual.json"),
			"the town palace saves into its own file")
	var palace_files := {}
	for f in DirAccess.get_files_at(ud()):
		if f.begins_with("town_palace_"):
			palace_files[f] = FileAccess.get_file_as_string(ud() + f)
	game_state.reset("relaxed", "test")
	await main._transition("test_climb_upper", "start", false, false)
	for i in 4:
		save_manager.autosave()
	save_manager.save_manual()
	var unchanged := true
	for f in palace_files:
		unchanged = unchanged and FileAccess.get_file_as_string(ud() + f) == palace_files[f]
	check(unchanged and not palace_files.is_empty(), "saving in the test building leaves the town palace files alone")
	check(FileAccess.file_exists(ud() + "test_autosave_2.json") and FileAccess.file_exists(ud() + "test_manual.json"),
			"the test building has its own autosave slots and manual save")
	var titles := []
	for e in save_manager.list_saves():
		if not titles.has(e["building"]):
			titles.append(e["building"])
	check(titles.has("Town Palace") and titles.has("Test Rooms"), "the load list shows the saves of all buildings")
	menu._open()
	menu._show_load()
	check(_labels_text(menu._load_box).contains("Load Game") and menu._load_box.get_children().any(
			func(c: Node) -> bool: return c is Button and c.text.begins_with("Test Rooms · ")),
			"load list entries start with the building title")
	menu._close()

	print("== Buildings: play time")
	await wait_idle()
	var t0: float = game_state.play_time
	await frames(60)
	check(game_state.play_time - t0 > 0.8, "play time counts while playing (+%.2f s)" % (game_state.play_time - t0))
	menu._open()
	var t1: float = game_state.play_time
	await frames(60)
	check(game_state.play_time == t1, "play time stands still in the menu")
	menu._close()

	print("== Buildings: new game via building and mode")
	menu._open()
	menu._show_buildings()
	check(menu._building_box.visible and menu._building_box.get_children().any(
			func(c: Node) -> bool: return c is Button and c.text == "Back"), "from the pause menu there is a way back")
	menu._on_building_chosen("test")
	menu._on_mode_chosen("relaxed")
	await wait_idle()
	check(game_state.building == "test" and main.room.room_id == "test_climb_upper" and not paused,
			"the test building starts in its start room")
	menu._open()
	menu._show_buildings()
	menu._on_building_chosen("town_palace")
	menu._on_mode_chosen("beginner")
	await wait_idle()
	check(game_state.building == "town_palace" and main.room.room_id == "room_01" and game_state.mode == "beginner",
			"the town palace starts in the entrance hall")

	print("== Key overview (shown at the start, H toggles it, pause menu)")
	var hud: CanvasLayer = main.hud
	check(hud.help_visible(), "a new game shows the key overview")
	var help_key := InputEventAction.new()
	help_key.action = "help"
	help_key.pressed = true
	hud._unhandled_input(help_key)
	await create_timer(hud.HELP_FADE_TIME + 0.1).timeout
	check(not hud.help_visible(), "H hides it")
	hud._unhandled_input(help_key)
	await create_timer(hud.HELP_FADE_TIME + 0.1).timeout
	check(hud.help_visible(), "H shows it again, and it stays")
	hud._unhandled_input(help_key)
	await create_timer(hud.HELP_FADE_TIME + 0.1).timeout
	check(not hud.help_visible(), "H hides it again")
	var help_pot := read_po("res://translations/castle.pot")
	var help_missing: Array = []
	for pair in hud.HELP_LINES:
		if not help_pot.has(pair[0]):
			help_missing.append(pair[0])
	check(help_missing.is_empty(), "every action of the key overview is in castle.pot %s" % [help_missing])
	menu._open()
	check(menu._pause_box.get_children().any(func(c: Node) -> bool: return c is Button and c.text == "Help (H)"),
			"the pause menu has Help")
	menu._show_help()
	check(menu._help_box.visible and menu._help_box.get_child(1) is GridContainer
			and menu._help_box.get_child(1).get_child_count() == hud.HELP_LINES.size() * 2,
			"Help shows the key overview")
	menu._show_home()
	check(menu._pause_box.visible, "Back leads to the pause menu")
	menu._close()
	await frames(2)

	print("== Buildings: treasure and end view")
	await main._transition("room_03", "from_tower", false, false)
	var treasure: Node = main.room.get_node("Items/Treasure")
	await place(player, Vector2(treasure.position.x, 544))  # on the dais
	check(save_manager.is_building_done("town_palace"), "the treasure clears the town palace")
	check(FileAccess.get_file_as_string(ud() + "progress.json").contains("town_palace"), "progress.json remembers it")
	check(main.hud._toast.text == "Town Palace cleared!", "message: %s" % main.hud._toast.text)
	await create_timer(main.CLEARED_VIEW_DELAY + 0.3).timeout
	check(menu.visible and paused and menu._cleared_box.visible, "the end view opens and pauses the game")
	var end_text := _labels_text(menu._cleared_box)
	check(end_text.contains("You cleared Town Palace") and end_text.contains("Coins: %d / " % game_state.coins)
			and end_text.contains("Time:") and end_text.contains("Rooms visited: %d / 13" % game_state.visited_rooms.size())
			and end_text.contains("Buildings cleared: 1 / "), "it shows title, coins, rooms and buildings with totals, play time")
	menu._unhandled_input(_pause_event())
	check(menu._cleared_box.visible, "Esc does not close the end view")
	menu._close()  # Keep exploring
	await frames(5)
	check(not paused and player.controls_enabled, "Keep exploring: the game goes on")
	await main._transition("room_03", "from_tower", false, false)
	var again: Node = main.room.get_node_or_null("Items/Treasure")
	check(again == null or again.is_queued_for_deletion(), "the treasure does not come back")
	menu._open()
	menu._show_buildings()
	check(menu._building_box.get_children().any(func(c: Node) -> bool:
			return c is Button and c.text.begins_with("Town Palace") and c.text.ends_with("✓")),
			"the building list shows a check mark for the cleared building")
	menu._close()
	save_manager.buildings_done.clear()
	save_manager.load_progress()
	check(save_manager.is_building_done("town_palace"), "the progress is read back from progress.json")

	print("== Buildings: main menu")
	await wait_idle()
	menu._open()
	menu._on_main_menu_pressed()
	check(menu._main_box.visible and paused and not save_manager.game_running, "Main menu saves and stops the game")
	check(not save_manager.autosave(), "nothing is saved while the main menu is open")
	menu._unhandled_input(_pause_event())
	check(menu._main_box.visible, "Esc does not close the main menu")
	await tap("inventory")
	check(menu._main_box.visible, "no inventory from the main menu")
	menu._show_load()
	menu._on_load_pressed(save_manager.list_saves()[0]["path"])
	await wait_idle()
	check(save_manager.game_running and not paused and not menu.visible, "loading from the main menu resumes the game")
	await frames(2)


## All room scenes: room_id -> instance (not in the tree). Free them with free_rooms().
func load_rooms() -> Dictionary:
	var rooms := {}
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() == "tscn":
			rooms[file.get_basename()] = (load("res://scenes/rooms/" + file) as PackedScene).instantiate()
	return rooms


func free_rooms(rooms: Dictionary) -> void:
	for id in rooms:
		rooms[id].free()


## true when the chain eye of a drawbridge lies in a wall (facade or stone tile, or a greybox
## block) on the wall side of the hinge.
func chain_on_wall(room: Node, bridge: Node) -> bool:
	var probe: Vector2 = room_pos(bridge, room) + bridge.wall_point()
	for layer_name in ["Facade", "Tiles"]:
		var layer := room.get_node_or_null(layer_name) as TileMapLayer
		if layer != null and layer.get_cell_source_id(layer.local_to_map(probe)) != -1:
			return true
	for block in nodes_with_script(room, "block.gd"):
		if Rect2(room_pos(block, room), block.size).has_point(probe):
			return true
	return false


## Position of node relative to its room (the room is not in the tree).
func room_pos(node: Node, room: Node) -> Vector2:
	var p := Vector2.ZERO
	var n := node
	while n != null and n != room:
		if n is Node2D:
			p += n.position
		n = n.get_parent()
	return p


## Solid ground (tile or greybox block) at a point of the room.
func solid_at(room: Node, point: Vector2) -> bool:
	var tiles := room.get_node_or_null("Tiles") as TileMapLayer
	if tiles != null and tiles.get_cell_source_id(tiles.local_to_map(point)) != -1:
		return true
	for block in nodes_with_script(room, "block.gd"):
		if Rect2(room_pos(block, room), block.size).has_point(point):
			return true
	return false


## Inside a ladder area (or standing on its top).
func on_ladder(room: Node, point: Vector2) -> bool:
	for c in nodes_with_script(room, "climbable.gd"):
		var top := room_pos(c, room)
		if c.kind == "ladder" and absf(point.x - top.x) <= 16.0 and point.y >= top.y - 1.0 and point.y <= top.y + c.height:
			return true
	return false


## Walk check inside a room (the reachability above only goes from room to room). The room becomes
## a grid of 32-px cells: solid (tiles, greybox blocks, ramps, the tipped seesaws, lowered drawbridges),
## one-way support (ladder heads, placed folding chairs), climb (ladders, ropes) and hazard. Every
## mechanism counts as solved: bridges down, seesaws tipped, chairs unfolded, gates open, secret walls
## open. Arnold needs two free cells, walks, falls, climbs and jumps at most WALK_JUMP_UP cells up and
## WALK_JUMP_WIDE cells sideways (straight up, across, straight down: a little less than the real jump).
const WALK_EMPTY := 0
const WALK_SOLID := 1
const WALK_CLIMB := 2
const WALK_HAZARD := 3
const WALK_SUPPORT := 4
const WALK_JUMP_UP := 3
const WALK_JUMP_WIDE := 5
const WALK_COLS := 40
const WALK_ROWS := 23


func walk_grid(room: Node) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(WALK_COLS * WALK_ROWS)
	var polygons := []   # [origin, PackedVector2Array]
	for r in nodes_with_script(room, "ramp.gd"):
		polygons.append([room_pos(r, room), r.polygon()])
	for s in nodes_with_script(room, "seesaw.gd"):
		polygons.append([room_pos(s, room), s.polygon(1.0 if s.direction == "right" else -1.0)])
	for b in nodes_with_script(room, "drawbridge.gd"):
		var d := -1.0 if b.side == "left" else 1.0
		polygons.append([room_pos(b, room), PackedVector2Array([Vector2(0, 0), Vector2(d * b.length, 0),
				Vector2(d * b.length, b.THICKNESS), Vector2(0, b.THICKNESS)])])
	var tiles := room.get_node_or_null("Tiles") as TileMapLayer
	var blocks := nodes_with_script(room, "block.gd")
	for row in WALK_ROWS:
		for col in WALK_COLS:
			var cell := WALK_EMPTY
			if tiles != null and tiles.get_cell_source_id(Vector2i(col, row)) != -1:
				cell = WALK_SOLID
			for block in blocks:
				if Rect2(room_pos(block, room), block.size).has_point(Vector2(col * 32 + 16, row * 32 + 16)):
					cell = WALK_SOLID
			for p in polygons:
				for dy in [8, 16, 24]:
					if Geometry2D.is_point_in_polygon(Vector2(col * 32 + 16, row * 32 + dy) - p[0], p[1]):
						cell = WALK_SOLID
			g[row * WALK_COLS + col] = cell
	for h in nodes_with_script(room, "hazard.gd"):
		var rect := Rect2(room_pos(h, room), h.size)
		for row in WALK_ROWS:
			for col in WALK_COLS:
				if rect.has_point(Vector2(col * 32 + 16, row * 32 + 16)):
					g[row * WALK_COLS + col] = WALK_HAZARD
	for c in nodes_with_script(room, "climbable.gd"):
		var top := room_pos(c, room)
		var col := int(top.x / 32.0)
		for row in range(int(top.y / 32.0), int(ceilf((top.y + c.height) / 32.0))):
			if col >= 0 and col < WALK_COLS and row >= 0 and row < WALK_ROWS and g[row * WALK_COLS + col] != WALK_SOLID:
				g[row * WALK_COLS + col] = WALK_CLIMB
	for chair in nodes_with_script(room, "chair_spot.gd"):
		var seat := room_pos(chair, room) - Vector2(0, chair.SEAT_HEIGHT)
		var i := int(seat.y / 32.0) * WALK_COLS + int(seat.x / 32.0)
		if i >= 0 and i < g.size() and g[i] == WALK_EMPTY:
			g[i] = WALK_SUPPORT
	return g


func _walk_cell(g: PackedByteArray, col: int, row: int) -> int:
	if col < 0 or col >= WALK_COLS:
		return WALK_SOLID
	if row < 0 or row >= WALK_ROWS:
		return WALK_EMPTY
	return g[row * WALK_COLS + col]


func _walk_body(g: PackedByteArray, col: int, row: int) -> bool:
	return _walk_cell(g, col, row) != WALK_SOLID and _walk_cell(g, col, row - 1) != WALK_SOLID


func _walk_supported(g: PackedByteArray, col: int, row: int) -> bool:
	return _walk_cell(g, col, row) == WALK_CLIMB or _walk_cell(g, col, row + 1) in [WALK_SOLID, WALK_SUPPORT, WALK_CLIMB]


## Where Arnold lands when he drops from a cell, Vector2i(-1, -1) for a hazard or the bottom edge.
func _walk_fall(g: PackedByteArray, col: int, row: int) -> Vector2i:
	while row < WALK_ROWS:
		if _walk_cell(g, col, row) == WALK_HAZARD:
			return Vector2i(-1, -1)
		if _walk_supported(g, col, row):
			return Vector2i(col, row)
		if not _walk_body(g, col, row + 1):
			return Vector2i(-1, -1)
		row += 1
	return Vector2i(-1, -1)


## Every cell Arnold can stand on (or hang in) from start.
func walk_reach(g: PackedByteArray, start: Vector2i) -> Dictionary:
	var first := _walk_fall(g, start.x, start.y) if _walk_body(g, start.x, start.y) else Vector2i(-1, -1)
	var seen := {}
	if first.x < 0:
		return seen
	seen[first] = true
	var queue: Array[Vector2i] = [first]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		var next: Array[Vector2i] = []
		if _walk_cell(g, p.x, p.y) == WALK_CLIMB:
			for dr in [-1, 1]:
				if _walk_body(g, p.x, p.y + dr) and (_walk_cell(g, p.x, p.y + dr) == WALK_CLIMB or dr == -1):
					next.append(Vector2i(p.x, p.y + dr))
		if _walk_cell(g, p.x, p.y + 1) == WALK_CLIMB:
			next.append(Vector2i(p.x, p.y + 1))
		for apex in range(p.y, p.y - WALK_JUMP_UP - 1, -1):
			if not _walk_body(g, p.x, apex):
				break
			for dc in range(-WALK_JUMP_WIDE, WALK_JUMP_WIDE + 1):
				var step := 1 if dc >= 0 else -1
				var clear := true
				for x in range(p.x, p.x + dc + step, step):
					if not _walk_body(g, x, apex):
						clear = false
						break
				if not clear:
					continue
				var land := _walk_fall(g, p.x + dc, apex)
				if land.x >= 0:
					next.append(land)
				if _walk_cell(g, p.x + dc, apex) == WALK_CLIMB:
					next.append(Vector2i(p.x + dc, apex))
		for n in next:
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


## Pairs of spawns of a room that cannot reach each other on foot ("a -> b").
func walk_blocked(room: Node) -> Array:
	var g := walk_grid(room)
	var spawns := {}
	var holder := room.get_node_or_null("Spawns")
	if holder != null:
		for sp in holder.get_children():
			var at := room_pos(sp, room)
			spawns[sp.name] = Vector2i(int(at.x / 32.0), int((at.y - 1.0) / 32.0))
	var bad := []
	for a in spawns:
		var seen := walk_reach(g, spawns[a])
		for b in spawns:
			if a == b:
				continue
			var land: Vector2i = _walk_fall(g, spawns[b].x, spawns[b].y) if _walk_body(g, spawns[b].x, spawns[b].y) else spawns[b]
			if not seen.has(spawns[b]) and not seen.has(land):
				bad.append("%s -> %s" % [a, b])
	return bad


## Exits of a room: [{"target", "spawn", "key", "item", "lever"}] from doors, stairs and ladders.
## "lever": an exit on the hinge side of a drawbridge (opposite its tip) needs the bridge down,
## so the lever ("<room_id>/<name>") of the bridge. A door that opens only from the inside
## (inside_only) never lets anybody in from here: item "(inside only)", which nobody holds.
func room_exits(room: Node) -> Array:
	var out := []
	for d in nodes_with_script(room, "door.gd"):
		var item: String = d.required_item if d.required_item != "" else seesaw_item(room, room_pos(d, room))
		if d.inside_only:
			item = "(inside only)"
		out.append({"target": d.target_room, "spawn": d.target_spawn, "key": d.required_key, "item": item,
				"lever": bridge_lever(room, room_pos(d, room))})
	for c in nodes_with_script(room, "climbable.gd"):
		for dir in ["up", "down"]:
			if c.get("exit_%s_room" % dir) != "":
				out.append({"target": c.get("exit_%s_room" % dir), "spawn": c.get("exit_%s_spawn" % dir),
						"key": "", "item": "", "lever": bridge_lever(room, room_pos(c, room))})
	return out


## "medicine_ball" if an exit at pos stands on the ledge of a seesaw (beyond its high end, at
## ledge height or above), else "".
func seesaw_item(room: Node, pos: Vector2) -> String:
	for s in nodes_with_script(room, "seesaw.gd"):
		var o := room_pos(s, room)
		var d := 1.0 if s.direction == "right" else -1.0
		if (pos.x - o.x) * d >= s.RUN / 2.0 and pos.y <= o.y - s.RISE + 8.0:
			return s.ITEM
	return ""


## The lever an exit at pos needs because it lies behind a drawbridge, or "": on the hinge side
## (opposite the tip) and not below the walking surface of the bridge (an exit on the ground under
## a raised walkway is reached on foot).
func bridge_lever(room: Node, pos: Vector2) -> String:
	for b in nodes_with_script(room, "drawbridge.gd"):
		var hinge := room_pos(b, room)
		if ((pos.x < hinge.x) if b.side == "right" else (pos.x > hinge.x)) and pos.y <= hinge.y + 8.0:
			return b.lever if b.lever.contains("/") else "%s/%s" % [room.room_id, b.lever]
	return ""


## Rooms of a building reachable from its start room. Keys ("key:red") and items found on
## the way are picked up, except `without` (to check that nothing lies behind its own door).
## `assume`: held from the start (keys of a building that is only partly built).
func reachable(rooms: Dictionary, building: String, without: String = "", assume: Array = []) -> Array:
	var seen := [game_state.BUILDINGS[building]["start_room"]]
	var held := assume.duplicate()
	var changed := true
	while changed:
		changed = false
		for id in seen.duplicate():
			var found := []
			for key in nodes_with_script(rooms[id], "key_pickup.gd"):
				found.append("key:" + key.key_color)
			for item in nodes_with_script(rooms[id], "item_pickup.gd"):
				found.append(item.item_id)
			for lever in nodes_with_script(rooms[id], "lever.gd"):
				found.append("lever:%s/%s" % [id, lever.name])
			for f in found:
				if f != without and not held.has(f):
					held.append(f)
					changed = true
			for result in game_state.RECIPES:
				if result != without and not held.has(result) \
						and game_state.RECIPES[result].all(func(part: String) -> bool: return held.has(part)):
					held.append(result)
					changed = true
			for e in room_exits(rooms[id]):
				if rooms.has(e["target"]) and rooms[e["target"]].building == building and not seen.has(e["target"]) \
						and (e["key"] == "" or held.has("key:" + e["key"])) and (e["item"] == "" or held.has(e["item"])) 						and (e["lever"] == "" or held.has("lever:" + e["lever"])):
					seen.append(e["target"])
					changed = true
	return seen



## Folding chair: every spot has its own chair, found without the ledge (rooms are not split
## here: the chair just must lie in a reachable room), and the ledge next to the spot is above
## Arnold's jump but below jump + seat (without the chair too high, with it reachable).
func check_chair_spots(rooms: Dictionary, ids: Array, reach: Array, label: String) -> void:
	var spot_script: Script = load("res://scripts/chair_spot.gd")
	var player_script: Script = load("res://scripts/player.gd")
	var jump_height: float = player_script.JUMP_VELOCITY * player_script.JUMP_VELOCITY / (2.0 * player_script.GRAVITY)
	var spots := 0
	var chairs := 0
	for id in ids:
		for pickup in nodes_with_script(rooms[id], "item_pickup.gd"):
			if pickup.item_id == "folding_chair":
				chairs += 1
				check(reach.has(id), "the folding chair in %s can be reached" % id)
		for spot in nodes_with_script(rooms[id], "chair_spot.gd"):
			spots += 1
			var at := room_pos(spot, rooms[id])
			check(solid_at(rooms[id], at + Vector2(0, 2)), "%s/%s stands on solid ground" % [id, spot.name])
			var heights := []
			for dx in range(-160, 161, 16):
				for h in range(48, 200, 4):
					var p := at + Vector2(dx, -h)
					if solid_at(rooms[id], p + Vector2(0, 2)) and not solid_at(rooms[id], p - Vector2(0, 2)):
						heights.append(h)
			var ledge := heights.filter(func(h: int) -> bool:
					return h > jump_height + 4.0 and h <= jump_height + spot_script.SEAT_HEIGHT - 8.0)
			var easy := heights.filter(func(h: int) -> bool: return h <= jump_height + 4.0)
			check(not ledge.is_empty() and easy.is_empty(),
					"%s/%s: a ledge %s px up, nothing lower nearby %s (jump %d, with chair %d)"
					% [id, spot.name, ledge, easy, jump_height, jump_height + spot_script.SEAT_HEIGHT])
	check(spots >= 1 and chairs == spots, "the %s has a chair spot and one chair per spot (%d / %d)" % [label, spots, chairs])


## Seesaw: the ball lies in a reachable room, the plank ends on the floor and flush with a ledge
## RISE px up that is above Arnold's jump, with a wall below it (no lower step).
func check_seesaws(rooms: Dictionary, ids: Array, reach: Array, label: String) -> void:
	var player_script: Script = load("res://scripts/player.gd")
	var jump_height: float = player_script.JUMP_VELOCITY * player_script.JUMP_VELOCITY / (2.0 * player_script.GRAVITY)
	var seesaws := 0
	var balls := 0
	for id in ids:
		for pickup in nodes_with_script(rooms[id], "item_pickup.gd"):
			if pickup.item_id == "medicine_ball":
				balls += 1
				check(reach.has(id), "the medicine ball in %s can be reached" % id)
		for s in nodes_with_script(rooms[id], "seesaw.gd"):
			seesaws += 1
			var o := room_pos(s, rooms[id])
			var d := 1.0 if s.direction == "right" else -1.0
			var h: float = s.RUN / 2.0
			check(solid_at(rooms[id], o + Vector2(-h * d, 2)) and solid_at(rooms[id], o + Vector2(0, 2))
					and not solid_at(rooms[id], o + Vector2(-h * d, -2)), "%s/%s: the plank rests on the floor" % [id, s.name])
			var top := o + Vector2((h + 16.0) * d, -s.RISE)
			check(solid_at(rooms[id], top + Vector2(0, 2)) and not solid_at(rooms[id], top - Vector2(0, 2))
					and not solid_at(rooms[id], o + Vector2((h - 2.0) * d, -s.RISE - 2)),
					"%s/%s: the high end lies flush with a ledge %d px up" % [id, s.name, s.RISE])
			var wall := true
			for y in range(8, int(s.RISE), 16):
				wall = wall and solid_at(rooms[id], o + Vector2((h + 4.0) * d, -y))
			check(wall and s.RISE > jump_height + 4.0, "%s/%s: below the ledge a wall, too high to jump (%d > %d)"
					% [id, s.name, s.RISE, jump_height])
	check(balls >= seesaws, "the %s has a medicine ball for every seesaw (%d / %d)" % [label, balls, seesaws])


## Castle ruin (25 rooms, tasks 21 to 24): the whole chain from the breach to the treasure.
func test_ruin(rooms: Dictionary) -> void:
	print("== Castle ruin: rooms and reachability")
	var ruin := []
	for id in rooms:
		if rooms[id].building == "ruin":
			ruin.append(id)
	check(game_state.BUILDINGS.has("ruin") and rooms.has(game_state.BUILDINGS["ruin"]["start_room"])
			and rooms["ruin_breach"].get_node_or_null("Spawns/start") != null, "the castle ruin starts in the breach")
	check(ruin.size() == 25, "the castle ruin has its 25 rooms (%d)" % ruin.size())
	for id in ruin:
		check(id.begins_with("ruin_"), "%s is named ruin_<name>" % id)
	var assume := []   # nothing assumed any more: every key lies somewhere in the ruin
	var reach := reachable(rooms, "ruin")
	check(reach.size() == ruin.size(), "every ruin room can be reached %s" % [
			ruin.filter(func(id: String) -> bool: return not reach.has(id))])
	check(reach.has("ruin_treasury") and not nodes_with_script(rooms["ruin_treasury"], "treasure.gd").is_empty(),
			"the treasure in the treasury can be reached")
	# No way around a lock: each of these rooms needs its key.
	for pair in [["ruin_roofless_hall", "yellow"], ["ruin_armory", "blue"], ["ruin_bedchamber", "green"],
			["ruin_cell_corridor", "red"], ["ruin_wine_cellar", "green"], ["ruin_treasury", "green"]]:
		if rooms.has(pair[0]):
			check(not reachable(rooms, "ruin", "key:" + pair[1], assume.filter(func(k: String) -> bool:
					return k != "key:" + pair[1])).has(pair[0]), "%s cannot be reached without the %s key" % pair)
	# The guardroom lies behind the moat: only with the drawbridge down, i.e. the gatehouse lever,
	# and that lever is reachable without the bridge.
	var no_lever := reachable(rooms, "ruin", "lever:ruin_gatehouse/Lever", assume)
	check(no_lever.has("ruin_gatehouse") and not no_lever.has("ruin_guardroom"),
			"the guardroom needs the drawbridge, the lever is reachable without it")
	var bridge: Node = rooms["ruin_forecourt"].get_node_or_null("Mechanics/Drawbridge")
	check(bridge != null and bridge.lever == "ruin_gatehouse/Lever", "the forecourt drawbridge hangs on the gatehouse lever")
	# Every drawbridge hangs its chains on a wall at the hinge, never in the air.
	var db_script: Script = load("res://scripts/drawbridge.gd")
	check(db_script.eye_height(256.0, -1.0) == 192.0 and db_script.eye_height(256.0, 100.0) == 100.0,
			"the chain eye sits 0.75 * length above the hinge unless anchor_height says otherwise")
	var all_rooms := load_rooms()
	var in_air := []
	var bridges := 0
	for id in all_rooms:
		for b in nodes_with_script(all_rooms[id], "drawbridge.gd"):
			bridges += 1
			if not chain_on_wall(all_rooms[id], b):
				in_air.append(id)
	free_rooms(all_rooms)
	check(bridges >= 2 and in_air.is_empty(), "drawbridge chain hangs in the air in %s" % [in_air] if not in_air.is_empty()
			else "every drawbridge (%d) hangs its chains on a wall" % bridges)
	var sizes := {"deck": Vector2(512, 28), "chain": Vector2(12, 20), "pulley": Vector2(80, 64)}
	var pictures_ok := true
	for part in sizes:
		var tex: Texture2D = load("res://assets/props/drawbridge_%s_2x.png" % part)
		pictures_ok = pictures_ok and tex != null and tex.get_size() == sizes[part]
	check(pictures_ok, "the drawbridge pictures load (deck 512x28, chain 12x20, pulley 80x64)")
	var pictured: Node = load("res://scenes/drawbridge.tscn").instantiate()
	pictured.length = 256.0
	pictured.anchor_height = 200.0
	var eye: Vector2 = pictured.anchor_point()
	check(eye == Vector2(33, -200) and pictured.wall_point() == Vector2(-4, -200),
			"the chain leaves the pulley wheel anchor_height above the hinge, the pulley sits on the wall (%s)" % eye)
	var ring_down: Vector2 = pictured.ring_point(0.0)
	var ring_up: Vector2 = pictured.ring_point(-PI / 2.0)
	check(ring_down.distance_to(Vector2(248.5, 2.5)) < 0.01 and ring_up.distance_to(Vector2(2.5, -248.5)) < 0.01,
			"the chain ring sits at the tip, down and up (%s, %s)" % [ring_down, ring_up])
	pictured.side = "left"
	check(pictured.anchor_point() == Vector2(-33, -200) and pictured.wall_point() == Vector2(4, -200)
			and pictured.ring_point(0.0).distance_to(Vector2(-248.5, 2.5)) < 0.01, "side left: everything mirrored")
	pictured.free()
	var bare := Node2D.new()
	var lonely: Node = load("res://scenes/drawbridge.tscn").instantiate()
	bare.add_child(lonely)
	check(not chain_on_wall(bare, lonely), "a drawbridge without a wall at the hinge is caught")
	bare.free()
	var lever: Node = rooms["ruin_gatehouse"].get_node_or_null("Mechanics/Lever")
	check(lever != null and not lever.one_way and lever.required_item == "", "the gatehouse lever can be pulled both ways")
	var moat := nodes_with_script(rooms["ruin_forecourt"], "hazard.gd").filter(func(h: Node) -> bool: return h.kind == "water")
	check(not moat.is_empty() and bridge != null and bridge.length > 5 * 32, "the moat is too wide to jump")
	var colors := []
	for id in ruin:
		for key in nodes_with_script(rooms[id], "key_pickup.gd"):
			colors.append(key.key_color)
			check(reachable(rooms, "ruin", "key:" + key.key_color, assume).has(id),
					"the %s key does not lie behind a %s door" % [key.key_color, key.key_color])
	check(colors.has("yellow") and reach.has("ruin_wall_walk"), "the yellow key lies on the wall walk")
	var found := {}
	for id in ruin:
		for item in nodes_with_script(rooms[id], "item_pickup.gd"):
			found[item.item_id] = id
	check(found.get("lantern") == "ruin_bedchamber" and found.get("crumpled_note") == "ruin_archive",
			"the lantern lies in the bedchamber, the note with the cave hint in the archive")
	check(nodes_with_script(rooms["ruin_armory"], "key_pickup.gd").map(func(k: Node) -> String: return k.key_color) == ["red"]
			and nodes_with_script(rooms["ruin_chapel"], "key_pickup.gd").map(func(k: Node) -> String: return k.key_color) == ["blue"],
			"blue key in the chapel, red key in the armory")
	check(room_exits(rooms["ruin_armory"]).size() == 1, "the armory has only the blue door")
	check_chair_spots(rooms, ruin, reach, "castle ruin")
	check_seesaws(rooms, ruin, reach, "castle ruin")
	check(found.get("medicine_ball") == "ruin_guardroom" and not no_lever.has("ruin_guardroom"),
			"the medicine ball lies in the guardroom, behind the drawbridge")
	var no_ball := reachable(rooms, "ruin", "medicine_ball")
	check(no_ball.has("ruin_secret_passage") and not no_ball.has("ruin_treasury") and not no_lever.has("ruin_treasury"),
			"the treasury needs the seesaw (the ball, so the drawbridge lever too)")
	check(nodes_with_script(rooms["ruin_dungeon"], "key_pickup.gd").map(func(k: Node) -> String: return k.key_color) == ["green"],
			"the green key lies in the dungeon")
	# The secret wall only leads to the goal, never to a key.
	check(not nodes_with_script(rooms["ruin_cave"], "secret_wall.gd").is_empty()
			and nodes_with_script(rooms["ruin_secret_passage"], "key_pickup.gd").is_empty()
			and nodes_with_script(rooms["ruin_treasury"], "key_pickup.gd").is_empty(),
			"the cave has the secret wall, behind it lies no key")
	check(rooms["ruin_cave"].dark and rooms["ruin_cave"].get_node_or_null("Climbables/CaveLadder") != null
			and rooms["ruin_cave"].get_node("Climbables/CaveLadder").exit_up_room == "ruin_well_shaft",
			"the cave is dark, the ladder leads up into the well shaft")
	var cows := 0
	for id in ruin:
		cows += nodes_with_script(rooms[id], "cow.gd").size()
	check(cows == 1, "the castle ruin has exactly one cow (%d)" % cows)
	game_state.fake_release = true
	check(not game_state.BUILDINGS["ruin"].get("dev_only", false) and game_state.menu_buildings().has("ruin")
			and not game_state.menu_buildings().has("test"), "the castle ruin is finished: in the menu of release builds too")
	game_state.fake_release = false


## Old school (30 rooms): rooms, keys, the box cutter and reachability.
func test_school_building(rooms: Dictionary) -> void:
	print("== Old school: rooms and reachability")
	var school := []
	for id in rooms:
		if rooms[id].building == "school":
			school.append(id)
	check(game_state.BUILDINGS.has("school") and rooms.has(game_state.BUILDINGS["school"]["start_room"])
			and rooms["school_forecourt"].get_node_or_null("Spawns/start") != null, "the old school starts on the forecourt")
	check(school.size() == 30, "the old school has 30 rooms (%d)" % school.size())
	var named := true
	for id in school:
		named = named and id.begins_with("school_") and rooms[id].theme == "school"
	check(named, "every school room is named school_<name> and has theme school")
	var found := {}
	for id in school:
		for pickup in nodes_with_script(rooms[id], "item_pickup.gd"):
			found[pickup.item_id] = id
	var reach := reachable(rooms, "school", "")
	check(reach.size() == school.size(), "every school room can be reached %s" % [
			school.filter(func(id: String) -> bool: return not reach.has(id))])
	# The scaffolding (and everything behind it) needs the walkway, i.e. the garden lever,
	# and that lever is reachable without it.
	var no_lever := reachable(rooms, "school", "lever:school_garden/Lever")
	check(no_lever.has("school_garden") and not no_lever.has("school_scaffolding") and not no_lever.has("school_staff_room"),
			"the scaffolding needs the walkway, the garden lever is reachable without it")
	var walkway: Node = rooms["school_building_yard"].get_node_or_null("Mechanics/Walkway")
	check(walkway != null and walkway.lever == "school_garden/Lever" and walkway.length > 5 * 32,
			"the walkway in the building site yard hangs on the garden lever and is too long to jump")
	var lever: Node = rooms["school_garden"].get_node_or_null("Mechanics/Lever")
	check(lever != null and not lever.one_way, "the garden lever can be pulled both ways")
	check(not reachable(rooms, "school", "key:yellow").has("school_office"), "the office needs the yellow key")
	var keys := {}
	for id in school:
		for key in nodes_with_script(rooms[id], "key_pickup.gd"):
			keys[key.key_color] = id
			check(reachable(rooms, "school", "key:" + key.key_color).has(id),
					"the %s key does not lie behind a %s door" % [key.key_color, key.key_color])
	check(keys.get("yellow") == "school_staff_room" and keys.get("blue") == "school_office"
			and keys.get("red") == "school_library" and keys.get("green") == "school_boiler_dark",
			"yellow key in the staff room, blue in the office, red in the library, green behind the boiler")
	# The cellar: red stairs down from the ground floor corridor, green stairs down to the workshop
	# with the box cutter, two pitch dark rooms.
	var no_red := reachable(rooms, "school", "key:red")
	check(no_red.has("school_hall_ground") and not no_red.has("school_cellar_hall") and not no_red.has("school_workshop"),
			"the cellar needs the red key")
	var no_green := reachable(rooms, "school", "key:green")
	check(no_green.has("school_boiler_dark") and not no_green.has("school_workshop") and not no_green.has("school_attic"),
			"the workshop (and with the box cutter the attic) needs the green key")
	check(found.get("cutter") == "school_workshop", "the box cutter lies in the caretaker's workshop")
	check(rooms["school_boiler_dark"].dark and rooms["school_archive_dark"].dark and not rooms["school_archive"].dark,
			"behind the boiler and the deep archive are pitch dark")
	var no_blue := reachable(rooms, "school", "key:blue")
	check(no_blue.has("school_hall_ground") and not no_blue.has("school_library") and not no_blue.has("school_gym"),
			"the library (and everything behind it) needs the blue key")
	# The main portal opens only from the foyer: from the forecourt the way in is the scaffolding.
	var portal: Node = rooms["school_forecourt"].get_node_or_null("Doors/ToFoyer")
	check(portal != null and portal.inside_only and portal.target_room == "school_foyer",
			"the main portal on the forecourt opens only from the inside")
	check(not reachable(rooms, "school", "key:yellow").has("school_foyer"),
			"the foyer is not reachable through the portal from outside")
	check(found.get("medicine_ball") == "school_gym" and found.get("lantern") == "school_equipment_room",
			"medicine ball in the gym, lantern in the equipment room")
	check_seesaws(rooms, school, reach, "old school")
	# Barrier tape: the attic (and the roof with the bell) needs the box cutter.
	var no_cutter := reachable(rooms, "school", "cutter")
	check(no_cutter.has("school_classroom_shell") and not no_cutter.has("school_attic") and not no_cutter.has("school_roof"),
			"the attic and the roof need the box cutter")
	var tape: Node = rooms["school_classroom_shell"].get_node_or_null("Doors/ToAttic")
	check(tape != null and tape.required_item == "cutter" and tape.style == "school_osb_taped" and tape.unlocked_style == "school_osb",
			"the door to the attic is taped off")
	var goals := school.filter(func(id: String) -> bool: return not nodes_with_script(rooms[id], "treasure.gd").is_empty())
	var bell: Node = nodes_with_script(rooms["school_roof"], "treasure.gd")[0] if goals == ["school_roof"] else null
	check(bell != null and reach.has("school_roof") and bell.picture == "res://assets/props/school_bell_2x.png"
			and bell.say == "Holidays.", "the school bell on the roof is the goal %s" % [goals])
	var cows := 0
	for id in school:
		cows += nodes_with_script(rooms[id], "cow.gd").size()
	check(cows <= 1, "the old school has at most one cow (%d)" % cows)
	# The castle mountain does not fit the school: every outdoor room shows the cloudy sky.
	var skies := school.filter(func(id: String) -> bool: return rooms[id].tone == "outdoor")
	check(skies.size() == 6 and skies.all(func(id: String) -> bool: return rooms[id].backdrop == "school")
			and ResourceLoader.exists("res://assets/outdoor/backdrop_school.png"),
			"the six outdoor rooms of the school show the school sky %s" % [skies.map(func(id: String) -> String: return rooms[id].backdrop)])
	game_state.fake_release = true
	check(not game_state.BUILDINGS["school"].get("dev_only", false) and game_state.menu_buildings().has("school"),
			"the old school is finished: in the menu of release builds too")
	game_state.fake_release = false


func test_palace() -> void:
	var rooms := load_rooms()

	print("== Rooms: every exit leads to an existing room and spawn")
	var broken := []
	for id in rooms:
		for e in room_exits(rooms[id]):
			if not rooms.has(e["target"]) or rooms[e["target"]].get_node_or_null("Spawns/" + e["spawn"]) == null:
				broken.append("%s -> %s/%s" % [id, e["target"], e["spawn"]])
	check(broken.is_empty(), "all doors, stairs and ladders lead somewhere %s" % [broken])
	var wormholes := []
	for id in rooms:
		for e in room_exits(rooms[id]):
			if rooms.has(e["target"]) and rooms[e["target"]].building != rooms[id].building:
				wormholes.append("%s -> %s" % [id, e["target"]])
	check(wormholes.is_empty(), "no exit leads into another building %s" % [wormholes])

	print("== Rooms: every spawn stands on the ground or on a ladder")
	var floating := []
	for id in rooms:
		var spawns: Node = rooms[id].get_node_or_null("Spawns")
		if spawns == null:
			continue
		for m in spawns.get_children():
			var feet: Vector2 = m.position
			if not solid_at(rooms[id], feet + Vector2(0, 2)) and not on_ladder(rooms[id], feet):
				floating.append("%s/%s %s" % [id, m.name, feet])
	check(floating.is_empty(), "no spawn hangs in the air %s" % [floating])

	print("== Rooms: no walker starts stuck in a wall or a ramp")
	# A walker whose body overlaps the world at the start only jitters on the spot (school_aula).
	var stuck := []
	var walker_size: Vector2 = load("res://scripts/walker.gd").SIZE
	for id in rooms:
		var ramps := []
		for r in nodes_with_script(rooms[id], "ramp.gd"):
			var shape := PackedVector2Array()
			var at: Vector2 = room_pos(r, rooms[id])
			for p in r.polygon():
				shape.append(at + p)
			ramps.append(shape)
		for w in nodes_with_script(rooms[id], "walker.gd"):
			var feet: Vector2 = room_pos(w, rooms[id])
			var half: float = walker_size.x / 2.0 - 1.0
			var inside := false
			var y: float = feet.y - walker_size.y + 1.0
			while y <= feet.y - 1.0 and not inside:
				var x: float = feet.x - half
				while x <= feet.x + half and not inside:
					var pt := Vector2(x, y)
					inside = solid_at(rooms[id], pt)
					x += 2.0
				y += 2.0
			# On a slope the corners of the body always dip in a little: only the feet must be above it.
			for shape in ramps:
				inside = inside or Geometry2D.is_point_in_polygon(feet + Vector2(0, -4), shape)
			if inside:
				stuck.append("%s/%s %s" % [id, w.name, feet])
	check(stuck.is_empty(), "no walker starts inside a wall or a ramp %s" % [stuck])

	print("== Rooms: pickups do not overlap, no tile reaches into a door")
	# Two things on one spot hide each other (a coin under an item, a badge on a key). Coins in a row
	# next to an item (32 px apart) are fine.
	var piled := []
	var into_doors := []
	for id in rooms:
		var pickups := []
		for file in ["item_pickup.gd", "key_pickup.gd", "armor_pickup.gd", "treasure.gd", "coin.gd"]:
			for p in nodes_with_script(rooms[id], file):
				pickups.append([p, file == "coin.gd"])
		for i in pickups.size():
			for j in range(i + 1, pickups.size()):
				if pickups[i][1] and pickups[j][1]:
					continue
				var limit := 24.0 if pickups[i][1] or pickups[j][1] else 48.0
				var a: Vector2 = room_pos(pickups[i][0], rooms[id])
				var b: Vector2 = room_pos(pickups[j][0], rooms[id])
				if a.distance_to(b) < limit:
					piled.append("%s: %s / %s" % [id, pickups[i][0].name, pickups[j][0].name])
		# A platform touching a door or stairs looks as if the door went into it (8 px of air above).
		for d in nodes_with_script(rooms[id], "door.gd"):
			var feet: Vector2 = room_pos(d, rooms[id])
			var half: float = 24.0 if d.kind == "door" else 32.0
			var hit := false
			var y: float = feet.y - 88.0
			while y <= feet.y - 1.0 and not hit:
				var x: float = feet.x - half + 1.0
				while x <= feet.x + half - 1.0 and not hit:
					hit = solid_at(rooms[id], Vector2(x, y))
					x += 4.0
				y += 4.0
			if hit:
				into_doors.append("%s/%s" % [id, d.name])
	check(piled.is_empty(), "no two pickups lie on the same spot %s" % [piled])
	check(into_doors.is_empty(), "no tile or block reaches into a door or stairs %s" % [into_doors])

	print("== Rooms: a ladder through a floor ends flush with it")
	# Only the top end of a ladder is solid (one-way). A ladder sticking up above a floor leaves
	# the hole in that floor open: walking sideways, Arnold drops into the shaft.
	var open_holes := []
	for id in rooms:
		for c in nodes_with_script(rooms[id], "climbable.gd"):
			if c.kind != "ladder":
				continue
			var top: Vector2 = room_pos(c, rooms[id])
			var y: float = top.y + 32.0
			while y < top.y + c.height:
				var floor_here: bool = solid_at(rooms[id], Vector2(top.x - 32, y + 16)) \
						and solid_at(rooms[id], Vector2(top.x + 32, y + 16)) \
						and not solid_at(rooms[id], Vector2(top.x - 32, y - 16)) \
						and not solid_at(rooms[id], Vector2(top.x, y + 16))
				if floor_here:
					open_holes.append("%s/%s at y %d" % [id, c.name, y])
				y += 32.0
	check(open_holes.is_empty(), "no ladder leaves an open hole in a floor %s" % [open_holes])

	print("== Rooms: ladders are short (rule, only a warning)")
	var long_ladders := 0
	for id in rooms:
		if rooms[id].building == "test":
			continue
		for c in nodes_with_script(rooms[id], "climbable.gd"):
			if c.kind == "ladder" and c.height > c.MAX_CLIMB_LENGTH:
				long_ladders += 1
				print("  WARN  %s/%s is %d px long (rule: at most %d)" % [id, c.name, c.height, c.MAX_CLIMB_LENGTH])
	check(true, "long ladders reported: %d" % long_ladders)
	var hint_builder: RefCounted = load("res://tools/room_builder.gd").new()
	var ladder_grid := func(top: int) -> Array:
		var g := []
		for r in 23:
			g.append(("H" if r >= top and r < 20 else ".") + ".".repeat(39))
		return g
	var ladder_hints := func(grid: Array) -> Array:
		return hint_builder.gap_hints(grid).filter(func(h: String) -> bool: return h.begins_with("ladder"))
	check(ladder_hints.call(ladder_grid.call(10)).is_empty(), "a ladder of 10 tiles (320 px) is fine for the builder")
	check(ladder_hints.call(ladder_grid.call(5)).size() == 1, "a longer ladder gives a builder hint")
	var platform_grid := func(row: int) -> Array:
		var g := []
		for r in 23:
			g.append("#".repeat(40) if r >= 20 else ("..........=====" + ".".repeat(25) if r == row else ".".repeat(40)))
		return g
	check(hint_builder.reach_hints(platform_grid.call(17)).is_empty(), "a platform 96 px above the floor can be reached")
	check(hint_builder.reach_hints(platform_grid.call(16)).size() == 1, "a platform 128 px above the floor gives a builder hint")

	print("== Rooms: enemy slots keep their distance to the entrances")
	var crowded := []
	for id in rooms:
		var enemies: Node = rooms[id].get_node_or_null("Enemies")
		var spawns: Node = rooms[id].get_node_or_null("Spawns")
		if enemies == null or enemies.get_child_count() == 0 or spawns == null or rooms[id].all_enemies:
			continue
		for m in spawns.get_children():
			var usable := 0
			for e in enemies.get_children():
				if rooms[id].slot_allowed(e, m.position.x) and rooms[id].slot_tier(e) == "beginner":
					usable += 1
			if usable == 0:
				crowded.append("%s/%s" % [id, m.name])
	check(crowded.is_empty(), "from every entrance at least one beginner slot can be rolled %s" % [crowded])

	print("== Rooms: enemy slot tiers")
	var bad_tiers := []
	var tier_table := {}  # building -> tier -> slots
	for id in rooms:
		var enemies: Node = rooms[id].get_node_or_null("Enemies")
		if enemies == null:
			continue
		var b: String = rooms[id].building
		if not tier_table.has(b):
			tier_table[b] = {"rooms": 0, "beginner": 0, "advanced": 0, "expert": 0}
		tier_table[b]["rooms"] += 1
		for e in enemies.get_children():
			var t: String = rooms[id].slot_tier(e)
			if not t in game_state.ENEMY_TIERS:
				bad_tiers.append("%s/%s (%s)" % [id, e.name, t])
			else:
				tier_table[b][t] += 1
	check(bad_tiers.is_empty(), "every enemy slot has a known tier %s" % [bad_tiers])
	for b in tier_table:
		print("    %s: %s" % [b, tier_table[b]])

	print("== Rooms: things to pick up lie away from the entrances")
	var room_rules: Script = load("res://scripts/room.gd")
	var too_close := []
	for id in rooms:
		if rooms[id].building == "test" or rooms[id].get_node_or_null("Spawns") == null:
			continue
		for script_name in ["key_pickup.gd", "item_pickup.gd", "armor_pickup.gd", "treasure.gd"]:
			for p in nodes_with_script(rooms[id], script_name):
				var at: Vector2 = p.position + p.get_parent().position  # rooms are not in the tree here
				for m in rooms[id].get_node("Spawns").get_children():
					if absf(at.x - m.position.x) < room_rules.MIN_PICKUP_DISTANCE \
							and absf(at.y - m.position.y) < room_rules.PICKUP_PATH_HEIGHT:
						too_close.append("%s/%s (%s)" % [id, p.name, m.name])
	check(too_close.is_empty(), "nothing lies within %d px of an entrance on Arnold's path %s"
			% [room_rules.MIN_PICKUP_DISTANCE, too_close])

	print("== Rooms: Arnold arrives standing in the door he came through")
	var off_door := []
	for id in rooms:
		for d in nodes_with_script(rooms[id], "door.gd"):
			var there: Node = rooms.get(d.target_room)
			var marker: Node = there.get_node_or_null("Spawns/" + d.target_spawn) if there else null
			if marker == null:
				continue
			var in_door := false
			for back in nodes_with_script(there, "door.gd"):
				if back.target_room == id:
					var at: Vector2 = back.position + back.get_parent().position
					in_door = in_door or at.distance_to(marker.position) < 1.0
			if not in_door:
				off_door.append("%s/%s" % [d.target_room, d.target_spawn])
	check(off_door.is_empty(), "every door spawn stands on the door back %s" % [off_door])

	print("== Town palace, castle ruin, school: wall tones by floor")
	var tones_ok := true
	for id in rooms:
		if rooms[id].building in ["town_palace", "ruin", "school"] and rooms[id].tone != "outdoor":
			var y: int = rooms[id].map_cell.y
			var want := "light" if y < 0 else ("mid" if y == 0 else "dark")
			if rooms[id].tone != want:
				tones_ok = false
				print("        %s is %s, expected %s" % [id, rooms[id].tone, want])
	check(tones_ok, "upper floors light, ground floor mid, cellars dark")
	var court: Node = rooms.get("palace_courtyard")
	check(court != null and court.tone == "outdoor" and court.backdrop == "day" and court.room_number == 13,
			"the town palace has its courtyard (outdoor, day, #13)")
	if court != null:
		var court_exits := room_exits(court)
		check(court_exits.size() == 1 and court_exits[0]["target"] == "room_01",
				"the courtyard leads back into the entrance hall only")
		var hall_door: Node = rooms["room_01"].get_node_or_null("Doors/ToCourtyard")
		check(hall_door != null and hall_door.style == "oak_arched" and hall_door.required_key == ""
				and hall_door.required_item == "", "the hall door to the courtyard is the open oak main door")
		# Only the firewood of the fireplace gag and the pumpkin cushion (a curiosity) lie there, needed for nothing.
		var court_items: Array = nodes_with_script(court, "item_pickup.gd").map(func(n: Node) -> String: return n.item_id)
		check(nodes_with_script(court, "key_pickup.gd").is_empty() and court_items == ["firewood", "pumpkin_cushion"]
				and nodes_with_script(court, "hazard.gd").is_empty(), "nothing needed and no hazards in the courtyard")
		var court_beginner: Array = court.get_node("Enemies").get_children().filter(
				func(e: Node) -> bool: return court.slot_tier(e) == "beginner")
		check(court_beginner.size() == 3, "the courtyard has three beginner enemy slots")

	print("== Town palace: reachability")
	var palace := []
	for id in rooms:
		if rooms[id].building == "town_palace":
			palace.append(id)
	check(palace.size() >= 10, "the town palace has its rooms (%d)" % palace.size())
	var reach := reachable(rooms, "town_palace")
	check(reach.size() == palace.size(), "every room can be reached with the keys found on the way %s" % [
			palace.filter(func(id: String) -> bool: return not reach.has(id))])
	var treasure_rooms := palace.filter(func(id: String) -> bool:
			return not nodes_with_script(rooms[id], "treasure.gd").is_empty())
	check(treasure_rooms.size() == 1 and reach.has(treasure_rooms[0]), "the treasure can be reached (%s)" % [treasure_rooms])
	var colors := []
	for id in palace:
		for key in nodes_with_script(rooms[id], "key_pickup.gd"):
			colors.append(key.key_color)
			var without := reachable(rooms, "town_palace", "key:" + key.key_color)
			check(without.has(id), "the %s key does not lie behind a %s door" % [key.key_color, key.key_color])
	for color in ["red", "green", "blue"]:
		check(colors.has(color), "the palace has a %s key" % color)
	var gates := 0
	for id in palace:
		for gate in nodes_with_script(rooms[id], "gate.gd"):
			gates += 1
			var lever_id: String = gate.lever if gate.lever.contains("/") else "%s/%s" % [id, gate.lever]
			var parts := lever_id.split("/")
			var lever_room: Node = rooms.get(parts[0])
			check(lever_room != null and reach.has(parts[0]) and lever_room.get_node_or_null("Mechanics/" + parts[1]) != null,
					"the lever of %s/%s exists in a reachable room (%s)" % [id, gate.name, lever_id])
	check(gates >= 1, "the palace has a lever with a gate")
	# Tools: every tool a door, lever or gate needs can be found without passing that place.
	var needed := {}
	for id in palace:
		for n in nodes_with_script(rooms[id], "door.gd") + nodes_with_script(rooms[id], "lever.gd") \
				+ nodes_with_script(rooms[id], "gate.gd"):
			if n.required_item != "":
				needed[n.required_item] = "%s/%s" % [id, n.name]
	for item_id in needed:
		var without_item := reachable(rooms, "town_palace", item_id)
		var lying := []
		for id in without_item:
			for pickup in nodes_with_script(rooms[id], "item_pickup.gd"):
				lying.append(pickup.item_id)
		var found: bool = lying.has(item_id) or (game_state.RECIPES.has(item_id)
				and game_state.RECIPES[item_id].all(func(part: String) -> bool: return lying.has(part)))
		check(found, "the %s for %s can be found before it is needed" % [item_id, needed[item_id]])
	check(needed.has("crank") and needed.has("meat_hook"), "the palace uses the crank and the meat hook")
	check_chair_spots(rooms, palace, reach, "palace")
	var counts := {}
	for id in palace:
		for t in ["secret_wall.gd", "spider.gd", "walker.gd"]:
			counts[t] = counts.get(t, 0) + nodes_with_script(rooms[id], t).size()
		for c in nodes_with_script(rooms[id], "climbable.gd"):
			counts[c.kind] = counts.get(c.kind, 0) + 1
	check(counts.get("secret_wall.gd", 0) >= 1 and counts.get("spider.gd", 0) >= 1 and counts.get("walker.gd", 0) >= 2
			and counts.get("ladder", 0) >= 2 and counts.get("rope", 0) >= 1,
			"secret wall, spider, walkers, ladders and a rope are in it %s" % [counts])
	test_ruin(rooms)
	test_school_building(rooms)
	check_seesaws(rooms, ["test_seesaw"], ["test_seesaw"], "seesaw test room")
	print("== Rooms: on foot every entrance reaches every other (mechanisms solved)")
	var blocked := []
	for id in rooms:
		if rooms[id].building != "test":
			for pair in walk_blocked(rooms[id]):
				blocked.append("%s: %s" % [id, pair])
	check(blocked.is_empty(), "no room blocks the way between its entrances %s" % [blocked])
	# The check itself: the schoolyard with the old seesaw ledge, a block down to the floor in the middle.
	var probe: Node = rooms["school_playground"].duplicate()
	var probe_tiles := probe.get_node("Tiles") as TileMapLayer
	for row in range(16, 20):
		for col in range(20, 26):
			probe_tiles.set_cell(Vector2i(col, row), 0, Vector2i(0, 0))
	check(not walk_blocked(probe).is_empty(), "a block too high to jump between two doors is found")
	probe.free()
	# And the stairwell without its ladder: from the foyer side nobody gets onto the stairs.
	probe = rooms["school_stairwell"].duplicate()
	for c in nodes_with_script(probe, "climbable.gd"):
		c.free()
	check(walk_blocked(probe).has("from_foyer -> from_hall_upper"), "stairs that can only be climbed from one side are found")
	probe.free()
	free_rooms(rooms)

	print("== Room builder")
	var builder: RefCounted = load("res://tools/room_builder.gd").new()
	var rows := []
	for r in 23:
		var row := "#" + ".".repeat(38) + "#"
		if r == 0 or r >= 20:
			row = "#".repeat(40)
		rows.append(row)
	rows[19] = "#...S...H.....c........................#"
	rows[18] = "#...S...H..............................#"
	rows[17] = "#..=====H..............................#"
	for r in [20, 21, 22]:
		rows[r] = "#####~~~~###________###############H####"
	var text := "title: Builder Test\nbuilding: test\nmap_cell: 9,9\nnumber: 99\n" + "\n".join(rows) + "\n" \
			+ "door ToX at=30,19 target=room_01/start key=red label=\"Test door\"\n" \
			+ "ladder Shaft at=35,21 down=room_01/start\n" \
			+ "spawn start at=20,19\n" \
			+ "enemy W1 walker at=25,19 direction=1\n"
	var sketch: Dictionary = builder.parse(text)
	check(sketch["ok"], "a sketch parses (%s)" % sketch["error"])
	var room: Node = builder.build(sketch, "builder_test")
	check(room != null, "and builds (%s)" % builder.last_error)
	if room != null:
		var tiles: TileMapLayer = room.get_node("Tiles")
		check(tiles.get_cell_source_id(Vector2i(0, 0)) != -1 and tiles.get_cell_source_id(Vector2i(4, 17)) != -1,
				"stone and wood become tiles")
		check(tiles.get_cell_source_id(Vector2i(4, 18)) == -1 and room.get_node_or_null("Secrets/SecretWall1") != null
				and room.get_node("Secrets/SecretWall1").size == Vector2(32, 64), "a secret wall is a node, not a tile")
		var look: TileMapLayer = room.get_node_or_null("Secrets/SecretWall1/Look")
		check(look != null and look.get_used_cells().size() == 2 and not look.collision_enabled,
				"the secret wall carries its own stone tiles without collision")
		check(room.tone == "light" and tiles.tile_set.resource_path.ends_with("castle_default_light.tres"),
				"without a tone line the room is light")
		var door: Node = room.get_node("Doors/ToX")
		check(door.position == Vector2(976, 640) and door.target_room == "room_01" and door.required_key == "red"
				and door.label == "Test door", "a door gets position, target, key and label")
		var shaft: Node = room.get_node_or_null("Climbables/Shaft")
		check(shaft != null and shaft.exit_down_room == "room_01" and is_equal_approx(shaft.height, 80.0),
				"a named ladder gets its exit and ends at the room edge")
		check(room.get_node("Climbables/Ladder1").position == Vector2(272, 544), "a ladder starts at the top of its column")
		check(room.get_node_or_null("Hazards/Water1") != null and room.get_node("Hazards/Water1").size == Vector2(128, 80)
				and room.get_node_or_null("Hazards/Pit1") != null, "water and pits become hazards (cut at the room edge)")
		check(room.get_node_or_null("Items/Coin1") != null and room.get_node("Enemies/W1").direction == 1,
				"coins from the grid, enemy properties from the object line")
		check(room.room_number == 99 and room.map_cell == Vector2i(9, 9) and room.building == "test", "header values")
		room.free()
	var path := "user://builder_test.tscn"
	DirAccess.remove_absolute(path)
	check(builder.save(sketch, "builder_test", path, false) == "built", "save builds a new room")
	check(builder.save(sketch, "builder_test", path, false) == "skipped (exists)", "an existing room is never overwritten")
	check(builder.save(sketch, "builder_test", path, true) == "built", "only replace overwrites it")
	var loaded: Node = (load(path) as PackedScene).instantiate()
	check(loaded.get_node_or_null("Doors/ToX") != null and loaded.get_node("Tiles").get_used_cells().size() > 50,
			"the saved scene loads with its tiles and doors")
	loaded.free()
	DirAccess.remove_absolute(path)
	var dark_sketch: Dictionary = builder.parse(text.replace("number: 99\n", "number: 99\ntone: dark\n"))
	var dark_room: Node = builder.build(dark_sketch, "builder_test")
	check(dark_room != null and dark_room.tone == "dark"
			and dark_room.get_node("Tiles").tile_set.resource_path.ends_with("castle_default_dark.tres"),
			"tone: dark picks the dark TileSet")
	if dark_room != null:
		dark_room.free()
	check(builder.build(builder.parse(text.replace("number: 99\n", "number: 99\ntone: pink\n")), "x") == null,
			"an unknown tone is an error")
	var bad: Dictionary = builder.parse(text.replace(rows[0] + "\n", rows[0] + "#\n"))
	check(not bad["ok"] and bad["error"].contains("line 5"), "a wrong row length names the line (%s)" % bad["error"])
	bad = builder.parse(text.replace("ladder Shaft", "ladder Shaft wrong"))
	check(not bad["ok"], "a broken object line is an error")
	var no_ladder: Dictionary = builder.parse(text.replace("at=35,21", "at=34,21"))
	check(builder.build(no_ladder, "x") == null and builder.last_error.contains("no ladder"), "a ladder line needs a ladder")
	check(not builder.gap_hints(sketch["grid"]).is_empty(), "wide gaps give a hint")

	print("== Room builder: ramps")
	var ramp_rows := []
	for r in 23:
		ramp_rows.append("#".repeat(40) if r >= 20 or r == 0 else "#" + ".".repeat(38) + "#")
	ramp_rows[17] = ramp_rows[17].substr(0, 7) + "/" + ramp_rows[17].substr(8, 12) + "BACKSLASH" + ramp_rows[17].substr(21)
	ramp_rows[18] = ramp_rows[18].substr(0, 6) + "/" + ramp_rows[18].substr(7, 14) + "BACKSLASH" + ramp_rows[18].substr(22)
	ramp_rows[19] = ramp_rows[19].substr(0, 5) + "/" + ramp_rows[19].substr(6, 16) + "BACKSLASH" + ramp_rows[19].substr(23)
	var ramp_text := "title: Ramps\nbuilding: test\nmap_cell: 0,0\nnumber: 99\n" + "\n".join(ramp_rows).replace("BACKSLASH", "\\") \
			+ "\nramp Flat at=10,19 steps=2 step_width=64 direction=left\n"
	var ramp_sketch: Dictionary = builder.parse(ramp_text)
	check(ramp_sketch["ok"], "a sketch with ramps parses (%s)" % ramp_sketch["error"])
	var ramp_room: Node = builder.build(ramp_sketch, "ramps")
	check(ramp_room != null, "and builds (%s)" % builder.last_error)
	if ramp_room != null:
		var r1: Node = ramp_room.get_node_or_null("Ramps/Ramp1")
		var r2: Node = ramp_room.get_node_or_null("Ramps/Ramp2")
		var flat: Node = ramp_room.get_node_or_null("Ramps/Flat")
		check(r1 != null and r1.direction == "right" and r1.steps == 3 and r1.step_width == 32.0
				and r1.position == Vector2(160, 640), "a chain of / is one 45-degree ramp up to the right")
		check(r2 != null and r2.direction == "left" and r2.steps == 3 and r2.position == Vector2(736, 640),
				"a chain of \\ is one ramp up to the left")
		check(flat != null and flat.direction == "left" and flat.steps == 2 and flat.step_width == 64.0
				and flat.position == Vector2(352, 640), "a ramp line builds a flatter ramp")
		ramp_room.free()
	check(builder.build(builder.parse(ramp_text.replace("direction=left", "direction=up")), "x") == null,
			"a ramp line with a wrong direction is an error")

	print("== Room builder: back wall")
	var wall_text := ramp_text + "backwall Back at=1,2 size=38,18 texture=school_brick tone=dark shade=0.9\n"
	var wall_room: Node = builder.build(builder.parse(wall_text), "walls")
	check(wall_room != null, "a sketch with a back wall builds (%s)" % builder.last_error)
	if wall_room != null:
		var back: Node = wall_room.get_node_or_null("Backwalls/Back")
		check(back != null and back.position == Vector2(32, 64) and back.size == Vector2(1216, 576)
				and back.texture == "school_brick" and back.tone == "dark" and is_equal_approx(back.shade, 0.9),
				"backwall: position, size, texture, tone and shade from the line")
		check(wall_room.get_node("Backwalls").get_index() == wall_room.get_node("Background").get_index() + 1
				and wall_room.get_node("Backwalls").get_index() < wall_room.get_node("Tiles").get_index(),
				"the back wall lies right above the background, below the tiles")
		wall_room.free()
	var plain_room: Node = builder.build(builder.parse(ramp_text), "x")
	check(plain_room.get_node_or_null("Backwalls") == null, "a room without a back wall gets no Backwalls node")
	plain_room.free()
	check(builder.build(builder.parse(wall_text.replace("size=38,18", "size=40,18")), "x") == null
			and builder.last_error.contains("leaves the room"), "a back wall outside the room is a clear error: %s" % builder.last_error)
	check(builder.build(builder.parse(wall_text.replace("texture=school_brick", "texture=nothing")), "x") == null
			and builder.last_error.contains("not found"), "an unknown back wall texture is an error")
	var backwall_script: Script = load("res://scripts/backwall.gd")
	for tone in backwall_script.TONES:
		check(ResourceLoader.exists(backwall_script.texture_path("school_brick", tone)), "back wall texture school_brick %s exists" % tone)


## Puts an item pickup into the current room at x (on the floor of test_mechanics).
func spawn_pickup(node_name: String, item_id: String, x: float) -> Node:
	var pickup: Node = (load("res://scenes/item_pickup.tscn") as PackedScene).instantiate()
	pickup.name = node_name
	pickup.item_id = item_id
	pickup.position = Vector2(x, 616)
	main.room.get_node("Items").add_child(pickup)
	return pickup


func test_food(player: CharacterBody2D) -> void:
	print("== Boost food (pure functions)")
	var gs: Node = game_state
	var stuffed: int = gs.BOOST_STUFFED
	var food: int = gs.PORTION_FOOD
	var drink: int = gs.PORTION_DRINK
	var full: int = gs.BOOST_FULL
	check(food == 2 and drink == 1 and full == 6, "food 2 points, drink 1, full at 6")
	check(gs.eat_step(0, food) == 2 and gs.eat_step(2, food) == 4 and gs.eat_step(4, food) == full
			and gs.eat_step(full, food) == -1, "bites: 0 -> 2 -> 4 -> full, refused while full")
	var sips: Array = []
	var p := 0
	while p >= 0 and sips.size() < 10:
		p = gs.eat_step(p, drink)
		sips.append(p)
	check(sips == [1, 2, 3, 4, 5, 6, -1], "sips: 0 -> 1 -> ... -> 6 = full, then refused (%s)" % [sips])
	check(gs.eat_step(gs.eat_step(gs.eat_step(2, drink), drink), food) == full and gs.eat_step(5, food) == full,
			"mixed: 2 + 1 + 1 + 2 = full; a bite beyond 6 makes full, too")
	check(gs.stage_of(0) == 0 and gs.stage_of(1) == 0 and gs.stage_of(2) == 1 and gs.stage_of(3) == 1
			and gs.stage_of(4) == 2 and gs.stage_of(5) == 2 and gs.stage_of(6) == stuffed, "stage = points / 2, full at 6")
	check(gs.boost_decay(6) == 0 and gs.boost_decay(5) == 3 and gs.boost_decay(3) == 1 and gs.boost_decay(1) == 0
			and gs.boost_decay(2) == 0 and gs.boost_decay(0) == 0, "timer runs out: one stage (2 points) down, full -> 0")
	check(gs.boost_duration(1) == gs.BOOST_STAGE_TIME, "a single sip runs the timer, too")
	check(gs.is_drink("cola_bottle") and gs.is_drink("herb_lemonade") and not gs.is_drink("pie")
			and not gs.is_drink("energy_drink_can"), "cola and lemonade are drinks")
	check(gs.item_portion("cola_bottle") == drink and gs.item_portion("pie") == food, "portions of drink and food")
	var pickup_script: Script = load("res://scripts/item_pickup.gd")
	check(pickup_script.full_text(false, false) == "Whoa. I'm stuffed." and pickup_script.full_text(true, false) == "Whoa. I'm sloshing."
			and pickup_script.full_text(false, true) == "Nope. Not another bite."
			and pickup_script.full_text(true, true) == "Nope. Not another drop.", "own lines for food and drinks")
	var never_slower := true
	for stage in [0, 1, 2, stuffed, -1, 7]:
		never_slower = never_slower and gs.speed_factor(stage) >= 1.0 and gs.climb_factor(stage) >= 1.0
	check(never_slower, "never slower than normal")
	check(gs.speed_factor(0) == 1.0 and gs.speed_factor(2) > gs.speed_factor(1) and gs.speed_factor(1) > 1.0
			and gs.speed_factor(stuffed) == 1.0, "stage 1 and 2 are faster, stuffed is normal")
	check(gs.boost_duration(2) == gs.BOOST_STAGE_TIME and gs.boost_duration(full) == gs.STUFFED_TIME
			and gs.boost_duration(0) == 0.0, "stage times")

	print("== Boost food")
	gs.reset("beginner")
	await main._transition("test_mechanics", "from_stomp", false, false)
	gs.lives = 3
	await place(player, Vector2(300, 640))
	var normal_speed := await walk_speed(player)
	spawn_pickup("Pie1", "pie", 900)
	await place(player, Vector2(900, 640))
	check(gs.boost_stage == 1 and gs.lives == 3, "eating gives boost stage 1, no life (%d)" % gs.boost_stage)
	check(gs.is_collected("test_mechanics/Pie1") and not gs.has_item("pie"),
			"eaten food counts as collected and is not in the inventory")
	check(main.hud._toast.text == "You eat the pie.", "message: %s" % main.hud._toast.text)
	check(main.hud._boost_box.visible and main.hud._boost_label.text == "Boost", "the HUD shows the boost")
	await place(player, Vector2(300, 640))
	var boost_speed := await walk_speed(player)
	check(boost_speed > normal_speed * 1.05, "Arnold walks faster (%.0f -> %.0f px/s)" % [normal_speed, boost_speed])
	spawn_pickup("Crisps1", "chips_bag", 800)
	await place(player, Vector2(800, 640))
	check(gs.boost_stage == 2, "second bite: stage 2")
	spawn_pickup("Bears1", "gummy_bears", 700)
	await place(player, Vector2(700, 640))
	check(gs.is_stuffed() and player.get_node("Bubble").text == "Whoa. I'm stuffed.", "third bite: full")
	check(main.hud._boost_label.text == "Full", "the HUD shows full")
	var refused: Node = spawn_pickup("Cola1", "cola_bottle", 1000)
	await place(player, Vector2(1000, 640))
	check(gs.is_stuffed() and not gs.is_collected("test_mechanics/Cola1") and is_instance_valid(refused)
			and not refused.is_queued_for_deletion(), "while full a drink stays where it is")
	check(player.get_node("Bubble").text == "Nope. Not another drop.", "Arnold refuses the drink")
	await place(player, Vector2(300, 640))
	var stuffed_speed := await walk_speed(player)
	check(absf(stuffed_speed - normal_speed) < normal_speed * 0.03, "full: normal speed again")
	gs.tick_boost(gs.STUFFED_TIME + 0.1)
	check(gs.boost_points == 0, "after the full time: normal")
	await frames(2)
	check(not main.hud._boost_box.visible, "the HUD hides the boost")
	await place(player, Vector2(1000, 640))
	check(gs.boost_points == 1 and gs.boost_stage == 0 and gs.is_collected("test_mechanics/Cola1"),
			"coming back later, Arnold drinks it: half a stage")
	await frames(2)
	check(main.hud._boost_box.visible and main.hud._boost_label.text == "Boost", "one sip shows the boost bar")
	gs.boost_points = 5
	spawn_pickup("Lemonade1", "herb_lemonade", 600)
	await place(player, Vector2(600, 640))
	check(gs.is_stuffed() and player.get_node("Bubble").text == "Whoa. I'm sloshing.", "full by a drink: sloshing")
	var refused_food: Node = spawn_pickup("Pie2", "pie", 500)
	await place(player, Vector2(500, 640))
	check(is_instance_valid(refused_food) and not gs.is_collected("test_mechanics/Pie2")
			and player.get_node("Bubble").text == "Nope. Not another bite.", "Arnold refuses food")
	gs.reset_boost()
	gs.eat(gs.PORTION_FOOD)
	gs.eat()
	gs.tick_boost(gs.BOOST_STAGE_TIME - 1.0)
	check(gs.boost_stage == 2, "the timer is still running")
	gs.tick_boost(2.0)
	check(gs.boost_stage == 1 and is_equal_approx(gs.boost_share(), 1.0), "time up: one stage down, timer full again")
	gs.tick_boost(gs.BOOST_STAGE_TIME + 0.1)
	check(gs.boost_stage == 0, "and then normal")
	gs.eat()
	gs.from_dict(gs.to_dict())
	check(gs.boost_stage == 0, "the boost is not saved: after loading Arnold is normal")
	gs.reset("relaxed")
	await main._transition("test_mechanics", "from_stomp", false, false)
	spawn_pickup("Leg1", "chicken_leg", 900)
	await place(player, Vector2(900, 640))
	check(gs.boost_stage == 1 and not gs.has_item("chicken_leg"), "relaxed: food is a boost, too")
	check(gs.ITEMS["pie"]["kind"] == "food" and gs.ITEMS["pie"].has("eat"), "food has an eat text")

	print("== First aid kit")
	gs.reset("beginner")
	await main._transition("test_mechanics", "from_stomp", false, false)
	check(gs.max_lives() == 5 and not gs.gain_life(), "full lives: no life to gain")
	var kit: Node = spawn_pickup("Kit1", "first_aid_kit", 900)
	await place(player, Vector2(900, 640))
	check(gs.lives == 5 and not gs.is_collected("test_mechanics/Kit1") and is_instance_valid(kit)
			and not kit.is_queued_for_deletion(), "with full lives the kit stays where it is")
	check(main.hud._toast.text == "Not hurt right now.", "message: %s" % main.hud._toast.text)
	gs.lives = 3
	await place(player, Vector2(760, 640))
	await place(player, Vector2(900, 640))
	check(gs.lives == 4 and gs.is_collected("test_mechanics/Kit1") and not gs.has_item("first_aid_kit"),
			"a missing life: the kit gives one back")
	check(main.hud._toast.text == "You patch yourself up. +1 life", "message: %s" % main.hud._toast.text)
	gs.reset("relaxed")
	await main._transition("test_mechanics", "from_stomp", false, false)
	spawn_pickup("Kit2", "first_aid_kit", 900)
	await place(player, Vector2(900, 640))
	check(gs.has_item("first_aid_kit"), "with infinite lives the kit is a normal item")
	var kits := 0
	var dir := "res://scenes/rooms/"
	for file in ResourceLoader.list_directory(dir):
		var state: SceneState = (load(dir + file) as PackedScene).get_state() if file.ends_with(".tscn") else null
		if state:
			for i in state.get_node_count():
				for k in state.get_node_property_count(i):
					if state.get_node_property_name(i, k) == "item_id" and state.get_node_property_value(i, k) == "first_aid_kit":
						kits += 1
	check(kits >= 1 and kits <= 3, "a few first aid kits in the rooms (%d)" % kits)
	gs.reset("beginner")


## Walking speed in px/s after holding right for a moment.
func walk_speed(player: CharacterBody2D) -> float:
	Input.action_press("move_right")
	await frames(20)
	var speed := player.velocity.x
	Input.action_release("move_right")
	await frames(10)
	return speed


## Every flyer in a real room passes near enough above some floor or ledge that Arnold's jump
## clearly reaches its body: his collision box reaches 108 + 44 = 152 px above the floor, his hat
## about 20 px more. A flyer between those heights looks hit but is not (Ralf 08.12.2026).
func test_flyer_reach() -> void:
	print("== Flyers: within reach of a jump")
	const MAX_GAP := 135.0  # body bottom above the nearest floor near the path, at the lowest point
	var had_switch: Dictionary = game_state.switches.duplicate()
	game_state.switches["ruin_gatehouse/Lever"] = true  # the lowered drawbridge is a floor too
	var view := SubViewport.new()  # own 2D world: the rooms here never touch the running game
	root.add_child(view)
	var too_high: Array[String] = []
	var count := 0
	for file in ResourceLoader.list_directory("res://scenes/rooms/"):
		if file.get_extension() != "tscn" or file.begins_with("test_"):
			continue
		var room: Node2D = (load("res://scenes/rooms/" + file) as PackedScene).instantiate()
		view.add_child(room)
		await frames(2)
		var space := room.get_world_2d().direct_space_state
		for e in room.get_node("Enemies").get_children():
			if not e.get_script().resource_path.ends_with("flyer.gd"):
				continue
			count += 1
			var best := INF
			for k in 11:
				var p: Vector2 = e.position + e.travel * (k / 10.0)
				for dx in range(-128, 129, 16):
					var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(
							p + Vector2(dx, 10), Vector2(p.x + dx, 760), 1))
					if not hit.is_empty():
						best = minf(best, hit.position.y - (p.y + e.BODY_SIZE.y / 2.0))
			if best > MAX_GAP:
				too_high.append("%s/%s (%d px)" % [file.get_basename(), e.name, best])
		room.free()
	view.queue_free()
	game_state.switches = had_switch
	check(count > 20 and too_high.is_empty(), "all %d flyers fly low enough to be reached by a jump %s" % [count, too_high])


func test_curiosities(player: CharacterBody2D) -> void:
	print("== Curiosities")
	var map: CanvasLayer = main.get_node("Map")
	game_state.reset("beginner")
	var total: int = map.curiosity_candidates("town_palace")
	check(total >= 13, "the town palace has at least 13 curiosities (%d)" % total)
	check(map.curiosity_candidates("ruin") >= 17, "the castle ruin has at least 17 curiosities (%d)" % map.curiosity_candidates("ruin"))
	check(map.curiosity_candidates("school") >= 11, "the old school has at least 11 curiosities (%d)" % map.curiosity_candidates("school"))
	check(map.curiosity_total("town_palace") == total, "without a raffle every curiosity counts")
	# Stone pig (castle ruin, gatehouse), pumpkin cushion (town palace, courtyard) and DVD (castle ruin, keep roof): data, pictures, German text, placement.
	TranslationServer.set_locale("de")
	for entry: Array in [["stone_pig", "ruin_gatehouse", "StonePig", "Steinschwein"],
			["pumpkin_cushion", "palace_courtyard", "PumpkinCushion", "Kürbiskissen"],
			["dvd_case", "ruin_keep_upper", "Dvd", "DVD: Alpenklinik Dr. Leitner"]]:
		var id: String = entry[0]
		check(game_state.ITEMS.has(id) and game_state.ITEMS[id]["kind"] == "curiosity", "%s is a curiosity" % id)
		check(game_state.item_title(id) == entry[3] and game_state.item_text(id) != game_state.ITEMS[id]["text"],
				"%s has a German title and text" % id)
		for size: int in [64, 32]:
			var tex: Texture2D = load("res://assets/items/%s_%d.png" % [id, size])
			check(tex != null and tex.get_width() == size and tex.get_height() == size, "%s_%d.png is %d px" % [id, size, size])
		var room: Node = (load("res://scenes/rooms/%s.tscn" % entry[1]) as PackedScene).instantiate()
		var pickup: Node = room.get_node_or_null("Items/" + entry[2])
		check(pickup != null and pickup.get("item_id") == id, "%s lies in %s" % [id, entry[1]])
		room.free()
	TranslationServer.set_locale("en")
	check(map.curiosity_total("test") == 1, "the test rooms have one (the test item)")
	game_state.reset("beginner")
	await main._transition("room_02", "from_room_01", false, false)
	check(game_state.curiosities_found() == 0, "a new game has found none")
	var duck: Node = main.room.get_node("Items/Duck")
	player.global_position = duck.position + Vector2(0, 16)
	await frames(10)
	check(game_state.has_item("rubber_duck") and game_state.curiosities_found() == 1, "picking up the duck counts")
	check(main.hud._toast.text == "You found the Rubber Duck!", "message: %s" % main.hud._toast.text)
	var d: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset()
	game_state.from_dict(d)
	check(game_state.curiosities_found() == 1, "the count survives saving and loading")
	main.menu.open_inventory()
	var shown := _labels_text(main.menu._inventory_box)
	check(shown.contains("Curiosities 1/%d" % total) and shown.contains("Squeaks."),
			"the inventory shows the counter and the duck")
	main.menu._close()
	main.menu.open_cleared()
	check(_labels_text(main.menu._cleared_box).contains("Curiosities 1/%d" % total), "the end view shows the counter")
	main.menu._close()
	await frames(2)


func test_curiosity_raffle() -> void:
	print("== Curiosity raffle")
	var map: CanvasLayer = main.get_node("Map")
	for n in range(0, 31):
		var r: Vector2i = game_state.curiosity_draw_range(n)
		var lo := mini(ceili(n * game_state.CURIOSITY_MIN_FACTOR), n)
		if n > 0:
			lo = maxi(lo, 1)
		if r.x != lo or r.y != mini(floori(n * game_state.CURIOSITY_MAX_FACTOR), n) or r.x > r.y:
			check(false, "draw range for %d curiosities: %s" % [n, r])
	check(game_state.curiosity_draw_range(0) == Vector2i.ZERO and game_state.curiosity_draw_range(1) == Vector2i(1, 1),
			"draw range: none of none, one of one")
	check(not game_state.is_raffled("posthorn") and not game_state.is_raffled("crumpled_note"),
			"posthorn and the hint note are never raffled")
	check(not game_state.is_raffled("crank") and not game_state.is_raffled("pie") and game_state.is_raffled("rubber_duck"),
			"only curiosities are raffled")
	for building: String in ["town_palace", "ruin"]:
		var pool: Array[String] = map.curiosity_pool(building)
		var candidates: int = map.curiosity_candidates(building)
		var always := candidates - pool.size()
		check(always == (1 if building == "town_palace" else 2), "%s: %d of %d curiosities always lie" % [building, always, candidates])
		var range_k: Vector2i = game_state.curiosity_draw_range(pool.size())
		print("   %s: %d curiosities, %d raffled, %d to %d of them lie" % [building, candidates, pool.size(), range_k.x, range_k.y])
		var seen := {}
		var ok := true
		for s in range(1, 41):
			game_state.reset("beginner", building)
			game_state.curiosity_rng.seed = s
			game_state.draw_curiosities(pool)
			var active: Array[String] = game_state.active_curiosities
			var unique := {}
			for id in active:
				unique[id] = true
				if not pool.has(id):
					ok = false
			if not game_state.curiosities_drawn or unique.size() != active.size() 					or active.size() < range_k.x or active.size() > range_k.y 					or map.curiosity_total(building) != always + active.size():
				ok = false
			var sorted := active.duplicate()
			sorted.sort()
			seen[str(sorted)] = true
		check(ok, "%s: every draw lies in the range, from the pool, without doubles, and is counted" % building)
		check(seen.size() > 1, "%s: different seeds give different draws (%d)" % [building, seen.size()])
	# Same seed, same draw.
	var pool_p: Array[String] = map.curiosity_pool("town_palace")
	game_state.reset("beginner", "town_palace")
	game_state.curiosity_rng.seed = 7
	game_state.draw_curiosities(pool_p)
	var first: Array[String] = game_state.active_curiosities.duplicate()
	game_state.curiosity_rng.seed = 7
	game_state.draw_curiosities(pool_p)
	check(first == game_state.active_curiosities, "the same seed gives the same draw")
	check(game_state.curiosity_active("room_01/Anything", "crank") and game_state.curiosity_active("palace_wine_cellar/Posthorn", "posthorn"),
			"tools and always-curiosities are always active")
	# Saving and loading keeps the draw, old saves have everything.
	var d: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset()
	game_state.from_dict(d)
	check(game_state.curiosities_drawn and game_state.active_curiosities == first, "the draw survives saving and loading")
	d.erase("active_curiosities")
	game_state.from_dict(d)
	check(not game_state.curiosities_drawn and game_state.curiosity_active("room_02/Duck", "rubber_duck")
			and map.curiosity_total("town_palace") == map.curiosity_candidates("town_palace"),
			"an old save without a draw has every curiosity")
	# Test rooms: no raffle.
	game_state.reset("beginner", "test")
	game_state.draw_curiosities(map.curiosity_pool("test"))
	check(not game_state.curiosities_drawn and map.curiosity_total("test") == 1, "the test rooms keep every curiosity")
	# In the room: a left-out curiosity is not there, a drawn one is.
	game_state.reset("beginner", "town_palace")
	game_state.curiosities_drawn = true
	game_state.active_curiosities.clear()
	await main._transition("room_02", "from_room_01", false, false)
	check(main.room.get_node_or_null("Items/Duck") == null or main.room.get_node("Items/Duck").is_queued_for_deletion(),
			"a curiosity left out of the draw is not in the room")
	game_state.active_curiosities.append("room_02/Duck")
	await main._transition("room_02", "from_room_01", false, false)
	var duck: Node = main.room.get_node_or_null("Items/Duck")
	check(duck != null and not duck.is_queued_for_deletion(), "a drawn curiosity lies in the room")
	game_state.reset("beginner")
	await frames(2)


func test_tools(player: CharacterBody2D) -> void:
	print("== Tools: crank")
	game_state.reset("beginner")
	await main._transition("test_mechanics", "from_stomp", false, false)
	var lever: Node = (load("res://scenes/lever.tscn") as PackedScene).instantiate()
	lever.name = "CrankLever"
	lever.required_item = "crank"
	lever.position = Vector2(820, 640)
	main.room.get_node("Mechanics").add_child(lever)
	await place(player, Vector2(820, 640))
	check(lever.is_broken(), "a lever without its crank has no handle")
	await tap("interact")
	check(not lever.is_on() and main.hud._toast.text == "The lever has no handle.", "without the crank nothing moves")
	game_state.add_item("crank")
	await tap("interact")
	check(lever.is_on() and not lever.is_broken(), "with the crank the lever works at once")
	check(not game_state.has_item("crank") and game_state.is_fitted("test_mechanics/CrankLever"),
			"the crank stays in the lever and leaves the inventory")
	await tap("interact")
	check(not lever.is_on(), "it can be pulled again without a new crank")
	var d: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset("beginner")
	game_state.from_dict(d)
	check(game_state.is_fitted("test_mechanics/CrankLever") and not game_state.has_item("crank"),
			"the fitted crank survives saving and loading")
	lever.queue_free()

	print("== Tools: gear")
	game_state.reset("beginner")
	var geared: Node = (load("res://scenes/lever.tscn") as PackedScene).instantiate()
	geared.name = "GearLever"
	geared.required_item = "gear"
	geared.position = Vector2(820, 640)
	main.room.get_node("Mechanics").add_child(geared)
	geared.pull()
	check(not geared.is_on() and main.hud._toast.text == "The mechanism is missing a gear.", "a missing gear blocks it")
	game_state.add_item("gear")
	geared.pull()
	check(geared.is_on() and not game_state.has_item("gear"), "the gear is fitted and used up")
	geared.queue_free()

	print("== Tools: boarded door")
	game_state.reset("beginner")
	var door: Node = (load("res://scenes/door.tscn") as PackedScene).instantiate()
	door.name = "Boarded"
	door.boarded = true
	door.required_item = "meat_hook"
	door.target_room = "test_mechanics"
	door.target_spawn = "from_stomp"
	main.room.get_node("Doors").add_child(door)
	door._try_open()
	await frames(5)
	check(not main._changing and not game_state.is_door_unlocked("test_mechanics/Boarded"),
			"a boarded door stays shut without the meat hook")
	game_state.add_item("meat_hook")
	door._try_open()
	check(game_state.is_door_unlocked("test_mechanics/Boarded") and game_state.has_item("meat_hook"),
			"the meat hook pries it open and stays in the inventory")
	await wait_idle()

	print("== Tools: gate to pry open")
	game_state.reset("beginner")
	await main._transition("test_mechanics", "from_stomp", false, false)
	var gate: Node = (load("res://scenes/gate.tscn") as PackedScene).instantiate()
	gate.name = "PryGate"
	gate.required_item = "meat_hook"
	gate.position = Vector2(800, 512)
	gate.size = Vector2(32, 128)
	main.room.get_node("Mechanics").add_child(gate)
	await place(player, Vector2(770, 640))
	await tap("interact")
	await frames(5)
	check(gate.is_closed(), "without the meat hook the gate stays shut")
	game_state.add_item("meat_hook")
	await place(player, Vector2(740, 640))
	await place(player, Vector2(770, 640))
	await tap("interact")
	await frames(40)
	check(gate.is_open() and game_state.is_switch_on("test_mechanics/PryGate"), "the meat hook pries the gate open")
	check(game_state.has_item("meat_hook"), "and stays in the inventory")
	gate.queue_free()
	await frames(2)


func test_recipes(player: CharacterBody2D) -> void:
	print("== Assembling")
	game_state.reset("beginner")
	game_state.add_item("crest_a")
	game_state.add_item("crest_b")
	check(not game_state.has_item("crest") and game_state.has_item("crest_a"), "two of three parts stay parts")
	game_state.add_item("crest_c")
	check(game_state.has_item("crest") and not game_state.has_item("crest_a") and not game_state.has_item("crest_c"),
			"the third part assembles the crest, the parts are gone")
	await frames(2)
	check(main.hud._toast.text == "You assembled the family crest!", "message: %s" % main.hud._toast.text)
	game_state.add_item("crest_a")
	game_state.add_item("crest_b")
	game_state.add_item("crest_c")
	check(Array(game_state.items).count("crest") == 1, "never a second crest")
	var d: Dictionary = JSON.parse_string(JSON.stringify(game_state.to_dict()))
	game_state.reset()
	game_state.from_dict(d)
	check(game_state.has_item("crest"), "the crest survives saving and loading")

	print("== The vault door")
	game_state.reset("beginner")
	await main._transition("room_02", "from_vault", false, false)
	var vault_door: Node = main.room.get_node("Doors/ToVault")
	vault_door._try_open()
	await frames(5)
	check(main.room.room_id == "room_02" and not main._changing, "the vault stays shut without the crest")
	for part in ["crest_a", "crest_b", "crest_c"]:
		game_state.add_item(part)
	vault_door._try_open()
	await wait_idle()
	check(main.room.room_id == "palace_vault" and game_state.has_item("crest"), "the crest opens the vault and is kept")


func test_darkness(_player: CharacterBody2D) -> void:
	print("== Dark rooms")
	game_state.reset("beginner")
	await main._transition("room_01", "start", false, false)
	check(main.light_radius() == 0.0 and not main._darkness.visible and not main._light.enabled,
			"a normal room is not dark")
	await main._transition("palace_cellar", "from_kitchen", false, false)
	check(main.room.dark and main._darkness.visible and main._light.enabled, "the cellar is dark, Arnold has a light")
	check(main.light_radius() == main.DARK_RADIUS_SMALL, "without the lantern the circle is small")
	check(main._darkness.color.v > 0.05, "never pitch black (the room stays fair)")
	game_state.add_item("lantern")
	check(main.light_radius() == main.DARK_RADIUS_LANTERN and is_equal_approx(main._light.texture_scale,
			2.0 * main.DARK_RADIUS_LANTERN / main.LIGHT_TEXTURE_SIZE), "the lantern widens the circle at once")
	await main._transition("palace_wine_cellar", "from_cellar", false, false)
	check(main._light.enabled and main.light_radius() == main.DARK_RADIUS_LANTERN, "the wine cellar is dark as well")
	await main._transition("palace_cellar", "from_wine_cellar", false, false)
	await main._transition("palace_kitchen", "from_cellar", false, false)
	check(not main._darkness.visible and not main._light.enabled, "leaving a dark room brings the light back")
	var builder: RefCounted = load("res://tools/room_builder.gd").new()
	check(builder.HEADERS.has("dark"), "sketches can mark a room as dark")


func test_feather(player: CharacterBody2D) -> void:
	print("== Feather")
	game_state.reset("beginner")
	await main._transition("test_hazards", "from_upper", false, false)
	check(player.fall_damage_height() == player.FALL_DAMAGE_HEIGHT, "without the feather the normal limit holds")
	await place(player, Vector2(544, 360))  # 280 px above the floor: deeper than the normal limit
	await frames(60)
	await settle()
	check(game_state.lives == 4, "a 280 px fall costs a life without the feather (%d)" % game_state.lives)
	var waited := 0
	while player.is_knocked_down() and waited < 200:
		await physics_frame
		waited += 1
	await frames(40)
	game_state.add_item("feather")
	check(is_equal_approx(player.fall_damage_height(), player.FALL_DAMAGE_HEIGHT * player.FEATHER_FALL_FACTOR),
			"the feather raises the limit")
	await place(player, Vector2(544, 360))
	await frames(60)
	await settle()
	check(game_state.lives == 4 and not player.is_knocked_down(), "with the feather the same fall is harmless")
	await place(player, Vector2(384, 680))  # into the pit
	await settle()
	check(game_state.lives == 3, "the feather does not help against pits")


## Holds a direction for up to max_frames; reports whether Arnold ever left the ground and the
## largest downward speed. Stops early once x passes stop_x.
func walk(player: CharacterBody2D, action: String, max_frames: int, stop_x: float) -> Dictionary:
	var dir := 1.0 if action == "move_right" else -1.0
	var airborne := false
	var max_vy := 0.0
	Input.action_press(action)
	for i in max_frames:
		await physics_frame
		airborne = airborne or not player.is_on_floor()
		max_vy = maxf(max_vy, player.velocity.y)
		if (player.global_position.x - stop_x) * dir > 0.0:
			break
	Input.action_release(action)
	await frames(10)
	return {"airborne": airborne, "max_vy": max_vy}


func test_ramps(player: CharacterBody2D) -> void:
	print("== Ramps (stairs inside a room)")
	game_state.reset("beginner")
	await main._transition("test_ramp", "from_upper", false, false)
	main.room.get_node("Enemies/WalkerRamp").queue_free()  # Arnold first; the walker has its own test below
	var gentle: Node = main.room.get_node("Ramps/RampGentle")
	check(gentle.width() == 256.0 and gentle.height() == 128.0, "a 4-step ramp of 64 x 32 is 256 x 128 px")
	var band: PackedVector2Array = gentle.polygon()
	var lowest_at_top := -INF
	for pt in band:
		if absf(pt.x) >= gentle.width():
			lowest_at_top = maxf(lowest_at_top, pt.y)
	check(band.size() == 5 and is_equal_approx(lowest_at_top, -gentle.height() + gentle.THICKNESS),
			"the ramp is a stone band, not a wedge: open below the high end")
	check((gentle.material as ShaderMaterial).get_shader_parameter("fill").resource_path.ends_with("stone_light.png"),
			"the ramp uses the stone of the room's tone")
	var up: Dictionary = await walk(player, "move_right", 200, 480.0)
	check(player.global_position.x > 470.0 and absf(player.global_position.y - 512.0) < 1.0 and player.is_on_floor(),
			"Arnold walks up the gentle ramp onto the level (%s)" % player.global_position)
	check(not up["airborne"], "going up he never leaves the ground")
	var lives: int = game_state.lives
	var down: Dictionary = await walk(player, "move_left", 200, 170.0)
	check(absf(player.global_position.y - 640.0) < 1.0 and player.is_on_floor(), "and back down to the floor")
	check(not down["airborne"] and down["max_vy"] < 200.0,
			"going down counts as walking: always on the ground, no falling speed (%.0f)" % down["max_vy"])
	check(game_state.lives == lives and player.get_node("Visual").jump_kind == "", "no fall damage, no landing squash")

	print("== Standing and jumping on a ramp")
	await place(player, Vector2(320, 576))  # middle of the gentle ramp
	await frames(20)
	var here := player.global_position
	await frames(60)
	check(player.is_on_floor() and player.global_position.distance_to(here) < 1.0,
			"standing on the ramp: no sliding (%.2f px)" % player.global_position.distance_to(here))
	var y0 := player.global_position.y
	Input.action_press("jump")
	await frames(12)
	Input.action_release("jump")
	check(player.global_position.y < y0 - 30.0, "jumping off the ramp works")
	await frames(60)

	print("== Steep ramp (1:1)")
	await place(player, Vector2(1200, 640))
	var steep: Dictionary = await walk(player, "move_left", 200, 1000.0)
	check(player.global_position.x < 1010.0 and absf(player.global_position.y - 512.0) < 1.0,
			"Arnold walks up the 45-degree ramp (%s)" % player.global_position)
	check(not steep["airborne"], "also without leaving the ground")
	steep = await walk(player, "move_right", 200, 1170.0)
	check(not steep["airborne"] and absf(player.global_position.y - 640.0) < 1.0, "and down again")

	print("== A walker on the ramp")
	await main._transition("test_ramp", "from_upper", false, false)
	await place(player, Vector2(700, 352))  # out of the way, on the upper level
	var walker: CharacterBody2D = main.room.get_node("Enemies/WalkerRamp")
	walker.speed = 100.0
	var turns := []
	var highest := 640.0
	var last_dir: int = walker.direction
	for i in 900:
		await physics_frame
		highest = minf(highest, walker.global_position.y)
		if walker.direction != last_dir:
			turns.append(roundi(walker.global_position.x))
			last_dir = walker.direction
	check(highest < 513.0, "the walker walks up the ramp onto the level (highest y %.0f)" % highest)
	var bad_turns := turns.filter(func(x: int) -> bool: return x > 60 and x < 740)
	check(turns.size() >= 2 and bad_turns.is_empty(),
			"it only turns at the end of the level and at the wall, never on the slope %s" % [turns])

	print("== Ramps on the map")
	var walls := 0
	for item in main.get_node("Map").read_room("test_ramp")["sketch"]:
		if item["t"] == "wall":
			walls += 1
	check(walls >= 12, "ramp steps are drawn on the map (%d wall pieces)" % walls)


func test_posthorn(player: CharacterBody2D) -> void:
	print("== Use key and posthorn")
	check(InputMap.has_action("use"), "there is a use action (U)")
	game_state.reset("beginner")
	await main._transition("test_stomp", "from_mechanics", false, false)
	await place(player, Vector2(1100, 640))
	var walker: Node = main.room.get_node("Enemies/WalkerFloor")
	var dir_before: int = walker.direction
	await tap("use")
	check(walker.direction == dir_before and not walker.is_scared(), "without an item to use nothing happens")
	game_state.add_item("posthorn")
	check(game_state.usable_item() == "posthorn", "the posthorn can be used")
	await tap("use")
	check(walker.direction == -dir_before and walker.is_scared(), "the walker turns around and is scared")
	var bubble: Label = player.get_node_or_null("Bubble")
	check(bubble != null and bubble.text == "Ta-ta-ta-taaa!" and bubble.modulate.a > 0.5, "Arnold blows: speech bubble")
	var flyers: Array = main.room.find_children("*", "", true, false).filter(func(n: Node) -> bool:
			return n.get_script() != null and n.get_script().resource_path.ends_with("flyer.gd"))
	if not flyers.is_empty():
		check(flyers[0].is_scared(), "flyers in the room are scared too")
	await tap("use")
	check(main.hud._toast.text == "Out of breath.", "right after it Arnold is out of breath")
	var scared_frames := 0
	while walker.is_scared() and scared_frames < 300:
		await physics_frame
		scared_frames += 1
	check(scared_frames > 90 and scared_frames < 150, "the fright lasts about 2 seconds (%d frames)" % scared_frames)
	check(not walker.is_defeated(), "the horn defeats nobody")

	print("== Posthorn: flyer and spider")
	var flyer: Node = (load("res://scenes/flyer.tscn") as PackedScene).instantiate()
	main.room.add_child(flyer)
	flyer._time = 1.0
	await physics_frame
	var t0: float = flyer._time
	flyer.scare(0.5)
	await frames(10)
	check(flyer._time < t0, "a scared flyer flies its path backwards")
	check(flyer.offset_at(-1.0) == flyer.offset_at(flyer.cycle_time() - 1.0), "its path also works with the clock going back")
	flyer.queue_free()
	var spider: Node = (load("res://scenes/spider.tscn") as PackedScene).instantiate()
	spider.phase = 0.0
	spider.steady = true
	main.room.add_child(spider)
	spider._time = spider.wait_top + spider.drop / spider.speed + 0.1  # at the bottom
	await physics_frame
	var low: float = spider.body_offset().y
	spider.scare(1.0)
	await frames(30)
	check(spider.body_offset().y < low - 100.0, "a scared spider pulls itself up (%.0f -> %.0f)" % [low, spider.body_offset().y])
	await frames(90)
	check(spider._lift == 0.0 and not spider.is_scared(), "and lets go again afterwards (back on its normal path)")
	spider.queue_free()

	print("== Posthorn: one per building (each building is its own game)")
	var horns := {}
	var rooms := load_rooms()
	for id in rooms:
		for item in nodes_with_script(rooms[id], "item_pickup.gd"):
			if item.item_id == "posthorn":
				horns[rooms[id].building] = horns.get(rooms[id].building, 0) + 1
	free_rooms(rooms)
	check(horns == {"town_palace": 1, "ruin": 1, "school": 1}, "exactly one posthorn in each building %s" % [horns])
	main.menu.open_inventory()
	check(_labels_text(main.menu._inventory_box).contains("Posthorn   (U: Blow)"), "the inventory shows how to use it")
	main.menu._close()
	await frames(2)


func test_fireplace(player: CharacterBody2D) -> void:
	print("== Fireplace gag")
	var fp_script: Script = load("res://scripts/fireplace.gd")
	check(fp_script.interact_result("empty", false, true, true)["text"] == "A fireplace. Cold and empty.",
			"empty without wood: cold and empty")
	check(fp_script.interact_result("wood", false, false, true)["text"].begins_with("Gasoline with no spark"),
			"fuel without a lighter: no spark")
	check(fp_script.interact_result("lit", true, true, true)["use"] == "", "a burning fireplace uses nothing")
	var props_ok := true
	for id in ["fireplace", "fireplace_wood", "fireplace_burnt", "fire_0", "fire_3", "fire_burst_0", "fire_burst_5"]:
		props_ok = props_ok and fp_script.prop(id) != null
	check(props_ok, "the fireplace pictures load")

	game_state.reset("beginner")
	await main._transition("test_hearth", "from_ramp", false, false)
	await frames(5)
	var fp: Node = main.room.get_node("Props/Fireplace")
	fp.interact()
	check(fp.state() == "empty" and main.hud._toast.text == "A fireplace. Cold and empty.", "empty: nothing happens")
	for item in ["Firewood", "Lighter", "FuelCan"]:
		await place(player, main.room.get_node("Items/" + item).global_position + Vector2(0, 24))
	check(game_state.has_item("firewood") and game_state.has_item("lighter") and game_state.has_item("fuel_can"),
			"firewood, lighter and fuel can picked up")
	game_state.items.erase("lighter")
	game_state.items.erase("fuel_can")
	fp.interact()
	check(fp.state() == "wood" and not game_state.has_item("firewood") and main.hud._toast.text == "You stack the firewood.",
			"the firewood goes in and leaves the inventory")
	fp.interact()
	check(main.hud._toast.text == "Nothing to light it with.", "without a lighter: nothing to light it with")
	game_state.add_item("lighter")
	fp.interact()
	check(fp.state() == "wood" and main.hud._toast.text == "Click. Click. The wood is damp.", "the lighter only clicks")
	game_state.add_item("fuel_can")
	fp.interact()
	check(fp.state() == "lit" and fp.is_bursting() and not game_state.has_item("fuel_can")
			and game_state.has_item("lighter"), "fuel and lighter: flash fire, the fuel is used, the lighter kept")
	check(player.get_node_or_null("Bubble") != null and player.get_node("Bubble").text == "Probably not my best idea.",
			"Arnold comments on it")
	await frames(45)
	check(fp.state() == "lit" and not fp.is_bursting(), "after the flash fire it just burns")
	fp.interact()
	check(main.hud._toast.text == "Warm. That's all it does.", "a burning fireplace is just warm")
	var data: Dictionary = game_state.to_dict()
	game_state.reset("beginner")
	game_state.from_dict(data)
	await main._transition("test_hearth", "from_ramp", false, false)
	await frames(3)
	fp = main.room.get_node("Props/Fireplace")
	check(fp.state() == "lit" and not fp.is_bursting(), "a loaded fireplace burns again, without a flash fire")
	check(main.room.get_node_or_null("Items/Lighter") == null, "picked up items stay gone")

	print("== Fireplace in the town palace and the castle ruin")
	# Where each part of the gag lies: the fireplace and its three items in four different rooms.
	for fp_building in ["town_palace", "ruin"]:
		_check_fireplace_rooms(fp_building)
	game_state.reset("beginner")
	await main._transition("palace_study", "from_gallery", false, false)
	await frames(3)
	var study_fp: Node = main.room.get_node_or_null("Props/Fireplace")
	check(study_fp != null and study_fp.state() == "empty", "the study has a cold fireplace")


func test_chair(player: CharacterBody2D) -> void:
	print("== Folding chair")
	var spot_script: Script = load("res://scripts/chair_spot.gd")
	check(spot_script.action(false, true) == "unfold" and spot_script.action(true, true) == ""
			and spot_script.action(false, false) == "", "E unfolds only a carried chair at a free spot")
	check(is_equal_approx(spot_script.pop_scale(0.0), spot_script.POP_START) and spot_script.pop_scale(spot_script.POP_TIME) == 1.0
			and spot_script.pop_scale(spot_script.POP_TIME * 0.7) > 1.0, "the chair pops up: small, a bit too big, then normal")
	check(game_state.ITEMS["folding_chair"]["kind"] == "tool" and game_state.ITEMS["folding_chair"].get("consumed", false),
			"the folding chair is a tool that is used up")
	check(ResourceLoader.exists(spot_script.PICTURE), "the open chair picture exists")
	var jump_height: float = player.JUMP_VELOCITY * player.JUMP_VELOCITY / (2.0 * player.GRAVITY)
	check(spot_script.SEAT_HEIGHT > 24.0 and spot_script.SEAT_HEIGHT < jump_height,
			"the seat can be jumped on from the floor (%d of %d px)" % [spot_script.SEAT_HEIGHT, jump_height])

	game_state.reset("beginner")
	await main._transition("test_hearth", "from_ramp", false, false)
	await frames(3)
	var floor_y := 640.0
	var spot: Node = (load("res://scenes/chair_spot.tscn") as PackedScene).instantiate()
	spot.name = "TestChair"
	spot.position = Vector2(920, floor_y)
	main.room.add_child(spot)
	var hints := []
	var on_hint := func(text: String) -> void: hints.append(text)
	game_state.hint_changed.connect(on_hint)
	await place(player, Vector2(920, floor_y - 120))
	await frames(20)
	check(absf(player.global_position.y - floor_y) < 1.0, "without the chair Arnold falls through the empty spot")
	check(not hints.has("E: Unfold chair"), "no hint without the chair")
	await place(player, Vector2(700, floor_y))
	game_state.add_item("folding_chair")
	hints.clear()
	await place(player, Vector2(920, floor_y))
	check(hints.has("E: Unfold chair"), "with the chair in the bag the spot says E: Unfold chair")
	spot.unfold()
	check(spot.is_set_up() and not game_state.has_item("folding_chair") and game_state.is_fitted("test_hearth/TestChair"),
			"unfolding uses the chair up and remembers the spot")
	check(player.get_node_or_null("Bubble") != null and player.get_node("Bubble").text == "You unfold the chair. Somebody had to.",
			"Arnold comments on it")
	hints.clear()
	spot.unfold()
	check(spot.is_set_up() and hints.is_empty(), "a second E does nothing")
	await frames(5)
	# One-way seat: from the floor Arnold jumps up through it and lands on top.
	var seat_y: float = floor_y - spot_script.SEAT_HEIGHT
	Input.action_press("jump")
	var top := floor_y
	for i in 60:
		await frames(1)
		top = minf(top, player.global_position.y)
	Input.action_release("jump")
	await frames(30)
	check(top < seat_y - 20.0 and absf(player.global_position.y - seat_y) < 2.0 and player.is_on_floor(),
			"Arnold jumps up through the seat and stands on it (top %d, now %d)" % [top, player.global_position.y])
	await place(player, Vector2(980, floor_y))
	check(absf(player.global_position.y - floor_y) < 1.0, "next to the chair the floor is free, nothing blocks the way")
	game_state.hint_changed.disconnect(on_hint)
	var data: Dictionary = game_state.to_dict()
	game_state.reset("beginner")
	game_state.from_dict(data)
	await main._transition("test_hearth", "from_ramp", false, false)
	await frames(3)
	var again: Node = (load("res://scenes/chair_spot.tscn") as PackedScene).instantiate()
	again.name = "TestChair"
	again.position = Vector2(920, floor_y)
	main.room.add_child(again)
	await frames(3)
	await place(player, Vector2(920, floor_y - 100))
	await frames(20)
	check(again.is_set_up() and absf(player.global_position.y - seat_y) < 2.0,
			"after loading the chair stands there again and carries Arnold")
	again.queue_free()

	print("== Folding chair in the library")
	var shelf_y := 416.0
	for with_chair in [false, true]:
		game_state.reset("beginner")
		await main._transition("room_02", "from_room_01", false, false)
		await frames(3)
		var library_spot: Node = main.room.get_node("Mechanics/ReadingChair")
		await place(player, library_spot.global_position)
		if with_chair:
			game_state.add_item("folding_chair")
			library_spot.unfold()
			await place(player, library_spot.global_position + Vector2(0, -spot_script.SEAT_HEIGHT))
		# Best try: run up from the left edge of the platform, jump at the spot, keep pushing right.
		var reached := false
		for start_dx in [0.0, -32.0, -64.0, -96.0]:
			var base: Vector2 = library_spot.global_position + Vector2(start_dx, -spot_script.SEAT_HEIGHT if with_chair else 0.0)
			if with_chair and start_dx != 0.0:
				continue
			await place(player, base)
			Input.action_press("move_right")
			await frames(2)
			Input.action_press("jump")
			await frames(50)
			Input.action_release("jump")
			await frames(30)
			Input.action_release("move_right")
			await frames(5)
			reached = reached or (absf(player.global_position.y - shelf_y) < 2.0 and player.is_on_floor())
		check(reached == with_chair, "the shelf in the library %s" % ("is reached from the chair" if with_chair
				else "cannot be reached without the chair"))


func test_seesaw(player: CharacterBody2D) -> void:
	print("== Seesaw and medicine ball")
	var s_script: Script = load("res://scripts/seesaw.gd")
	check(s_script.action(false, true) == "place" and s_script.action(false, false) == "too_light"
			and s_script.action(true, true) == "" and s_script.action(true, false) == "",
			"E places a carried ball on an untipped seesaw, without a ball Arnold comments, tipped nothing")
	var a := atan2(s_script.RISE, s_script.RUN)
	check(is_equal_approx(s_script.plank_angle(-1.0, 1.0), a) and is_equal_approx(s_script.plank_angle(s_script.TIP_TIME, 1.0), -a)
			and is_equal_approx(s_script.plank_angle(9.0, -1.0), a) and absf(s_script.plank_angle(s_script.TIP_TIME * 0.5, 1.0)) < a,
			"the plank tips from far end up to ledge end up (ledge right and left)")
	var poly: PackedVector2Array = s_script.polygon(1.0)
	check(poly[1] == Vector2(s_script.RUN / 2.0, -s_script.RISE) and is_equal_approx(poly[0].y, 0.0)
			and is_equal_approx(s_script.surface_height(-s_script.RUN / 2.0, 1.0), 0.0)
			and is_equal_approx(s_script.surface_height(s_script.RUN / 2.0, 1.0), s_script.RISE)
			and is_equal_approx(s_script.surface_height(-s_script.RUN / 2.0, -1.0), s_script.RISE)
			and s_script.surface_height(s_script.RUN, 1.0) < 0.0, "the slope runs from the floor up to the ledge")
	check(rad_to_deg(a) < player.FLOOR_MAX_ANGLE_DEG, "Arnold can walk the tipped plank (%d degrees)" % rad_to_deg(a))
	check(game_state.ITEMS["medicine_ball"]["kind"] == "tool" and game_state.ITEMS["medicine_ball"].get("consumed", false),
			"the medicine ball is a tool that is used up")

	game_state.reset("beginner")
	await main._transition("test_seesaw", "from_mechanics", false, false)
	await frames(3)
	var seesaw: Node = main.room.get_node("Mechanics/Seesaw")
	var o: Vector2 = seesaw.global_position
	var ledge_y: float = o.y - s_script.RISE
	var hints := []
	var on_hint := func(text: String) -> void: hints.append(text)
	game_state.hint_changed.connect(on_hint)
	# Without the plank tipped, the ledge is out of reach: best try with a run-up from the floor
	# and from the raised far end of the plank (it has no collision, Arnold falls through).
	var reached := false
	for start in [o + Vector2(40, 0), o + Vector2(64, 0), o + Vector2(-80, 0)]:
		await place(player, start)
		Input.action_press("move_right")
		await frames(2)
		Input.action_press("jump")
		await frames(50)
		Input.action_release("jump")
		await frames(30)
		Input.action_release("move_right")
		await frames(5)
		reached = reached or player.global_position.y < ledge_y + 2.0
	check(not reached, "without the ball the ledge cannot be reached")
	await place(player, o + Vector2(-s_script.RUN / 2.0, -s_script.RISE - 40.0))
	await frames(30)
	check(absf(player.global_position.y - o.y) < 1.0, "the raised end of the plank carries nothing")
	check(not hints.has("E: Place medicine ball"), "no hint without the ball")
	seesaw.place_ball()
	check(not seesaw.is_tipped() and player.get_node_or_null("Bubble") != null
			and player.get_node("Bubble").text == "Too light. Needs something heavy.", "without the ball Arnold says it is too light")
	await place(player, o + Vector2(-300, 0))
	game_state.add_item("medicine_ball")
	hints.clear()
	await place(player, o + Vector2(-s_script.RUN / 2.0 + 20.0, 0))
	check(hints.has("E: Place medicine ball"), "with the ball in the bag the seesaw says E: Place medicine ball")
	seesaw.place_ball()
	check(seesaw.is_tipped() and not game_state.has_item("medicine_ball") and game_state.is_fitted("test_seesaw/Seesaw"),
			"placing the ball uses it up and remembers the seesaw")
	check(player.get_node("Bubble").text == "You heave the ball onto the plank. Physics does the rest.", "Arnold comments on it")
	hints.clear()
	seesaw.place_ball()
	check(hints.is_empty() and player.get_node("Bubble").text != "Too light. Needs something heavy.", "a second E does nothing")
	await frames(int(s_script.TIP_TIME * 60.0) + 10)
	check(player.global_position.y <= o.y + 1.0 and player.global_position.y > ledge_y,
			"Arnold standing where the plank came down is on top of it, not inside (%d)" % player.global_position.y)
	game_state.hint_changed.disconnect(on_hint)
	# Walk up the plank onto the ledge, no jump.
	await place(player, o + Vector2(-s_script.RUN / 2.0 - 60.0, 0))
	Input.action_press("move_right")
	await frames(150)
	Input.action_release("move_right")
	await frames(10)
	check(absf(player.global_position.y - ledge_y) < 2.0 and player.global_position.x > o.x + s_script.RUN / 2.0
			and player.is_on_floor(), "Arnold walks up the tipped plank onto the ledge (%s)" % player.global_position)
	# And back down without a landing.
	Input.action_press("move_left")
	await frames(150)
	Input.action_release("move_left")
	await frames(10)
	check(absf(player.global_position.y - o.y) < 2.0 and player.is_on_floor(), "and back down to the floor")
	var data: Dictionary = game_state.to_dict()
	game_state.reset("beginner")
	game_state.from_dict(data)
	await main._transition("test_seesaw", "from_mechanics", false, false)
	await frames(3)
	var again: Node = main.room.get_node("Mechanics/Seesaw")
	await place(player, again.global_position + Vector2(s_script.RUN / 4.0, -s_script.RISE))
	await frames(30)
	# On a slope the box rests on its lower corner: up to half its width * slope higher.
	check(again.is_tipped() and absf(player.global_position.y - (o.y - s_script.RISE * 0.75)) < 12.0,
			"after loading the plank lies tipped right away and carries Arnold (%d)" % player.global_position.y)


func test_outdoor(player: CharacterBody2D) -> void:
	print("== Outdoor: courtyard sample room")
	var prop_script: Script = load("res://scripts/prop.gd")
	var missing := []
	for kind in prop_script.KINDS:
		if prop_script.texture(kind) == null:
			missing.append(kind)
	check(missing.is_empty(), "every prop picture loads %s" % [missing])
	check(is_equal_approx(prop_script.draw_size("well").y, 88.0), "props are drawn at game scale (well 88 px high)")
	check(prop_script.scale_of("lindwurm_coiled") == 0.5 and is_equal_approx(prop_script.draw_size("lindwurm_lying").y, 89.0),
			"the lindwurm statues are drawn at half size (lying 89 px high)")
	var spout: Script = load("res://scripts/water_spout.gd")
	check(spout.outlet("beard", Vector2(60, 75), false) == Vector2(30, 50.5) and spout.outlet("pipe", Vector2(75, 60), true) == Vector2(19, 40),
			"the water leaves the spout at its mouth, mirrored too")
	var dashes: Array = spout.dash_offsets(0.37, 100.0)
	check(not dashes.is_empty() and dashes.all(func(y: float) -> bool: return y >= 0.0 and y < 100.0),
			"the stream highlights stay on the stream")
	for kind in spout.OUTLETS:
		check(ResourceLoader.exists(spout.PATH % kind), "the %s spout picture exists" % kind)
	var ruin_rooms := load_rooms()
	check(ruin_rooms["ruin_fountain_yard"].get_node_or_null("Props/Gargoyle") != null
			and ruin_rooms["ruin_herb_garden"].get_node_or_null("Props/Lindwurm") != null,
			"a gargoyle spits water in the fountain yard, the lindwurm lies in the herb garden")
	check(ResourceLoader.exists("res://assets/outdoor/backdrop_day.png"), "the day backdrop exists")
	# Water spout: Arnold gets wet under the stream (pure helpers first).
	var o: Vector2 = spout.outlet("beard", Vector2(60, 75), false)
	var sp := Vector2(100, 200)
	var feet := Vector2(sp.x + o.x, sp.y + o.y + 160.0)
	check(spout.is_under_stream(sp, o, 160.0, feet), "Arnold under the stream gets wet")
	check(not spout.is_under_stream(sp, o, 160.0, feet + Vector2(spout.WET_HALF_WIDTH + 2.0, 0))
			and not spout.is_under_stream(sp, o, 160.0, feet - Vector2(spout.WET_HALF_WIDTH + 2.0, 0)),
			"just left or right of the stream stays dry")
	check(not spout.is_under_stream(sp, o, 160.0, feet + Vector2(0, 80)), "below the floor the stream does not reach")
	var op: Vector2 = spout.outlet("pipe", Vector2(75, 60), false)
	var of: Vector2 = spout.outlet("pipe", Vector2(75, 60), true)
	var pipe_feet := Vector2(sp.x + op.x, sp.y + op.y + 160.0)
	check(spout.is_under_stream(sp, of, 160.0, Vector2(sp.x + of.x, pipe_feet.y)) and not spout.is_under_stream(sp, of, 160.0, pipe_feet),
			"a flipped spout wets on its other side")
	check(spout.trickle_volume(0.0) == 1.0 and spout.trickle_volume(spout.TRICKLE_RANGE + 1.0) == 0.0
			and spout.trickle_volume(spout.TRICKLE_RANGE / 2.0) > 0.0, "the trickle is loud under the stream and fades out")
	var line := -1
	var repeated := false
	for i in 12:
		var next: int = spout.next_line(line, 5)
		repeated = repeated or next == line
		line = next
	check(not repeated, "the spout never says the same line twice in a row")
	check(spout.may_speak(0.0, -1.0) and not spout.may_speak(7.9, 0.0) and spout.may_speak(8.0, 0.0),
			"a spout speaks at most every 8 seconds")
	check(spout.lines_for(true).size() == 5 and spout.lines_for(false).size() == 5
			and spout.lines_for(true) != spout.lines_for(false), "five indoor and five outdoor remarks")
	check(spout.indoor_for("auto", "outdoor") == false and spout.indoor_for("auto", "mid")
			and spout.indoor_for("indoor", "outdoor") and not spout.indoor_for("outdoor", "dark"),
			"auto reads the room tone, indoor and outdoor override it")
	var pot := FileAccess.get_file_as_string("res://translations/castle.pot")
	var unlisted := []
	for l in spout.lines_for(true) + spout.lines_for(false):
		if not pot.contains("msgid \"%s\"" % l):
			unlisted.append(l)
	check(unlisted.is_empty(), "every spout remark is in castle.pot %s" % [unlisted])
	game_state.reset("beginner")
	await main._transition("ruin_fountain_yard", "from_gatehouse", false, false)
	await frames(5)
	var gargoyle: Node2D = main.room.get_node("Props/Gargoyle")
	var go: Vector2 = spout.outlet(gargoyle.kind, gargoyle._size(), gargoyle.flip)
	main.player.global_position = gargoyle.global_position + go + Vector2(0, gargoyle.fall)
	main.player.velocity = Vector2.ZERO
	await frames(10)
	var bubble: Label = main.player.get_node_or_null("Bubble")
	check(gargoyle._under and bubble != null and spout.lines_for(false).has(bubble.text),
			"walking under the fountain yard gargoyle: Arnold is wet and makes an outdoor remark")
	check(main.player.get_node("Visual").modulate.b > main.player.get_node("Visual").modulate.r, "wet Arnold looks bluish")

	game_state.reset("beginner")
	await main._transition("test_courtyard", "from_hearth", false, false)
	await frames(5)
	var room: Node = main.room
	var tiles: TileMapLayer = room.get_node("Tiles")
	var backdrop: Sprite2D = room.get_node_or_null("Backdrop")
	check(backdrop != null and backdrop.get_index() == 0, "the backdrop lies behind everything")
	check(tiles.tile_set.resource_path.ends_with("castle_default_outdoor.tres"), "tone outdoor picks the outdoor TileSet")
	var ground := Vector2i(10, 19)
	var ground_data := tiles.get_cell_tile_data(ground)
	check(tiles.get_cell_alternative_tile(ground) == 1 and ground_data != null
			and ground_data.get_collision_polygons_count(0) == 1, "cobblestones are solid ground")
	check(((ground_data.material as ShaderMaterial).get_shader_parameter("fill") as Texture2D).resource_path
			.ends_with("cobble_game.png"), "cobblestones use the cobble texture")
	var facade: TileMapLayer = room.get_node("Facade")
	check(not facade.collision_enabled and facade.get_cell_source_id(Vector2i(35, 15)) == 0
			and tiles.get_cell_source_id(Vector2i(35, 15)) == -1, "the facade is a wall look without collision")
	check(room.get_node("Props").get_index() < tiles.get_index(), "props stand behind the tiles")
	# Arnold walks in front of the facade to the door.
	player.global_position = room.get_spawn_position("from_hearth")
	player.velocity = Vector2.ZERO
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(player.global_position.x > 1100 and player.is_on_floor(), "Arnold walks along the facade on the cobblestones")

	var builder: RefCounted = load("res://tools/room_builder.gd").new()
	var text := FileAccess.get_file_as_string("res://tools/rooms/test/test_courtyard.txt")
	check(builder.build(builder.parse(text.replace("tone: outdoor\n", "")), "x") == null,
			"cobblestones without tone outdoor are an error")


func test_squirrel(player: CharacterBody2D) -> void:
	print("== Squirrel")
	var sq_script: Script = load("res://scripts/squirrel.gd")
	check(sq_script.flee_direction(100.0, 50.0, -1) == 1 and sq_script.flee_direction(100.0, 150.0, 1) == -1
			and sq_script.flee_direction(100.0, 100.0, 1) == -1, "it runs away from Arnold")
	check(sq_script.frame_for(0.3, 4.0) == 1 and sq_script.frame_for(1.1, 4.0) == 0, "idle frames at 4 per second")
	var pics_ok := true
	for i in 4:
		pics_ok = pics_ok and sq_script.texture(sq_script.IDLE_PATH, i) != null and sq_script.texture(sq_script.RUN_PATH, i) != null
	check(pics_ok, "the squirrel pictures load")

	game_state.reset("beginner")
	await main._transition("test_hearth", "from_ramp", false, false)
	await frames(5)
	var sq: Node = main.room.get_node("Props/Squirrel")
	check(not sq.is_in_group("enemy"), "the squirrel is not an enemy (the posthorn ignores it)")
	var home: Vector2 = sq.position
	check(sq.mode == sq.Mode.IDLE, "it sits in its corner")
	await place(player, Vector2(home.x - 90, 640))
	await frames(20)
	check(sq.mode != sq.Mode.IDLE and sq.position.x > home.x, "Arnold comes close: it runs away from him (%s)" % sq.position)
	await frames(30)
	check(sq.mode == sq.Mode.GONE and sq.modulate.a == 0.0, "at the wall it fades out")
	await place(player, Vector2(300, 640))
	sq._time = sq.RETURN_TIME
	await frames(30)
	check(sq.mode == sq.Mode.IDLE and sq.position == home and sq.modulate.a > 0.9, "later it is back at its place")

	sq.flee_distance = 0.0   # a squirrel that doesn't run, to touch it
	var lives: int = game_state.lives
	await place(player, Vector2(home.x - 8, 640))
	await frames(10)
	check(game_state.lives == lives and sq.mode == sq.Mode.IDLE, "touching it from the side does nothing")
	await place(player, Vector2(300, 640))
	game_state.put_on_armor(5)
	var coins: int = game_state.coins
	await place(player, Vector2(home.x, 560))   # falls onto it
	await frames(20)
	check(game_state.lives == lives - 1, "jumping on it costs a life (%d)" % game_state.lives)
	check(game_state.armor_hits == 5, "the armor does not help and is not worn")
	check(game_state.coins == coins and player.is_on_floor(), "no coin and no bounce")
	check(main.hud._toast.text == "You stepped on a squirrel. Shame on you.", "message: %s" % main.hud._toast.text)
	check(player.get_node("Bubble").text == "I'm a monster.", "Arnold knows what he did")
	check(sq.mode == sq.Mode.POOF or sq.mode == sq.Mode.GONE, "it vanishes in a little dust cloud")
	await frames(20)
	check(sq.mode == sq.Mode.GONE, "and is gone for now")

	game_state.reset("relaxed")
	await main._transition("test_hearth", "from_ramp", false, false)
	await frames(5)
	sq = main.room.get_node("Props/Squirrel")
	sq.flee_distance = 0.0
	await place(player, Vector2(sq.position.x, 560))
	await frames(20)
	check(game_state.has_infinite_lives() and not game_state.game_over and sq.mode != sq.Mode.IDLE
			and main.hud._toast.text == "You stepped on a squirrel. Shame on you.", "relaxed: only the message")


func test_cow(player: CharacterBody2D) -> void:
	print("== Cow")
	var cow_script: Script = load("res://scripts/cow.gd")
	var pics_ok := true
	for i in cow_script.FRAMES:
		pics_ok = pics_ok and cow_script.texture(i) != null
	check(pics_ok, "the four cow pictures load")
	check(is_equal_approx(cow_script.body_size().x, 100.0), "the cow is about 100 px wide in the game")
	var replies := []
	for roll in [0.0, 0.34, 0.35, 0.74, 0.75, 0.99]:
		replies.append(cow_script.moo_reply(roll)["text"])
	check(replies == ["", "", "Moo.", "Moo.", "Mooooo.", "Mooooo."], "moo replies: none, short, long %s" % [replies])
	var delays_ok := true
	for roll in [0.35, 0.5, 0.74, 0.75, 0.99]:
		var d: float = cow_script.moo_reply(roll)["delay"]
		delays_ok = delays_ok and d >= cow_script.REPLY_DELAY_MIN and d <= cow_script.REPLY_DELAY_MAX
	check(delays_ok, "the answer comes after 0.8 to 2 s")
	check(cow_script.chew_frame(0.1) == 0 and cow_script.chew_frame(0.4) == 1 and cow_script.chew_frame(0.75) == 0,
			"chewing: frames 0 and 1 take turns")

	game_state.reset("beginner")
	await main._transition("test_courtyard", "from_hearth", false, false)
	await frames(5)
	for enemy in main.room.get_node("Enemies").get_children():
		enemy.queue_free()   # nobody else bumps into Arnold here
	var cow: Node = main.room.get_node("Props/Cow")
	check(cow != null and not cow.is_in_group("enemy"), "the cow is not an enemy (the posthorn ignores it)")
	var spot: Vector2 = cow.global_position
	# Step off the door first: leaving it clears the hint, also in the same frame as the cow's.
	await place(player, Vector2(spot.x + 200, 608))
	await frames(5)
	await place(player, Vector2(spot.x + 60, 608))
	await frames(5)
	check(main.hud._hint.text == "E: Say moo", "next to the cow: E says moo ('%s')" % main.hud._hint.text)
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	check(player.get_node("Bubble").text == "Moo." and player.get_node("Bubble").modulate.a > 0.9, "Arnold says moo")
	check(not cow.talk(), "no second conversation during the cooldown")
	cow._reply_in = 0.05
	cow._reply_text = "Mooooo."
	await frames(10)
	check(cow.bubble_text() == "Mooooo.", "the cow answers above its head")

	var hurt := [0]
	var count_hurt := func(_reset: bool, _cause: String) -> void: hurt[0] += 1
	game_state.player_hurt.connect(count_hurt)
	game_state.put_on_armor(5)
	var lives: int = game_state.lives
	await place(player, Vector2(spot.x - 20, 608))   # inside the cow, on the ground
	await frames(10)
	check(cow.bubble_text() != "Moo!", "touching it from the side does nothing")
	await place(player, Vector2(spot.x, 520))   # falls onto it
	await frames(25)
	check(cow.bubble_text() == "Moo!" and player.get_node("Bubble").text == "Sorry.", "jumped on: Moo! and Sorry.")
	check(game_state.lives == lives and game_state.armor_hits == 5 and hurt[0] == 0,
			"jumping on the cow is harmless (no life, no armor, no hurt)")
	check(player.is_on_floor(), "no bounce off the cow")
	game_state.player_hurt.disconnect(count_hurt)

	var builder: RefCounted = load("res://tools/room_builder.gd").new()
	var text := FileAccess.get_file_as_string("res://tools/rooms/test/test_courtyard.txt")
	var built: Node = builder.build(builder.parse(text), "test_courtyard")
	var built_cow: Node = built.get_node_or_null("Props/Cow") if built else null
	check(built_cow != null and built_cow.facing == -1 and built_cow.position == Vector2(720, 608),
			"the room builder places a cow line")
	if built:
		built.free()
	var cows := 0
	var dir := "res://scenes/rooms/"
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".tscn"):
			var state: SceneState = (load(dir + file) as PackedScene).get_state()
			for i in state.get_node_count():
				var inst := state.get_node_instance(i)
				if inst and inst.resource_path == "res://scenes/cow.tscn":
					cows += 1
	check(cows == 3, "one cow each in the sample courtyard, the palace courtyard and the ruin's outer yard (%d)" % cows)


func test_options() -> void:
	print("== Settings and options menu")
	var settings: Node = root.get_node("Settings")
	check(settings.system_language("de_AT") == "de" and settings.system_language("en_US") == "en"
			and settings.system_language("fr") == "en", "the system language picks German or English")
	var menu: Node = main.menu
	menu._open()
	var pause_texts := []
	for child in menu._pause_box.get_children():
		check(not child is CheckButton, "the autosave switch moved out of the pause menu")
		if child is Button:
			pause_texts.append(child.text)
	check(pause_texts.find("Options") == pause_texts.find("Load …") + 1
			and pause_texts.find("New Game") == pause_texts.find("Options") + 1, "pause menu: Load, Options, New Game")
	var main_texts: Array = menu._main_box.get_children().filter(func(c: Node) -> bool: return c is Button).map(
			func(c: Button) -> String: return c.text)
	check(main_texts.has("Options"), "the main menu has Options")
	menu._show_options()
	check(menu._options_box.visible and menu._language_select.has_focus(), "Options opens with the language focused")
	check(menu._language_select.get_item_text(1) == "Deutsch", "languages are named in their own language")
	menu._choose_language("de")
	await frames(2)
	check(settings.language() == "de" and TranslationServer.get_locale() == "de", "choosing Deutsch switches at once")
	check(stats_text().begins_with("Leben: "), "the HUD follows the language ('%s')" % stats_text())
	check(menu._options_box.visible and menu._language_select.selected == 1, "the options stay open, Deutsch selected")
	menu._choose_language("en")
	await frames(2)
	check(stats_text().begins_with("Lives: "), "and back to English")
	var autosave: CheckButton = null
	for child in menu._options_box.get_children():
		if child is CheckButton:
			autosave = child
	check(autosave != null and autosave.button_pressed, "the autosave switch is in the options")
	autosave.button_pressed = false
	check(not save_manager.autosave_enabled, "autosave can be turned off in the options")
	for child in menu._options_box.get_children():
		if child is Button and child.text == "Reset to defaults":
			child.pressed.emit()
	check(save_manager.autosave_enabled and settings.language() == "en", "reset to defaults: autosave on, language kept")
	for child in menu._options_box.get_children():
		if child is Button and child.text == "Back":
			child.pressed.emit()
	check(menu._pause_box.visible, "Back returns to the pause menu")
	menu._close()


func test_audio() -> void:
	print("== Audio: effects")
	var audio: Node = root.get_node("AudioManager")
	for bus in ["Music", "SFX", "Voice"]:
		check(AudioServer.get_bus_index(bus) > 0, "audio bus %s exists" % bus)
	check(audio.bus_for("arnold_hit") == "Voice" and audio.bus_for("coin") == "SFX", "Arnold's voice has its own bus")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var no_repeat := true
	var seen := {}
	var last := -1
	for i in 60:
		var v: int = audio.pick_variant(3, last, rng)
		no_repeat = no_repeat and v != last and v >= 0 and v < 3
		seen[v] = true
		last = v
	check(no_repeat and seen.size() == 3, "variants: never the same twice in a row, all of them come up")
	check(audio.pick_variant(1, 0, rng) == 0 and audio.pick_variant(0, -1, rng) == 0, "one variant: always that one")
	check(not audio.play_sfx("does_not_exist") and not audio.has_sfx("does_not_exist"), "a missing effect plays nothing")
	check(not audio.play_loop("does_not_exist") and not audio.is_looping("does_not_exist"), "a missing loop plays nothing")
	var plain: Array = audio.variant_paths("coin")
	check(plain.size() <= 1, "an effect without numbered variants has at most its plain file (%s)" % [plain])
	if audio.has_sfx("ui_move"):
		check(audio.play_sfx("ui_move") and not audio.play_sfx("ui_move"), "the same effect at most every 0.05 s")

	print("== Audio: music")
	var no_back_to_back := true
	var bag := []
	var last_track := ""
	var all := ["a", "b", "c", "d", "e"]
	for round_index in 6:
		var played := []
		for i in all.size():
			var r: Dictionary = audio.next_track(bag, all, last_track, rng)
			no_back_to_back = no_back_to_back and r["track"] != last_track
			last_track = r["track"]
			bag = r["bag"]
			played.append(r["track"])
		played.sort()
		check(played == all, "shuffle bag round %d: every track exactly once" % round_index)
	check(no_back_to_back, "never the same track twice in a row, also across rounds")
	var one: Dictionary = audio.next_track([], ["a"], "a", rng)
	check(one["track"] == "a", "one track: it plays again")
	var two := []
	bag = []
	last_track = ""
	for i in 8:
		var r: Dictionary = audio.next_track(bag, ["a", "b"], last_track, rng)
		bag = r["bag"]
		last_track = r["track"]
		two.append(last_track)
	var alternating := true
	for i in range(1, two.size()):
		alternating = alternating and two[i] != two[i - 1]
	check(alternating, "two tracks take turns %s" % [two])
	check(audio.next_track([], [], "", rng)["track"] == "", "no tracks: nothing")
	audio.play_music("castle")
	check(audio.music_group() == "castle", "the castle music group is set (also without files)")
	await main._transition("room_02", "from_room_01", false, false)
	check(audio.music_group() == "castle", "a room change keeps the music")

	print("== Audio: volume")
	check(audio.volume_to_db(0.0) == audio.SILENT_DB and is_equal_approx(audio.volume_to_db(1.0), 0.0)
			and audio.volume_to_db(0.5) < 0.0, "volume to dB: 0 is silent, 1 is 0 dB")
	var settings: Node = root.get_node("Settings")
	settings.set_value("music", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at 0 mutes the music bus")
	settings.set_value("music", 0.5)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music"))
			and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.5)),
			"music at 50 % sets the bus")
	settings.set_value("muted", true)
	check(AudioServer.is_bus_mute(0), "mute all mutes the master bus")
	settings.reset_to_defaults()
	check(not AudioServer.is_bus_mute(0), "reset to defaults: sound on again")
	main.menu._open()
	main.menu._show_options()
	var sliders: Array = []
	for row in main.menu._options_box.get_children():
		for c in row.get_children():
			if c is HSlider:
				sliders.append(c)
	check(sliders.size() == 3 and is_equal_approx(sliders[0].value, 70.0), "options: three volume sliders, music at 70")
	sliders[1].value = 40
	check(is_equal_approx(float(settings.get_value("sfx")), 0.4), "the effects slider sets the setting")
	settings.reset_to_defaults()
	main.menu._close()

	print("== Game over screen")
	var screen_script: GDScript = main.GAME_OVER_SCRIPT
	var lines: Array = screen_script.stat_lines({"play_time": 75.0, "coins": 3, "enemies": 2, "rooms": 4, "buildings": 1})
	check(lines.size() == 5 and lines[1] == "Coins: 3" and lines[2] == "Enemies defeated: 2", "five number lines %s" % [lines])
	check(screen_script.stat_lines({"coins": 3}).size() == 1 and screen_script.stat_lines({}).is_empty(),
			"a missing number leaves its line out")
	lines = screen_script.stat_lines({"coins": 12, "coins_total": 47, "enemies": 5, "enemies_total": 9,
			"rooms": 12, "rooms_total": 13, "buildings": 0, "buildings_total": 1, "curiosities": 2, "curiosities_total": 13})
	check(lines == ["Coins: 12 / 47", "Curiosities 2/13", "Enemies defeated: 5 / 9", "Rooms visited: 12 / 13",
			"Buildings cleared: 0 / 1"], "with totals: '12 / 47' %s" % [lines])
	var stat_map: Node = main.get_node("Map")
	var stats: Dictionary = screen_script.current_stats(stat_map)
	var met := 0
	for r in game_state.enemy_rolls:
		met += game_state.enemy_rolls[r].size()
	check(game_state.enemies_met() == met, "enemies met = occupied slots of the rooms entered (%d)" % met)
	check(stats["coins_total"] == stat_map.coin_total(game_state.building) + met
			and stats["rooms_total"] == stat_map.room_counts()[game_state.building]
			and stats["buildings_total"] == game_state.menu_buildings().size(),
			"totals: coins lying + one per enemy met, rooms of the building, buildings %s" % [stats])
	check(stat_map.coin_total("town_palace") > 0 and stat_map.room_counts()["town_palace"] == 13,
			"the town palace has %d coins lying in 13 rooms" % stat_map.coin_total("town_palace"))
	var saved_rolls: Dictionary = game_state.enemy_rolls.duplicate(true)
	var saved_defeated: Dictionary = game_state.defeated_enemies.duplicate(true)
	game_state.enemy_rolls = {}
	game_state.defeated_enemies = {}
	check(not screen_script.current_stats(stat_map).has("enemies"), "no enemies met (relaxed): no enemy line")
	game_state.enemy_rolls = saved_rolls
	game_state.defeated_enemies = saved_defeated
	var quips_ok := true
	var last_quip := ""
	for i in 30:
		var q: String = screen_script.next_quip(rng)
		quips_ok = quips_ok and q != last_quip and screen_script.QUIPS.has(q)
		last_quip = q
	check(quips_ok, "a quip never comes twice in a row")


func test_translations() -> void:
	print("== Translations")
	var pot := read_po("res://translations/castle.pot")
	var de := read_po("res://translations/de.po")
	check(pot.size() > 150, "castle.pot has its entries (%d)" % pot.size())
	var missing := []
	var empty := []
	var placeholders := []
	for id in pot:
		if not de.has(id):
			missing.append(id)
		elif de[id] == "":
			empty.append(id)
		elif placeholder_list(id) != placeholder_list(de[id]):
			placeholders.append(id)
	check(missing.is_empty(), "every entry of castle.pot is in de.po %s" % [missing])
	check(empty.is_empty(), "no empty translation in de.po %s" % [empty])
	check(placeholders.is_empty(), "translations keep the placeholders %s" % [placeholders])
	var extra := de.keys().filter(func(id: String) -> bool: return not pot.has(id))
	check(extra.is_empty(), "de.po has no entries that are not in castle.pot %s" % [extra])

	# Texts that only live in data (ITEMS, BUILDINGS, MODES, key phrases, room titles).
	var keys := []
	for id in game_state.ITEMS:
		for field in ["title", "text", "eat", "heal", "missing", "fit", "use", "verb", "sealed"]:
			if game_state.ITEMS[id].has(field):
				keys.append(game_state.ITEMS[id][field])
	for id in game_state.BUILDINGS:
		keys.append(game_state.BUILDINGS[id]["title"])
	for id in game_state.MODES:
		keys.append(game_state.MODES[id]["title"])
	var phrases_ok := true
	for color in game_state.KEY_COLORS:
		phrases_ok = phrases_ok and game_state.KEY_PHRASES.has(color)
		keys.append(game_state.KEY_PHRASES.get(color, ""))
	check(phrases_ok, "every key color has a phrase")
	for file in DirAccess.get_files_at("res://scenes/rooms"):
		if file.ends_with(".tscn") and not file.begins_with("test_"):
			var room: Node = (load("res://scenes/rooms/" + file) as PackedScene).instantiate()
			keys.append(room.room_title)
			for door in nodes_with_script(room, "door.gd"):
				if door.label != "":
					keys.append(door.label)
			room.free()
	var untranslated := keys.filter(func(k: String) -> bool: return not pot.has(k))
	check(untranslated.is_empty(), "every data text is in castle.pot %s" % [untranslated])

	TranslationServer.set_locale("de")
	check(game_state.item_title("pie") == "Pastete", "German: the pie is a Pastete")
	check(main.tr("Resume") == "Weiter", "German: Resume is Weiter")
	check(game_state.key_phrase("red") == "den roten Schlüssel", "German: key phrase in the accusative")
	check(game_state.item_in_sentence("crank") == "Kurbel", "German: nouns keep their capital letter")
	TranslationServer.set_locale("en")
	check(game_state.item_title("pie") == "Pie" and game_state.item_in_sentence("crank") == "crank", "back to English")


## A .po/.pot file as {msgid: msgstr} (header and comments skipped).
func read_po(path: String) -> Dictionary:
	var out := {}
	var id := ""
	var str_value := ""
	var field := ""
	for raw in FileAccess.get_file_as_string(path).split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("msgid "):
			if id != "":
				out[id] = str_value
			id = po_string(line.substr(6))
			str_value = ""
			field = "id"
		elif line.begins_with("msgstr "):
			str_value = po_string(line.substr(7))
			field = "str"
		elif line.begins_with("\""):
			if field == "id":
				id += po_string(line)
			elif field == "str":
				str_value += po_string(line)
		else:
			field = ""
	if id != "":
		out[id] = str_value
	return out


func po_string(quoted: String) -> String:
	return quoted.strip_edges().trim_prefix("\"").trim_suffix("\"").c_unescape()


## The placeholders of a text in order (%s, %d, %%).
func placeholder_list(text: String) -> Array:
	var out := []
	var re := RegEx.create_from_string("%[sd%]")
	for m in re.search_all(text):
		out.append(m.get_string())
	out.sort()
	return out


func test_themes(player: CharacterBody2D) -> void:
	print("== Room themes")
	var themes: Script = load("res://scripts/themes.gd")
	check(themes.has_theme("castle") and themes.has_theme("school") and themes.edges("castle") == "rough"
			and themes.edges("school") == "straight", "themes.json knows castle (rough edges) and school (straight)")
	check(themes.tones("castle", "default") == ["light", "mid", "dark", "outdoor"], "the castle has one look in all four tones")
	var files_ok := true
	var count := 0
	for theme in themes.theme_ids():
		files_ok = files_ok and ResourceLoader.exists("res://assets/tiles/atlas_%s.png" % themes.edges(theme))
		for look in themes.looks(theme):
			for tone in themes.tones(theme, look):
				count += 1
				var ts := load(themes.tileset_path(theme, look, tone)) as TileSet
				files_ok = files_ok and ts != null
				for layer in themes.LAYERS:
					var path: String = themes.texture_path(theme, look, tone, layer)
					files_ok = files_ok and path != "" and ResourceLoader.exists(path)
				var floor_path: String = themes.texture_path(theme, look, tone, themes.FLOOR)
				if floor_path != "":
					files_ok = files_ok and ResourceLoader.exists(floor_path) and ts != null \
							and ts.get_source(0).has_alternative_tile(Vector2i(0, 0), themes.FLOOR_ALT)
				if not files_ok:
					print("        missing for %s/%s/%s" % [theme, look, tone])
					files_ok = true
					count = -1000
	check(count > 20, "every theme, look and tone has its atlas, TileSet and textures (%d TileSets)" % count)
	check(themes.theme_of_look("school_glass") == "school" and themes.theme_of_look("oak_arched") == "castle"
			and themes.theme_of_look("stone") == "castle", "door and stairs looks belong to the theme of their prefix")
	check(themes.texture_path("castle", "default", "outdoor", "floor").ends_with("cobble_game.png")
			and themes.texture_path("castle", "default", "mid", "stone").ends_with("stone_mid.png")
			and themes.texture_path("castle", "default", "mid", "floor") == "",
			"a tone entry overrides the layers of a look, the floor is optional")

	var rooms := load_rooms()
	var valid := []
	var per_building := {}
	var tileset_refs := []
	for id in rooms:
		var r: Node = rooms[id]
		if not themes.is_valid(r.theme, r.look, r.tone):
			valid.append("%s (%s/%s/%s)" % [id, r.theme, r.look, r.tone])
		if r.building != "test":
			per_building.get_or_add(r.building, {})[r.theme] = true
		var tiles := r.get_node_or_null("Tiles") as TileMapLayer
		if tiles != null and tiles.tile_set != null and tiles.tile_set.resource_path != r.tileset_path():
			tileset_refs.append(id)
	check(valid.is_empty(), "every room has a known theme, look and tone %s" % [valid])
	var mixed := []
	for b in per_building:
		if per_building[b].size() != 1:
			mixed.append(b)
	check(mixed.is_empty(), "all rooms of a building share one theme %s" % [mixed])
	check(tileset_refs.is_empty(), "every tiled room scene refers to the TileSet of its theme, look and tone %s" % [tileset_refs])
	check(rooms["room_01"].theme == "castle" and rooms["room_01"].look == "default", "castle rooms have theme castle, look default")
	var odd: Node = rooms["room_01"]
	odd.look = "no_such_look"
	check(odd.tileset_path() == themes.tileset_path("castle", "default", odd.tone), "an unknown look falls back to the castle")
	free_rooms(rooms)

	game_state.reset("beginner")
	await main._transition("test_school", "from_seesaw", false, false)
	await frames(5)
	var room: Node = main.room
	var tiles: TileMapLayer = room.get_node("Tiles")
	check(room.theme == "school" and tiles.tile_set.resource_path.ends_with("school_new_light.tres"),
			"the school test room uses the TileSet of theme school, look new")
	var source := tiles.tile_set.get_source(0) as TileSetAtlasSource
	check(source.texture.resource_path.ends_with("atlas_straight.png"), "school tiles have straight edges")
	var ground := Vector2i(5, 20)
	var ground_data := tiles.get_cell_tile_data(ground)
	check(tiles.get_cell_alternative_tile(ground) == themes.FLOOR_ALT and ground_data != null
			and ((ground_data.material as ShaderMaterial).get_shader_parameter("fill") as Texture2D).resource_path
			.ends_with("school_linoleum_light.png"), "the school floor is linoleum")
	var ramp: Node = room.get_node("Ramps").get_child(0)
	check(((ramp.material as ShaderMaterial).get_shader_parameter("fill") as Texture2D).resource_path
			.ends_with("school_ceiling_light.png"), "a ramp takes the stone texture of the room's look")
	var door: Node = room.get_node("Doors/ToSeesaw")
	check(door._style == "school_glass" and door._theme() == "school", "the door knows its look and its room's theme")
	player.global_position = room.get_spawn_position("from_seesaw")
	player.velocity = Vector2.ZERO
	await frames(20)
	check(player.is_on_floor(), "Arnold stands on the school floor")

	var builder: RefCounted = load("res://tools/room_builder.gd").new()
	var text := FileAccess.get_file_as_string("res://tools/rooms/test/test_school.txt")
	var built: Node = builder.build(builder.parse(text.replace("look: new", "look: shell")), "x")
	check(built != null and built.look == "shell" and built.get_node("Tiles").tile_set.resource_path.ends_with("school_shell_light.tres"),
			"the generator builds a room in another look")
	if built != null:
		built.free()
	check(builder.build(builder.parse(text.replace("theme: school", "theme: factory")), "x") == null
			and builder.last_error.contains("unknown theme"), "an unknown theme is an error")
	check(builder.build(builder.parse(text.replace("look: new", "look: yard")), "x") == null
			and builder.last_error.contains("no look"), "a look without that tone is an error")


## The walkway in the building site yard really carries Arnold from the landing to the scaffold
## deck when it is down, and without it he drops to the ground.
func test_school_walkway(player: CharacterBody2D) -> void:
	print("== Old school: walkway to the scaffolding")
	for down in [true, false]:
		game_state.reset("relaxed", "school")
		game_state.set_switch("school_garden/Lever", down)
		await main._transition("school_building_yard", "from_schoolyard", false, false)
		player.global_position = Vector2(21 * 32, 320)
		player.velocity = Vector2.ZERO
		await frames(10)
		Input.action_press("move_left")
		await frames(150)
		Input.action_release("move_left")
		await frames(10)
		if down:
			check(player.is_on_floor() and player.global_position.x < 11 * 32 and absf(player.global_position.y - 320) < 2.0,
					"with the walkway down Arnold walks onto the scaffold deck (%s)" % player.global_position)
		else:
			check(player.global_position.y > 600, "without the walkway Arnold drops to the ground (%s)" % player.global_position)


## The main portal of the school opens only from the inside: shut from the forecourt, opened from
## the foyer, and from then on open from both sides.
func test_school_portal() -> void:
	print("== Old school: the portal opens only from the inside")
	game_state.reset("beginner", "school")
	await main._transition("school_forecourt", "start", false, false)
	var outside: Node = main.room.get_node("Doors/ToFoyer")
	outside._try_open()
	await frames(5)
	check(not main._changing and main.room.room_id == "school_forecourt"
			and main.hud._toast.text == "Locked. It only opens from the inside.",
			"from the forecourt the portal stays shut (%s)" % main.hud._toast.text)
	await main._transition("school_foyer", "from_hall", false, false)
	main.room.get_node("Doors/ToForecourt")._try_open()
	await wait_idle()
	check(main.room.room_id == "school_forecourt" and game_state.is_door_unlocked("school_forecourt/ToFoyer"),
			"from the foyer it opens and leads out to the forecourt")
	main.room.get_node("Doors/ToFoyer")._try_open()
	await wait_idle()
	check(main.room.room_id == "school_foyer", "afterwards it opens from the forecourt too")


## Barrier tape (test_school): the taped door stays shut without the box cutter, the cutter cuts the
## tape (kept in the inventory), the picture changes on both sides and the state survives a save.
func test_tape_door() -> void:
	print("== Barrier tape and box cutter")
	game_state.reset("beginner", "test")
	await main._transition("test_school", "above_tape", false, false)
	var door: Node = main.room.get_node("Doors/Taped")
	var back: Node = main.room.get_node("Doors/TapedBack")
	check(door.picture_style() == "school_osb_taped" and back.picture_style() == "school_osb_taped",
			"both sides show the tape while it is shut")
	check(game_state.item_sealed_text("cutter") == "Taped off" and game_state.item_verb_text("cutter") == "Cut the tape"
			and game_state.item_verb_text("meat_hook") == "", "the cutter brings its own door hints")
	door._try_open()
	await frames(5)
	check(not main._changing and not game_state.is_door_unlocked("test_school/Taped")
			and main.hud._toast.text == "Keep out. Says the tape.", "without the cutter the tape stays (%s)" % main.hud._toast.text)
	game_state.add_item("cutter")
	door._try_open()
	check(game_state.is_door_unlocked("test_school/Taped") and game_state.has_item("cutter")
			and main.hud._toast.text == "The tape started it.", "the cutter cuts the tape and stays in the inventory")
	await wait_idle()
	door = main.room.get_node("Doors/Taped")
	back = main.room.get_node("Doors/TapedBack")
	check(door.picture_style() == "school_osb" and back.picture_style() == "school_osb",
			"afterwards both sides show the plain board")
	var saved: Dictionary = game_state.to_dict()
	game_state.reset("beginner", "test")
	game_state.from_dict(saved)
	check(game_state.is_door_unlocked("test_school/Taped"), "the cut tape survives saving and loading")
	var treasure: Node = (load("res://scenes/treasure.tscn") as PackedScene).instantiate()
	treasure.picture = "res://assets/props/school_bell_2x.png"
	main.room.add_child(treasure)
	check(treasure._texture != null and treasure._texture.get_size() == Vector2(128, 128),
			"a goal can show its own picture (the school bell)")
	treasure.free()


func test_key_coin_looks() -> void:
	print("== Key and coin looks")
	var key_script: Script = load("res://scripts/key_pickup.gd")
	var keys_ok := true
	for color in game_state.KEY_COLORS:
		keys_ok = keys_ok and key_script.key_texture(color) != null
	check(keys_ok, "every key color has a picture")
	check(key_script.key_texture("no_such_color") == null, "an unknown color has no picture (lines are drawn)")
	var coin_script: Script = load("res://scripts/coin.gd")
	check(coin_script.frames().size() == 8, "the coin has 8 pictures")
	var seq := []
	for i in 10:
		seq.append(coin_script.frame_for(i * 0.1 + 0.05))
	check(seq == [0, 1, 2, 3, 4, 5, 6, 7, 0, 1], "the coin turns one frame per 0.1 s (%s)" % [seq])


func test_door_looks() -> void:
	print("== Door and gate looks")
	var door_script: Script = load("res://scripts/door.gd")
	var styles: Dictionary = door_script.door_styles()
	var files_ok := true
	for id in styles:
		for suffix in ["", "_2x", "_open", "_open_2x"]:
			files_ok = files_ok and ResourceLoader.exists("res://assets/doors/door_%s%s.png" % [id, suffix])
		files_ok = files_ok and styles[id].has("lock")
	var school_count := 0
	for id in styles:
		if str(id).begins_with("school_"):
			school_count += 1
	check(styles.size() == 26 and school_count == 15 and files_ok,
			"every door look in doors.json has its 4 pictures and a lock (%d, %d school)" % [styles.size(), school_count])
	var stable := true
	var picks := {}
	for i in 60:
		var pick: String = door_script.style_for("auto", "palace_gallery", "room_%d" % i)
		stable = stable and pick == door_script.style_for("auto", "palace_gallery", "room_%d" % i) and styles.has(pick)
		stable = stable and pick == door_script.style_for("auto", "room_%d" % i, "palace_gallery")
		stable = stable and not pick.begins_with("school_")
		picks[pick] = true
	check(stable and picks.size() >= 6 and door_script.style_for("iron_cross", "a", "b") == "iron_cross",
			"auto picks a stable castle look, the same from both rooms, explicit looks are kept (%d different)" % picks.size())
	var school_only := true
	var school_picks := {}
	for i in 60:
		var pick: String = door_script.style_for("auto", "school_foyer", "school_room_%d" % i, "school")
		school_only = school_only and pick.begins_with("school_") \
				and pick == door_script.style_for("auto", "school_room_%d" % i, "school_foyer", "school")
		school_picks[pick] = true
	check(school_only and school_picks.size() >= 6 and door_script.style_for("school_glass", "room_01", "x") == "school_glass",
			"school-theme rooms pick only school doors on auto, an explicit school look works anywhere (%d different)" % school_picks.size())
	check(door_script.stairs_style_for("auto", "school_foyer", "school_x", "school") in door_script.STAIRS_STYLES,
			"a theme without stairs looks of its own falls back to all stairs")

	print("== Both sides of a door look the same")
	# Every door (kind door) of every room, as room -> [[target room, look]].
	var doors_of := {}
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() != "tscn":
			continue
		var r: Node = (load("res://scenes/rooms/" + file) as PackedScene).instantiate()
		var list := []
		var holder: Node = r.get_node_or_null("Doors")
		if holder != null:
			for d in holder.get_children():
				if d.get("kind") == "door":
					list.append([str(d.target_room), str(door_script.style_for(d.style, r.room_id, d.target_room, r.theme)), d.name])
		doors_of[r.room_id] = list
		r.free()
	var mismatches := []
	for room_id in doors_of:
		for entry in doors_of[room_id]:
			for back in doors_of.get(entry[0], []):
				if back[0] == room_id and back[1] != entry[1]:
					mismatches.append("%s/%s (%s) <> %s/%s (%s)" % [room_id, entry[2], entry[1], entry[0], back[2], back[1]])
	check(mismatches.is_empty(), "a door and the door back look the same %s" % str(mismatches))
	game_state.reset("beginner")
	await main._transition("palace_gallery", "from_hall", false, false)
	var all_ok := true
	for door in main.room.get_node("Doors").get_children():
		if door.kind == "door":
			all_ok = all_ok and styles.has(door._style)
			door.queue_redraw()
	await frames(2)
	check(all_ok, "every door in the gallery has a look and draws")
	var key_door: Node = null
	for door in main.room.get_node("Doors").get_children():
		if door.kind == "door" and door.required_key != "":
			key_door = door
	check(key_door != null and key_door._is_locked(), "the gallery has a locked key door (%s)" % key_door.name)
	game_state.add_key(key_door.required_key)
	game_state.unlock_door(key_door._door_id())
	key_door.queue_redraw()
	await frames(2)
	check(not key_door._is_locked() and door_script.door_texture(key_door._style, true) != null
			and door_script.door_texture(key_door._style, true) != door_script.door_texture(key_door._style, false),
			"an unlocked key door has its own open picture")

	print("== Stairs looks")
	var tex_ok := true
	for id in door_script.STAIRS_STYLES:
		for up in [true, false]:
			tex_ok = tex_ok and door_script.stairs_texture(id, up) != null
			for suffix in ["", "_2x"]:
				tex_ok = tex_ok and ResourceLoader.exists("res://assets/stairs/stairs_%s_%s%s.png" % [id, "up" if up else "down", suffix])
	check(tex_ok, "every stairs material has its pictures up and down")
	var stairs_stable := true
	var stairs_picks := {}
	for i in 30:
		var pick: String = door_script.stairs_style_for("auto", "room_01", "room_%d" % i)
		stairs_stable = stairs_stable and pick in door_script.STAIRS_STYLES \
				and pick == door_script.stairs_style_for("auto", "room_%d" % i, "room_01") \
				and pick == door_script.stairs_style_for("oak_arched", "room_01", "room_%d" % i)
		stairs_picks[pick] = true
	check(stairs_stable and stairs_picks.size() == 3 and door_script.stairs_style_for("slate", "a", "b") == "slate",
			"stairs: stable material from both rooms, unknown ids count as auto, explicit kept")
	game_state.reset("beginner")
	await main._transition("room_01", "start", false, false)
	var hall_stairs: Node = null
	for d in main.room.get_node("Doors").get_children():
		if d.kind == "stairs_up":
			hall_stairs = d
	check(hall_stairs != null and hall_stairs._style in door_script.STAIRS_STYLES
			and hall_stairs._style == door_script.stairs_style_for("auto", hall_stairs.target_room, "room_01")
			and hall_stairs.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR,
			"the hall stairs have a material, the same as the stairs back down")
	hall_stairs.queue_redraw()
	await frames(2)
	var bob_ok := absf(door_script.arrow_offset(0)) < 0.001 			and is_equal_approx(door_script.arrow_offset(300), door_script.STAIRS_ARROW_BOB) 			and is_equal_approx(door_script.arrow_offset(900), -door_script.STAIRS_ARROW_BOB) 			and is_equal_approx(door_script.arrow_offset(1700), door_script.arrow_offset(500))
	for ms in range(0, 2400, 37):
		bob_ok = bob_ok and absf(door_script.arrow_offset(ms)) <= door_script.STAIRS_ARROW_BOB + 0.001
	check(bob_ok, "the stairs triangle bobs by at most 1.5 px, once per 1.2 s")

	print("== The door back shows the same lock")
	game_state.reset("beginner")
	await main._transition("palace_ballroom", "from_gallery", false, false)
	var back: Node = main.room.get_node("Doors/ToGallery")
	check(back._mirror.get("key") == "red" and back._mirror.get("id") == "palace_gallery/ToBallroom",
			"the ballroom door knows the red lock of the gallery door")
	check(back._look()["locked"] and back._look()["key"] == "red" and not back._is_locked(),
			"it looks locked in red but never locks you in")
	game_state.unlock_door("palace_gallery/ToBallroom")
	check(not back._look()["locked"], "once the gallery door is unlocked, the back looks open too")
	game_state.reset("beginner")
	back.queue_redraw()
	await frames(2)
	back._try_open()
	await wait_idle()
	check(main.room.room_id == "palace_gallery" and game_state.is_door_unlocked("palace_gallery/ToBallroom"),
			"opening it from the inside opens it on both sides")
	await main._transition("palace_storeroom", "from_gallery", false, false)
	var store_back: Node = null
	for d in main.room.get_node("Doors").get_children():
		if d.target_room == "palace_gallery":
			store_back = d
	check(store_back != null and store_back._mirror.get("boarded") == true and store_back._look()["item"] == "meat_hook",
			"the storeroom side of the boarded door shows the boards too")
	await main._transition("room_01", "start", false, false)
	var plain_ok := true
	for d in main.room.get_node("Doors").get_children():
		if d.get("kind") == "door" and d.target_room == "palace_kitchen":
			plain_ok = plain_ok and d._mirror.is_empty()
	check(plain_ok, "a door without a lock on either side stays plain")

	for st in ["lattice", "grid"]:
		check(ResourceLoader.exists("res://assets/doors/gate_%s_2x.png" % st), "gate tile %s exists" % st)
	await main._transition("test_mechanics", "from_hazards", false, false)
	var looks := []
	for gate in main.room.get_node("Mechanics").get_children():
		if "style" in gate and gate.has_method("pry"):
			looks.append(gate.style)
	await frames(2)
	check("bars" in looks and "lattice" in looks and "grid" in looks, "the mechanics room shows all three gate looks %s" % [looks])


func _pause_event() -> InputEvent:
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	return ev


func _run() -> void:
	var settings: Node = root.get_node("Settings")
	profiles = root.get_node("PlayerProfiles")
	profiles.remember = false   # user://players.cfg (the real last player) stays untouched
	var players_cfg_before := FileAccess.get_file_as_string(profiles.GLOBAL_PATH) \
			if FileAccess.file_exists(profiles.GLOBAL_PATH) else "<none>"
	var real_before := real_profiles_snapshot()
	wipe_saves()
	profiles.active = ""   # start without a player (only in memory)
	settings.set_language("en", false)   # the checks compare English texts
	settings.set_value("autosave", true)
	game_state = root.get_node("GameState")
	save_manager = root.get_node("SaveManager")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(10)
	var player: CharacterBody2D = main.player

	print("== Title screen at program start")
	check(main.title != null and main.title.visible and not main.menu.visible, "the game starts with the title screen")
	var title_ref: CanvasLayer = main.title
	title_ref.press()
	check(not title_ref._leaving, "a key within the first 0.5 s does nothing")
	await create_timer(title_ref.INPUT_LOCK).timeout
	await tap("jump")
	check(title_ref._leaving, "then any key leaves the title")
	await create_timer(title_ref.FADE_OUT_TIME + 0.3).timeout
	check(main.title == null and main.menu.visible and main.menu._main_box.visible, "and the main menu opens")

	print("== First start: main menu, player name, building and mode")
	check(main.menu.visible and paused and main.menu._main_box.visible, "the game starts in the main menu")
	var start_texts := _labels_text(main.menu._main_box)
	check(start_texts.contains("Player: -"), "no player yet: 'Player: -' ('%s')" % start_texts)
	var start_buttons: Array = main.menu._main_box.get_children().filter(func(c: Node) -> bool: return c is Button).map(
			func(c: Button) -> String: return c.text)
	check(not start_buttons.has("Continue") and start_buttons.has("Switch player"), "no Continue without a save")
	main.menu._require_player(main.menu._show_buildings)
	# (Real profiles may exist on this computer: then the view asks "Who is playing?" with the list.)
	check(main.menu._players_box.visible and main.menu._name_edit.is_inside_tree(),
			"New Game without a player asks for the name first")
	var ok_button: Button = null
	for b in main.menu._players_box.find_children("*", "Button", true, false):
		if b.text == "OK":
			ok_button = b
	main.menu._name_edit.text = "   "
	ok_button.pressed.emit()
	check(main.menu._players_box.visible and main.menu._name_error.text == "Please enter a name.", "an empty name is refused")
	check(main.menu._name_edit.max_length == 20, "the name input takes at most 20 characters")
	main.menu._name_edit.text = "__test__"
	ok_button.pressed.emit()
	check(profiles.has_active() and profiles.display_name() == "__test__", "the player is created and active")
	check(main.menu.visible and paused and main.menu._building_box.visible, "then the building selection")
	var first_texts := _labels_text(main.menu._building_box)
	var first_buttons: Array = main.menu._building_box.get_children().filter(func(c: Node) -> bool: return c is Button)
	check(first_buttons.size() == game_state.menu_buildings().size() + 1, "one button per building and Back")
	check(first_buttons[0].text.begins_with("Town Palace") and first_buttons[0].text.contains("rooms"),
			"buildings show title and room count ('%s')" % first_buttons[0].text)
	check(first_texts.contains("New Game"), "the view is titled New Game")
	main.menu._on_building_chosen("town_palace")
	check(main.menu._mode_box.visible and main.menu._mode_title.text.contains("Town Palace"), "then the mode selection")
	main.menu._on_mode_chosen("beginner")
	await wait_idle()
	await frames(30)
	check(not paused and not main.menu.visible, "game runs after choosing a mode")
	check(game_state.mode == "beginner" and game_state.lives == 5, "beginner starts with 5 lives")

	print("== Start")
	check(main.room != null and main.room.room_id == "room_01", "start room is room_01")
	check(player.is_on_floor(), "player stands on the floor")
	check(game_state.has_position, "safe position was set")
	var tiles: TileMapLayer = main.room.get_node_or_null("Tiles")
	check(tiles != null and tiles.get_used_cells().size() > 200, "entrance hall is built from tiles")
	check(main.room.tone == "mid" and tiles.tile_set.resource_path.ends_with("castle_default_mid.tres"),
			"the entrance hall uses the mid tone")
	check(main.room.get_node_or_null("Shadow") != null
			and main.room.get_node("Shadow").get_index() == tiles.get_index() - 1,
			"a soft shadow lies between background and tiles")

	print("== Every room fits on one screen (no scrolling)")
	check(player.get_node_or_null("Camera2D") == null, "no camera follows the player")
	for file in DirAccess.get_files_at("res://scenes/rooms/"):
		if file.get_extension() == "tscn":
			check_room_fits(file)

	print("== Walking and jumping")
	var x0 := player.global_position.x
	await hold("move_right", 30)
	check(player.global_position.x > x0 + 40.0, "player walks right")
	var y0 := player.global_position.y
	var min_y := y0
	Input.action_press("jump")
	for i in 40:
		await physics_frame
		min_y = minf(min_y, player.global_position.y)
	Input.action_release("jump")
	await frames(60)
	check(y0 - min_y > 60.0, "jump reaches at least 60 px (%.0f)" % (y0 - min_y))
	check(player.is_on_floor(), "player lands again")

	print("== Room change")
	player.global_position = Vector2(1200, 640)  # door to the library
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_02", "moved to the library")
	check(player.global_position.distance_to(main.room.get_spawn_position("from_room_01")) < 2.0,
			"player appears at spawn 'from_room_01'")

	print("== Secret passage and key")
	player.global_position = Vector2(900, 640)
	await frames(10)
	await hold("move_right", 45)
	check(player.global_position.x > 1000.0, "player walks through the secret wall (x=%.0f)" % player.global_position.x)
	check(game_state.is_secret_discovered("room_02/SecretWall1"), "secret passage is stored as discovered")
	player.global_position = Vector2(1168, 640)
	await frames(10)
	check(game_state.has_key("green"), "green key collected")
	check(game_state.is_collected("room_02/GreenKey"), "key marked as collected")

	print("== Locked doors")
	player.global_position = Vector2(80, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_01", "back in the entrance hall")
	player.global_position = Vector2(656, 640)  # stairs up to the gallery
	await frames(10)
	await tap("move_up")
	await wait_idle()
	check(main.room.room_id == "palace_gallery", "up the stairs into the gallery")
	player.global_position = Vector2(80, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "palace_gallery", "the ballroom door stays shut without the red key")
	player.global_position = Vector2(1200, 320)  # the study door is on the upper level
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "palace_study", "the green key opens the study")
	check(game_state.is_door_unlocked("palace_gallery/ToStudy"), "door is remembered as unlocked")

	print("== Saving and loading")
	check(save_manager.save_manual(), "manual save")
	check(FileAccess.file_exists(ud() + "town_palace_manual.json"), "town_palace_manual.json exists")
	check(not FileAccess.file_exists(ud() + "town_palace_manual.json.tmp"), "no .tmp leftovers")
	var saved_room: String = game_state.current_room
	game_state.reset()
	check(not game_state.has_key("green"), "state reset")
	check(save_manager.load_path(save_manager.manual_path()), "load from manual save")
	await wait_idle()
	check(game_state.current_room == saved_room and main.room.room_id == saved_room, "correct room after loading")
	check(game_state.has_key("green"), "key present after loading")
	check(game_state.is_secret_discovered("room_02/SecretWall1"), "secret passage discovered after loading")

	print("== Collected key does not reappear")
	await main._transition("room_02", "from_room_01", false, false)
	var green_key: Node = main.room.get_node_or_null("Items/GreenKey")
	check(green_key == null or green_key.is_queued_for_deletion(), "key is gone")

	print("== Autosave rotation")
	for i in 5:
		save_manager.autosave()
		await create_timer(0.05).timeout
	var count := 0
	for slot in 3:
		if FileAccess.file_exists(ud() + "town_palace_autosave_%d.json" % slot):
			count += 1
	check(count == 3, "exactly 3 autosave slots used (%d)" % count)
	check(not FileAccess.file_exists(ud() + "town_palace_autosave_3.json"), "no fourth slot")
	save_manager.set_autosave_enabled(false)
	var before := FileAccess.get_modified_time(ud() + "town_palace_autosave_0.json")
	check(not save_manager.autosave(), "autosave can be turned off")
	save_manager.set_autosave_enabled(true)
	check(FileAccess.get_modified_time(ud() + "town_palace_autosave_0.json") == before, "nothing changes while autosave is off")

	print("== Safe position when saving mid-jump")
	var floor_pos: Vector2 = game_state.player_position
	Input.action_press("jump")
	await frames(15)
	check(not player.is_on_floor(), "player is in the air")
	save_manager.save_manual()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ud() + "town_palace_manual.json"))
	var p: Array = data["state"]["player_position"]
	check(absf(float(p[1]) - floor_pos.y) < 1.0, "the floor position is saved, not the air position")
	Input.action_release("jump")
	await frames(60)

	print("== Loading and menu blocked during a room change")
	save_manager.save_manual()
	game_state.add_key("blue")  # change the state after saving
	main._transition("room_01", "start", false, false)  # no await: the fade is running
	await frames(2)
	check(main._changing, "room change in progress")
	await tap("quick_load")
	await tap("pause")
	check(not paused and not main.menu.visible, "menu does not open during the fade")
	await wait_idle()
	check(main.room.room_id == "room_01" and game_state.current_room == "room_01", "room change completed cleanly")
	check(game_state.has_key("blue"), "F9 during the fade was ignored")

	print("== Broken files")
	var f := FileAccess.open(ud() + "town_palace_manual.json", FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	var entries: Array = save_manager.list_saves()
	var manual_listed := false
	for e in entries:
		if e["kind"] == "manual":
			manual_listed = true
	check(not manual_listed, "broken manual save is ignored")
	check(save_manager.load_latest(), "newest valid autosave is still loaded")
	await wait_idle()

	print("== Menu")
	main.menu._open()
	check(paused and main.menu.visible, "menu opens and pauses the game")
	main.menu._show_load()
	check(main.menu._load_box.visible and main.menu._load_box.get_child_count() >= 3, "load list shows entries")
	main.menu._show_main()
	main.menu._close()
	check(not paused and not main.menu.visible, "menu closes and resumes the game")

	print("== Missing room in save game")
	game_state.current_room = "does_not_exist"
	game_state.has_position = true
	main._place_room("does_not_exist", "start", true)
	check(main.room.room_id == "room_01", "falls back to the default room")
	await frames(10)

	await test_controls(player)
	await test_rules(player)
	await test_enemies(player)
	await test_stomp(player)
	await test_armor(player)
	await test_mechanics(player)
	await test_visual(player)
	await test_map(player)
	await test_inventory(player)
	await test_buildings(player)
	test_palace()
	await test_food(player)
	await test_flyer_reach()
	await test_curiosities(player)
	await test_curiosity_raffle()
	await test_tools(player)
	await test_recipes(player)
	await test_darkness(player)
	await test_feather(player)
	await test_ramps(player)
	await test_posthorn(player)
	await test_door_looks()
	await test_themes(player)
	await test_school_walkway(player)
	await test_school_portal()
	await test_tape_door()
	test_key_coin_looks()
	await test_fireplace(player)
	await test_chair(player)
	await test_seesaw(player)
	await test_squirrel(player)
	await test_cow(player)
	await test_outdoor(player)
	test_translations()
	await test_options()
	await test_audio()

	await test_title()
	await test_profiles()

	print("== Real player profiles are untouched")
	var players_cfg_after := FileAccess.get_file_as_string(profiles.GLOBAL_PATH) \
			if FileAccess.file_exists(profiles.GLOBAL_PATH) else "<none>"
	check(players_cfg_after == players_cfg_before, "user://players.cfg is untouched by the test")
	check(real_profiles_snapshot() == real_before, "no file of a real player changed")

	print()
	print("== No engine or script errors during the run")
	for e in error_log.errors:
		print("        ", e)
	check(error_log.errors.is_empty(), "no errors logged (%d)" % error_log.errors.size())

	print()
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("%d TEST(S) FAILED" % failures)
	wipe_saves()
	quit(1 if failures > 0 else 0)


func test_profiles() -> void:
	var settings: Node = root.get_node("Settings")
	var menu: Node = main.menu
	print("== Player profiles: names")
	check(profiles.id_for("Ralf") == profiles.id_for("  rALF ") and profiles.id_for("Ralf").length() == 16,
			"the folder id ignores case and spaces at the edges")
	check(profiles.id_for("Ralf") != profiles.id_for("Ralph"), "different names, different folders")
	check(profiles.id_for("Ralf") == "ralf".sha256_text().substr(0, 16), "id = first 16 hex characters of SHA-256")
	check(profiles.clean_name(" Ra\tlf\n ") == "Ralf", "control characters and edge spaces are removed")
	check(profiles.name_error("") == "empty" and profiles.name_error("  \t ") == "empty", "an empty name is refused")
	check(profiles.name_error("x".repeat(20)) == "" and profiles.name_error("x".repeat(21)) == "too_long",
			"20 characters are fine, 21 are refused")
	check(profiles.name_error("Ömer ß 🙂") == "", "everything else is allowed")

	print("== Player profiles: separate players")
	var a_id: String = profiles.active
	check(a_id == profiles.id_for("__test__") and profiles.dir() == "user://players/%s/" % a_id, "the test player's folder")
	check(profiles.find("__TEST__") == a_id, "an existing name is found, whatever the case")
	check(profiles.create("__Test__") == "", "an existing name is not created twice")
	settings.set_value("autosave", false)
	check(FileAccess.file_exists(ud() + "settings.cfg"), "the settings lie in the player's folder")
	check(FileAccess.file_exists(ud() + "town_palace_manual.json"), "the saves lie in the player's folder")
	var a_saves: int = save_manager.list_saves().size()
	var b_id: String = profiles.create("__Test_B__")
	check(b_id == profiles.id_for("__test_b__") and profiles.active == b_id, "a second player is created and active")
	check(profiles.display_name() == "__Test_B__", "the display name keeps how it was typed")
	check(not bool(settings.get_value("autosave")), "a new player takes over the settings in use")
	check(save_manager.list_saves().is_empty() and save_manager.buildings_done.is_empty(),
			"the new player has no saves and no progress")
	settings.set_value("autosave", true)
	settings.set_language("de")
	profiles.activate(a_id)
	check(not bool(settings.get_value("autosave")) and settings.language() == "en",
			"switching back loads the first player's settings")
	check(save_manager.list_saves().size() == a_saves and save_manager.is_building_done("town_palace"),
			"and the first player's saves and progress")
	profiles.activate(b_id)
	check(bool(settings.get_value("autosave")) and settings.language() == "de", "each player keeps their own settings")
	settings.set_language("en")
	var names: Array = profiles.list().map(func(p: Dictionary) -> String: return p["name"])
	check(names.has("__test__") and names.has("__Test_B__") and names[0] == "__Test_B__",
			"the list shows both, the last active first")

	print("== Player profiles: menu")
	menu.open_main_menu()
	check(_labels_text(menu._main_box).contains("Player: __Test_B__"), "the main menu shows the active player")
	check(String(ProjectSettings.get_setting("application/config/version", "")) != ""
			and menu._version_label.visible and menu._version_label.text.begins_with("v"),
			"the main menu shows the game version bottom right")
	menu._show_players(menu._show_main_menu)
	check(_labels_text(menu._players_box).contains("Who is playing?"), "Switch player lists the players")
	if ResourceLoader.exists(menu.BACKDROP_PATH):
		check(menu._backdrop != null and menu._backdrop.visible, "the main menu and its views show the blurred title picture")
	check(menu.blurred_picture("res://does/not/exist.png", 4) == null, "without a picture the menu stays plain")
	check(menu.version_text("0.1.0-beta1") == "v0.1.0-beta1" and menu.version_text(" ") == "",
			"the main menu shows the version as v<version>, nothing without one")
	menu._name_edit.text = " __TEST__ "
	menu._on_name_entered(menu._show_main_menu)
	check(menu._confirm_box.visible and _labels_text(menu._confirm_box).contains("There is already a player '__test__'"),
			"a known name asks whether to play as that player")
	_press(menu._confirm_box, "No")
	check(menu._players_box.visible and profiles.active == b_id, "No goes back to the name input")
	menu._on_name_entered(menu._show_main_menu)
	_press(menu._confirm_box, "Yes")
	check(profiles.active == a_id and menu._main_box.visible, "Yes plays as the existing player")
	check(menu._main_box.get_children().any(func(c: Node) -> bool: return c is Button and c.text == "Continue"),
			"Continue appears for a player with saves")
	menu._show_options()
	check(menu._options_box.get_children().any(func(c: Node) -> bool: return c is Button and c.text == "Delete player …"),
			"Delete player is in the options of the main menu")

	print("== Main menu: about page")
	var menu_script: Script = menu.get_script()
	check(menu_script.parse_about("\n\nOne\nline.\n\n\n\nTwo.\n\n") == ["One line.", "Two."],
			"about text: paragraphs split at empty lines, lines joined, empty edges ignored")
	check(menu_script.parse_about("").is_empty() and menu_script.parse_about("\n \n").is_empty(), "an empty about text has no paragraphs")
	check(str(menu_script.about_paragraphs("de_AT")[0]).begins_with("[About-Text"), "German players read about_de.txt")
	check(str(menu_script.about_paragraphs("fr")[0]).begins_with("[About text"), "a language without a file falls back to English")
	check(menu_script.about_paragraphs("de", "res://assets/ui/does_not_exist_%s.txt").is_empty(), "no files: no paragraphs, no error")
	menu._show_main_menu()
	var main_buttons: Array = menu._main_box.get_children().filter(func(c: Node) -> bool: return c is Button).map(
			func(c: Button) -> String: return c.text)
	check(main_buttons.find("About") == main_buttons.find("Options") + 1 and main_buttons.find("Quit") == main_buttons.find("About") + 1,
			"About sits between Options and Quit %s" % [main_buttons])
	_press(menu._main_box, "About")
	var about_text := _labels_text(menu._about_box)
	check(menu._about_box.visible and about_text.contains("Castles and Things") and about_text.contains("Arnold Takes a Walk"),
			"About opens a page with the name and the subtitle")
	check(about_text.contains("[About text, paragraph 1") and about_text.contains("Game design: Ralf Geschke")
			and about_text.contains("Engine: Godot"), "it shows the text and the names")
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	menu._unhandled_input(esc)
	check(menu._main_box.visible and not menu._about_box.visible, "Esc goes back to the main menu")
	menu.about_path = "res://assets/ui/does_not_exist_%s.txt"
	_press(menu._main_box, "About")
	about_text = _labels_text(menu._about_box)
	check(menu._about_box.visible and about_text.contains("Code: Claude Code") and not about_text.contains("[About"),
			"without the text files the page shows only the names")
	_press(menu._about_box, "Back")
	check(menu._main_box.visible, "Back goes to the main menu")
	menu.about_path = menu_script.ABOUT_PATH
	check(str(FileAccess.get_file_as_string("res://assets/ui/credits.txt")).begins_with("Game design: Ralf Geschke"),
			"the credits say Game design, not Concept")
	menu._show_options()
	menu._show_delete_players()
	_press(menu._players_box, "__Test_B__")
	check(menu._confirm_box.visible and _labels_text(menu._confirm_box).contains("All saves of '__Test_B__' will be lost"),
			"deleting asks first")
	_press(menu._confirm_box, "Yes")
	check(not DirAccess.dir_exists_absolute(profiles.ROOT + b_id) and DirAccess.dir_exists_absolute(profiles.ROOT + a_id),
			"only the chosen player's folder is gone")
	check(profiles.active == a_id and menu._options_box.visible, "the active player stays, back in the options")

	print("== Player profiles: deleting the active player")
	profiles.delete(a_id)
	check(not profiles.has_active() and profiles.dir() == "", "nobody is active after deleting the active player")
	check(save_manager.list_saves().is_empty() and not save_manager.save_manual(), "no saves without a player")
	menu._show_main_menu()
	check(_labels_text(menu._main_box).contains("Player: -"), "the main menu shows '-' again")
	menu._close()


## Presses the button with this text in a menu box.
func _press(box: Node, text: String) -> void:
	for b in box.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit()
			return
	check(false, "button '%s' not found" % text)


func test_title() -> void:
	var Title := load("res://scripts/title_screen.gd")
	var Credits := load("res://scripts/credits_overlay.gd")
	print("== Credits file")
	var blocks: Array = Credits.parse("\n\nConcept: A\nMore\n\n\n\nMusic: B\r\n\n")
	check(blocks.size() == 2 and blocks[0] == PackedStringArray(["Concept: A", "More"])
			and blocks[1] == PackedStringArray(["Music: B"]), "blocks split at empty lines, edges ignored")
	check(Credits.parse("").is_empty() and Credits.parse("\n \n").is_empty(), "an empty file gives no blocks")
	check(not Credits.load_blocks().is_empty(), "assets/ui/credits.txt has blocks")
	var length: float = Credits.FADE_TIME * 2.0 + Credits.SHOW_TIME
	check(Credits.block_at(0.0, 2) == {"index": 0, "alpha": 0.0}, "the first block starts invisible")
	check(Credits.block_at(Credits.FADE_TIME * 0.5, 2)["alpha"] == 0.5, "and fades in")
	check(Credits.block_at(3.0, 2) == {"index": 0, "alpha": 1.0}, "then it is fully visible")
	check(is_equal_approx(Credits.block_at(length - Credits.FADE_TIME * 0.25, 2)["alpha"], 0.25), "and fades out")
	check(Credits.block_at(length + 0.1, 2)["index"] == 1, "then the next block")
	check(Credits.block_at(length * 2.0, 2)["index"] == -1 and Credits.block_at(0.0, 0)["index"] == -1,
			"done after the last block (at once without blocks)")

	print("== Title screen rules")
	check(not Title.accepts_input(0.2) and Title.accepts_input(0.6), "input only after 0.5 s")
	var a: float = Title.prompt_alpha(0.0)
	var top: float = Title.prompt_alpha(Title.PROMPT_CYCLE * 0.25)
	var low: float = Title.prompt_alpha(Title.PROMPT_CYCLE * 0.75)
	check(is_equal_approx(top, 1.0) and is_equal_approx(low, 0.25) and a > low and a < top,
			"'Press any key' pulses between 0.25 and 1.0")
	var st: Dictionary = Title.idle_step(29.0, 0.5, false)
	check(not st["start_credits"] and st["idle"] == 29.5, "no credits before 30 s")
	st = Title.idle_step(29.9, 0.2, false)
	check(st["start_credits"] and st["idle"] == 0.0, "credits after 30 s idle, the timer starts again")
	st = Title.idle_step(10.0, 0.5, true)
	check(not st["start_credits"] and st["idle"] == 0.0, "no idle time counts while the credits run")

	print("== Title and game over lettering")
	check(Title.display_name("Castles and Things (beta)") == "Castles and Things", "the bracket note is cut off")
	check(Title.display_name("Castles and Things") == "Castles and Things" and Title.display_name("  No Hudln ") == "No Hudln"
			and Title.display_name("") == "", "without a bracket the name stays")
	var font: Font = load(Title.TITLE_FONT)
	var max_w: float = Title.TITLE_MAX_X - Title.TITLE_ANCHOR.x
	var lines: PackedStringArray = Title.title_lines(font, "Castles and Things", max_w, Title.TITLE_FONT_SIZE)
	check(lines == PackedStringArray(["Castles", "and Things"]), "the name breaks into balanced lines (%s)" % [lines])
	check(Title.title_lines(font, "Hut", max_w, 72) == PackedStringArray(["Hut"]) and Title.title_lines(font, "", max_w, 72).is_empty(),
			"a short name stays in one line, an empty one gives no lines")
	var fs: int = Title.fit_font_size(font, lines, max_w, Title.TITLE_FONT_SIZE)
	check(fs >= Title.TITLE_FONT_SIZE - 2 and font.get_string_size("and Things", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			+ Title.TITLE_OUTLINE / 2.0 <= max_w, "'and Things' fits at (nearly) full size (%d)" % fs)
	var long_lines := PackedStringArray(["Extraordinarily"])
	fs = Title.fit_font_size(font, long_lines, max_w, Title.TITLE_FONT_SIZE)
	check(fs < Title.TITLE_FONT_SIZE and fs >= Title.TITLE_MIN_FONT_SIZE, "a too wide line makes the font smaller (%d)" % fs)
	check(Title.fit_font_size(font, PackedStringArray(), max_w, 96) == 96, "an empty name gives no trouble")
	var GameOver := load("res://scripts/game_over_screen.gd")
	for with_picture in [true, false]:
		var tl: CanvasLayer = Title.new()
		if not with_picture:
			tl.picture_path = "res://assets/ui/does_not_exist.png"
		root.add_child(tl)
		await frames(2)
		var r: Rect2 = tl.title_label.get_global_rect()
		check(tl.title_label.visible and tl.title_label.text.replace("
", " ") == Title.display_name(
				str(ProjectSettings.get_setting("application/config/name", "")))
				and r.position.x >= Title.TITLE_ANCHOR.x - 1 and r.end.x <= Title.TITLE_MAX_X + 1,
				"title: the name shows top left, left of the castle (picture: %s, %s)" % [with_picture, r])
		var sr: Rect2 = tl.subtitle_label.get_global_rect()
		check(tl.subtitle_label.visible and tl.subtitle_label.text == Title.SUBTITLE
				and sr.position.y + ThemeDB.fallback_font.get_ascent(Title.SUBTITLE_FONT_SIZE) <= Title.SUBTITLE_MAX_Y and sr.position.y >= r.position.y + r.size.y * 0.5
				and absf(sr.end.x - (r.position.x + tl.subtitle_label.custom_minimum_size.x)) < 1.0,
				"title: the subtitle sits below, right-aligned, above Arnold's hat (%s)" % sr)
		tl.queue_free()
		var go: CanvasLayer = GameOver.new()
		if not with_picture:
			go.picture_path = "res://assets/ui/does_not_exist.png"
		root.add_child(go)
		await frames(2)
		check(go.title_label.visible and go.title_label.text == "GAME OVER",
				"game over: 'GAME OVER' shows (picture: %s)" % with_picture)
		go.queue_free()
	await frames(2)

	print("== Title screen: a key during the credits")
	var t: CanvasLayer = Title.new()
	var done := [false]
	t.finished.connect(func() -> void: done[0] = true)
	root.add_child(t)
	await frames(2)
	check(not t.credits.is_running() and t._prompt.visible, "the prompt shows, no credits yet")
	t._idle = Title.TITLE_IDLE_TO_CREDITS - 0.01
	await frames(3)
	check(t.credits.is_running() and not t._prompt.visible, "after the idle time the credits run, the prompt hides")
	t._time = 1.0
	t.press()
	check(not t.credits.is_running(), "a key stops the credits")
	await create_timer(Title.FADE_OUT_TIME + 0.3).timeout
	check(done[0] and not is_instance_valid(t), "and leaves the title")


## The fireplace gag of one building: one fireplace, its three items, four different rooms.
func _check_fireplace_rooms(which: String) -> void:
	var where := {}
	var dir := "res://scenes/rooms/"
	for file in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tscn"):
			continue
		var state: SceneState = (load(dir + file) as PackedScene).get_state()
		var building := "town_palace"
		for k in state.get_node_property_count(0):
			if state.get_node_property_name(0, k) == "building":
				building = state.get_node_property_value(0, k)
		if building != which:
			continue
		for i in state.get_node_count():
			var inst := state.get_node_instance(i)
			if inst and inst.resource_path == "res://scenes/fireplace.tscn":
				where["fireplace"] = where.get("fireplace", []) + [file]
			for k in state.get_node_property_count(i):
				if state.get_node_property_name(i, k) == "item_id" and state.get_node_property_value(i, k) in ["firewood", "lighter", "fuel_can"]:
					var id: String = state.get_node_property_value(i, k)
					where[id] = where.get(id, []) + [file]
	var rooms := {}
	var once := true
	for id in ["fireplace", "firewood", "lighter", "fuel_can"]:
		once = once and where.get(id, []).size() == 1
		if where.has(id):
			rooms[where[id][0]] = true
	check(once, "%s has one fireplace and each of its items once %s" % [which, where])
	check(rooms.size() == 4, "%s: fireplace, firewood, lighter and fuel can lie in four different rooms" % which)
