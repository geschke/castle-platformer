extends Node2D
## Ein Raum = eine Szene unter res://scenes/rooms/<room_id>.tscn.
## Der Dateiname MUSS room_id entsprechen, Türen finden Räume darüber.
##
## Aufbau einer Raum-Szene:
##   Solids  - Blöcke (Boden, Wände, Plattformen)
##   Doors   - Türen (Ziel-Raum, Ziel-Spawn, optional Schlüsselfarbe)
##   Items   - Schlüssel usw.
##   Spawns  - Marker2D, Name = Spawn-Name ("start", "from_room_02", ...)

@export var room_id: String = ""
@export var room_title: String = ""
## Kamera-Grenzen in Pixeln (Standard: ein Bildschirm).
@export var bounds: Rect2 = Rect2(0, 0, 1280, 720)


func _enter_tree() -> void:
	# _enter_tree läuft vor den _ready()-Aufrufen der Kinder, so finden Türen,
	# Schlüssel und Geheimgänge ihren Raum sicher.
	add_to_group("room")


func get_spawn_position(spawn_name: String) -> Vector2:
	var spawns := get_node_or_null("Spawns")
	if spawns:
		var marker: Node2D = null
		if spawn_name != "":
			marker = spawns.get_node_or_null(spawn_name) as Node2D
		if marker == null:
			marker = spawns.get_node_or_null(GameState.DEFAULT_SPAWN) as Node2D
		if marker:
			return marker.global_position
	push_warning("Raum '%s': Spawn '%s' nicht gefunden." % [room_id, spawn_name])
	return bounds.position + Vector2(100, 100)
