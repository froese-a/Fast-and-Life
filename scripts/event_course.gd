class_name EventCourse
extends RefCounted
## Strecke eines Wochen-Events: Tore (Ringe, Bojen, Münzen), Weg und Zeiten für die Sterne.
## Der Zufall hängt nur an der Woche und am Event: Alle Spieler bekommen dieselbe Strecke.

var kind := ""                                ## "air", "road", "land", "water" oder "coins"
var gates: Array[Vector3] = []
var radius := 10.0                            ## so nah muss man am Tor vorbei
var line := PackedVector3Array()              ## geglätteter Weg durch alle Tore
var route := PackedVector3Array()             ## Straßenmitte fürs Navi (nur "road")
var gate_index: Array[int] = []               ## Tor -> Punkt in route
var start := {}                               ## {pos, dir}
var times: Array[float] = []                  ## Zeit in Sekunden für 1 bis 5 Sterne (1 Stern = Zeitlimit)

## So viel langsamer als für 5 Sterne darf man für 1 bis 4 Sterne sein
const SLOWER := [2.6, 1.6, 1.32, 1.14]
const STEP := 4.0
## Hier beginnt die Rallye: die sanfteren Hügel südlich der Stadt
const LAND_AREA := Rect2(-800, -150, 1500, 850)

var _rng := RandomNumberGenerator.new()
var _main: Node3D


## Strecke bauen. def ist ein Eintrag aus Events.DEFS. null = hier ist kein Platz dafür
static func build(main: Node3D, def: Dictionary, seed_value: int) -> EventCourse:
	var c := EventCourse.new()
	c._main = main
	c.kind = def.type
	c._rng.seed = seed_value
	var ok := false
	match c.kind:
		"air":
			ok = c._air(def)
		"road":
			ok = c._road()
		"land":
			ok = c._land()
		"water":
			ok = c._water()
		"coins":
			ok = c._coins()
	c._main = null
	if not ok:
		return null
	var best := ideal_time(c.line, def.pace, c.kind == "air" or c.kind == "water") * float(def.pace.five)
	for f in SLOWER:
		c.times.append(ceilf(best * f))
	c.times.append(ceilf(best))
	return c


func length() -> float:
	var l := 0.0
	for k in range(1, line.size()):
		l += line[k - 1].distance_to(line[k])
	return l


## Zeit, die ein sehr guter Fahrer braucht: In Kurven begrenzen Haftung (lat, m/s²) und Lenkung
## (turn, rad/s) das Tempo, dazwischen Beschleunigung (acc) und Bremse (brake).
static func ideal_time(pts: PackedVector3Array, pace: Dictionary, rolling: bool) -> float:
	var v := speeds(pts, pace, rolling)
	var t := 0.0
	for k in range(1, pts.size()):
		t += pts[k].distance_to(pts[k - 1]) / maxf((v[k] + v[k - 1]) * 0.5, 1.0)
	return t


## Tempo (m/s) an jedem Punkt des Wegs
static func speeds(pts: PackedVector3Array, pace: Dictionary, rolling: bool) -> PackedFloat32Array:
	var n := pts.size()
	var v := PackedFloat32Array()
	v.resize(n)
	for k in n:
		v[k] = pace.vmax
		if k > 0 and k < n - 1:
			var a := pts[k] - pts[k - 1]
			var b := pts[k + 1] - pts[k]
			a.y = 0.0
			b.y = 0.0
			var bend := a.angle_to(b) / maxf((a.length() + b.length()) * 0.5, 0.01)
			if bend > 0.0001:
				v[k] = minf(v[k], minf(sqrt(pace.lat / bend), pace.get("turn", 100.0) / bend))
	v[0] = pace.vmax * 0.5 if rolling else 2.0
	for k in range(1, n):
		# Beschleunigung lässt zum Höchsttempo hin nach
		var acc: float = pace.acc * maxf(1.0 - pow(v[k - 1] / pace.vmax, 3.0), 0.05)
		var d := pts[k].distance_to(pts[k - 1])
		if pace.get("hills", false):
			acc -= 12.0 * (pts[k].y - pts[k - 1].y) / maxf(d, 0.01)      # bergauf langsamer
		v[k] = minf(v[k], sqrt(maxf(v[k - 1] * v[k - 1] + 2.0 * acc * d, 25.0)))
	for k in range(n - 2, -1, -1):
		v[k] = minf(v[k], sqrt(v[k + 1] * v[k + 1] + 2.0 * pace.brake * pts[k].distance_to(pts[k + 1])))
	return v


## Gleichmäßige Punkte im Abstand STEP
static func resample(pts: PackedVector3Array, step := STEP) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	var rest := step
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var d := a.distance_to(pts[k])
		var s := rest
		while s <= d:
			out.append(a.lerp(pts[k], s / d))
			s += step
		rest = s - d
	if out[-1].distance_to(pts[-1]) > 0.5:
		out.append(pts[-1])
	return out


## Ecken abrunden, wie man sie auch fährt
static func smooth(pts: PackedVector3Array, passes := 3, window := 3) -> PackedVector3Array:
	for p in passes:
		var out := pts.duplicate()
		for k in range(1, pts.size() - 1):
			var w := mini(window, mini(k, pts.size() - 1 - k))
			var sum := Vector3.ZERO
			for m in range(-w, w + 1):
				sum += pts[k + m]
			out[k] = sum / (2 * w + 1)
		pts = out
	return pts


## Weiche Kurve durch alle Punkte
static func spline(pts: Array[Vector3]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in pts.size() - 1:
		var a := pts[maxi(k - 1, 0)]
		var d := pts[mini(k + 2, pts.size() - 1)]
		var steps := maxi(int(pts[k].distance_to(pts[k + 1]) / STEP), 1)
		for m in steps:
			out.append(pts[k].cubic_interpolate(pts[k + 1], a, d, float(m) / steps))
	out.append(pts[-1])
	return out


## Richtung des Wegs an einem Tor (für die Ringe)
func gate_dir(i: int) -> Vector3:
	if kind == "coins":
		return Vector3.FORWARD
	var best := 0
	for k in line.size():
		if line[k].distance_squared_to(gates[i]) < line[best].distance_squared_to(gates[i]):
			best = k
	var d := line[mini(best + 2, line.size() - 1)] - line[maxi(best - 2, 0)]
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


# ---------------------------------------------------------------- In der Luft

## Zwei Runden über der Stadt, die Ringe mal weiter innen, mal weiter außen
func _air(def: Dictionary) -> bool:
	var area := City.area().grow(-30.0)
	var c := area.get_center()
	var half := area.size * 0.5
	radius = def.ring
	var n: int = def.gates
	var spread: float = def.spread
	var a0 := _rng.randf() * TAU
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	var pts: Array[Vector3] = []
	for k in n:
		var a := a0 + way * k * TAU * 2.0 / n
		# Zweite Runde weiter innen, dazu etwas Zufall
		var f := lerpf(1.0, 0.62, float(k) / n) * (1.0 - _rng.randf() * spread)
		var h := lerpf(def.low, def.high, _rng.randf())
		pts.append(Vector3(c.x + cos(a) * half.x * f, h, c.y + sin(a) * half.y * f))
	# Anlauf vor dem ersten Ring
	pts.insert(0, pts[0] - (pts[1] - pts[0]).normalized() * float(def.run_up))
	pts[0].y = pts[1].y
	# Genug Platz über den Dächern, auch zwischen den Ringen
	var space := _main.get_world_3d().direct_space_state
	var clear := radius + 5.0
	for k in pts.size():
		pts[k].y = maxf(pts[k].y, _top(space, pts[k], radius) + clear)
	for pass_ in 8:
		# Keine Stufe steiler, als das Fluggerät steigen kann
		for k in range(1, pts.size()):
			pts[k].y = maxf(pts[k].y, pts[k - 1].y - def.steep * _flat(pts[k], pts[k - 1]))
		for k in range(pts.size() - 2, -1, -1):
			pts[k].y = maxf(pts[k].y, pts[k + 1].y - def.steep * _flat(pts[k], pts[k + 1]))
		var ok := true
		for k in range(1, pts.size()):
			var a := pts[maxi(k - 2, 0)]
			var d := pts[mini(k + 1, pts.size() - 1)]
			var up := 0.0
			for m in range(1, 10):
				var q := pts[k - 1].cubic_interpolate(pts[k], a, d, m / 10.0)
				up = maxf(up, _top(space, q, 6.0) + 10.0 - q.y)
			if up > 0.0:
				ok = false
				pts[k - 1].y += up
				pts[k].y += up
		if ok:
			break
	line = spline(pts)
	start = {"pos": pts[0], "dir": _dir(pts[0], line[3])}
	gates.assign(pts.slice(1))
	return true


## Höchster Punkt (Dach, Boden) rund um q
func _top(space: PhysicsDirectSpaceState3D, q: Vector3, r: float) -> float:
	var best := maxf(Terrain.height(q.x, q.z), 0.0)
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x + o.x, 400.0, q.z + o.y), Vector3(q.x + o.x, -5.0, q.z + o.y))
		ray.collision_mask = Terrain.SOLID
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			best = maxf(best, hit.position.y)
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _dir(a: Vector3, b: Vector3) -> Vector3:
	var d := b - a
	d.y = 0.0
	return d.normalized()


# ---------------------------------------------------------------- Auf der Straße

## Zufälliger Weg über die Straßen der Stadt, keine Straße zweimal
func _road() -> bool:
	var city: City = _main.city
	var goal := 1500.0 if Gfx.small_map else 2300.0
	var best := []
	var best_len := 0.0
	for attempt in 150:
		var walk := _walk(city, goal)
		var l := 0.0
		for e in walk:
			l += city.edges[e[0]].len
		if l > best_len:
			best = walk
			best_len = l
		if l >= goal:
			break
	if best_len < goal * 0.6:
		return false
	radius = City.ROAD_W * 0.5 + 3.0
	var pts := PackedVector3Array()
	for k in best.size():
		var e: Dictionary = city.edges[best[k][0]]
		var part: PackedVector3Array = e.pts.duplicate()
		var s0 := 14.0 if k == 0 else 0.0
		var s1: float = e.len - (20.0 if k == best.size() - 1 else 0.0)
		if not best[k][1]:
			part.reverse()
		part = _cut(part, s0, s1)
		if k == 0:
			start = {"pos": part[0], "dir": _dir(part[0], part[1])}
		# Tore mitten auf den Straßen: so muss man jede Abbiegung mitnehmen
		var len := s1 - s0
		var count := maxi(int(round(len / 170.0)), 1)
		var base := pts.size()
		for m in part.size():
			if m > 0 or pts.is_empty():
				pts.append(part[m])
		if k == 0 and len < 90.0:
			continue
		for m in count:
			var f := 1.0 if k == best.size() - 1 and m == count - 1 else (m + 0.5) / count
			var g := _along(part, len * f)
			gates.append(g.pos)
			gate_index.append(clampi(base + g.index - (0 if base == 0 else 1), 0, pts.size() - 1))
	route = pts
	line = smooth(resample(pts), 3, 4)
	return gates.size() >= 5


## Kanten hintereinander: [Kante, vorwärts]
func _walk(city: City, goal: float) -> Array:
	var ei := _rng.randi() % city.edges.size()
	if not city.is_traffic_edge(ei) or city.edges[ei].len < 90.0:
		return []
	var fwd := _rng.randf() < 0.5
	var out := [[ei, fwd]]
	var used := {ei: true}
	var l: float = city.edges[ei].len
	while l < goal:
		var e: Dictionary = city.edges[ei]
		var node: int = e.b if fwd else e.a
		var heading: Vector3 = city.pose_at(ei, e.len if fwd else 0.0).dir * (1.0 if fwd else -1.0)
		var options := []
		for o: int in city.node_edges[node]:
			if used.has(o) or not city.is_traffic_edge(o) or city.edges[o].len < 45.0:
				continue
			var of: bool = city.edges[o].a == node
			var od: Vector3 = city.pose_at(o, 0.0 if of else city.edges[o].len).dir * (1.0 if of else -1.0)
			if heading.dot(od) > -0.35:      # keine Spitzkehren
				options.append([o, of])
		if options.is_empty():
			return out
		var pick: Array = options[_rng.randi() % options.size()]
		out.append(pick)
		ei = pick[0]
		fwd = pick[1]
		used[ei] = true
		l += city.edges[ei].len
	return out


static func _cut(pts: PackedVector3Array, s0: float, s1: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var s := 0.0
	for k in range(1, pts.size()):
		var d := pts[k - 1].distance_to(pts[k])
		if s + d >= s0 and out.is_empty():
			out.append(pts[k - 1].lerp(pts[k], clampf((s0 - s) / maxf(d, 0.001), 0.0, 1.0)))
		if not out.is_empty():
			if s + d >= s1:
				out.append(pts[k - 1].lerp(pts[k], clampf((s1 - s) / maxf(d, 0.001), 0.0, 1.0)))
				return out
			out.append(pts[k])
		s += d
	return out


static func _along(pts: PackedVector3Array, s: float) -> Dictionary:
	for k in range(1, pts.size()):
		var d := pts[k - 1].distance_to(pts[k])
		if s <= d:
			return {"pos": pts[k - 1].lerp(pts[k], s / maxf(d, 0.001)), "index": k}
		s -= d
	return {"pos": pts[-1], "index": pts.size() - 1}


# ---------------------------------------------------------------- Münzen in der Stadt

## Münzen auf den Straßen der Innenstadt, die Reihenfolge ist frei
func _coins() -> bool:
	var city: City = _main.city
	radius = 5.5
	var center := Vector3(City.DOWNTOWN.x, 0, City.DOWNTOWN.y)
	var first := city.nearest_road_pose(center)
	start = {"pos": first.pos, "dir": first.dir}
	var reach := 260.0
	for attempt in 400:
		var q: Vector3 = city.random_road_point(_rng)
		if _flat(q, center) > reach or _flat(q, first.pos) < 45.0 or city.road_kind_at(q) != "street":
			continue
		if gates.any(func(g): return _flat(g, q) < 55.0):
			continue
		gates.append(q)
		if gates.size() >= 15:
			break
	if gates.size() < 10:
		return false
	# Kurze Rundfahrt: immer zur nächsten Münze, dann die Reihenfolge verbessern
	var nav: Navigation = _main.nav
	var all: Array[Vector3] = [first.pos]
	all.append_array(gates)
	var snaps := all.map(func(p): return nav._snap(p))
	var dist := all.map(func(p): return nav.road_distances(p, snaps))
	var tour := [0]
	while tour.size() < all.size():
		var from: int = tour[-1]
		var next := -1
		for k in all.size():
			if not tour.has(k) and (next < 0 or dist[from][k] < dist[from][next]):
				next = k
		tour.append(next)
	var better := true
	while better:
		better = false
		for i in range(1, tour.size() - 1):
			for j in range(i + 1, tour.size()):
				var old: float = dist[tour[i - 1]][tour[i]] + (dist[tour[j]][tour[j + 1]] if j + 1 < tour.size() else 0.0)
				var new: float = dist[tour[i - 1]][tour[j]] + (dist[tour[i]][tour[j + 1]] if j + 1 < tour.size() else 0.0)
				if new < old - 0.5:
					var part := tour.slice(i, j + 1)
					part.reverse()
					tour = tour.slice(0, i) + part + tour.slice(j + 1)
					better = true
	var pts := PackedVector3Array([all[0]])
	for k in range(1, tour.size()):
		pts.append_array(nav.find_path(all[tour[k - 1]], all[tour[k]]))
		gates[k - 1] = all[tour[k]]
	line = smooth(resample(pts), 3, 4)
	# In die Richtung losfahren, in die es geht
	if first.dir.dot(_dir(line[0], line[mini(8, line.size() - 1)])) < 0.0:
		start.dir = -start.dir
	return true


# ---------------------------------------------------------------- Durch die Wüste

## Weg durch freies Gelände, Tor für Tor weitergetastet: nicht zu steil, kein Wasser, nichts Gebautes
func _land() -> bool:
	radius = 11.0
	if Gfx.small_map:
		return false      # außen herum nur steile Hügel
	for attempt in 1200:
		var p := LAND_AREA.position + LAND_AREA.size * Vector2(_rng.randf(), _rng.randf())
		var heading := _rng.randf() * TAU
		if not _free(p):
			continue
		var pts: Array[Vector3] = [_on_ground(p)]
		var dead_ends := 0
		while pts.size() < 17:
			var found := false
			for tries in 24:
				var h := heading + _rng.randf_range(-1.0, 1.0) * (0.5 + tries * 0.04)
				var q := p + Vector2.from_angle(h) * _rng.randf_range(65.0, 105.0)
				if _drivable(p, q) and not pts.any(func(o): return _flat(o, _on_ground(q)) < 50.0):
					p = q
					heading = h
					found = true
					break
			if found:
				pts.append(_on_ground(p))
				continue
			# Sackgasse: ein paar Tore zurück und anders weiter
			dead_ends += 1
			if pts.size() < 5 or dead_ends > 12:
				break
			pts.resize(pts.size() - 3)
			p = Vector2(pts[-1].x, pts[-1].z)
			heading = Vector2(pts[-1].x - pts[-2].x, pts[-1].z - pts[-2].z).angle() if pts.size() > 1 else _rng.randf() * TAU
		if pts.size() < 17:
			continue
		line = smooth(spline(pts), 1, 3)
		for k in line.size():
			line[k] = _on_ground(Vector2(line[k].x, line[k].z))
		start = {"pos": pts[0], "dir": _dir(line[0], line[4])}
		gates.assign(pts.slice(1))
		return true
	return false


static func _on_ground(v: Vector2) -> Vector3:
	return Vector3(v.x, Terrain.height(v.x, v.y), v.y)


## Kommt man geradeaus von a nach b?
func _drivable(a: Vector2, b: Vector2) -> bool:
	var before := a
	var space := _main.get_world_3d().direct_space_state
	for m in 10:
		var q := a.lerp(b, (m + 1) / 10.0)
		if absf(Terrain.height(q.x, q.y) - Terrain.height(before.x, before.y)) > 0.28 * q.distance_to(before) or not _free(q) or _rock_at(space, q):
			return false
		before = q
	return true


## Felsen oder Kaktus im Weg?
func _rock_at(space: PhysicsDirectSpaceState3D, v: Vector2) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 6.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = Terrain.SOLID
	q.transform.origin = _on_ground(v) + Vector3.UP
	return space.intersect_shape(q, 8).any(func(r): return not r.collider.get_parent() is Terrain)


func _free(v: Vector2) -> bool:
	return v.x > Terrain.X0 + 170.0 and v.x < Terrain.X1 - 170.0 and v.y > Terrain.Z0 + 170.0 and v.y < Terrain.Z1 - 170.0 \
		and not City.area().grow(25.0).has_point(v) \
		and not Terrain.is_site(v.x, v.y, 25.0) and not Terrain.in_pit(v.x, v.y) \
		and _main.city.road_dist(v) > 24.0 and _main.track.distance_to_center(Vector3(v.x, 0, v.y)) > 40.0 \
		and Terrain.water_dist(v.x, v.y) > 22.0


# ---------------------------------------------------------------- Auf dem Wasser

## Slalom um den See: Bojentore abwechselnd nah am Ufer und weiter innen
func _water() -> bool:
	radius = 9.0
	var l: Array = Terrain.LAKES[1 if Gfx.small_map else 0]
	var c: Vector2 = l[0]
	if Terrain.boat_depth(c.x, c.y) < 1.5:
		return false
	var rounds := 3 if Gfx.small_map else 2
	var n := 7 if Gfx.small_map else 9
	var a0 := _rng.randf() * TAU
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	var pts: Array[Vector3] = []
	for k in n * rounds + 1:
		var a := a0 + way * k * TAU / n
		var f := (0.8 if k % 2 == 0 else 0.55) * _rng.randf_range(0.9, 1.0)
		var q := c + Vector2.from_angle(a) * _shore(c, a) * f
		pts.append(Vector3(q.x, Terrain.WATER_Y, q.y))
	# Zu flach unterwegs (Landzunge, Steg): beide Tore weiter zur Mitte
	var mid := Vector3(c.x, Terrain.WATER_Y, c.y)
	for pass_ in 20:
		var ok := true
		for k in range(1, pts.size()):
			for m in 25:
				var q := pts[k - 1].cubic_interpolate(pts[k], pts[maxi(k - 2, 0)], pts[mini(k + 1, pts.size() - 1)], m / 24.0)
				if Terrain.boat_depth(q.x, q.z) < 1.3:
					pts[k - 1] = pts[k - 1].lerp(mid, 0.15)
					pts[k] = pts[k].lerp(mid, 0.15)
					ok = false
					break
		if ok:
			break
	line = spline(pts)
	start = {"pos": pts[0], "dir": _dir(line[0], line[3])}
	gates.assign(pts.slice(1))
	return true


## Vom See aus bis zum Ufer in Richtung a
func _shore(c: Vector2, a: float) -> float:
	var r := 10.0
	while r < 200.0:
		var q := c + Vector2.from_angle(a) * r
		if Terrain.boat_depth(q.x, q.y) < 1.8:
			break
		r += 4.0
	return r
