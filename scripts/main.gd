extends Node
## Main scene: holds the player and the current room, switches rooms, starts/loads games.

## Pause between taking the treasure and the end view (the message is read first).
const CLEARED_VIEW_DELAY := 1.2

## Dark rooms (room.dark): the world is dimmed, a circle of light follows Arnold.
## Never pitch black, so a dark room stays fair without the lantern.
const DARK_COLOR := Color(0.16, 0.15, 0.20)
const DARK_RADIUS_SMALL := 120.0     # px, without the lantern
const DARK_RADIUS_LANTERN := 280.0   # px, with the lantern
const LIGHT_OFFSET := Vector2(0, -24)  # light on the body, not at the feet
const LIGHT_TEXTURE_SIZE := 256

const ROOM_DIR := "res://scenes/rooms/"
const PARK_POSITION := Vector2(-10000, -10000)  # far away from every room, during a room change
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const TITLE_SCRIPT := preload("res://scripts/title_screen.gd")
const GAME_OVER_SCRIPT := preload("res://scripts/game_over_screen.gd")

@onready var world: Node2D = $World
@onready var hud: CanvasLayer = $Hud
@onready var menu: CanvasLayer = $Menu

var room: Node2D
var player: CharacterBody2D

## The title screen while it shows (only at program start), otherwise null.
var title: CanvasLayer
## The game over picture while it shows, otherwise null.
var game_over_screen: CanvasLayer
var _changing: bool = false
var _darkness: CanvasModulate
var _light: PointLight2D


func _ready() -> void:
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	_build_darkness()

	GameState.room_change_requested.connect(_on_room_change_requested)
	SaveManager.loaded.connect(_on_save_loaded)
	menu.new_game_requested.connect(new_game)
	GameState.player_hurt.connect(_on_player_hurt)
	GameState.building_cleared.connect(_on_building_cleared)
	GameState.stats_changed.connect(_update_darkness)  # the lantern widens the light
	SaveManager.saved.connect(func(kind: String) -> void:
		AudioManager.play_sfx("save" if kind == "manual" else "autosave"))

	# The game starts with the title screen, then the main menu (Continue, New Game, Load ...
	# build the room).
	hud.set_black()
	player.controls_enabled = false
	title = TITLE_SCRIPT.new()
	add_child(title)
	title.finished.connect(func() -> void:
		title = null
		menu.open_main_menu())


func _unhandled_input(event: InputEvent) -> void:
	# No saving or loading during a room change: loading would replace the game state
	# immediately, but the new room would never be built (_transition is already running).
	if _changing:
		return
	if event.is_action_pressed("quick_save"):
		SaveManager.save_manual()
	elif event.is_action_pressed("quick_load"):
		if not SaveManager.load_path(SaveManager.manual_path()):
			GameState.toast.emit(tr("No manual save found"))


func _physics_process(delta: float) -> void:
	if _changing or room == null:
		return
	# Only runs while the game is not paused (menu, map, inventory pause the tree).
	if SaveManager.game_running and not GameState.game_over:
		GameState.play_time += delta
		PlayerProfiles.unsaved_time += delta
		GameState.tick_boost(delta)
	# Falling out of the bottom of the room counts like a pit.
	if player.global_position.y > room.ROOM_SIZE.y + 64.0:
		AudioManager.play_sfx("pit_fall")
		_on_player_hurt(true, "hazard")


func new_game(building: String, mode: String) -> void:
	GameState.reset(mode, building)
	GameState.draw_curiosities(get_node("Map").curiosity_pool(GameState.building))
	SaveManager.game_running = true
	AudioManager.play_sfx("new_game")
	AudioManager.play_music("castle")
	await _transition(GameState.start_room(), GameState.start_spawn(), false, true)
	hud.show_help()


func _build_darkness() -> void:
	_darkness = CanvasModulate.new()
	_darkness.color = DARK_COLOR
	_darkness.visible = false
	world.add_child(_darkness)
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.6, Color(1, 1, 1, 0.85))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = LIGHT_TEXTURE_SIZE
	texture.height = LIGHT_TEXTURE_SIZE
	_light = PointLight2D.new()
	_light.texture = texture
	_light.position = LIGHT_OFFSET
	_light.enabled = false
	player.add_child(_light)


## Light radius in the current room: 0 = the room is not dark.
func light_radius() -> float:
	if room == null or not room.dark:
		return 0.0
	return DARK_RADIUS_LANTERN if GameState.has_item("lantern") else DARK_RADIUS_SMALL


func _update_darkness() -> void:
	var radius := light_radius()
	_darkness.visible = radius > 0.0
	_light.enabled = radius > 0.0
	if radius > 0.0:
		_light.texture_scale = 2.0 * radius / LIGHT_TEXTURE_SIZE


func _on_building_cleared() -> void:
	SaveManager.autosave()
	await get_tree().create_timer(CLEARED_VIEW_DELAY).timeout
	if not GameState.game_over and not menu.visible:
		menu.open_cleared()


## Hazard (reset = true: back to the safe position), fall damage or enemy hit (reset = false).
## cause: "hazard", "fall", "enemy" or "heavy_enemy". Armor takes the damage instead of a
## life: light enemies (walker, flyer) wear it down, everything else breaks it completely.
## Fall damage that costs a life knocks Arnold down.
func _on_player_hurt(reset: bool, cause: String) -> void:
	if _changing or GameState.game_over:
		return
	if cause == "squirrel":
		# Jumped on a squirrel: the armor doesn't help, no respawn, no knockdown.
		AudioManager.play_sfx("squirrel_squeak")
		AudioManager.play_sfx("arnold_squirrel_oops")
		player.say(tr("I'm a monster."))
		GameState.toast.emit(tr("You stepped on a squirrel. Shame on you."))
		if GameState.hazards_cost_life() and GameState.lose_life():
			_game_over()
		return
	if GameState.hazards_cost_life() and GameState.has_armor():
		var gone := GameState.wear_armor() if cause == "enemy" else true
		AudioManager.play_sfx("armor_break" if gone else "armor_hit")
		if gone:
			GameState.break_armor()
			GameState.toast.emit(tr("Your armor is gone!"))
		else:
			GameState.toast.emit(tr("Armor: %d%%") % GameState.armor_percent())
		player.armor_flash()
	elif GameState.hazards_cost_life():
		var knockdown := cause == "fall"
		if GameState.lose_life():
			if knockdown:
				player.knock_down(true)  # stays on the ground
				await get_tree().create_timer(player.get_node("Visual").KNOCKDOWN_FALL_TIME).timeout
			_game_over()
			return
		AudioManager.play_sfx("life_lost")
		GameState.toast.emit(tr("Ouch! Lives left: %d") % GameState.lives)
		if knockdown:
			player.knock_down(false)
	if reset:
		await _respawn()


## Back to the last safe position in the same room (the room is not rebuilt).
func _respawn() -> void:
	_changing = true
	player.controls_enabled = false
	await hud.fade_out()
	if GameState.has_position:
		player.global_position = GameState.player_position
	else:
		player.global_position = room.get_spawn_position(GameState.DEFAULT_SPAWN)
	player.reset_motion()
	await hud.fade_in()
	player.controls_enabled = true
	_changing = false


## Game over: the music fades out, the picture fades in with Arnold's sigh, then the game over
## music loops and after MENU_DELAY the menu opens. Loading or a new game meanwhile wins.
func _game_over() -> void:
	player.controls_enabled = false
	player.velocity = Vector2.ZERO
	AudioManager.stop_music()
	clear_game_over()
	game_over_screen = GAME_OVER_SCRIPT.new()
	add_child(game_over_screen)
	game_over_screen.show_text(GAME_OVER_SCRIPT.next_quip(AudioManager.rng),
			GAME_OVER_SCRIPT.stat_lines(GAME_OVER_SCRIPT.current_stats(get_node("Map"))))
	AudioManager.play_sfx("arnold_game_over")
	await get_tree().create_timer(AudioManager.MUSIC_FADE_OUT).timeout
	if not GameState.game_over:
		return
	if AudioManager.tracks("gameover").is_empty():
		AudioManager.play_sfx("game_over")  # short stand-in while the track is missing
	AudioManager.play_music("gameover")
	await get_tree().create_timer(GAME_OVER_SCRIPT.MENU_DELAY - AudioManager.MUSIC_FADE_OUT).timeout
	if GameState.game_over:
		menu.open_game_over()


## Removes the game over picture (new game, loading, main menu).
func clear_game_over() -> void:
	if game_over_screen != null:
		game_over_screen.queue_free()
		game_over_screen = null


func _on_room_change_requested(room_id: String, spawn: String) -> void:
	await _transition(room_id, spawn, false, true)


func _on_save_loaded() -> void:
	SaveManager.game_running = true  # also when loading from the main menu
	AudioManager.play_music("castle")
	# Don't autosave right after loading, otherwise the oldest autosave slot would be
	# overwritten even though nothing has changed.
	await _transition(GameState.current_room, "", true, false)
	hud.show_help()


func _transition(room_id: String, spawn: String, use_saved_position: bool, autosave: bool) -> void:
	if _changing:
		return
	_changing = true
	player.controls_enabled = false
	await hud.fade_out()
	# The physics server takes a teleported player's new position only with the next physics
	# step (physics_frame fires before it, hence two). Without this park the new room's first
	# step still sees Arnold where he stood in the old room, and an item lying there is
	# picked up (posthorn in the wine cellar, next to the cellar door).
	player.global_position = PARK_POSITION
	for i in 2:
		await get_tree().physics_frame
	_place_room(room_id, spawn, use_saved_position)
	await hud.fade_in()
	player.controls_enabled = true
	_changing = false
	if autosave:
		SaveManager.autosave()


func _place_room(room_id: String, spawn: String, use_saved_position: bool) -> void:
	var path := ROOM_DIR + room_id + ".tscn"
	if not ResourceLoader.exists(path):
		push_warning("Room '%s' not found, starting in the start room of the building." % room_id)
		room_id = GameState.start_room()
		spawn = GameState.start_spawn()
		use_saved_position = false
		path = ROOM_DIR + room_id + ".tscn"

	AudioManager.stop_all_loops()  # a burning fireplace starts its own again
	clear_game_over()
	if room != null:
		world.remove_child(room)
		room.queue_free()
	room = (load(path) as PackedScene).instantiate()
	world.add_child(room)
	world.move_child(room, 0)  # draw the room behind the player

	GameState.current_room = room_id
	GameState.current_room_title = room.room_title
	GameState.mark_visited(room_id)

	var pos: Vector2
	if use_saved_position and GameState.has_position:
		pos = GameState.player_position
	else:
		pos = room.get_spawn_position(spawn)
	player.global_position = pos
	player.reset_motion()
	GameState.set_safe_position(pos)
	room.setup_enemies(pos)

	hud.show_room_title(tr(room.room_title))
	hud.show_room_number(room.room_number, room_id)
	_update_darkness()
	GameState.hint_changed.emit("")
