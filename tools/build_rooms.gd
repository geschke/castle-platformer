extends SceneTree
## Builds room scenes from the text sketches in tools/rooms/<building>/<room_id>.txt.
##   godot --headless --path . -s tools/build_rooms.gd
##   godot --headless --path . -s tools/build_rooms.gd -- --replace room_02
## Existing scenes are never overwritten, except the ONE room named after --replace.
## After building, the .tscn is the source of truth (edit it in the Godot editor).

const SKETCH_DIR := "res://tools/rooms/"
const ROOM_DIR := "res://scenes/rooms/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var replace := ""
	var i := args.find("--replace")
	if i >= 0 and i + 1 < args.size():
		replace = args[i + 1]
	var script: GDScript = load("res://tools/room_builder.gd")
	if script == null or not script.can_instantiate():
		print("ERROR: tools/room_builder.gd does not compile")
		quit(1)
		return
	var builder: RefCounted = script.new()
	var failed := false
	var replaced := false
	for building in DirAccess.get_directories_at(SKETCH_DIR):
		for file in DirAccess.get_files_at(SKETCH_DIR + building):
			if file.get_extension() != "txt":
				continue
			var room_id := file.get_basename()
			var sketch: Dictionary = builder.parse(FileAccess.get_file_as_string(SKETCH_DIR + building + "/" + file))
			if not sketch["ok"]:
				print("%-24s ERROR %s" % [room_id, sketch["error"]])
				failed = true
				continue
			if sketch["header"]["building"] != building:
				print("%-24s ERROR building '%s' does not match the folder '%s'" % [room_id, sketch["header"]["building"], building])
				failed = true
				continue
			var result: String = builder.save(sketch, room_id, ROOM_DIR + room_id + ".tscn", room_id == replace)
			print("%-24s %s" % [room_id, result])
			replaced = replaced or (room_id == replace and result == "built")
			failed = failed or result.begins_with("ERROR")
			for hint in sketch["hints"]:
				print("%-24s   hint: %s" % ["", hint])
	if replace != "" and not replaced:
		print("--replace %s: no such sketch was built" % replace)
		failed = true
	quit(1 if failed else 0)
