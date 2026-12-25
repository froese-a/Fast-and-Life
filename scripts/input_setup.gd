class_name InputSetup
extends RefCounted
## Legt alle Steuerungs-Aktionen im Code an (Tastatur, Controller).
## Die Touch-Buttons im HUD lösen dieselben Aktionen aus.


static func setup() -> void:
	# Aktion: [Tasten], [Controller-Knöpfe], [Controller-Achse, Richtung]
	_add("gas", [KEY_W, KEY_UP], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0])
	_add("brake", [KEY_S, KEY_DOWN], [], [JOY_AXIS_TRIGGER_LEFT, 1.0])
	_add("steer_left", [KEY_A, KEY_LEFT], [], [JOY_AXIS_LEFT_X, -1.0])
	_add("steer_right", [KEY_D, KEY_RIGHT], [], [JOY_AXIS_LEFT_X, 1.0])
	_add("handbrake", [KEY_SHIFT], [JOY_BUTTON_A], [])
	# Leertaste: im Fahrzeug Nitro, zu Fuß rennen (es zählt immer nur eine der beiden Aktionen)
	_add("nitro", [KEY_SPACE], [JOY_BUTTON_DPAD_DOWN], [])
	# Shift zusätzlich: viele Tastaturen melden Leertaste + Pfeil hoch + Pfeil links nicht
	# gleichzeitig (Rennen und nach links drehen ging dann nicht), Shift schon
	_add("run", [KEY_SPACE, KEY_SHIFT], [JOY_BUTTON_A], [])
	_add("blinker_left", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	_add("blinker_right", [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_add("hazard", [KEY_X], [JOY_BUTTON_X], [])
	_add("lights", [KEY_L], [JOY_BUTTON_DPAD_LEFT], [])
	_add("horn", [KEY_H], [JOY_BUTTON_DPAD_RIGHT], [])
	_add("camera", [KEY_C], [JOY_BUTTON_DPAD_UP], [])
	_add("reset_car", [KEY_R], [JOY_BUTTON_Y], [])
	_add("interact", [KEY_ENTER, KEY_F], [JOY_BUTTON_B], [])
	_add("climb", [KEY_B], [JOY_BUTTON_LEFT_STICK], [])
	_add("door", [KEY_G], [JOY_BUTTON_RIGHT_STICK], [])
	# Fliegen: links steigen und sinken (W/S), rechts der Schub (Pfeiltasten)
	_add("nose_up", [KEY_W], [], [JOY_AXIS_LEFT_Y, -1.0])
	_add("nose_down", [KEY_S], [], [JOY_AXIS_LEFT_Y, 1.0])
	_add("thrust_up", [KEY_UP], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0])
	_add("thrust_down", [KEY_DOWN], [], [JOY_AXIS_TRIGGER_LEFT, 1.0])
	_add("map", [KEY_M], [JOY_BUTTON_BACK], [])
	_add("stvo_toggle", [KEY_V], [], [])
	_add("chat", [KEY_T], [], [])
	_add("missions", [KEY_J], [], [])
	_add("help", [KEY_F1, KEY_ESCAPE], [JOY_BUTTON_START], [])


static func _add(action: String, keys: Array, buttons: Array, axis: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.15)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
	if axis.size() == 2:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axis[0]
		jm.axis_value = axis[1]
		InputMap.action_add_event(action, jm)
