extends Node
## Registers all input actions in code.
## Keeps project.godot small and readable. Actions that are later bound manually
## in the project settings are not overwritten here.


func _ready() -> void:
	_add("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	# Up/W/Down/S are for climbing and stairs; jumping is Space only.
	_add("move_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("jump", [KEY_SPACE], [JOY_BUTTON_A], [])
	_add("interact", [KEY_E, KEY_ENTER], [JOY_BUTTON_X], [])
	_add("pause", [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_add("map", [KEY_TAB], [JOY_BUTTON_BACK], [])
	_add("mute", [KEY_M], [], [])  # all sound on/off (AudioManager)
	_add("inventory", [KEY_I], [JOY_BUTTON_Y], [])
	_add("use", [KEY_U], [JOY_BUTTON_B], [])  # use an item (posthorn ...)
	_add("quick_save", [KEY_F5], [], [])
	_add("quick_load", [KEY_F9], [], [])


func _add(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.5)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	for button in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		InputMap.action_add_event(action, ev)
	for axis in axes:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis[0]
		ev.axis_value = axis[1]
		InputMap.action_add_event(action, ev)
