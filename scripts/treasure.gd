extends Area2D
## The goal of a building. Origin = center.
## Taking it marks the building as cleared (SaveManager progress, over all games) and
## opens the end view (GameState.building_cleared, Main listens). Collected like a key:
## once taken it never reappears; the player may keep exploring afterwards.

const GLOW_SPEED := 2.0  # rad/s

## Picture of this building's goal: a "_2x" image drawn at half size, centered on the origin
## (e.g. "res://assets/props/school_bell_2x.png"). Empty or missing = the placeholder chest.
@export var picture: String = ""
## What Arnold says when he takes it (English, translated when said; empty = nothing).
@export var say: String = ""

var _texture: Texture2D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if GameState.is_collected(_pickup_id()):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Loaded here, not for the first time inside _draw() (see gate.gd).
	if picture != "" and ResourceLoader.exists(picture):
		_texture = load(picture)


func _process(_delta: float) -> void:
	queue_redraw()


func _pickup_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or is_queued_for_deletion():
		return
	GameState.collect(_pickup_id())
	SaveManager.mark_building_done(GameState.building)
	AudioManager.play_sfx("treasure_get")
	GameState.toast.emit(tr("%s cleared!") % GameState.building_title())
	if say != "" and body.has_method("say"):
		body.say(tr(say))
	GameState.building_cleared.emit()
	queue_free()


## A soft glow behind the picture; without one a small placeholder chest with a golden band.
func _draw() -> void:
	var glow := 0.25 + 0.15 * sin(Time.get_ticks_msec() / 1000.0 * GLOW_SPEED)
	draw_circle(Vector2(0, -2), 30.0, Color(1.0, 0.85, 0.3, glow * 0.5))
	if _texture != null:
		var size := _texture.get_size() / 2.0
		draw_texture_rect(_texture, Rect2(-size / 2.0, size), false)
		return
	var wood := Color(0.50, 0.30, 0.14)
	var gold := Color(0.95, 0.78, 0.25)
	draw_rect(Rect2(-20, -6, 40, 22), wood)                 # box
	draw_rect(Rect2(-20, -18, 40, 12), wood.lightened(0.1))  # lid
	draw_rect(Rect2(-20, -18, 40, 34), gold, false, 2.0)
	draw_line(Vector2(-20, -6), Vector2(20, -6), gold, 2.0)
	draw_rect(Rect2(-3, -9, 6, 8), gold)                     # lock
