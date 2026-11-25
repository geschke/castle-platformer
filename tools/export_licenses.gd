extends SceneTree
## Writes THIRD-PARTY.txt for the export: the Godot license and all engine third-party notices
## straight from the running engine (Engine.get_license_text() etc.), plus the game's credits.
## Called by tools/export.ps1:
##   godot --headless --path . -s tools/export_licenses.gd -- <output file>

const CREDITS := "res://assets/ui/credits.txt"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: -s tools/export_licenses.gd -- <output file>")
		quit(1)
		return
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s" % args[0])
		quit(1)
		return
	file.store_string(build_text())
	file.close()
	print("written: %s" % args[0])
	quit(0)


static func build_text() -> String:
	var lines: PackedStringArray = []
	lines.append("THIRD-PARTY NOTICES")
	lines.append("===================")
	lines.append("")
	lines.append("Made with the Godot Engine (godotengine.org), MIT license,")
	lines.append("(c) Juan Linietsky, Ariel Manzur and contributors.")
	lines.append("")
	lines.append("Music, graphics and sounds: see LICENSE-ASSETS.md. Game code: see LICENSE (MIT).")
	lines.append("")
	lines.append("Credits")
	lines.append("-------")
	lines.append("")
	if FileAccess.file_exists(CREDITS):
		lines.append(FileAccess.get_file_as_string(CREDITS).strip_edges())
		lines.append("")
	lines.append("")
	lines.append("Godot Engine license")
	lines.append("--------------------")
	lines.append("")
	lines.append(Engine.get_license_text().strip_edges())
	lines.append("")
	lines.append("")
	lines.append("Third-party components of the Godot Engine")
	lines.append("------------------------------------------")
	for component in Engine.get_copyright_info():
		lines.append("")
		lines.append("Component: %s" % component["name"])
		for part in component["parts"]:
			for owner in part["copyright"]:
				lines.append("  (c) %s" % owner)
			lines.append("  License: %s" % part["license"])
	lines.append("")
	lines.append("")
	lines.append("License texts")
	lines.append("-------------")
	var licenses: Dictionary = Engine.get_license_info()
	for name in licenses:
		lines.append("")
		lines.append("License: %s" % name)
		lines.append("")
		lines.append(String(licenses[name]).strip_edges())
	lines.append("")
	return "\n".join(lines)
