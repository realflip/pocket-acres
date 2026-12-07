extends Node
## Registers all input actions in code so keyboard + controller bindings live in one place.
## (Mobile touch controls will feed these same actions later.)


func _enter_tree() -> void:
	_action("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_action("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_action("move_up", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_action("move_down", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_action("run", [KEY_SHIFT], [JOY_BUTTON_B])
	_action("interact", [KEY_E, KEY_SPACE], [JOY_BUTTON_A])
	_action("zoom_in", [KEY_EQUAL, KEY_KP_ADD], [JOY_BUTTON_RIGHT_SHOULDER])
	_action("zoom_out", [KEY_MINUS, KEY_KP_SUBTRACT], [JOY_BUTTON_LEFT_SHOULDER])


func _action(name: String, keys: Array, buttons: Array = [], axes: Array = []) -> void:
	if InputMap.has_action(name):
		return
	InputMap.add_action(name, 0.25)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(name, ev)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(name, jb)
	for a in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[0]
		jm.axis_value = a[1]
		InputMap.action_add_event(name, jm)
