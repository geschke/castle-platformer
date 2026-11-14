extends Node
## Hauptszene: hält Figur und aktuellen Raum, wechselt Räume, startet/lädt Spielstände.

const ROOM_DIR := "res://scenes/rooms/"
const PLAYER_SCENE := preload("res://scenes/player.tscn")

# Nur für den Grafik-Test (F2): beide Atlanten haben dasselbe Layout, darum reicht es,
# im gemeinsamen TileSet die Textur zu tauschen. Fliegt raus, sobald der Stil entschieden ist.
const TILESET := preload("res://assets/tiles/castle_tileset.tres")
const ATLAS_PAINTED := preload("res://assets/tiles/atlas_painted.png")
const ATLAS_RETRO := preload("res://assets/tiles/atlas_retro.png")

@onready var world: Node2D = $World
@onready var hud: CanvasLayer = $Hud
@onready var menu: CanvasLayer = $Menu

var room: Node2D
var player: CharacterBody2D
var camera: Camera2D

var _changing: bool = false
var retro_tiles: bool = false


func _ready() -> void:
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	camera = player.get_node("Camera2D")

	GameState.room_change_requested.connect(_on_room_change_requested)
	SaveManager.loaded.connect(_on_save_loaded)
	menu.new_game_requested.connect(new_game)

	hud.set_black()
	if SaveManager.load_latest():
		_place_room(GameState.current_room, "", true)
	else:
		GameState.reset()
		_place_room(GameState.DEFAULT_ROOM, GameState.DEFAULT_SPAWN, false)
	SaveManager.game_running = true
	await hud.fade_in()


func _unhandled_input(event: InputEvent) -> void:
	# Während eines Raumwechsels weder speichern noch laden: Laden würde den Spielstand
	# sofort ersetzen, der neue Raum aufgebaut würde aber nicht (_transition läuft schon).
	if _changing:
		return
	if event.is_action_pressed("quick_save"):
		SaveManager.save_manual()
	elif event.is_action_pressed("quick_load"):
		if not SaveManager.load_path(SaveManager.MANUAL_PATH):
			GameState.toast.emit("Kein manueller Spielstand vorhanden")
	elif event.is_action_pressed("toggle_tile_style"):
		toggle_tile_style()


func toggle_tile_style() -> void:
	retro_tiles = not retro_tiles
	(TILESET.get_source(0) as TileSetAtlasSource).texture = ATLAS_RETRO if retro_tiles else ATLAS_PAINTED
	# Retro-Pixel sollen beim Skalieren scharf bleiben, die gemalte Variante darf weich sein.
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if retro_tiles \
		else CanvasItem.TEXTURE_FILTER_LINEAR
	GameState.toast.emit("Grafikstil: %s" % ("Retro" if retro_tiles else "Gemalt"))


func new_game() -> void:
	GameState.reset()
	await _transition(GameState.DEFAULT_ROOM, GameState.DEFAULT_SPAWN, false, true)


func _on_room_change_requested(room_id: String, spawn: String) -> void:
	await _transition(room_id, spawn, false, true)


func _on_save_loaded() -> void:
	# Nach dem Laden nicht sofort autospeichern, sonst würde der älteste Autosave-Slot
	# überschrieben, obwohl sich am Stand nichts geändert hat.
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
		push_warning("Raum '%s' nicht gefunden, starte im Standardraum." % room_id)
		room_id = GameState.DEFAULT_ROOM
		spawn = GameState.DEFAULT_SPAWN
		use_saved_position = false
		path = ROOM_DIR + room_id + ".tscn"

	if room != null:
		world.remove_child(room)
		room.queue_free()
	room = (load(path) as PackedScene).instantiate()
	world.add_child(room)
	world.move_child(room, 0)  # Raum hinter die Figur zeichnen

	GameState.current_room = room_id
	GameState.current_room_title = room.room_title
	GameState.mark_visited(room_id)

	var pos: Vector2
	if use_saved_position and GameState.has_position:
		pos = GameState.player_position
	else:
		pos = room.get_spawn_position(spawn)
	player.global_position = pos
	player.velocity = Vector2.ZERO
	GameState.set_safe_position(pos)

	_apply_camera_limits(room.bounds)
	hud.show_room_title(room.room_title)
	GameState.hint_changed.emit("")


func _apply_camera_limits(bounds: Rect2) -> void:
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	camera.reset_smoothing()
