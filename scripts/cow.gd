extends Area2D
## Cow (a gag, not an enemy: not in the group "enemy", the posthorn ignores it, nothing is saved).
## Origin = feet (bottom center). Lies there chewing, now and then an ear or the tail twitches.
## E next to it: Arnold says "Moo." and sometimes the cow answers (moo_reply()). Jumping on it
## is harmless: no bounce, no life lost, only an indignant "Moo!". No collision with the world.

## Where it looks: 1 = right (as drawn), -1 = mirrored.
@export_range(-1, 1, 2) var facing: int = 1

const PATH := "res://assets/outdoor/props/cow_%d_2x.png"   # 300 x 124, feet = bottom center
const FRAMES := 4               # 0 mouth shut, 1 mouth open (chewing), 2 ear up, 3 tail aside
const DRAW_SCALE := 1.0 / 3.0   # like prop.gd: _2x picture at the 96-px scale -> 64-px game scale
const CHEW_TIME := 0.35         # seconds per chewing frame (0 and 1 take turns)
const TWITCH_MIN := 4.0         # seconds between two ear/tail twitches, random in this range
const TWITCH_MAX := 9.0
const TWITCH_TIME := 0.5        # how long the ear is up or the tail aside
const TALK_MARGIN := 24.0       # px beside the cow where E still talks to it
const COOLDOWN := 1.5           # seconds between two conversations
const BUBBLE_TIME := 1.5        # seconds the cow's speech bubble stays
const BUBBLE_HEAD := Vector2(30, -58)   # bubble center relative to the feet (facing right)
const STOMP_COOLDOWN := 1.0     # one indignant moo per jump, not one per frame
const SAY_PLAYER := "Moo."
const STOMP_REPLY := "Moo!"
const STOMP_SORRY := "Sorry."
## Reply chances (pure moo_reply()): below NO_REPLY nothing, below SHORT_REPLY "Moo.", else "Mooooo.".
const NO_REPLY := 0.35
const SHORT_REPLY := 0.75
const REPLY_DELAY_MIN := 0.8
const REPLY_DELAY_MAX := 2.0

static var _textures := {}

var _rng := RandomNumberGenerator.new()   # own random numbers, not GameState.rng (nothing saved)
var _time: float = 0.0
var _twitch_in: float = 0.0     # seconds until the next twitch
var _twitch: float = 0.0        # > 0: twitching for this long
var _twitch_frame: int = 2
var _cooldown: float = 0.0
var _stomp_cooldown: float = 0.0
var _reply_in: float = -1.0     # > 0: an answer is on its way
var _reply_text: String = ""
var _player_inside: bool = false
var _bubble: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in FRAMES:
		texture(i)  # loaded here, never for the first time inside _draw()
	var size := body_size()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size.x + 2.0 * TALK_MARGIN, size.y)
	shape.shape = rect
	shape.position = Vector2(0, -size.y / 2.0)
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_twitch_in = _rng.randf_range(TWITCH_MIN, TWITCH_MAX)


static func texture(i: int) -> Texture2D:
	var p := PATH % i
	if not _textures.has(p):
		_textures[p] = load(p) if ResourceLoader.exists(p) else null
	return _textures[p]


## Size of the cow in the game (px).
static func body_size() -> Vector2:
	var tex := texture(0)
	return tex.get_size() * DRAW_SCALE if tex else Vector2(100, 41)


## The answer to Arnold's "Moo." (pure). roll in 0..1: no answer, a short or a long one.
## The delay (seconds) comes from the same roll, spread over REPLY_DELAY_MIN..MAX.
static func moo_reply(roll: float) -> Dictionary:
	if roll < NO_REPLY:
		return {"delay": 0.0, "text": ""}
	var t: float
	var text: String
	if roll < SHORT_REPLY:
		t = (roll - NO_REPLY) / (SHORT_REPLY - NO_REPLY)
		text = "Moo."
	else:
		t = (roll - SHORT_REPLY) / (1.0 - SHORT_REPLY)
		text = "Mooooo."
	return {"delay": lerpf(REPLY_DELAY_MIN, REPLY_DELAY_MAX, clampf(t, 0.0, 1.0)), "text": text}


## Frame without twitch (pure): chewing, 0 and 1 take turns.
static func chew_frame(t: float) -> int:
	return posmod(int(t / CHEW_TIME), 2)


func frame() -> int:
	return _twitch_frame if _twitch > 0.0 else chew_frame(_time)


## E: Arnold says moo, the cow maybe answers later. Returns false during the cooldown.
func talk() -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = COOLDOWN
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("say"):
		player.say(tr(SAY_PLAYER))
	var reply := moo_reply(_rng.randf())
	if reply["text"] != "":
		_reply_in = reply["delay"]
		_reply_text = reply["text"]
	return true


## Arnold jumped on it: harmless, only an indignant moo (and an apology).
func stomped() -> void:
	_stomp_cooldown = STOMP_COOLDOWN
	_reply_in = -1.0
	_say(STOMP_REPLY)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("say"):
		player.say(tr(STOMP_SORRY))


func _process(delta: float) -> void:
	_time += delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	_stomp_cooldown = maxf(_stomp_cooldown - delta, 0.0)
	if _twitch > 0.0:
		_twitch -= delta
	else:
		_twitch_in -= delta
		if _twitch_in <= 0.0:
			_twitch = TWITCH_TIME
			_twitch_frame = 2 if _rng.randf() < 0.5 else 3
			_twitch_in = _rng.randf_range(TWITCH_MIN, TWITCH_MAX)
	if _reply_in > 0.0:
		_reply_in -= delta
		if _reply_in <= 0.0:
			_say(_reply_text)
	if _player_inside and Input.is_action_just_pressed("interact"):
		talk()
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _stomp_cooldown > 0.0 or not _player_inside:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not player.has_method("is_stomping"):
		return
	# Only over the cow itself, not the talking margin beside it.
	if absf(player.global_position.x - global_position.x) > body_size().x / 2.0:
		return
	if player.is_stomping(global_position.y):
		stomped()


## Speech bubble above the cow's head (translated text).
func _say(text: String) -> void:
	if _bubble == null:
		_bubble = Label.new()
		_bubble.name = "Bubble"
		_bubble.add_theme_font_size_override("font_size", 16)
		_bubble.add_theme_color_override("font_outline_color", Color.BLACK)
		_bubble.add_theme_constant_override("outline_size", 5)
		_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bubble.size = Vector2(120, 24)
		add_child(_bubble)
	_bubble.position = Vector2(BUBBLE_HEAD.x * facing - 60.0, BUBBLE_HEAD.y - 12.0)
	_bubble.text = tr(text)
	_bubble.modulate.a = 1.0
	AudioManager.play_sfx("cow_moo_long" if text == "Mooooo." else "cow_moo")
	var tween := _bubble.create_tween()
	tween.tween_interval(BUBBLE_TIME)
	tween.tween_property(_bubble, "modulate:a", 0.0, 0.3)


## The text in the cow's bubble while it is visible ("" otherwise), for the test.
func bubble_text() -> String:
	return _bubble.text if _bubble and _bubble.modulate.a > 0.0 else ""


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		GameState.hint_changed.emit("%s: %s" % ["E", tr("Say moo")])


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		GameState.hint_changed.emit("")


func _draw() -> void:
	var tex := texture(frame())
	if tex == null:
		draw_rect(Rect2(-50, -41, 100, 41), Color(0.85, 0.82, 0.78))  # fallback: a pale block
		return
	var size := tex.get_size() * DRAW_SCALE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1))
	draw_texture_rect(tex, Rect2(-size.x / 2.0, -size.y, size.x, size.y), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
