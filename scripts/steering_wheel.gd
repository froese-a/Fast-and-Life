class_name SteeringWheel
extends Control
## Lenkrad zum Drehen mit dem Finger oder der Maus. value: -1 (rechts) .. +1 (links),
## wie "steer_left minus steer_right" beim Fahren mit Tasten.

var value := 0.0
var _angle := 0.0          ## aktueller Drehwinkel in Radiant (positiv = im Uhrzeigersinn)
var _touch := -2           ## Finger-Index, -1 = Maus, -2 = nichts
var _last := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(230, 230)
	size = Vector2(230, 230)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _half_range() -> float:
	return deg_to_rad(GameSettings.wheel_range) * 0.5


func _pos_angle(p: Vector2) -> float:
	var c := size * 0.5
	return (p - c).angle()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -2:
			_touch = event.index
			_last = _pos_angle(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch:
			_touch = -2
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch:
		_turn_to(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return    # kommt von einem Finger, der schon oben behandelt wird
		if event.pressed and _touch == -2:
			_touch = -1
			_last = _pos_angle(event.position)
		elif not event.pressed and _touch == -1:
			_touch = -2
		accept_event()
	elif event is InputEventMouseMotion and _touch == -1:
		_turn_to(event.position)
		accept_event()


func _turn_to(p: Vector2) -> void:
	var a := _pos_angle(p)
	var d := wrapf(a - _last, -PI, PI)
	_last = a
	_angle = clampf(_angle + d, -_half_range(), _half_range())


func _process(delta: float) -> void:
	if _touch == -2 and absf(_angle) > 0.001:
		# Lenkrad dreht von selbst zurück in die Mitte
		_angle = move_toward(_angle, 0.0, _half_range() * 2.2 * delta)
	value = clampf(-_angle / _half_range() * GameSettings.steer_sens, -1.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 6.0
	var held := _touch != -2
	var rim := Color(0.85, 0.85, 0.9, 0.55 if held else 0.38)
	draw_circle(c, r, Color(0, 0, 0, 0.18))
	draw_arc(c, r, 0.0, TAU, 48, rim, 14.0, true)
	draw_arc(c, r - 8.0, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 2.0, true)
	for k in 3:
		var a := _angle + k * TAU / 3.0 + PI / 2.0 * (1 if k == 0 else 1)
		var dir := Vector2(cos(a), sin(a))
		draw_line(c, c + dir * (r - 10.0), rim, 10.0, true)
	draw_circle(c, 26.0, Color(0.9, 0.9, 0.95, 0.5))
	# Markierung oben (rot), damit man die Drehung sieht
	var top := Vector2(cos(_angle - PI / 2.0), sin(_angle - PI / 2.0))
	draw_line(c + top * (r - 20.0), c + top * (r + 4.0), Color(1, 0.3, 0.3, 0.9), 8.0, true)
