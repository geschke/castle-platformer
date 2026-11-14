extends Area2D
## Tür. Ursprung = Füße (unten Mitte). Mit E (oder X am Controller) öffnen.
## Eine Tür weiß nur, wohin sie führt und ob sie einen Schlüssel braucht.
## Einmal aufgeschlossen bleibt sie offen (wird im Spielstand gespeichert).
## Der Schlüssel wird dabei nicht verbraucht und passt auch zu anderen Türen der Farbe.

@export var target_room: String = ""
@export var target_spawn: String = "start"
## Leer = nicht abgeschlossen. Sonst Farbe des Schlüssels: rot, blau, gruen, gelb.
@export var required_key: String = ""
## Beschriftung über der Tür (nur Greybox-Hilfe).
@export var label: String = ""

var _player_inside: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		_try_open()


func _door_id() -> String:
	var room := get_tree().get_first_node_in_group("room")
	return "%s/%s" % [room.room_id if room else "", name]


func _is_locked() -> bool:
	return required_key != "" and not GameState.is_door_unlocked(_door_id())


func _try_open() -> void:
	if target_room == "":
		return
	if _is_locked():
		if not GameState.has_key(required_key):
			GameState.toast.emit("Verschlossen. Dir fehlt %s." % GameState.key_phrase(required_key))
			return
		GameState.unlock_door(_door_id())
		GameState.toast.emit("Aufgeschlossen!")
		queue_redraw()
	GameState.hint_changed.emit("")
	GameState.room_change_requested.emit(target_room, target_spawn)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	if _is_locked():
		if GameState.has_key(required_key):
			GameState.hint_changed.emit("E: aufschließen")
		else:
			GameState.hint_changed.emit("Verschlossen – du brauchst %s" % GameState.key_phrase(required_key))
	else:
		GameState.hint_changed.emit("E: Tür öffnen")


func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	GameState.hint_changed.emit("")


func _draw() -> void:
	var locked := _is_locked()
	var body_color := Color(0.42, 0.28, 0.17)
	if required_key != "":
		body_color = GameState.key_color(required_key).darkened(0.35)
	if required_key != "" and not locked:
		body_color = Color(0.10, 0.08, 0.12)  # offen: dunkler Durchgang
	draw_rect(Rect2(-24, -80, 48, 80), body_color)
	draw_rect(Rect2(-24, -80, 48, 80), body_color.lightened(0.35), false, 3.0)
	if locked:
		draw_circle(Vector2(12, -38), 5.0, Color(0.95, 0.85, 0.4))
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-60, -90), label,
				HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(0.9, 0.9, 0.9))
