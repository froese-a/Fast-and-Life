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
## Orte: [{pos, color, name}]
var markers: Array = []

var meters := 260.0      # Sichtweite: Radius in Metern
var _track_pts: Array[Vector2] = []
var _roads: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if track:
		var n := 160
		for k in n + 1:
			var p: Vector3 = track.sample(track.length * k / n).pos
			_track_pts.append(Vector2(p.x, p.z))


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		open_map.emit()
		accept_event()


func _process(_delta: float) -> void:
	queue_redraw()


func _radius() -> float:
	return minf(size.x, size.y) * 0.5


## Weltpunkt (x, z) auf die Karte (relativ zum Mittelpunkt, ungeschnitten)
func _to_map(w: Vector2) -> Vector2:
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var f3: Vector3 = player.global_basis.z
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
		draw_line(c + seg[0], c + seg[1], col, w)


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
	# Seen und Flüsse
	var pc := Vector2(player.global_position.x, player.global_position.z)
	var wcol := Color(0.2, 0.5, 0.75, 0.75)
	for wc in Terrain.water_cells(pc, meters * 1.1):
		var q0 := _to_map(wc)
		var q1 := _to_map(wc + Vector2(Terrain.STEP, 0))
		var q2 := _to_map(wc + Vector2(Terrain.STEP, Terrain.STEP))
		var q3 := _to_map(wc + Vector2(0, Terrain.STEP))
		if q0.length() > rad - 4.0 or q2.length() > rad - 4.0 or q1.length() > rad - 4.0 or q3.length() > rad - 4.0:
			continue
		draw_colored_polygon(PackedVector2Array([c + q0, c + q1, c + q2, c + q3]), wcol)
	if boats:
		for b in boats.list:
			if is_instance_valid(b) and b.kind != "civil":
				var bm := _to_map(Vector2(b.global_position.x, b.global_position.z))
				if bm.length() < rad - 8.0:
					var bc := Color(0.4, 0.9, 1.0) if b.kind != "police" else Color(1.0, 0.35, 0.35)
					draw_rect(Rect2(c + bm - Vector2(4, 4), Vector2(8, 8)), bc)
					draw_rect(Rect2(c + bm - Vector2(4, 4), Vector2(8, 8)), Color(0, 0, 0, 0.7), false, 1.5)
	if fleet:
		for a in fleet.list:
			var am := _to_map(Vector2(a.global_position.x, a.global_position.z))
			if am.length() < rad - 10.0 and not a.is_player:
				ActionIcon.paint(self, c + am, 18.0, "heli" if a.is_heli() else "airport", Color(0.45, 0.8, 1.0))
	var road := Color(0.8, 0.8, 0.82, 0.9)
	var rw := 3.0
	if city:
		# Gebäude als kleine Flächen in ihrer Neonfarbe
		var pv := Vector2(player.global_position.x, player.global_position.z)
		var reach := meters + 40.0
		for b in city.buildings:
			var bc: Vector2 = b.rect.get_center()
			if absf(bc.x - pv.x) > reach or absf(bc.y - pv.y) > reach:
				continue
			var poly := PackedVector2Array()
			var inside := true
			for q in City.building_corners(b):
				var m := _to_map(q)
				if m.length() > rad - 3.0:
					inside = false
					break
				poly.append(c + m)
			if inside:
				var col: Color = b.color
				col.a = 0.55
				draw_colored_polygon(poly, col)
		if _roads.is_empty():
			_roads = city.road_lines()
		for line: PackedVector2Array in _roads:
			if line.is_empty():
				continue
			var near := false
			for k in range(0, line.size(), 4):
				if absf(line[k].x - pv.x) < reach and absf(line[k].y - pv.y) < reach:
					near = true
					break
			if not near:
				continue
			for k in range(1, line.size()):
				_line(c, line[k - 1], line[k], road, rw)
	for k in range(1, _track_pts.size()):
		_line(c, _track_pts[k - 1], _track_pts[k], Color(1, 0.4, 0.4, 0.95), rw)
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
		_edge_icon(c, Vector2(mp.x, mp.z), WorldMap.icon_kind(m.get("kind", "")), m.color, 18.0)
	# Gegner im Rennen als rote Punkte
	if race and race.is_active():
		for r in race.racers:
			if r.car != player and is_instance_valid(r.car):
				var gp: Vector3 = r.car.global_position
				_edge_dot(c, Vector2(gp.x, gp.z), Color(1, 0.15, 0.15), 5.0)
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
	draw_arc(c, rr, 0.0, TAU, 64, Color(0, 0, 0, 0.55), 6.0, true)
	var ch := clampf(car_health, 0.0, 1.0)
	var ph := clampf(person_health, 0.0, 1.0)
	var gap := 0.06
	if ch > 0.005:
		draw_arc(c, rr, PI / 2.0 + gap, PI / 2.0 + gap + (PI - 2.0 * gap) * ch, 32, Color(0.25, 0.95, 0.4), 6.0, true)
	if ph > 0.005:
		draw_arc(c, rr, PI / 2.0 - gap, PI / 2.0 - gap - (PI - 2.0 * gap) * ph, 32, Color(1.0, 0.3, 0.35), 6.0, true)
	# Spieler: Pfeil in der Mitte, zeigt immer nach oben
	var tri := PackedVector2Array([c + Vector2(0, -10), c + Vector2(7, 7), c + Vector2(-7, 7)])
	draw_colored_polygon(tri, Color(1, 0.9, 0.2))
	# Norden am Rand
	var n := _to_map(Vector2(player.global_position.x, player.global_position.z - 1000.0))
	var np := c + n.normalized() * (rad - 10.0)
	draw_circle(np, 9.0, Color(0, 0, 0, 0.7))
	draw_string(ThemeDB.fallback_font, np + Vector2(-5, 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
	draw_arc(c, rad, 0, TAU, 64, Color(1, 1, 1, 0.55), 2.0, true)


## Symbol zeichnen; liegt es außerhalb, kommt es an den Rand (zeigt die Richtung)
func _edge_icon(c: Vector2, w: Vector2, kind: String, col: Color, px: float) -> void:
	if not w.is_finite():
		return
	var m := _to_map(w)
	var rad := _radius() - px * 0.5 - 2.0
	if m.length() > rad:
		m = m.normalized() * rad
	ActionIcon.paint(self, c + m, px, kind, col)


## Punkt zeichnen; liegt er außerhalb, wird er an den Rand gesetzt (zeigt die Richtung)
func _edge_dot(c: Vector2, w: Vector2, col: Color, r: float) -> void:
	if not w.is_finite():
		return
	var m := _to_map(w)
	var rad := _radius() - r - 2.0
	if m.length() > rad:
		m = m.normalized() * rad
	draw_circle(c + m, r, col)
	draw_arc(c + m, r, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.5)
