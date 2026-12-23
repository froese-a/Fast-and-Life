class_name Joystick
extends Control
## Virtueller Joystick (Finger oder Maus), beim Fliegen als Steuerknüppel gezeichnet. value.x: rechts = +1, value.y: nach oben = +1.

var value := Vector2.ZERO
var flight := false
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
	if flight:
		_draw_stick(c)
		return
	draw_circle(c + _knob, 38.0, Color(1, 1, 1, 0.55 if _touch != -2 else 0.35))
	draw_arc(c + _knob, 38.0, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 2.0, true)


## Steuerknüppel: Pfeile am Rand, Stange von der Mitte zum Griff mit rotem Knopf
func _draw_stick(c: Vector2) -> void:
	for k in 4:
		var d := Vector2.UP.rotated(k * PI * 0.5)
		var side := d.orthogonal() * 13.0
		var on := _knob.dot(d) > RADIUS * 0.3
		var tip := c + d * 91.0
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 17.0 + side, tip - d * 17.0 - side]),
			Color(0.45, 0.85, 1.0, 0.95) if on else Color(1, 1, 1, 0.6))
	draw_circle(c, 24.0, Color(0.08, 0.09, 0.12, 0.75))
	draw_line(c, c + _knob, Color(0.3, 0.32, 0.38, 0.95), 18.0, true)
	var g := c + _knob
	draw_circle(g, 36.0, Color(0.13, 0.14, 0.18, 0.95 if _touch != -2 else 0.8))
	draw_arc(g, 36.0, 0.0, TAU, 40, Color(1, 1, 1, 0.85), 3.0, true)
	draw_circle(g, 15.0, Color(0.95, 0.2, 0.18, 0.95))
	draw_circle(g + Vector2(-4, -5), 4.5, Color(1, 1, 1, 0.45))
