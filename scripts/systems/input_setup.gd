extends Node
## Autoload: registers the whole input map in code.
##
## Keeping the bindings here (instead of a hand-edited project.godot block)
## makes them readable, versionable and impossible to corrupt from the editor.

func _ready() -> void:
	_register("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [Vector2(-1.0, 0.0)])
	_register("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [Vector2(1.0, 0.0)])
	_register("jump", [KEY_SPACE, KEY_W, KEY_UP], [JOY_BUTTON_A], [Vector2(0.0, -1.0)])
	_register("slide", [KEY_S, KEY_DOWN], [JOY_BUTTON_B], [Vector2(0.0, 1.0)])
	_register("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])
	_register("restart", [KEY_R], [JOY_BUTTON_Y], [])
	_register("toggle_fullscreen", [KEY_F11], [], [])


func _register(action: String, keys: Array, buttons: Array, axes: Array, deadzone: float = 0.35) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	for keycode in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action, ev)
	for button in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		InputMap.action_add_event(action, ev)
	for axis_vec in axes:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_X if absf(axis_vec.x) > absf(axis_vec.y) else JOY_AXIS_LEFT_Y
		ev.axis_value = axis_vec.x if absf(axis_vec.x) > absf(axis_vec.y) else axis_vec.y
		InputMap.action_add_event(action, ev)
