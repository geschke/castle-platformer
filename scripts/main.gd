extends Node
## Main scene: holds the player and the current room, switches rooms, starts/loads games.

const ROOM_DIR := "res://scenes/rooms/"
const PLAYER_SCENE := preload("res://scenes/player.tscn")

@onready var world: Node2D = $World
@onready var hud: CanvasLayer = $Hud
@onready var menu: CanvasLayer = $Menu

var room: Node2D
var player: CharacterBody2D

var _changing: bool = false


func _ready() -> void:
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)

	GameState.room_change_requested.connect(_on_room_change_requested)
	SaveManager.loaded.connect(_on_save_loaded)
	menu.new_game_requested.connect(new_game)
	GameState.player_hurt.connect(_on_player_hurt)

	hud.set_black()
	if SaveManager.load_latest():
		_place_room(GameState.current_room, "", true)
		SaveManager.game_running = true
		await hud.fade_in()
	else:
		# Very first start: choose a mode first (new_game builds the room).
		player.controls_enabled = false
		menu.open_first_start()


func _unhandled_input(event: InputEvent) -> void:
	# No saving or loading during a room change: loading would replace the game state
	# immediately, but the new room would never be built (_transition is already running).
	if _changing:
		return
	if event.is_action_pressed("quick_save"):
		SaveManager.save_manual()
	elif event.is_action_pressed("quick_load"):
		if not SaveManager.load_path(SaveManager.MANUAL_PATH):
			GameState.toast.emit("No manual save found")


func _physics_process(_delta: float) -> void:
	# Falling out of the bottom of the room counts like a pit.
	if _changing or room == null:
		return
	if player.global_position.y > room.ROOM_SIZE.y + 64.0:
		_on_player_hurt(true, "hazard")


func new_game(mode: String) -> void:
	GameState.reset(mode)
	SaveManager.game_running = true
	await _transition(GameState.DEFAULT_ROOM, GameState.DEFAULT_SPAWN, false, true)


## Hazard (reset = true: back to the safe position), fall damage or enemy hit (reset = false).
## cause: "hazard", "fall", "enemy" or "heavy_enemy". Armor takes the damage instead of a
## life: light enemies (walker, flyer) wear it down, everything else breaks it completely.
## Fall damage that costs a life knocks Arnold down.
func _on_player_hurt(reset: bool, cause: String) -> void:
	if _changing or GameState.game_over:
		return
	if GameState.hazards_cost_life() and GameState.has_armor():
		var gone := GameState.wear_armor() if cause == "enemy" else true
		if gone:
			GameState.break_armor()
			GameState.toast.emit("Your armor is gone!")
		else:
			GameState.toast.emit("Armor: %d%%" % GameState.armor_percent())
		player.armor_flash()
	elif GameState.hazards_cost_life():
		var knockdown := cause == "fall"
		if GameState.lose_life():
			if knockdown:
				player.knock_down(true)  # stays on the ground
				await get_tree().create_timer(player.get_node("Visual").KNOCKDOWN_FALL_TIME).timeout
			_game_over()
			return
		GameState.toast.emit("Ouch! Lives left: %d" % GameState.lives)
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


func _game_over() -> void:
	player.controls_enabled = false
	player.velocity = Vector2.ZERO
	menu.open_game_over()


func _on_room_change_requested(room_id: String, spawn: String) -> void:
	await _transition(room_id, spawn, false, true)


func _on_save_loaded() -> void:
	# Don't autosave right after loading, otherwise the oldest autosave slot would be
	# overwritten even though nothing has changed.
	await _transition(GameState.current_room, "", true, false)


func _transition(room_id: String, spawn: String, use_saved_position: bool, autosave: bool) -> void:
	if _changing:
		return
	_changing = true
	player.controls_enabled = false
	await hud.fade_out()
	_place_room(room_id, spawn, use_saved_position)
	await hud.fade_in()
	player.controls_enabled = true
	_changing = false
	if autosave:
		SaveManager.autosave()


func _place_room(room_id: String, spawn: String, use_saved_position: bool) -> void:
	var path := ROOM_DIR + room_id + ".tscn"
	if not ResourceLoader.exists(path):
		push_warning("Room '%s' not found, starting in the default room." % room_id)
		room_id = GameState.DEFAULT_ROOM
		spawn = GameState.DEFAULT_SPAWN
		use_saved_position = false
		path = ROOM_DIR + room_id + ".tscn"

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

	hud.show_room_title(room.room_title)
	hud.show_room_number(room.room_number, room_id)
	GameState.hint_changed.emit("")
