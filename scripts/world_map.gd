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
var online: OnlinePlay
var markers: Array = []

const MARKER_PX := 30.0   ## Größe der Orts-Symbole auf der Karte
## x, z Bereich der Karte
static var WORLD: Rect2 = Rect2(Terrain.X0, Terrain.Z0, Terrain.X1 - Terrain.X0, Terrain.Z1 - Terrain.Z0) if Gfx.small_map \
	else OnlineMap.FLAT[Gfx.online].grow(90.0) if Gfx.online != "" \
	else (Rect2(-560, -560, 1120, 1120) if Gfx.track_only else Rect2(-800, -1120, 1600, 2020))

var _canvas: Control
var _hint: Label
var _stop: Button
var _track_pts: Array[Vector2] = []
var _previews: PreviewCache
var _sel_panel: PanelContainer
var _sel_img: TextureRect
var _sel_name: Label
var _sel_sub: Label
var _sel_pos := Vector3.ZERO
var _sel_radius := 14.0
var _has_sel := false

const KIND_TEXT := {
	"bank": "Bank: Sparkonto", "garage": "Tuning, Lack und Reparatur", "paint": "Lackiererei: neuer Lack bei Polizeijagd", "police": "Polizei",
	"casino": "Kasino", "fence": "Hehler: geklaute Autos verkaufen", "home": "Deine Garage",
	"dealer": "Autohaus: Neuwagen", "hotel": "Hotel", "office": "Bürogebäude",
	"parking": "Parkplatz", "park": "Park",
	"airport": "Flughafen: Jets und Hubschrauber", "hangar": "Dein Hangar: Boote behalten oder verkaufen", "harbor": "Hafen: Jetskis, Boote, Wasserflugzeuge",
}


func _ready() -> void:
	_opened_ms = Time.get_ticks_msec()
	layer = 6
	var n := 200
	for k in (n + 1 if Gfx.has_track else 0):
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
		b.pressed.connect(func(): zoom_smooth(_canvas.size * 0.5, f))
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
	_build_selection_panel()
	_update_hint()


func _build_selection_panel() -> void:
	_previews = PreviewCache.new()
	add_child(_previews)
	_sel_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.92)
	sb.border_color = Color(0.3, 0.9, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14)
	_sel_panel.add_theme_stylebox_override("panel", sb)
	_sel_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_sel_panel.offset_left = -330
	_sel_panel.offset_right = -30
	_sel_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sel_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_sel_panel.visible = false
	add_child(_sel_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_sel_panel.add_child(v)
	_sel_img = TextureRect.new()
	_sel_img.custom_minimum_size = Vector2(260, 150)
	_sel_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sel_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(_sel_img)
	_sel_name = Label.new()
	_sel_name.add_theme_font_size_override("font_size", 24)
	_sel_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sel_name)
	_sel_sub = Label.new()
	_sel_sub.add_theme_font_size_override("font_size", 16)
	_sel_sub.add_theme_color_override("font_color", Color(0.8, 0.82, 0.9))
	_sel_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sel_sub)


## Route zum gewählten Punkt sofort berechnen (kein extra Knopf)
func _start_route() -> void:
	if not _has_sel or nav == null:
		return
	nav.set_target(_sel_pos, _sel_name.text, _sel_radius)
	_has_sel = false
	_update_hint()


func _show_selection(name: String, kind: String, model: String, pos: Vector3, radius: float) -> void:
	_has_sel = true
	_sel_pos = pos
	_sel_radius = radius
	_sel_name.text = name
	_sel_sub.text = KIND_TEXT.get(kind, "")
	_sel_img.texture = _previews.get_preview(model, 2.2) if model != "" else null
	_sel_img.visible = model != ""
	_sel_panel.visible = true
	_canvas.queue_redraw()
	# Erst nach dem Loslassen des Fingers / der Maus (der Tipp ist dann vorbei)
	_start_route.call_deferred()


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
	# Ohne Route auch kein Banner zum Ziel
	if not nav.has_target and not _has_sel:
		_sel_panel.visible = false
	_canvas.queue_redraw()


var _zoom := 1.0
var _terrain_tex: ImageTexture
var _roads: Array = []
var boats: Boats
var fleet: AirFleet
var _center := WORLD.get_center()
var _centered := false
var _vel := Vector2.ZERO          ## Schwung beim Schieben (Pixel/s)
var _last_pos := Vector2.ZERO
var _last_move_ms := 0
var _pinch_mid := Vector2.ZERO
var _zoom_target := 1.0
var _zoom_anchor := Vector2.ZERO
var _opened_ms := 0
var _last_touch_ms := -100000
const OPEN_GRACE_MS := 450
var _touches := {}          ## Finger-Index -> Position
var _pinch_dist := 0.0
var _press_pos := Vector2.INF
var _press_time := 0
var _moved := false


## Symbol (siehe ActionIcon) für eine Gebäude- oder Ortsart
static func icon_kind(kind: String) -> String:
	match kind:
		"stunt":
			return "jump"
	return kind


func _scale() -> float:
	var s := _canvas.size
	# Die Karte füllt immer den ganzen Bereich: nichts außerhalb der Karte ist zu sehen
	return maxf(s.x / WORLD.size.x, s.y / WORLD.size.y) * _zoom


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
	# Nur bis zum Kartenrand verschieben
	var half := _canvas.size * 0.5 / _scale()
	for k in 2:
		var lo: float = WORLD.position[k] + half[k]
		var hi: float = WORLD.end[k] - half[k]
		_center[k] = clampf(_center[k], lo, hi) if lo <= hi else WORLD.get_center()[k]


func _pan(screen_delta: Vector2) -> void:
	var before := _center
	_center -= screen_delta / _scale()
	_clamp_center()
	# Am Rand: Schwung in diese Richtung beenden
	var want := before - screen_delta / _scale()
	if absf(_center.x - want.x) > 0.01:
		_vel.x = 0.0
	if absf(_center.y - want.y) > 0.01:
		_vel.y = 0.0
	_canvas.queue_redraw()


func _on_input(event: InputEvent) -> void:
	# Vom Finger nachgemachte Mausereignisse ignorieren (sonst doppelt)
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var now := Time.get_ticks_msec()
	# Der Tipp, der die Karte geöffnet hat, darf hier keinen Punkt wählen:
	# kurz nach dem Öffnen zählt nichts, und ein Tipp muss auf der Karte beginnen.
	if now - _opened_ms < OPEN_GRACE_MS:
		_press_pos = Vector2.INF
		_touches.clear()
		return
	# Browser schicken nach einem Fingertipp oft noch Maus-Klicks hinterher: ignorieren
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch_ms = now
	elif event is InputEventMouse and now - _last_touch_ms < 800:
		return
	# Mausrad: weich zoomen
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_smooth(event.position, 1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.25)
		return
	if event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)
		_zoom_target = _zoom
		return
	# Finger: einer schiebt (mit Schwung), zwei zoomen und schieben zugleich
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			_vel = Vector2.ZERO
			if _touches.size() == 1:
				_press_pos = event.position
				_press_time = now
				_last_pos = event.position
				_moved = false
			elif _touches.size() == 2:
				_moved = true
				_start_pinch()
		else:
			_touches.erase(event.index)
			if _touches.size() == 1:
				# Ein Finger bleibt: ab hier ohne Sprung weiterschieben
				_last_pos = _touches.values()[0]
				_vel = Vector2.ZERO
			elif _touches.is_empty():
				if not _moved and _press_pos != Vector2.INF and event.position.distance_to(_press_pos) < 14.0 and now - _press_time < 600:
					_tap(event.position)
				_release_fling(now)
				_press_pos = Vector2.INF
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var v: Array = _touches.values()
			var mid: Vector2 = (v[0] + v[1]) * 0.5
			var d: float = v[0].distance_to(v[1])
			if _pinch_dist > 1.0:
				zoom_at(mid, d / _pinch_dist)
				_zoom_target = _zoom
			_pan(mid - _pinch_mid)
			_pinch_dist = d
			_pinch_mid = mid
		else:
			_drag_to(event.position, now, 12.0)
		return
	# Maus: ziehen schiebt (mit Schwung), Klick wählt
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
			_press_time = now
			_last_pos = event.position
			_moved = false
			_vel = Vector2.ZERO
		else:
			if not _moved and _press_pos != Vector2.INF and event.position.distance_to(_press_pos) < 10.0 and now - _press_time < 600:
				_tap(event.position)
			_release_fling(now)
			_press_pos = Vector2.INF
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and _press_pos != Vector2.INF:
		_drag_to(event.position, now, 8.0)


## Zwei Finger liegen auf: Abstand und Mitte merken
func _start_pinch() -> void:
	var v: Array = _touches.values()
	_pinch_dist = v[0].distance_to(v[1])
	_pinch_mid = (v[0] + v[1]) * 0.5
	_vel = Vector2.ZERO


## Ein Finger / die Maus zieht. Erst ab einer kleinen Strecke wird geschoben,
## dann aber ohne Sprung (die ersten Pixel werden nachgeholt).
func _drag_to(pos: Vector2, now: int, threshold: float) -> void:
	if _press_pos == Vector2.INF:
		_last_pos = pos
		return
	if not _moved and pos.distance_to(_press_pos) > threshold:
		_moved = true
	if _moved:
		var d := pos - _last_pos
		_pan(d)
		# Geschwindigkeit für den Schwung nach dem Loslassen (geglättet)
		var dt := maxf((now - _last_move_ms) / 1000.0, 0.008)
		_vel = _vel.lerp(d / dt, 0.4) if now - _last_move_ms < 100 else d / dt
		_last_move_ms = now
	_last_pos = pos


## Loslassen: Karte gleitet mit Schwung weiter, wenn gerade noch bewegt wurde
func _release_fling(now: int) -> void:
	if not _moved or now - _last_move_ms > 80:
		_vel = Vector2.ZERO
	else:
		_vel = _vel.limit_length(4000.0)


## Weich zoomen (Knöpfe, Mausrad): Ziel setzen, _process nähert sich an
func zoom_smooth(screen_pos: Vector2, factor: float) -> void:
	_zoom_target = clampf(_zoom_target * factor, 1.0, 8.0)
	_zoom_anchor = screen_pos


func _process(delta: float) -> void:
	if _canvas == null:
		return
	# Schwung
	if _touches.is_empty() and _vel.length() > 15.0:
		_pan(_vel * delta)
		_vel *= exp(-4.5 * delta)
	elif _touches.is_empty():
		_vel = Vector2.ZERO
	# Weiches Zoomen
	if absf(_zoom_target - _zoom) > 0.0005:
		var k := 1.0 - exp(-14.0 * delta)
		zoom_at(_zoom_anchor, pow(_zoom_target / _zoom, k))
		if absf(_zoom_target - _zoom) < 0.002:
			zoom_at(_zoom_anchor, _zoom_target / _zoom)


func _tap(pos: Vector2) -> void:
	var w := _to_world(pos)
	if not WORLD.has_point(w):
		return
	var w3 := Vector3(w.x, 0, w.y)
	# Ort oder Gebäude angetippt? Banner mit Bild, und die Route startet sofort
	var best_d := 30.0 / _scale()
	var best_m := {}
	for m in markers:
		var mp: Vector3 = m.pos
		var d := Vector2(mp.x, mp.z).distance_to(w)
		if d < best_d:
			best_d = d
			best_m = m
	if not best_m.is_empty():
		var bld: Dictionary = city.building_near(best_m.pos, 8.0) if city else {}
		var model: String = bld.get("model", "")
		var kind: String = bld.get("kind", "")
		if best_m.name == "Rennstrecke":
			kind = ""
		_show_selection(best_m.name, kind, model, best_m.pos, 24.0)
		return
	if city:
		var b := city.building_near(w3, 4.0)
		if not b.is_empty():
			var rc: Vector2 = b.rect.get_center()
			var rad: float = maxf(b.rect.size.x, b.rect.size.y) * 0.5 + 12.0
			_show_selection(b.name, b.kind, b.get("model", ""), Vector3(rc.x, 0, rc.y), rad)
			return
	# Freie Stelle: Route zu genau diesem Punkt
	_show_selection("Gewählter Punkt", "", "", w3, Navigation.ARRIVE_DIST)


func _draw_map() -> void:
	# Beim Öffnen zeigt die Karte die Gegend um dich herum
	if not _centered and player != null:
		_centered = true
		var pp := Vector2(player.global_position.x, player.global_position.z)
		# Nur Rennstrecke: gleich die ganze Strecke im Bild
		_center = WORLD.get_center() if Gfx.track_only and Terrain.FLAT_TRACK.has_point(pp) else pp
	_clamp_center()
	var sc := _scale()
	var road_w := maxf(3.0, City.ROAD_W * sc * 0.6)
	var road := Color(0.66, 0.66, 0.67)     # Straßen: etwas heller als die Häuser
	var house := Color(0.45, 0.45, 0.46)
	# Wüste
	var tl := _to_screen(WORLD.position)
	_canvas.draw_rect(Rect2(tl, WORLD.size * sc), Terrain.MAP_SAND)
	if _terrain_tex == null:
		_terrain_tex = Terrain.overview_texture()
	_canvas.draw_texture_rect(_terrain_tex, Rect2(_to_screen(Vector2(Terrain.X0, Terrain.Z0)), Vector2(Terrain.X1 - Terrain.X0, Terrain.Z1 - Terrain.Z0) * sc), false)
	if crime != null and crime.wanted > 0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0.8, 0.05, 0.05, 0.28))
	if city:
		for bd in city.buildings:
			var col := house
			var poly := PackedVector2Array()
			for q in City.building_corners(bd):
				poly.append(_to_screen(q))
			_canvas.draw_colored_polygon(poly, col)
		# Kleine Symbole auf allen übrigen Gebäuden, sobald weit genug hineingezoomt ist
		for bd in city.buildings:
			if bd.get("on_map", false):
				continue
			var px: float = minf(bd.rect.size.x, bd.rect.size.y) * sc * 0.8
			if px < 13.0:
				continue
			var bc: Vector2 = _to_screen(bd.rect.get_center())
			if not Rect2(Vector2.ZERO, _canvas.size).grow(20.0).has_point(bc):
				continue
			ActionIcon.paint(_canvas, bc, minf(px, 30.0), icon_kind(bd.kind), Color(0.62, 0.64, 0.7))
		if _roads.is_empty():
			_roads = city.road_lines()
		for line: PackedVector2Array in _roads:
			var sp := PackedVector2Array()
			for q in line:
				sp.append(_to_screen(q))
			if sp.size() >= 2:
				_canvas.draw_polyline(sp, road, road_w)
	var pts := PackedVector2Array()
	for p in _track_pts:
		pts.append(_to_screen(p))
	if pts.size() >= 2:
		_canvas.draw_polyline(pts, road, road_w)
	# Route
	if nav.has_target and nav.route.size() > 1:
		var rp := PackedVector2Array()
		for p in nav.route:
			rp.append(_to_screen(Vector2(p.x, p.z)))
		_canvas.draw_polyline(rp, Color(0.2, 1, 0.35), road_w + 3.0)
		_canvas.draw_circle(_to_screen(Vector2(nav.target.x, nav.target.z)), 10.0, Color(0.2, 1, 0.35))
	if _has_sel:
		var sp0 := _to_screen(Vector2(_sel_pos.x, _sel_pos.z))
		_canvas.draw_circle(sp0, 9.0, Color(1, 0.85, 0.2))
		_canvas.draw_arc(sp0, 14.0, 0, TAU, 24, Color(1, 1, 1), 3.0)
	if boats:
		for b in boats.list:
			if is_instance_valid(b) and not b.kind in ["civil", "police"]:
				var bp := _to_screen(Vector2(b.global_position.x, b.global_position.z))
				_canvas.draw_rect(Rect2(bp - Vector2(6, 6), Vector2(12, 12)), Color(1.0, 0.7, 0.25) if b.owner_state != "" else Color(0.4, 0.9, 1.0))
				_canvas.draw_rect(Rect2(bp - Vector2(6, 6), Vector2(12, 12)), Color(0, 0, 0, 0.7), false, 2.0)
	if fleet and _zoom > 1.8:
		for a in fleet.list:
			if a.is_player:
				continue
			ActionIcon.paint(_canvas, _to_screen(Vector2(a.global_position.x, a.global_position.z)), 20.0, "heli" if a.is_heli() else "airport", Color(0.45, 0.8, 1.0))
	# Orte mit Namen
	var font := ThemeDB.fallback_font
	for m in markers:
		var mp: Vector3 = m.pos
		var sp := _to_screen(Vector2(mp.x, mp.z))
		_canvas.draw_circle(sp, MARKER_PX * 0.5 + 1.5, Color(0, 0, 0, 0.55))
		ActionIcon.paint(_canvas, sp, MARKER_PX, icon_kind(m.get("kind", "")), m.color)
		if _has_sel and mp.distance_to(_sel_pos) < 12.0:
			_canvas.draw_arc(sp, MARKER_PX * 0.5 + 5.0, 0, TAU, 32, Color(1, 1, 1), 3.0)
	if online:
		for r: RemotePlayer in online.remotes.values():
			if r.mode == RemotePlayer.Mode.HIDDEN:
				continue
			var rp2 := _to_screen(Vector2(r.global_position.x, r.global_position.z))
			_canvas.draw_circle(rp2, 7.0, r.color)
			_canvas.draw_arc(rp2, 7.0, 0, TAU, 20, Color(0, 0, 0, 0.7), 2.0, true)
			var who := str(r.info.get("n", ""))
			_canvas.draw_string_outline(font, rp2 + Vector2(12, 6), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0, 0, 0))
			_canvas.draw_string(font, rp2 + Vector2(12, 6), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, r.color.lightened(0.4))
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
