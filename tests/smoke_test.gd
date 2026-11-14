extends SceneTree
## Smoke-Test ohne Fenster:
##   godot --headless --path . -s tests/smoke_test.gd
## Beendet sich mit Exit-Code 0 (alles ok) oder 1 (mindestens ein Test fehlgeschlagen).
## ACHTUNG: löscht die Spielstände im user://-Ordner dieses Projekts.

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
		print("  FEHLER ", label)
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
	# wartet, bis Raumwechsel/Überblendung durch ist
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
	check(main.room != null and main.room.room_id == "room_01", "Startraum ist room_01")
	check(player.is_on_floor(), "Figur steht auf dem Boden")
	check(game_state.has_position, "sichere Position wurde gesetzt")
	var tiles: TileMapLayer = main.room.get_node_or_null("Tiles")
	check(tiles != null and tiles.get_used_cells().size() > 200, "Eingangshalle ist aus Kacheln gebaut")

	print("== Grafikstil umschalten (F2)")
	var atlas: TileSetAtlasSource = tiles.tile_set.get_source(0)
	await tap("toggle_tile_style")
	check(main.retro_tiles and atlas.texture == main.ATLAS_RETRO, "F2 schaltet auf Retro")
	check(atlas.get_tiles_count() == 21, "Kacheln bleiben beim Umschalten erhalten (%d)" % atlas.get_tiles_count())
	await tap("toggle_tile_style")
	check(not main.retro_tiles and atlas.texture == main.ATLAS_PAINTED, "F2 schaltet zurück auf Gemalt")

	print("== Laufen und Springen")
	var x0 := player.global_position.x
	await hold("move_right", 30)
	check(player.global_position.x > x0 + 40.0, "Figur läuft nach rechts")
	var y0 := player.global_position.y
	var min_y := y0
	Input.action_press("jump")
	for i in 40:
		await physics_frame
		min_y = minf(min_y, player.global_position.y)
	Input.action_release("jump")
	await frames(60)
	check(y0 - min_y > 60.0, "Sprung bringt mindestens 60 px Höhe (%.0f)" % (y0 - min_y))
	check(player.is_on_floor(), "Figur landet wieder")

	print("== Verschlossene Tür ohne Schlüssel")
	player.global_position = Vector2(1000, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_01", "Tür zur Schatzkammer bleibt zu")

	print("== Raumwechsel")
	player.global_position = Vector2(1480, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_02", "Wechsel in die Bibliothek")
	check(absf(player.global_position.x - 160.0) < 2.0, "Figur erscheint am Spawn 'from_room_01'")

	print("== Geheimgang und Schlüssel")
	player.global_position = Vector2(900, 640)
	await frames(10)
	await hold("move_right", 45)
	check(player.global_position.x > 1000.0, "Figur läuft durch die Geheimwand (x=%.0f)" % player.global_position.x)
	check(game_state.is_secret_discovered("room_02/SecretWall"), "Geheimgang ist als entdeckt gespeichert")
	player.global_position = Vector2(1110, 640)
	await frames(10)
	check(game_state.has_key("rot"), "roter Schlüssel eingesammelt")
	check(game_state.is_collected("room_02/RedKey"), "Schlüssel als eingesammelt markiert")

	print("== Aufschließen")
	player.global_position = Vector2(90, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_01", "zurück in der Eingangshalle")
	player.global_position = Vector2(1000, 640)
	await frames(10)
	await tap("interact")
	await wait_idle()
	check(main.room.room_id == "room_03", "mit Schlüssel in der Schatzkammer")
	check(game_state.is_door_unlocked("room_01/ToRoom03"), "Tür bleibt als aufgeschlossen gemerkt")

	print("== Speichern und Laden")
	check(save_manager.save_manual(), "manuelles Speichern")
	check(FileAccess.file_exists("user://savegame_manual.json"), "Datei savegame_manual.json existiert")
	check(not FileAccess.file_exists("user://savegame_manual.json.tmp"), "keine .tmp-Reste")
	var saved_room: String = game_state.current_room
	game_state.reset()
	check(not game_state.has_key("rot"), "Zustand zurückgesetzt")
	check(save_manager.load_path(save_manager.MANUAL_PATH), "Laden aus manuellem Stand")
	await wait_idle()
	check(game_state.current_room == saved_room and main.room.room_id == saved_room, "richtiger Raum nach dem Laden")
	check(game_state.has_key("rot"), "Schlüssel nach dem Laden vorhanden")
	check(game_state.is_secret_discovered("room_02/SecretWall"), "Geheimgang nach dem Laden entdeckt")

	print("== Eingesammelter Schlüssel erscheint nicht neu")
	await main._transition("room_02", "from_room_01", false, false)
	var red_key: Node = main.room.get_node_or_null("Items/RedKey")
	check(red_key == null or red_key.is_queued_for_deletion(), "Schlüssel ist nicht mehr da")

	print("== Autosave-Rotation")
	for i in 5:
		save_manager.autosave()
		await create_timer(0.05).timeout
	var count := 0
	for slot in 3:
		if FileAccess.file_exists("user://autosave_%d.json" % slot):
			count += 1
	check(count == 3, "genau 3 Autosave-Slots belegt (%d)" % count)
	check(not FileAccess.file_exists("user://autosave_3.json"), "kein vierter Slot")
	save_manager.set_autosave_enabled(false)
	var before := FileAccess.get_modified_time("user://autosave_0.json")
	check(not save_manager.autosave(), "Autosave lässt sich abschalten")
	save_manager.set_autosave_enabled(true)
	check(FileAccess.get_modified_time("user://autosave_0.json") == before, "bei ausgeschaltetem Autosave bleibt alles unverändert")

	print("== Sichere Position beim Speichern mitten im Sprung")
	var floor_pos: Vector2 = game_state.player_position
	Input.action_press("jump")
	await frames(15)
	check(not player.is_on_floor(), "Figur ist in der Luft")
	save_manager.save_manual()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://savegame_manual.json"))
	var p: Array = data["state"]["player_position"]
	check(absf(float(p[1]) - floor_pos.y) < 1.0, "gespeichert wird die Bodenposition, nicht die Luftposition")
	Input.action_release("jump")
	await frames(60)

	print("== Laden und Menü während eines Raumwechsels gesperrt")
	save_manager.save_manual()
	game_state.add_key("blau")  # Zustand nach dem Speichern verändern
	main._transition("room_01", "start", false, false)  # ohne await: Überblendung läuft
	await frames(2)
	check(main._changing, "Raumwechsel läuft")
	await tap("quick_load")
	await tap("pause")
	check(not paused and not main.menu.visible, "Menü öffnet nicht während der Überblendung")
	await wait_idle()
	check(main.room.room_id == "room_01" and game_state.current_room == "room_01", "Raumwechsel sauber abgeschlossen")
	check(game_state.has_key("blau"), "F9 während der Überblendung wurde ignoriert")

	print("== Defekte Dateien")
	var f := FileAccess.open("user://savegame_manual.json", FileAccess.WRITE)
	f.store_string("{ das ist kein json")
	f.close()
	var entries: Array = save_manager.list_saves()
	var manual_listed := false
	for e in entries:
		if e["kind"] == "manual":
			manual_listed = true
	check(not manual_listed, "kaputter manueller Stand wird ignoriert")
	check(save_manager.load_latest(), "neuester gültiger Autosave wird trotzdem geladen")
	await wait_idle()

	print("== Menü")
	main.menu._open()
	check(paused and main.menu.visible, "Menü öffnet und pausiert das Spiel")
	main.menu._show_load()
	check(main.menu._load_box.visible and main.menu._load_box.get_child_count() >= 3, "Ladeliste zeigt Einträge")
	main.menu._show_main()
	main.menu._close()
	check(not paused and not main.menu.visible, "Menü schließt und setzt das Spiel fort")

	print("== Fehlender Raum im Spielstand")
	game_state.current_room = "gibt_es_nicht"
	game_state.has_position = true
	main._place_room("gibt_es_nicht", "start", true)
	check(main.room.room_id == "room_01", "Fallback auf Standardraum")

	print()
	if failures == 0:
		print("ALLE TESTS BESTANDEN")
	else:
		print("%d TEST(S) FEHLGESCHLAGEN" % failures)
	wipe_saves()
	quit(1 if failures > 0 else 0)
