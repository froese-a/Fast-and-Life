class_name Minimap
extends Control
## Runde Minikarte: dreht sich mit dem Auto (Fahrtrichtung zeigt nach oben).
## Zeigt Straßen, Gebäude, Orte (Rennen, Autohaus, ...), die grüne Navi-Route
## und im Rennen die Gegner als rote Punkte. Antippen öffnet die große Karte.

signal open_map

var track: Track
var city: City
var player: Node3D
var car_health := 1.0       ## 0..1, linke Ringhälfte
var person_health := 1.0    ## 0..1, rechte Ringhälfte
var nav: Navigation
var race: Race
var crime: Crime
var boats: Boats
var fleet: AirFleet
var nitros: Nitros
var online: OnlinePlay
## Orte: [{pos, color, name}]
var markers: Array = []

var meters := 260.0      # Sichtweite: Radius in Metern
var _track_pts: Array[Vector2] = []
var _map_layer: Control      ## Straßen, Gebäude, Wasser (ein fertiges Mesh)
var _map_mesh: ArrayMesh
var _map_mat: ShaderMaterial
var _top: Control            ## Route, Symbole, Ring, Pfeil


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if track and Gfx.has_track:
		var n := 160
		for k in n + 1:
			var p: Vector3 = track.sample(track.length * k / n).pos
			_track_pts.append(Vector2(p.x, p.z))
	_map_layer = _layer()
	_map_layer.draw.connect(func():
		if _map_mesh:
			_map_layer.draw_mesh(_map_mesh, null))
	_map_mat = ShaderMaterial.new()
	_map_mat.shader = load("res://scripts/minimap_map.gdshader")
	_map_layer.material = _map_mat
	_top = _layer()
	_top.draw.connect(_draw_top)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		open_map.emit()
		accept_event()


## Alle Orts-Symbole liegen fertig gemalt in einem Bild. Jedes Symbol besteht aus vielen
## Einzelteilen; jedes Bild neu gemalt wären das über 400 Zeichenaufrufe.
const ICON_PX := 54
const CRAFT_ICONS := [{"kind": "airport", "color": Color(0.45, 0.8, 1.0)}, {"kind": "heli", "color": Color(0.45, 0.8, 1.0)}]
var _icon_vp: SubViewport
var _icon_canvas: Control
var _icon_index := {}      ## "Symbol|Farbe" -> Platz im Bild


func _icon_key(m: Dictionary) -> String:
	return "%s|%s" % [WorldMap.icon_kind(m.get("kind", "")), (m.color as Color).to_html()]


func _update_icons() -> void:
	var added := false
	for m in markers + CRAFT_ICONS:
		var key := _icon_key(m)
		if not _icon_index.has(key):
			_icon_index[key] = _icon_index.size()
			added = true
	if not added:
		return
	if _icon_vp == null:
		_icon_vp = SubViewport.new()
		_icon_vp.transparent_bg = true
		_icon_vp.disable_3d = true
		add_child(_icon_vp)
		_icon_canvas = Control.new()
		_icon_canvas.draw.connect(func():
			for key: String in _icon_index:
				var part := key.split("|")
				var pos := Vector2((_icon_index[key] + 0.5) * ICON_PX, ICON_PX * 0.5)
				ActionIcon.paint(_icon_canvas, pos, ICON_PX - 4.0, part[0], Color.html(part[1])))
		_icon_vp.add_child(_icon_canvas)
	_icon_vp.size = Vector2i(_icon_index.size() * ICON_PX, ICON_PX)
	_icon_canvas.queue_redraw()
	_icon_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _layer() -> Control:
	var l := Control.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	queue_redraw()
	_top.queue_redraw()
	_update_map_layer()
	_update_icons()


func _update_map_layer() -> void:
	if player == null or not player.global_position.is_finite():
		return
	if _map_mesh == null:
		_build_map_mesh()
		_map_layer.queue_redraw()
		# Die Punkte werden erst im Shader an ihren Platz geschoben: nicht nach der Lage im Mesh ausblenden
		RenderingServer.canvas_item_set_custom_rect(_map_layer.get_canvas_item(), true, Rect2(Vector2.ZERO, size))
	var f3: Vector3 = Car.heading_of(player)
	var f := Vector2(f3.x, f3.z).normalized()
	_map_mat.set_shader_parameter("player", Vector2(player.global_position.x, player.global_position.z))
	_map_mat.set_shader_parameter("ahead", f)
	_map_mat.set_shader_parameter("right", Vector2(-f.y, f.x))
	_map_mat.set_shader_parameter("px_per_m", _radius() / meters)
	_map_mat.set_shader_parameter("center", size * 0.5)
	_map_mat.set_shader_parameter("radius", _radius() - 2.0)


## Wasser, Gebäude, Straßen und Rennstrecke einmal als Mesh bauen
func _build_map_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := Terrain.STEP
	for w in Terrain.water_cells(Vector2.ZERO, 5000.0):
		_quad(st, [w, w + Vector2(s, 0), w + Vector2(s, s), w + Vector2(0, s)], Color(0.2, 0.5, 0.75, 0.75))
	if city:
		for b in city.buildings:
			var col: Color = b.color
			col.a = 0.55
			_quad(st, City.building_corners(b), col)
		for line: PackedVector2Array in city.road_lines():
			_strip(st, line, Color(0.8, 0.8, 0.82, 0.9))
	_strip(st, PackedVector2Array(_track_pts), Color(1, 0.4, 0.4, 0.95))
	_map_mesh = st.commit()


func _quad(st: SurfaceTool, q: Array, col: Color, uv: Array = []) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_uv(uv[i] if not uv.is_empty() else Vector2.ZERO)
		st.add_vertex(Vector3(q[i].x, q[i].y, 0))


## Linie mit fester Breite in Pixeln (Breite steckt in UV, siehe Shader)
func _strip(st: SurfaceTool, line: PackedVector2Array, col: Color, width := 3.0) -> void:
	for k in range(1, line.size()):
		var a := line[k - 1]
		var b := line[k]
		var n := (b - a).normalized().orthogonal() * width * 0.5
		_quad(st, [a, b, b, a], col, [n, n, -n, -n])


func _radius() -> float:
	return minf(size.x, size.y) * 0.5


## Weltpunkt (x, z) auf die Karte (relativ zum Mittelpunkt, ungeschnitten)
func _to_map(w: Vector2) -> Vector2:
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var f3: Vector3 = Car.heading_of(player)
	var f := Vector2(f3.x, f3.z).normalized()
	var r := Vector2(-f.y, f.x)
	var rel := w - pp
	var s := _radius() / meters
	return Vector2(rel.dot(r), -rel.dot(f)) * s


## Strecke a-b auf den Kreis zuschneiden. Leer = ganz außerhalb.
func _clip(a: Vector2, b: Vector2, rad: float) -> Array:
	if a.length() <= rad and b.length() <= rad:
		return [a, b]
	var d := b - a
	var qa := d.dot(d)
	if qa < 0.0001:
		return []
	var qb := 2.0 * a.dot(d)
	var qc := a.dot(a) - rad * rad
	var disc := qb * qb - 4.0 * qa * qc
	if disc <= 0.0:
		return []
	var sq := sqrt(disc)
	var t1 := clampf((-qb - sq) / (2.0 * qa), 0.0, 1.0)
	var t2 := clampf((-qb + sq) / (2.0 * qa), 0.0, 1.0)
	if t2 <= t1:
		return []
	return [a + d * t1, a + d * t2]


func _line(c: Vector2, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var seg := _clip(_to_map(a), _to_map(b), _radius() - 2.0)
	if seg.size() == 2:
		_top.draw_line(c + seg[0], c + seg[1], col, w)


func _draw() -> void:
	if player == null:
		return
	if not player.global_position.is_finite():
		return
	var rad := _radius()
	var c := size * 0.5
	var bg := Color(0.04, 0.05, 0.08, 0.72)
	if crime and crime.wanted > 0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
		bg = Color(0.32 + 0.1 * pulse, 0.03, 0.04, 0.78)
	draw_circle(c, rad, bg)


## Alles über dem festen Kartenbild: Boote, Route, Symbole, Lebensring, Pfeil
func _draw_top() -> void:
	if player == null or not player.global_position.is_finite():
		return
	var rad := _radius()
	var c := size * 0.5
	if boats:
		for b in boats.list:
			if is_instance_valid(b) and b.kind != "civil":
				var bm := _to_map(Vector2(b.global_position.x, b.global_position.z))
				if bm.length() < rad - 8.0:
					var bc := (Color(1.0, 0.7, 0.25) if b.owner_state != "" else Color(0.4, 0.9, 1.0)) if b.kind != "police" else Color(1.0, 0.35, 0.35)
					_top.draw_rect(Rect2(c + bm - Vector2(4, 4), Vector2(8, 8)), bc)
					_top.draw_rect(Rect2(c + bm - Vector2(4, 4), Vector2(8, 8)), Color(0, 0, 0, 0.7), false, 1.5)
	if fleet:
		for a in fleet.list:
			var am := Vector2(a.global_position.x, a.global_position.z)
			if not a.is_player and _to_map(am).length() < rad - 10.0:
				_edge_icon(c, am, _icon_key(CRAFT_ICONS[1 if a.is_heli() else 0]), 18.0)
	# Nitro-Flaschen in der Nähe: kleine blaue Punkte (nur im Auto, zu Fuß nützen sie nichts)
	if nitros and player is Car:
		for b in nitros.bottles:
			var nm := _to_map(Vector2(b.pos.x, b.pos.z))
			if b.wait <= 0.0 and nm.length() < rad - 8.0:
				_top.draw_circle(c + nm, 4.5, Color(0, 0, 0, 0.7))
				_top.draw_circle(c + nm, 3.5, Color(0.3, 0.75, 1.0))
	# Navi-Route
	if nav and nav.has_target and nav.route.size() > 1:
		for k in range(1, nav.route.size()):
			var p0 := nav.route[k - 1]
			var p1 := nav.route[k]
			_line(c, Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Color(0.2, 1, 0.35), 5.0)
		_edge_dot(c, Vector2(nav.target.x, nav.target.z), Color(0.2, 1, 0.35), 6.0)
	# Orte
	for m in markers:
		var mp: Vector3 = m.pos
		_edge_icon(c, Vector2(mp.x, mp.z), _icon_key(m), 18.0)
	# Nächster Checkpoint im Rennen
	if race and race.gates and race.gates.visible:
		var cp := race.gates.next_pos()
		_edge_dot(c, Vector2(cp.x, cp.z), race.gates.next_color(), 6.0)
	# Gegner im Rennen als rote Punkte
	if race and race.is_active():
		for r in race.racers:
			if r.car != player and is_instance_valid(r.car):
				var gp: Vector3 = r.car.global_position
				_edge_dot(c, Vector2(gp.x, gp.z), Color(1, 0.15, 0.15), 5.0)
	if online:
		for r: RemotePlayer in online.remotes.values():
			if r.mode != RemotePlayer.Mode.HIDDEN:
				_edge_dot(c, Vector2(r.global_position.x, r.global_position.z), r.color, 5.0)
	# Streifenwagen blinken rot/blau
	if crime and crime.wanted > 0:
		var blue := fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0
		for cop in crime.cops:
			if is_instance_valid(cop):
				var cpos: Vector3 = cop.global_position
				_edge_dot(c, Vector2(cpos.x, cpos.z), Color(0.2, 0.4, 1) if blue else Color(1, 0.2, 0.2), 5.0)
	# Leben: Ring um die Karte. Linke Hälfte = Auto (grün), rechte Hälfte = Figur (rot).
	# Beide füllen sich von unten nach oben und werden mit Schaden leerer.
	var rr := rad - 3.0
	_top.draw_arc(c, rr, 0.0, TAU, 64, Color(0, 0, 0, 0.55), 6.0, true)
	var ch := clampf(car_health, 0.0, 1.0)
	var ph := clampf(person_health, 0.0, 1.0)
	var gap := 0.06
	if ch > 0.005:
		_top.draw_arc(c, rr, PI / 2.0 + gap, PI / 2.0 + gap + (PI - 2.0 * gap) * ch, 32, Color(0.25, 0.95, 0.4), 6.0, true)
	if ph > 0.005:
		_top.draw_arc(c, rr, PI / 2.0 - gap, PI / 2.0 - gap - (PI - 2.0 * gap) * ph, 32, Color(1.0, 0.3, 0.35), 6.0, true)
	# Spieler: Pfeil in der Mitte, zeigt immer nach oben
	var tri := PackedVector2Array([c + Vector2(0, -10), c + Vector2(7, 7), c + Vector2(-7, 7)])
	_top.draw_colored_polygon(tri, Color(1, 0.9, 0.2))
	# Norden am Rand
	var n := _to_map(Vector2(player.global_position.x, player.global_position.z - 1000.0))
	var np := c + n.normalized() * (rad - 10.0)
	_top.draw_circle(np, 9.0, Color(0, 0, 0, 0.7))
	_top.draw_string(ThemeDB.fallback_font, np + Vector2(-5, 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
	_top.draw_arc(c, rad, 0, TAU, 64, Color(1, 1, 1, 0.55), 2.0, true)


## Symbol zeichnen; liegt es außerhalb, kommt es an den Rand (zeigt die Richtung)
func _edge_icon(c: Vector2, w: Vector2, key: String, px: float) -> void:
	if not w.is_finite() or not _icon_index.has(key):
		return
	var m := _to_map(w)
	var rad := _radius() - px * 0.5 - 2.0
	if m.length() > rad:
		m = m.normalized() * rad
	var full := px * ICON_PX / (ICON_PX - 4.0)
	_top.draw_texture_rect_region(_icon_vp.get_texture(), Rect2(c + m - Vector2(full, full) * 0.5, Vector2(full, full)),
		Rect2(_icon_index[key] * ICON_PX, 0, ICON_PX, ICON_PX))


## Punkt zeichnen; liegt er außerhalb, wird er an den Rand gesetzt (zeigt die Richtung)
func _edge_dot(c: Vector2, w: Vector2, col: Color, r: float) -> void:
	if not w.is_finite():
		return
	var m := _to_map(w)
	var rad := _radius() - r - 2.0
	if m.length() > rad:
		m = m.normalized() * rad
	_top.draw_circle(c + m, r, col)
	_top.draw_arc(c + m, r, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.5)
