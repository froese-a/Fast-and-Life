class_name WorldMap
extends CanvasLayer
## Große Karte (Norden oben). Einen Ort antippen: Der Weg dorthin wird berechnet
## und grün angezeigt. Nach dem Schließen sieht man die Route auf der Minikarte
## und als grüne Linie auf der Straße.

signal closed

var track: Track
var city: City
var player: Node3D
var nav: Navigation
var crime: Crime
var markers: Array = []

const WORLD := Rect2(-260, -800, 520, 1020)   # x, z Bereich der Karte

var _canvas: Control
var _hint: Label
var _stop: Button
var _track_pts: Array[Vector2] = []


func _ready() -> void:
	layer = 6
	var n := 200
	for k in n + 1:
		var p: Vector3 = track.sample(track.length * k / n).pos
		_track_pts.append(Vector2(p.x, p.z))
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.offset_top = 70
	_canvas.offset_bottom = -20
	_canvas.offset_left = 20
	_canvas.offset_right = -20
	_canvas.draw.connect(_draw_map)
	_canvas.clip_contents = true
	_canvas.gui_input.connect(_on_input)
	add_child(_canvas)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 20
	bar.offset_right = -20
	bar.offset_top = 10
	bar.offset_bottom = 64
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_hint)
	for zb in [["+", 1.5], ["-", 1.0 / 1.5]]:
		var b := Button.new()
		b.text = zb[0]
		b.add_theme_font_size_override("font_size", 26)
		b.custom_minimum_size = Vector2(56, 52)
		var f: float = zb[1]
		b.pressed.connect(func(): zoom_at(_canvas.size * 0.5, f))
		bar.add_child(b)
	_stop = Button.new()
	_stop.text = "Route löschen"
	_stop.add_theme_font_size_override("font_size", 20)
	_stop.custom_minimum_size = Vector2(170, 52)
	_stop.pressed.connect(func():
		nav.clear_target()
		_update_hint())
	bar.add_child(_stop)
	var close := Button.new()
	close.text = "Zurück"
	close.add_theme_font_size_override("font_size", 20)
	close.custom_minimum_size = Vector2(130, 52)
	close.pressed.connect(func(): closed.emit())
	bar.add_child(close)
	_update_hint()


func _update_hint() -> void:
	if nav.has_target:
		var dist := 0.0
		for k in range(1, nav.route.size()):
			dist += nav.route[k - 1].distance_to(nav.route[k])
		var label := nav.target_name if nav.target_name != "" else "Ziel"
		_hint.text = "Route zu %s: %.1f km. Folge der grünen Linie." % [label, dist / 1000.0]
	else:
		_hint.text = "Tippe auf einen Ort für eine Route. Zoomen: zwei Finger oder + / -, verschieben: wischen."
	_stop.visible = nav.has_target
	_canvas.queue_redraw()


var _zoom := 1.0
var _center := WORLD.get_center()
var _touches := {}          ## Finger-Index -> Position
var _pinch_dist := 0.0
var _press_pos := Vector2.INF
var _moved := false


func _scale() -> float:
	var s := _canvas.size
	return minf(s.x / WORLD.size.x, s.y / WORLD.size.y) * _zoom


func _to_screen(w: Vector2) -> Vector2:
	return _canvas.size * 0.5 + (w - _center) * _scale()


func _to_world(s: Vector2) -> Vector2:
	return (s - _canvas.size * 0.5) / _scale() + _center


## Zoomen um einen Punkt auf dem Bildschirm (der Punkt bleibt, wo er ist)
func zoom_at(screen_pos: Vector2, factor: float) -> void:
	var before := _to_world(screen_pos)
	_zoom = clampf(_zoom * factor, 1.0, 8.0)
	var after := _to_world(screen_pos)
	_center += before - after
	_clamp_center()
	_canvas.queue_redraw()


func _clamp_center() -> void:
	if _zoom <= 1.0:
		_center = WORLD.get_center()
		return
	_center.x = clampf(_center.x, WORLD.position.x, WORLD.end.x)
	_center.y = clampf(_center.y, WORLD.position.y, WORLD.end.y)


func _pan(screen_delta: Vector2) -> void:
	_center -= screen_delta / _scale()
	_clamp_center()
	_canvas.queue_redraw()


func _on_input(event: InputEvent) -> void:
	# Vom Finger nachgemachte Mausereignisse ignorieren (sonst doppelt)
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# Mausrad: zoomen
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(event.position, 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
		return
	if event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)
		return
	# Finger: einer schiebt, zwei zoomen
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 1:
				_press_pos = event.position
				_moved = false
			elif _touches.size() == 2:
				_moved = true
				var v: Array = _touches.values()
				_pinch_dist = v[0].distance_to(v[1])
		else:
			_touches.erase(event.index)
			if _touches.is_empty() and not _moved and _press_pos != Vector2.INF:
				_tap(event.position)
			_press_pos = Vector2.INF
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var v: Array = _touches.values()
			var d: float = v[0].distance_to(v[1])
			if _pinch_dist > 1.0:
				zoom_at((v[0] + v[1]) * 0.5, d / _pinch_dist)
			_pinch_dist = d
		else:
			if _press_pos != Vector2.INF and event.position.distance_to(_press_pos) > 12.0:
				_moved = true
			if _moved:
				_pan(event.relative)
		return
	# Maus: ziehen schiebt, Klick wählt
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
			_moved = false
		else:
			if not _moved and _press_pos != Vector2.INF:
				_tap(event.position)
			_press_pos = Vector2.INF
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and _press_pos != Vector2.INF:
		if event.position.distance_to(_press_pos) > 8.0:
			_moved = true
		if _moved:
			_pan(event.relative)


func _tap(pos: Vector2) -> void:
	var w := _to_world(pos)
	# Ort in der Nähe angetippt? Dann genau diesen Ort als Ziel
	var best_name := ""
	var best_pos := Vector3(w.x, 0, w.y)
	var best_d := 30.0 / _scale()
	for m in markers:
		var mp: Vector3 = m.pos
		var d := Vector2(mp.x, mp.z).distance_to(w)
		if d < best_d:
			best_d = d
			best_name = m.name
			best_pos = mp
	if best_name == "" and city:
		var b := city.building_near(Vector3(w.x, 0, w.y), 4.0)
		if not b.is_empty():
			best_name = b.name
			var rc: Vector2 = b.rect.get_center()
			best_pos = Vector3(rc.x, 0, rc.y)
	nav.set_target(best_pos, best_name)
	_update_hint()


func _draw_map() -> void:
	var sc := _scale()
	var road_w := maxf(3.0, City.ROAD_W * sc * 0.6)
	var road := Color(0.8, 0.8, 0.82)
	# Wüste
	var tl := _to_screen(WORLD.position)
	_canvas.draw_rect(Rect2(tl, WORLD.size * sc), Color(0.45, 0.35, 0.24, 0.5))
	if crime != null and crime.wanted > 0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0.8, 0.05, 0.05, 0.28))
	if city:
		var b := city.bounds()
		_canvas.draw_rect(Rect2(_to_screen(b.position), b.size * sc), Color(0.25, 0.25, 0.28))
		for bd in city.buildings:
			var r: Rect2 = bd.rect
			var col: Color = bd.color
			col.a = 0.7
			_canvas.draw_rect(Rect2(_to_screen(r.position), r.size * sc), col)
		var a := city.node_pos(0, 0)
		var e := city.node_pos(City.NX - 1, City.NZ - 1)
		for j in City.NZ:
			var z := a.z + j * City.SPACING
			_canvas.draw_line(_to_screen(Vector2(a.x, z)), _to_screen(Vector2(e.x, z)), road, road_w)
		for i in City.NX:
			var x := a.x + i * City.SPACING
			_canvas.draw_line(_to_screen(Vector2(x, a.z)), _to_screen(Vector2(x, e.z)), road, road_w)
		_canvas.draw_line(_to_screen(Vector2(City.CONNECTOR_X, e.z)), _to_screen(Vector2(City.CONNECTOR_X, City.CONNECTOR_Z_END)), road, road_w)
	var pts := PackedVector2Array()
	for p in _track_pts:
		pts.append(_to_screen(p))
	_canvas.draw_polyline(pts, Color(1, 0.4, 0.4), road_w)
	# Route
	if nav.has_target and nav.route.size() > 1:
		var rp := PackedVector2Array()
		for p in nav.route:
			rp.append(_to_screen(Vector2(p.x, p.z)))
		_canvas.draw_polyline(rp, Color(0.2, 1, 0.35), road_w + 3.0)
		_canvas.draw_circle(_to_screen(Vector2(nav.target.x, nav.target.z)), 10.0, Color(0.2, 1, 0.35))
	# Orte mit Namen
	var font := ThemeDB.fallback_font
	for m in markers:
		var mp: Vector3 = m.pos
		var sp := _to_screen(Vector2(mp.x, mp.z))
		_canvas.draw_circle(sp, 10.0, m.color)
		_canvas.draw_arc(sp, 10.0, 0, TAU, 20, Color(0, 0, 0, 0.7), 2.0)
		_canvas.draw_string_outline(font, sp + Vector2(14, 6), m.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0))
		_canvas.draw_string(font, sp + Vector2(14, 6), m.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))
	# Spieler
	if player:
		var pp := _to_screen(Vector2(player.global_position.x, player.global_position.z))
		var f3: Vector3 = player.global_basis.z
		var f := Vector2(f3.x, f3.z).normalized()
		var r := Vector2(-f.y, f.x)
		var tri := PackedVector2Array([pp + f * 14.0, pp - f * 8.0 + r * 8.0, pp - f * 8.0 - r * 8.0])
		_canvas.draw_colored_polygon(tri, Color(1, 0.9, 0.2))
	# Norden
	_canvas.draw_string_outline(font, Vector2(16, 34), "N (oben)", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 5, Color(0, 0, 0))
	_canvas.draw_string(font, Vector2(16, 34), "N (oben)", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
