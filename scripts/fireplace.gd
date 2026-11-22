extends Area2D
## Fireplace (a gag, it does nothing useful). Origin = bottom center (foot line of the hearth).
## Pure decoration without collision: only the interaction area, used with E like a lever.
## Firewood goes in, but it is damp: the lighter only clicks. With the fuel can there is a
## flash fire and then it keeps burning. States are stored in GameState.fitted as
## "<room_id>/<node name>#wood" and "#lit".

const PROP_PATH := "res://assets/props/%s_2x.png"     # 192 x 192, drawn at half size
const DRAW_RECT := Rect2(-48, -96, 96, 96)             # all pictures relative to the origin
const FIRE_FRAMES := 4
const FIRE_RATE := 8.0          # flame loop, frames per second
const BURST_FRAMES := 6
const BURST_RATE := 12.0        # flash fire, played once (0.5 s), then the flame loop
const GLOW_PATH := "res://assets/props/fire_glow.png"  # 160 x 160, additive
const GLOW_OFFSET := Vector2(0, -38)                   # center of the fire chamber
const GLOW_ALPHA := 0.85
const GLOW_FLICKER := 0.15      # +- share of the glow alpha
const GLOW_BURST := 1.6         # glow factor at the start of the flash fire
const SAY_BURST := "Probably not my best idea."

## The states, in order.
const EMPTY := "empty"
const WOOD := "wood"
const LIT := "lit"

static var _textures := {}

var _player_inside: bool = false
var _burst: float = -1.0        # seconds since the flash fire, -1 = none
var _time: float = 0.0
var _glow: Sprite2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Load all pictures here, not for the first time inside _draw().
	for id in ["fireplace", "fireplace_wood", "fireplace_burnt"]:
		prop(id)
	for i in FIRE_FRAMES:
		prop("fire_%d" % i)
	for i in BURST_FRAMES:
		prop("fire_burst_%d" % i)
	_glow = Sprite2D.new()
	_glow.texture = load(GLOW_PATH) if ResourceLoader.exists(GLOW_PATH) else null
	_glow.position = GLOW_OFFSET
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	add_child(_glow)
	_update_glow()
	if state() == LIT:
		AudioManager.play_loop("fire_crackle")  # main stops it on the next room change


## A picture from assets/props (null if missing).
static func prop(id: String) -> Texture2D:
	if not _textures.has(id):
		var path := PROP_PATH % id
		_textures[id] = load(path) if ResourceLoader.exists(path) else null
	return _textures[id]


func place_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func state() -> String:
	if GameState.is_fitted(place_id() + "#lit"):
		return LIT
	if GameState.is_fitted(place_id() + "#wood"):
		return WOOD
	return EMPTY


## What pressing E does (pure): the message, and which tool is used up ("" = none).
## The new state follows from the tool: firewood -> WOOD, fuel_can -> LIT.
static func interact_result(current: String, wood: bool, lighter: bool, fuel: bool) -> Dictionary:
	match current:
		EMPTY:
			if wood:
				return {"use": "firewood", "text": GameState.item_fit_text("firewood")}
			return {"use": "", "text": "A fireplace. Cold and empty."}
		WOOD:
			if lighter and fuel:
				return {"use": "fuel_can", "text": ""}
			if lighter:
				return {"use": "", "text": "Click. Click. The wood is damp."}
			if fuel:
				return {"use": "", "text": "Gasoline with no spark. Even Arnold knows that much."}
			return {"use": "", "text": "Nothing to light it with."}
	return {"use": "", "text": "Warm. That's all it does."}


func interact() -> void:
	var result := interact_result(state(), GameState.has_item("firewood"),
			GameState.has_item("lighter"), GameState.has_item("fuel_can"))
	match result["use"]:
		"firewood":
			GameState.use_item("firewood", place_id() + "#wood")
			AudioManager.play_sfx("wood_stack")
		"fuel_can":
			GameState.use_item("fuel_can", place_id() + "#lit")
			_burst = 0.0
			AudioManager.play_sfx("fire_burst")
			AudioManager.play_sfx("arnold_fire_oops")
			AudioManager.play_loop("fire_crackle")
			var player := get_tree().get_first_node_in_group("player")
			if player and player.has_method("say"):
				player.say(tr(SAY_BURST))
	if result["text"] == "Click. Click. The wood is damp.":
		AudioManager.play_sfx("lighter_click")
	if result["text"] != "":
		GameState.toast.emit(tr(result["text"]))
	_update_hint()
	_update_glow()
	queue_redraw()


func is_bursting() -> bool:
	return _burst >= 0.0


func _process(delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		interact()
	if state() != LIT:
		return
	_time += delta
	if is_bursting():
		_burst += delta
		if _burst >= BURST_FRAMES / BURST_RATE:
			_burst = -1.0
	_update_glow()
	queue_redraw()


func _update_glow() -> void:
	if _glow == null:
		return
	_glow.visible = state() == LIT
	var a := GLOW_ALPHA * (1.0 + GLOW_FLICKER * sin(_time * 11.0) * sin(_time * 4.3))
	if is_bursting():
		a *= lerpf(GLOW_BURST, 1.0, _burst / (BURST_FRAMES / BURST_RATE))
	_glow.modulate.a = a


func _update_hint() -> void:
	if not _player_inside:
		return
	match state():
		EMPTY:
			if GameState.has_item("firewood"):
				GameState.hint_changed.emit(tr("E: Use the %s") % GameState.item_in_sentence("firewood"))
			else:
				GameState.hint_changed.emit(GameState.item_missing_text("firewood"))
		WOOD:
			if GameState.has_item("lighter"):
				GameState.hint_changed.emit(tr("E: Use the %s") % GameState.item_in_sentence("lighter"))
			else:
				GameState.hint_changed.emit(tr("Nothing to light it with."))
		_:
			GameState.hint_changed.emit(tr("Warm. That's all it does."))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_update_hint()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		GameState.hint_changed.emit("")


func _draw() -> void:
	var s := state()
	var base := {EMPTY: "fireplace", WOOD: "fireplace_wood", LIT: "fireplace_burnt"}[s] as String
	var tex := prop(base)
	if tex == null:
		draw_rect(Rect2(-40, -80, 80, 80), Color(0.35, 0.33, 0.32))   # fallback: a plain block
		draw_rect(Rect2(-24, -60, 48, 44), Color(0.08, 0.07, 0.07))
	else:
		draw_texture_rect(tex, DRAW_RECT, false)
	if s != LIT:
		return
	var flame: Texture2D
	if is_bursting():
		flame = prop("fire_burst_%d" % mini(int(_burst * BURST_RATE), BURST_FRAMES - 1))
	else:
		flame = prop("fire_%d" % (int(_time * FIRE_RATE) % FIRE_FRAMES))
	if flame != null:
		draw_texture_rect(flame, DRAW_RECT, false)
