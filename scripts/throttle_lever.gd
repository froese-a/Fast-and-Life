class_name ThrottleLever
extends Control
## Schubhebel für Flugzeuge und Hubschrauber (Finger oder Maus). Er bleibt stehen, wo man ihn loslässt.
## value: 0 (unten, Leerlauf) .. 1 (oben, voller Schub).

var value := 0.0
var min_mark := 0.0        ## Strich für den Mindestschub zum Fliegen, 0 = keiner
var _touch := -2           ## Finger-Index, -1 = Maus, -2 = nichts
var _grab := 0.0           ## Abstand Finger zu Griffmitte beim Anfassen
const TOP := 54.0          ## Griffmitte bei vollem Schub
const BOTTOM := 40.0       ## Abstand der Griffmitte vom unteren Rand im Leerlauf
const GRIP := Vector2(104, 48)


func _ready() -> void:
	custom_minimum_size = Vector2(130, 300)
	size = Vector2(130, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP


func is_held() -> bool:
	return _touch != -2


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -2:
			_touch = event.index
			_take(event.position.y)
			accept_event()
		elif not event.pressed and event.index == _touch:
			_touch = -2
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch:
		_move_to(event.position.y)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return    # kommt von einem Finger, der schon oben behandelt wird
		if event.pressed and _touch == -2:
			_touch = -1
			_take(event.position.y)
		elif not event.pressed and _touch == -1:
			_touch = -2
		accept_event()
	elif event is InputEventMouseMotion and _touch == -1:
		_move_to(event.position.y)
		accept_event()


func _grip_y(v: float) -> float:
	return lerpf(size.y - BOTTOM, TOP, v)


## Am Griff angefasst: er springt nicht. Daneben getippt: er kommt zum Finger
func _take(y: float) -> void:
	_grab = y - _grip_y(value)
	if absf(_grab) > GRIP.y * 0.6:
		_grab = 0.0
	_move_to(y)


func _move_to(y: float) -> void:
	var v := clampf(inverse_lerp(size.y - BOTTOM, TOP, y - _grab), 0.0, 1.0)
	# An den Enden einrasten, damit Leerlauf und Vollschub leicht zu treffen sind
	value = 0.0 if v < 0.04 else (1.0 if v > 0.96 else v)


func _process(_d: float) -> void:
	if not is_visible_in_tree():
		_touch = -2
		return
	queue_redraw()


func _draw() -> void:
	var cx := size.x * 0.5
	var top := _grip_y(1.0)
	var low := _grip_y(0.0)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(0, 18), "SCHUB", HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, 5, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(0, 18), "SCHUB", HORIZONTAL_ALIGNMENT_CENTER, size.x, 17)
	# Schlitz, von unten bis zum Griff gefüllt
	var y := _grip_y(value)
	draw_rect(Rect2(cx - 13, top - 14, 26, low - top + 28), Color(1, 1, 1, 0.4))
	draw_rect(Rect2(cx - 10, top - 11, 20, low - top + 22), Color(0.08, 0.09, 0.12, 0.85))
	draw_rect(Rect2(cx - 10, y, 20, low + 11 - y), Color(0.4, 0.85, 1.0, 0.85))
	for k in 11:
		var ty := lerpf(low, top, k / 10.0)
		var w := 16.0 if k % 5 == 0 else 9.0
		for x in [cx - 18.0 - w, cx + 18.0]:
			draw_line(Vector2(x, ty), Vector2(x + w, ty), Color(1, 1, 1, 0.7), 2.0)
	if min_mark > 0.0:
		var my := _grip_y(min_mark)
		draw_line(Vector2(cx - 44, my), Vector2(cx + 44, my), Color(1, 0.75, 0.2, 0.95), 4.0)
	# Griff
	var grip := Rect2(Vector2(cx, y) - GRIP * 0.5, GRIP)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.14, 0.18, 0.95 if is_held() else 0.82)
	sb.border_color = Color(1, 1, 1, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	draw_style_box(sb, grip)
	draw_line(Vector2(cx - 32, y), Vector2(cx + 32, y), Color(0.95, 0.2, 0.18, 0.95), 8.0)
