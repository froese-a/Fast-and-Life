class_name Joystick
extends Control
## Virtueller Joystick (Finger oder Maus). value.x: rechts = +1, value.y: nach oben = +1.

var value := Vector2.ZERO
var _touch := -2           ## Finger-Index, -1 = Maus, -2 = nichts
var _knob := Vector2.ZERO  ## Knopfposition relativ zur Mitte (Pixel)
const RADIUS := 80.0


func _ready() -> void:
	custom_minimum_size = Vector2(230, 230)
	size = Vector2(230, 230)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -2:
			_touch = event.index
			_move_to(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch:
			_release()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch:
		_move_to(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.pressed and _touch == -2:
			_touch = -1
			_move_to(event.position)
		elif not event.pressed and _touch == -1:
			_release()
		accept_event()
	elif event is InputEventMouseMotion and _touch == -1:
		_move_to(event.position)
		accept_event()


func _move_to(p: Vector2) -> void:
	var d := p - size * 0.5
	if d.length() > RADIUS:
		d = d.normalized() * RADIUS
	_knob = d
	var v := d / RADIUS
	value = Vector2(v.x, -v.y)


func _release() -> void:
	_touch = -2
	_knob = Vector2.ZERO
	value = Vector2.ZERO


func _process(_d: float) -> void:
	if not is_visible_in_tree() and _touch != -2:
		_release()
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, RADIUS + 20.0, Color(1, 1, 1, 0.10))
	draw_arc(c, RADIUS + 20.0, 0.0, TAU, 48, Color(1, 1, 1, 0.45), 3.0, true)
	draw_circle(c + _knob, 38.0, Color(1, 1, 1, 0.55 if _touch != -2 else 0.35))
	draw_arc(c + _knob, 38.0, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 2.0, true)
