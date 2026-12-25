class_name OnlineMap
extends RacePark
## Die drei Karten zum Online-Spielen (Gfx.site). Den Stuntpark gibt es auch allein (Gfx.online leer):
## - "rennbahn": eigene, längere Rennstrecke mit Boxengasse und Tribünen
## - "stunt": großer Platz mit Rampen, vor jeder Rampe mindestens 150 m Anlauf
## - "stadt": kleine Stadt mit eigenem Straßennetz, Autohaus und Läden
## Verkehr, Fußgänger und Polizei gibt es hier nicht: Die wären bei jedem Spieler woanders.

const FLAT := {
	"rennbahn": Rect2(-370, -270, 740, 610),
	"stunt": Rect2(-330, -260, 660, 700),
	"stadt": Rect2(-330, -990, 460, 430),
}
const TOWN := Rect2(-315, -975, 430, 400)            ## Straßen und Häuser der kleinen Stadt
const TOWN_C := Vector2(-100, -775)
const WORLD := Rect2(-650, -1330, 1100, 1110)        ## Gelände der kleinen Stadt
const TOWN_PLACES := [
	["home", "Deine Garage", "home"],
	["garage", "Turbo Garage (Tuning)", "garage"],
	["casino", "Golden Dune Casino", "casino"],
	["clothes", "Neon Threads (Kleiderladen)", "clothes"],
	["bank", "Vegas Bank (Sparkonto)", "bank"],
]

## Rennbahn
const ONLINE_PIT := Rect2(-90, -244, 170, 50)
const ONLINE_FRONT := -221.0
const ONLINE_STANDS := [Rect2(-60, -160, 80, 14), Rect2(50, -160, 80, 14)]

## Stuntpark: asphaltierter Platz, die Bahnen laufen in x-Richtung
const FIELD := Rect2(-320, -205, 640, 635)
const STUNT_FRONT := -222.0
const LANE_GAP := 46.0
const LANE_Z0 := -160.0         ## Mitte der ersten Bahn
## Je Bahn: Rampen [Beginn x, Richtung, Länge, Breite, Höhe]
const JUMPS := [
	[[-90.0, 1.0, 9.0, 8.0, 1.6], [0.0, 1.0, 9.0, 8.0, 1.6], [90.0, 1.0, 9.0, 8.0, 1.6]],
	[[20.0, -1.0, 14.0, 9.0, 3.0]],
	[[-40.0, 1.0, 20.0, 10.0, 4.6]],
	[[60.0, -1.0, 28.0, 12.0, 6.6]],
	[[-90.0, 1.0, 40.0, 14.0, 9.5]],
	[[60.0, -1.0, 24.0, 12.0, 5.6]],
	[[-60.0, 1.0, 16.0, 10.0, 4.4]],
	[[10.0, -1.0, 12.0, 9.0, 2.4]],
]
## Tafelberg auf der siebten Bahn: Auffahrt, Plateau, Abfahrt
const TABLE_LANE := 6
const TABLE_LEN := 22.0
## Neunte Bahn: der Looping (Mitte x), Einfahrt von links oder rechts
const LOOP_X := 60.0
const LOOP_Z := LANE_Z0 + 8 * LANE_GAP
## Halfpipe neben den Bahnen: Rinne in x-Richtung, an den Enden offen
const PIPE_Z := 305.0
const PIPE_HALF_LEN := 60.0
const PIPE_FLOOR := 12.0        ## halbe Breite des flachen Bodens
const PIPE_R := 14.0            ## Radius der Wände
const PIPE_LIP := 0.96          ## Winkel an der Kante (rad, 55 Grad)
const PIPE_DECK := 13.0         ## Plattform oben
const PIPE_SLOPE := 23.0        ## Schräge hinter der Plattform bis zum Boden
const PIPE_SIDE := PIPE_FLOOR + 11.47 + PIPE_DECK + PIPE_SLOPE   ## halbe Breite von allem
## Gebogene Salto-Rampen an beiden Enden der Rinne: Abstand von der Mitte, Radius, Winkel, Breite
const KICK_X := 92.0
const KICK_R := 40.0
const KICK_LIP := 0.5
const KICK_W := 11.0


func _ready() -> void:
	_rng.seed = 2027
	Terrain.PARKS = []
	Terrain.BUILT = []
	_body = StaticBody3D.new()
	add_child(_body)
	match Gfx.site:
		"rennbahn":
			_build_race_site()
		"stunt":
			_build_stunt_site()
		"stadt":
			_build_town()


func _process(delta: float) -> void:
	if Gfx.site == "stadt":
		_phase_time += delta
		if _phase_time >= PHASE_TIMES[light_phase]:
			_phase_time = 0.0
			light_phase = (light_phase + 1) % 4
			_update_light_visuals()
		_update_fallen_lights(delta)


## Felsen und Kakteen bleiben hier weg
static func is_built(p: Vector2, margin := 0.0) -> bool:
	match Gfx.site:
		"rennbahn":
			return ONLINE_PIT.grow(margin).has_point(p) or ONLINE_STANDS.any(func(s: Rect2): return s.grow(margin).has_point(p))
		"stunt":
			return FLAT.stunt.grow(margin).has_point(p)
	return TOWN.grow(margin).has_point(p)


func is_on_road(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	match Gfx.site:
		"rennbahn":
			return ONLINE_PIT.has_point(v)
		"stunt":
			return FLAT.stunt.has_point(v)
	return TOWN.has_point(v)


func nearest_road_pose(p: Vector3) -> Dictionary:
	var here := Vector3(p.x, 0, p.z)
	match Gfx.site:
		"rennbahn":
			if ONLINE_PIT.has_point(Vector2(p.x, p.z)):
				var q := Vector3(clampf(p.x, ONLINE_PIT.position.x + 8.0, ONLINE_PIT.end.x - 8.0), 0, ONLINE_FRONT + 10.0)
				return {"pos": q, "dir": Vector3.RIGHT, "d": here.distance_to(q)}
			var t := track.sample(track.offset_of(p))
			t["d"] = here.distance_to(t.pos)
			return t
		"stunt":
			if p.z > LOOP_Z + LANE_GAP * 0.75:
				# Bei der Halfpipe: unten in die Rinne, zur Mitte schauend
				var h := Vector3(clampf(p.x, -PIPE_HALF_LEN, PIPE_HALF_LEN), 0, PIPE_Z)
				return {"pos": h, "dir": Vector3.RIGHT if h.x < 0.0 else Vector3.LEFT, "d": here.distance_to(h)}
			# Zwischen zwei Bahnen steht nie eine Rampe
			var k := clampi(roundi((p.z - LANE_Z0) / LANE_GAP + 0.5), 0, JUMPS.size() + 1)
			var q := Vector3(clampf(p.x, FIELD.position.x + 15.0, FIELD.end.x - 15.0), 0, LANE_Z0 + (k - 0.5) * LANE_GAP)
			return {"pos": q, "dir": Vector3.RIGHT if q.x < 0.0 else Vector3.LEFT, "d": here.distance_to(q)}
	# Kleine Stadt: nächste Fahrspur wie in der großen
	var n := _nearest_all(Vector2(p.x, p.z))
	var e: Dictionary = edges[n[1]]
	var cum: PackedFloat32Array = e.cum
	var s := clampf(lerpf(cum[n[2]], cum[n[2] + 1], n[3]), 3.0, e.len - 3.0)
	var ps := pose_at(n[1], s)
	var pa: Vector3 = ps.pos + ps.right * LANE
	var pb: Vector3 = ps.pos - ps.right * LANE
	if pa.distance_to(here) <= pb.distance_to(here):
		return {"pos": pa, "dir": ps.dir, "d": pa.distance_to(here)}
	return {"pos": pb, "dir": -ps.dir, "d": pb.distance_to(here)}


func random_road_point(rng: RandomNumberGenerator) -> Vector3:
	match Gfx.site:
		"rennbahn":
			return track.sample(rng.randf() * track.length).pos
		"stunt":
			return nearest_road_pose(Vector3(rng.randf_range(FIELD.position.x, FIELD.end.x), 0, rng.randf_range(FIELD.position.y, FIELD.end.y))).pos
	return nearest_road_pose(Vector3(rng.randf_range(TOWN.position.x, TOWN.end.x), 0, rng.randf_range(TOWN.position.y, TOWN.end.y))).pos


## Startplatz: jeder der acht Spieler steht woanders
func spawn_pose(slot := 0) -> Dictionary:
	match Gfx.site:
		"rennbahn":
			return {"pos": Vector3(-30.0 + slot * 9.0, 0, ONLINE_FRONT + 13.0), "dir": Vector3.RIGHT}
		"stunt":
			return {"pos": Vector3(-28.0 + slot * 8.0, 0, STUNT_FRONT + 21.0), "dir": Vector3.BACK}
	var home := Vector3.ZERO
	for b in buildings:
		if b.kind == "home":
			home = Vector3(b.rect.get_center().x, 0, b.rect.get_center().y)
	var pose := nearest_road_pose(home)
	var n := _nearest_all(Vector2(pose.pos.x, pose.pos.z))
	var e: Dictionary = edges[n[1]]
	# Hintereinander auf derselben Straße, vier je Fahrtrichtung
	var s := clampf(e.cum[n[2]], 30.0, maxf(e.len - 30.0, 30.0)) + (slot / 2 - 1.5) * 9.0
	var ps := pose_at(n[1], s)
	var side := 1.0 if slot % 2 == 0 else -1.0
	return {"pos": ps.pos + ps.right * LANE * side, "dir": ps.dir * side}


# ---------------------------------------------------------------- Rennbahn

func _build_race_site() -> void:
	for k in 24:
		_add_node(track.sample(track.length * k / 24.0).pos)
	var sb := SiteBuilder.new()
	# Boden der Boxengasse: folgt außen dem Rand der Strecke
	var asphalt := Color(0.34, 0.34, 0.36)
	var prev := []
	var x := ONLINE_PIT.position.x
	while x <= ONLINE_PIT.end.x:
		var s := track.sample(track.offset_of(Vector3(x, 0, -180)))
		var left: Vector3 = Vector3.UP.cross(s.dir).normalized()
		var edge: Vector3 = s.pos + left * (Track.ROAD_WIDTH * 0.5 + Track.CURB_WIDTH)
		var cur := [Vector3(edge.x, 0.03, edge.z), Vector3(edge.x, 0.03, ONLINE_PIT.position.y)]
		if not prev.is_empty():
			sb._quad(sb._floor, prev[0], cur[0], cur[1], prev[1], Vector3.UP, asphalt)
		prev = cur
		x += 2.5
	sb.floor_rect(Rect2(ONLINE_PIT.position.x + 8, ONLINE_FRONT + 5.0, ONLINE_PIT.size.x - 16, 0.3), 0.045, Color(0.95, 0.95, 0.9))
	_build_box(sb, "Deine Garage", "home", -50.0, Color(1.0, 0.8, 0.3), ONLINE_FRONT)
	_build_box(sb, "Turbo Garage (Tuning)", "garage", 52.0, Color(1.0, 0.45, 0.2), ONLINE_FRONT)
	_build_bank(sb, 1.0, ONLINE_FRONT)
	for st: Rect2 in ONLINE_STANDS:
		_build_stand(sb, st)
	sb.commit(self)


# ---------------------------------------------------------------- Stuntpark

func _build_stunt_site() -> void:
	var sb := SiteBuilder.new()
	var orange := Color(1.0, 0.55, 0.15)
	var white := Color(0.9, 0.9, 0.86)
	sb.floor_rect(Rect2(FIELD.position.x, STUNT_FRONT - 22.0, FIELD.size.x, FIELD.end.y - STUNT_FRONT + 22.0), 0.03, Color(0.33, 0.31, 0.3))
	for k in JUMPS.size() + 2:
		var z := LANE_Z0 + (k - 0.5) * LANE_GAP
		sb.floor_rect(Rect2(FIELD.position.x + 6, z - 0.2, FIELD.size.x - 12, 0.4), 0.045, orange)
	for k in JUMPS.size():
		var z := LANE_Z0 + k * LANE_GAP
		var jumps: Array = JUMPS[k]
		_add_node(Vector3(0, 0, z + LANE_GAP * 0.5))
		for j: Array in jumps:
			_ramp(Vector3(j[0], 0, z), Vector3(j[1], 0, 0), j[2], j[3], j[4])
			site_lines.append(PackedVector2Array([Vector2(j[0], z), Vector2(j[0] + j[1] * j[2], z)]))
		var first: Array = jumps[0]
		var dir: float = first[1]
		_arrows(sb, first[0] - dir * 22.0, z, dir, white)
		if k == TABLE_LANE:
			var h: float = first[4]
			var x0: float = first[0] + dir * first[2]
			sb.box(Vector3(x0 + dir * TABLE_LEN * 0.5, 0, z), Vector3(TABLE_LEN, h, first[3]), Color(0.45, 0.43, 0.42), true)
			_ramp(Vector3(x0 + dir * (TABLE_LEN + first[2]), 0, z), Vector3(-dir, 0, 0), first[2], first[3], h)
	# Umriss des Platzes für die Karten
	var f := FIELD
	site_lines.append(PackedVector2Array([f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y), f.position]))
	# Leuchtende Ringe über den beiden größten Sprüngen: hindurchspringen
	for r in [[4, 34.0, 15.0], [3, 28.0, 11.5]]:
		var j: Array = JUMPS[r[0]][0]
		_ring(Vector3(j[0] + j[1] * (j[2] + r[1]), r[2], LANE_Z0 + r[0] * LANE_GAP), 7.5, NEON[r[0] % NEON.size()])
	_build_box(sb, "Deine Garage", "home", -70.0, Color(1.0, 0.8, 0.3), STUNT_FRONT)
	_build_box(sb, "Turbo Garage (Tuning)", "garage", 70.0, Color(1.0, 0.45, 0.2), STUNT_FRONT)
	_build_loop(sb, white)
	_build_halfpipe(sb, white)
	sb.commit(self)


## Pfeile auf dem Anlauf zeigen, von wo man kommt
func _arrows(sb: SiteBuilder, x: float, z: float, dir: float, col: Color) -> void:
	while absf(x) < 285.0:
		for s in [-1.0, 1.0]:
			var tip := Vector3(x + dir * 5.0, 0.05, z)
			var back := Vector3(x, 0.05, z + s * 3.2)
			sb._quad(sb._floor, tip, back, back - Vector3(dir * 1.8, 0, 0), tip - Vector3(dir * 1.8, 0, 0), Vector3.UP, col)
		x -= dir * 30.0


func _build_loop(sb: SiteBuilder, white: Color) -> void:
	var l := LoopTrack.new()
	l.name = "Looping"
	l.position = Vector3(LOOP_X, 0, LOOP_Z)
	add_child(l)
	_add_node(Vector3(0, 0, LOOP_Z + LANE_GAP * 0.5))
	var z0 := LOOP_Z - LoopTrack.SHIFT * 0.5
	var z1 := LOOP_Z + LoopTrack.SHIFT * 0.5
	_arrows(sb, LOOP_X - LoopTrack.R - 12.0, z0, 1.0, white)
	_arrows(sb, LOOP_X + LoopTrack.R + 12.0, z1, -1.0, white)
	# Auf der Karte: Kreis mit Ein- und Ausfahrt
	var ring := PackedVector2Array([Vector2(LOOP_X - 60.0, z0)])
	for k in 25:
		ring.append(Vector2(LOOP_X, LOOP_Z) + Vector2.from_angle(-PI / 2.0 + TAU * k / 24.0) * 9.0)
	ring.append(Vector2(LOOP_X + 60.0, z1))
	site_lines.append(ring)
	_stunt_place("Looping", "loop", Color(0.2, 0.85, 1.0), Rect2(LOOP_X - LoopTrack.R, LOOP_Z - 12.0, LoopTrack.R * 2.0, 24.0),
		Vector2(LOOP_X - 50.0, z0 - 9.0))


## Halfpipe: runde Wände, oben Plattformen, außen Schrägen zum Hochfahren und Landen.
## An beiden Enden der Rinne steht eine gebogene Rampe für Saltos.
func _build_halfpipe(sb: SiteBuilder, white: Color) -> void:
	var pink := Color(0.95, 0.12, 0.5)
	for s in [1.0, -1.0]:
		var pts: Array[Vector2] = _curve(PIPE_R, PIPE_LIP, 14)
		var lip: Vector2 = pts[-1]
		pts.append(lip + Vector2(PIPE_DECK, 0))
		pts.append(Vector2(lip.x + PIPE_DECK + PIPE_SLOPE, 0))
		var xf := Transform3D(Basis(Vector3(0, 0, s), Vector3.UP, Vector3(-s, 0, 0)), Vector3(0, 0, PIPE_Z + s * PIPE_FLOOR))
		_profile(sb, xf, pts, PIPE_HALF_LEN, pink)
		# Leuchtende Kante, an ihr sieht man den Absprung
		sb.box(xf * Vector3(lip.x + 0.25, lip.y - 0.02, 0), Vector3(PIPE_HALF_LEN * 2.0, 0.06, 0.3), pink, false, 0.0, "light")
		for e: float in [PIPE_FLOOR, PIPE_FLOOR + lip.x, PIPE_FLOOR + lip.x + PIPE_DECK, PIPE_SIDE]:
			site_lines.append(PackedVector2Array([Vector2(-PIPE_HALF_LEN, PIPE_Z + s * e), Vector2(PIPE_HALF_LEN, PIPE_Z + s * e)]))
		# Salto-Rampe am Ende der Rinne
		var kick: Array[Vector2] = _curve(KICK_R, KICK_LIP, 10)
		var run: float = kick[-1].x
		kick.append(Vector2(run + 0.05, 0))
		var kf := Transform3D(Basis(Vector3(s, 0, 0), Vector3.UP, Vector3(0, 0, s)), Vector3(s * KICK_X, 0, PIPE_Z))
		_profile(sb, kf, kick, KICK_W * 0.5, pink)
		site_lines.append(PackedVector2Array([Vector2(s * KICK_X, PIPE_Z), Vector2(s * (KICK_X + run), PIPE_Z)]))
		_pipe_arrows(sb, s, white)
	_add_node(Vector3(0, 0, PIPE_Z))
	_stunt_place("Halfpipe", "halfpipe", pink, Rect2(-PIPE_HALF_LEN, PIPE_Z - PIPE_SIDE, PIPE_HALF_LEN * 2.0, PIPE_SIDE * 2.0),
		Vector2(-PIPE_HALF_LEN - 12.0, PIPE_Z - 18.0))
	var l := Label3D.new()
	l.text = "HALFPIPE"
	l.font_size = 160
	l.outline_size = 22
	l.pixel_size = 0.035
	l.modulate = pink.lightened(0.2)
	l.outline_modulate = Color(0.15, 0.0, 0.08)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = Vector3(-PIPE_HALF_LEN + 4.0, 12.0, PIPE_Z - PIPE_FLOOR - 18.0)
	add_child(l)
	sb.box(Vector3(l.position.x, 5.9, l.position.z), Vector3(0.4, 4.4, 0.4), pink, false, 0.0, "light")


## Pfeile in der Rinne zur Salto-Rampe an ihrem Ende
func _pipe_arrows(sb: SiteBuilder, dir: float, col: Color) -> void:
	for x: float in [20.0, 45.0, 70.0]:
		for s in [-1.0, 1.0]:
			var tip := Vector3(dir * (x + 5.0), 0.05, PIPE_Z)
			var back := Vector3(dir * x, 0.05, PIPE_Z + s * 3.2)
			sb._quad(sb._floor, tip, back, back - Vector3(dir * 1.8, 0, 0), tip - Vector3(dir * 1.8, 0, 0), Vector3.UP, col)


## Ort mit Banner und Punkt auf den Karten (Lichtsäule nur mit Aktion: main.BEACON_KINDS)
func _stunt_place(title: String, kind: String, col: Color, rect: Rect2, spot: Vector2) -> void:
	buildings.append({"name": title, "kind": kind, "color": col, "model": "", "rect": rect, "rot": 0.0, "spot": spot})


## Kreisbogen vom Boden aus: Punkte (Weite, Höhe)
static func _curve(r: float, lip: float, n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in n + 1:
		var a := lip * k / n
		out.append(Vector2(sin(a) * r, (1.0 - cos(a)) * r))
	return out


## Körper mit dem Querschnitt pts (Weite, Höhe), nach beiden Seiten half breit (lokal z), mit Kollision
func _profile(sb: SiteBuilder, xf: Transform3D, pts: Array[Vector2], half: float, col: Color) -> void:
	var grey := Color(0.3, 0.3, 0.35)
	var side := Color(0.2, 0.14, 0.26)
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var n := (xf.basis * Vector3(a.y - b.y, b.x - a.x, 0)).normalized()
		sb._quad(sb._solid, xf * Vector3(a.x, a.y, -half), xf * Vector3(b.x, b.y, -half), xf * Vector3(b.x, b.y, half), xf * Vector3(a.x, a.y, half), n,
			grey if k % 2 == 0 else grey.lerp(col, 0.45))
		for s in [-1.0, 1.0]:
			sb._quad(sb._solid, xf * Vector3(a.x, 0, s * half), xf * Vector3(b.x, 0, s * half), xf * Vector3(b.x, b.y, s * half), xf * Vector3(a.x, a.y, s * half),
				xf.basis * Vector3(0, 0, s), side)
		if b.x - a.x < 0.1:
			continue
		var shape := ConvexPolygonShape3D.new()
		var hull := PackedVector3Array()
		for z: float in [-half, half]:
			for q: Vector2 in [a, b, Vector2(a.x, -0.6), Vector2(b.x, -0.6)]:
				hull.append(xf * Vector3(q.x, q.y, z))
		shape.points = hull
		var cs := CollisionShape3D.new()
		cs.shape = shape
		_body.add_child(cs)


## Neonring quer zur Bahn, ohne Kollision
func _ring(c: Vector3, r: float, col: Color) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.35
	tm.outer_radius = r
	tm.rings = 40
	tm.ring_segments = 8
	var m := StandardMaterial3D.new()      # ohne Licht: sonst überstrahlt die Sonne die Farbe
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	tm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.position = c
	mi.rotation.z = PI / 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- Kleine Stadt

func _build_town() -> void:
	_make_light_materials()
	_build_town_network()
	_index_segments()
	_build_road_field()
	_build_roads()
	var cells := _cells(TOWN_C)
	_build_park(cells[0])
	_build_dealer(cells[2])
	_build_parking(cells[5])
	parking_slots.clear()      # hier stehen keine Autos zum Klauen
	_build_roadside_ramps()
	_build_frontage()
	_assign_landmarks(TOWN_PLACES, 60.0)
	_limit_casinos(0)
	_flush_buildings()
	_build_palms()
	_build_traffic_lights()


## 4 x 4 Kreuzungen, leicht verschoben und mit geschwungenen Straßen dazwischen
func _build_town_network() -> void:
	const N := 4
	var step := Vector2(122, 112)
	for j in N:
		for i in N:
			var p := TOWN_C + (Vector2(i, j) - Vector2(1.5, 1.5)) * step
			p += Vector2(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9))
			grid_node[Vector2i(i, j)] = _add_node(Vector3(p.x, 0, p.y))
	for j in N:
		for i in N:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var k := Vector2i(i, j)
				if not grid_node.has(k + d):
					continue
				var a: Vector3 = nodes[grid_node[k]]
				var b: Vector3 = nodes[grid_node[k + d]]
				var pa := Vector2(a.x, a.z)
				var pb := Vector2(b.x, b.z)
				var bend := (pb - pa).normalized().orthogonal() * _rng.randf_range(-13.0, 13.0)
				var third := (pb - pa) / 3.0
				_add_edge(grid_node[k], grid_node[k + d], _bezier(pa, pa + third + bend, pb - third + bend, pb), "street", Vector2(-1, -1), -1)
	for n in nodes.size():
		if node_edges[n].size() >= 3:
			light_nodes.append(n)


## Kleinstadt: kein Haus ist höher als etwa sechs Stockwerke
func _add_building(c: Vector2, w: float, d: float, rot: float, bh: float, bname: String, kind: String, col: Color, flip: bool) -> void:
	super(c, w, d, rot, minf(bh * 0.55, 24.0), bname, kind, col, flip)
