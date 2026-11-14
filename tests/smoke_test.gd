extends SceneTree
## Headless smoke test:
##   godot --headless --path . -s tests/smoke_test.gd
## Exits with code 0 (all good) or 1 (at least one check failed).
## WARNING: deletes the save games in this project's user:// folder.

var failures: int = 0
var main: Node
var game_state: Node
var save_manager: Node


func _initialize() -> void:
	_run.call_deferred()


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


func wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	for f in dir.get_files():
		dir.remove(f)


func wait_idle() -> void:
	# waits until the room change / screen fade is done
	var guard := 0
	while main._changing and guard < 600:
		await physics_frame
		guard += 1
	await frames(5)


func _run() -> void:
	wipe_saves()
	game_state = root.get_node("GameState")
	save_manager = root.get_node("SaveManager")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(60)
	var player: CharacterBody2D = main.player

	print("== Start")
	check(main.room != null and main.room.room_id == "room_01", "start room is room_01")
	check(player.is_on_floor(), "player stands on the floor")
	check(game_state.has_position, "safe position was set")
	var tiles: TileMapLayer = main.room.get_node_or_null("Tiles")
	check(tiles != null and tiles.get_used_cells().size() > 200, "entrance hall is built from tiles")

	print("== Toggle graphics style (F2)")
	var atlas: TileSetAtlasSource = tiles.tile_set.get_source(0)
	await tap("toggle_tile_style")
	check(main.retro_tiles and atlas.texture == main.ATLAS_RETRO, "F2 switches to retro")
	check(atlas.get_tiles_count() == 21, "tiles survive the switch (%d)" % atlas.get_tiles_count())
	await tap("toggle_tile_style")
	check(not main.retro_tiles and atlas.texture == main.ATLAS_PAINTED, "F2 switches back to painted")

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

	print("== Locked door without key")
	player.global_position = Vector2(1000, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_01", "treasury door stays shut")

	print("== Room change")
	player.global_position = Vector2(1480, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_02", "moved to the library")
	check(absf(player.global_position.x - 160.0) < 2.0, "player appears at spawn 'from_room_01'")

	print("== Secret passage and key")
	player.global_position = Vector2(900, 640)
	await frames(10)
	await hold("move_right", 45)
	check(player.global_position.x > 1000.0, "player walks through the secret wall (x=%.0f)" % player.global_position.x)
	check(game_state.is_secret_discovered("room_02/SecretWall"), "secret passage is stored as discovered")
	player.global_position = Vector2(1110, 640)
	await frames(10)
	check(game_state.has_key("red"), "red key collected")
	check(game_state.is_collected("room_02/RedKey"), "key marked as collected")

	print("== Unlocking")
	player.global_position = Vector2(90, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_01", "back in the entrance hall")
	player.global_position = Vector2(1000, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_03", "in the treasury with the key")
	check(game_state.is_door_unlocked("room_01/ToRoom03"), "door is remembered as unlocked")

	print("== Saving and loading")
	check(save_manager.save_manual(), "manual save")
	check(FileAccess.file_exists("user://savegame_manual.json"), "savegame_manual.json exists")
	check(not FileAccess.file_exists("user://savegame_manual.json.tmp"), "no .tmp leftovers")
	var saved_room: String = game_state.current_room
	game_state.reset()
	check(not game_state.has_key("red"), "state reset")
	check(save_manager.load_path(save_manager.MANUAL_PATH), "load from manual save")
	await wait_idle()
	check(game_state.current_room == saved_room and main.room.room_id == saved_room, "correct room after loading")
	check(game_state.has_key("red"), "key present after loading")
	check(game_state.is_secret_discovered("room_02/SecretWall"), "secret passage discovered after loading")

	print("== Collected key does not reappear")
	await main._transition("room_02", "from_room_01", false, false)
	var red_key: Node = main.room.get_node_or_null("Items/RedKey")
	check(red_key == null or red_key.is_queued_for_deletion(), "key is gone")

	print("== Autosave rotation")
	for i in 5:
		save_manager.autosave()
		await create_timer(0.05).timeout
	var count := 0
	for slot in 3:
		if FileAccess.file_exists("user://autosave_%d.json" % slot):
			count += 1
	check(count == 3, "exactly 3 autosave slots used (%d)" % count)
	check(not FileAccess.file_exists("user://autosave_3.json"), "no fourth slot")
	save_manager.set_autosave_enabled(false)
	var before := FileAccess.get_modified_time("user://autosave_0.json")
	check(not save_manager.autosave(), "autosave can be turned off")
	save_manager.set_autosave_enabled(true)
	check(FileAccess.get_modified_time("user://autosave_0.json") == before, "nothing changes while autosave is off")

	print("== Safe position when saving mid-jump")
	var floor_pos: Vector2 = game_state.player_position
	Input.action_press("jump")
	await frames(15)
	check(not player.is_on_floor(), "player is in the air")
	save_manager.save_manual()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://savegame_manual.json"))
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
	var f := FileAccess.open("user://savegame_manual.json", FileAccess.WRITE)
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

	print()
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("%d TEST(S) FAILED" % failures)
	wipe_saves()
	quit(1 if failures > 0 else 0)
