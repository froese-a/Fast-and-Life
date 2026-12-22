class_name DragScroll
extends Node
## Listen mit dem Finger (oder gedrückter Maus) direkt auf dem Inhalt scrollen, nicht nur
## am Scrollbalken. Knöpfe in der Liste werden dabei nicht ausgelöst; nach dem Loslassen
## gleitet die Liste noch etwas nach.
## Benutzung: DragScroll.attach(scroll_container)

const THRESHOLD := 12.0      ## so weit (Pixel) muss man ziehen, bevor gescrollt wird
const FRICTION := 4.0        ## wie schnell das Nachgleiten abklingt

var scroll: ScrollContainer
var _down := false
var _dragging := false
var _start := Vector2.ZERO
var _start_scroll := Vector2.ZERO
var _vel := Vector2.ZERO     # Pixel pro Sekunde
var _last_t := 0


static func attach(sc: ScrollContainer) -> DragScroll:
	var d := DragScroll.new()
	d.name = "DragScroll"
	d.scroll = sc
	sc.add_child(d, false, Node.INTERNAL_MODE_BACK)
	return d


func _vertical() -> bool:
	return scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED


func _scroll_pos() -> Vector2:
	return Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)


func _set_scroll(v: Vector2) -> void:
	if _vertical():
		scroll.scroll_vertical = int(round(v.y))
	if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		scroll.scroll_horizontal = int(round(v.x))


func _inside(ev: InputEvent) -> bool:
	var local := scroll.make_input_local(ev) as InputEventMouse
	return Rect2(Vector2.ZERO, scroll.size).has_point(local.position)


func _input(ev: InputEvent) -> void:
	if _skip > 0 and ev is InputEventMouse and ev.position.x < -5000.0:
		_skip -= 1
		return
	if scroll == null or not scroll.is_visible_in_tree():
		_down = false
		_dragging = false
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if _inside(ev):
				_down = true
				_dragging = false
				_start = ev.position
				_start_scroll = _scroll_pos()
				_vel = Vector2.ZERO
				_last_t = Time.get_ticks_msec()
		elif _down:
			_down = false
			if _dragging:
				_dragging = false
				if Time.get_ticks_msec() - _last_t > 100:
					_vel = Vector2.ZERO   # vor dem Loslassen angehalten: nicht nachgleiten
				get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _down:
		var d: Vector2 = ev.position - _start
		var along := absf(d.y) if _vertical() else absf(d.x)
		if not _dragging and along > THRESHOLD:
			_dragging = true
			_start = ev.position   # ab hier ohne Sprung scrollen
			_start_scroll = _scroll_pos()
			d = Vector2.ZERO
			_cancel_press()
		if _dragging:
			_set_scroll(_start_scroll - d)
			_last_t = Time.get_ticks_msec()
			get_viewport().set_input_as_handled()


## Der Knopf unter dem Finger soll nicht ausgelöst werden: ihm melden, dass der Finger
## weggezogen und losgelassen wurde (weit außerhalb des Bildschirms)
func _cancel_press() -> void:
	var far := Vector2(-10000, -10000)
	var mv := InputEventMouseMotion.new()
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.position = far
	mv.global_position = far
	_skip += 2
	Input.parse_input_event(mv)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = far
	up.global_position = far
	Input.parse_input_event(up)


var _skip := 0
var _prev_scroll := Vector2.ZERO


func _process(delta: float) -> void:
	if _dragging:
		# Geschwindigkeit für das Nachgleiten aus der Bewegung pro Bild
		var now := _scroll_pos()
		_vel = _vel.lerp((now - _prev_scroll) / maxf(delta, 0.001), 0.5)
		_prev_scroll = now
		return
	_prev_scroll = _scroll_pos()
	if _down or _vel.length() < 5.0:
		return
	_set_scroll(_scroll_pos() + _vel * delta)
	_vel *= exp(-FRICTION * delta)
