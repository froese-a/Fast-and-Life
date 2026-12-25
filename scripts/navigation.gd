class_name Navigation
extends Node3D
## Navi: Straßennetz als Graph (Stadtkreuzungen, Zubringer, Rennstrecke).
## Berechnet den kürzesten Weg zu einem Ziel und zeigt ihn als grüne Linie
## auf der Straße, auf der Minikarte und auf der großen Karte.
## Im Boot führt der Weg stattdessen übers Wasser (WaterNav).

signal arrived

const RIBBON_WIDTH := 2.4
const RIBBON_LEN := 260.0       ## so weit voraus wird die Linie auf der Straße gezeichnet
const RIBBON_STEP := 2.0
const CORNER_R := 7.0           ## Abbiegungen werden zu Bögen
const LANE_OFFSET := 3.0        ## Linie liegt auf der rechten Fahrspur
const ARRIVE_DIST := 14.0
const HANGAR_NEAR := 32.0       ## Ziele so nah am Hangar (Halle, Lichtsäule) meinen den Hangar
var arrive_radius := ARRIVE_DIST

var city: City
var track: Track
var player: Node3D

var target := Vector3.ZERO
var has_target := false
var target_name := ""
var route: PackedVector3Array = PackedVector3Array()
## Vorgegebener Weg (Events) statt des kürzesten: Straßenmitte vom letzten Tor bis zum Ziel
var fixed_route := PackedVector3Array()

var _nodes: Array[Vector3] = []
var _adj: Array = []            # pro Knoten: Array von [Nachbar, Länge, Kante]
var _gedges: Array = []         # {a, b, pts (PackedVector3Array), cum, len}
var _ribbon: MeshInstance3D
var _ribbon_mat: ShaderMaterial
var _timer := 0.0
var _water: WaterNav          ## entsteht erst bei der ersten Route im Boot


func _ready() -> void:
	_build_graph()
	_ribbon = MeshInstance3D.new()
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon_mat = ShaderMaterial.new()
	_ribbon_mat.shader = preload("res://scripts/nav_ribbon.gdshader")
	_ribbon_mat.set_shader_parameter("view_len", RIBBON_LEN)
	_ribbon_mat.render_priority = 1
	_ribbon.material_override = _ribbon_mat
	add_child(_ribbon)


func _add_node(p: Vector3) -> int:
	_nodes.append(p)
	_adj.append([])
	return _nodes.size() - 1


func _link(a: int, b: int, pts: PackedVector3Array = PackedVector3Array()) -> void:
	if pts.is_empty():
		pts = PackedVector3Array([_nodes[a], _nodes[b]])
	var cum := PackedFloat32Array()
	cum.resize(pts.size())
	var s := 0.0
	for k in pts.size():
		if k > 0:
			s += Vector2(pts[k].x, pts[k].z).distance_to(Vector2(pts[k - 1].x, pts[k - 1].z))
		cum[k] = s
	_gedges.append({"a": a, "b": b, "pts": pts, "cum": cum, "len": s})
	var ei := _gedges.size() - 1
	_adj[a].append([b, s, ei])
	_adj[b].append([a, s, ei])


func _build_graph() -> void:
	# Straßennetz der Stadt (mit Zubringer und Bergwerksstraße), Kurven als Punktlisten
	for p in city.nodes:
		_add_node(Vector3(p.x, 0, p.z))
	for e in city.edges:
		_link(e.a, e.b, e.pts)
	if not Gfx.has_track:
		return
	# Rennstrecke als Ring aus Punkten
	var n := int(track.length / 15.0)
	var first := -1
	var prev := -1
	var conn_end := Vector3(City.CONNECTOR_X, 0, City.CONNECTOR_Z_END)
	if city.connector_edge >= 0:
		conn_end = city.nodes[city.edges[city.connector_edge].b]
	var best_track := -1
	var best_d := INF
	for k in n:
		var tp: Vector3 = track.sample(track.length * k / n).pos
		var id := _add_node(Vector3(tp.x, 0, tp.z))
		if first < 0:
			first = id
		if prev >= 0:
			_link(prev, id)
		prev = id
		var d := _nodes[id].distance_to(conn_end)
		if d < best_d:
			best_d = d
			best_track = id
	_link(prev, first)
	# Ende des Zubringers mit der Strecke verbinden
	if city.connector_edge >= 0:
		_link(city.edges[city.connector_edge].b, best_track)


func _point(ei: int, s: float) -> Vector3:
	var e: Dictionary = _gedges[ei]
	var cum: PackedFloat32Array = e.cum
	var pts: PackedVector3Array = e.pts
	s = clampf(s, 0.0, e.len)
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := maxf(cum[hi] - cum[lo], 0.001)
	return pts[lo].lerp(pts[hi], clampf((s - cum[lo]) / seg, 0.0, 1.0))


## Punkte entlang einer Kante von Bogenlänge s0 nach s1 (in beide Richtungen)
func _sub(ei: int, s0: float, s1: float) -> PackedVector3Array:
	var out := PackedVector3Array([_point(ei, s0)])
	var cum: PackedFloat32Array = _gedges[ei].cum
	var pts: PackedVector3Array = _gedges[ei].pts
	if s1 >= s0:
		for k in cum.size():
			if cum[k] > s0 and cum[k] < s1:
				out.append(pts[k])
	else:
		for k in range(cum.size() - 1, -1, -1):
			if cum[k] < s0 and cum[k] > s1:
				out.append(pts[k])
	out.append(_point(ei, s1))
	return out


## Nächster Punkt auf dem Netz: {e (Kante), s (Bogenlänge), pos}
func _snap(p: Vector3) -> Dictionary:
	var v := Vector2(p.x, p.z)
	var best := {"e": 0, "s": 0.0, "d": INF}
	for ei in _gedges.size():
		var pts: PackedVector3Array = _gedges[ei].pts
		var cum: PackedFloat32Array = _gedges[ei].cum
		for k in pts.size() - 1:
			var a := Vector2(pts[k].x, pts[k].z)
			var ab := Vector2(pts[k + 1].x, pts[k + 1].z) - a
			var t := clampf((v - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var d := v.distance_squared_to(a + ab * t)
			if d < best.d:
				best = {"e": ei, "s": cum[k] + (cum[k + 1] - cum[k]) * t, "d": d}
	return best


## Kürzester Weg von p nach q (Dijkstra über die Kreuzungen). Gibt Punktliste zurück.
func find_path(p: Vector3, q: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if _gedges.is_empty():
		return out
	var sp := _snap(p)
	var tp := _snap(q)
	var se: Dictionary = _gedges[sp.e]
	var te: Dictionary = _gedges[tp.e]
	var dist := {}
	var prev := {}       # Knoten -> [Vorgänger-Knoten, Kante] (Vorgänger -1 = Start)
	dist[se.a] = sp.s
	prev[se.a] = [-1, sp.e]
	if not dist.has(se.b) or se.len - sp.s < dist[se.b]:
		dist[se.b] = se.len - sp.s
		prev[se.b] = [-1, sp.e]
	var open: Array = [se.a, se.b]
	var done := {}
	while not open.is_empty():
		var u: int = open[0]
		for o in open:
			if dist[o] < dist[u]:
				u = o
		open.erase(u)
		if done.has(u):
			continue
		done[u] = true
		for e in _adj[u]:
			var v: int = e[0]
			var nd: float = dist[u] + e[1]
			if not dist.has(v) or nd < dist[v]:
				dist[v] = nd
				prev[v] = [u, e[2]]
				open.append(v)
	# Ziel über eins der beiden Enden seiner Kante erreichen (oder direkt auf derselben Kante)
	var via_a: float = dist.get(te.a, INF) + tp.s
	var via_b: float = dist.get(te.b, INF) + te.len - tp.s
	var direct := absf(tp.s - sp.s) if sp.e == tp.e else INF
	if direct <= minf(via_a, via_b):
		out = _sub(sp.e, sp.s, tp.s)
	else:
		var end: int = te.a if via_a <= via_b else te.b
		if not dist.has(end):
			return out
		# Kette der Kanten rückwärts sammeln
		var chain := []
		var cur := end
		while true:
			var pr: Array = prev[cur]
			chain.push_front([pr[0], cur, pr[1]])
			if pr[0] < 0:
				break
			cur = pr[0]
		for k in chain.size():
			var from: int = chain[k][0]
			var to: int = chain[k][1]
			var ei: int = chain[k][2]
			var g: Dictionary = _gedges[ei]
			var part: PackedVector3Array
			if from < 0:
				part = _sub(ei, sp.s, 0.0 if to == g.a else g.len)
			else:
				part = _sub(ei, 0.0 if from == g.a else g.len, 0.0 if to == g.a else g.len)
			if not out.is_empty():
				part.remove_at(0)
			out.append_array(part)
		var last := _sub(tp.e, 0.0 if end == te.a else te.len, tp.s)
		last.remove_at(0)
		out.append_array(last)
	out.append(Vector3(q.x, out[out.size() - 1].y if out.size() > 0 else 0.0, q.z))
	return out


## Straßenentfernung (m) von p zu mehreren Punkten im Netz (aus _snap) in einem Durchgang.
## Nicht erreichbar = INF.
func road_distances(p: Vector3, snaps: Array) -> Array:
	var sp := _snap(p)
	var se: Dictionary = _gedges[sp.e]
	var dist := {se.a: float(sp.s)}
	dist[se.b] = minf(dist.get(se.b, INF), se.len - sp.s)
	var open := {se.a: true, se.b: true}
	while not open.is_empty():
		var u := -1
		for o in open:
			if u < 0 or dist[o] < dist[u]:
				u = o
		open.erase(u)
		for e in _adj[u]:
			var nd: float = dist[u] + e[1]
			if nd < dist.get(e[0], INF):
				dist[e[0]] = nd
				open[e[0]] = true
	var out := []
	for tp in snaps:
		var te: Dictionary = _gedges[tp.e]
		var d := minf(dist.get(te.a, INF) + tp.s, dist.get(te.b, INF) + te.len - tp.s)
		if tp.e == sp.e:
			d = minf(d, absf(tp.s - sp.s))
		out.append(d)
	return out


func set_target(p: Vector3, name := "", radius := ARRIVE_DIST) -> void:
	arrive_radius = radius
	target = Vector3(p.x, 0, p.z)
	target_name = name
	has_target = true
	_recalc()


func clear_target() -> void:
	has_target = false
	route = PackedVector3Array()
	_ribbon.mesh = null


func _process(delta: float) -> void:
	if not has_target or player == null:
		return
	var pp := player.global_position
	var goal := _goal()
	var radius := minf(arrive_radius, Hangar.DOCK_R) if goal != target else arrive_radius
	if Vector2(pp.x, pp.z).distance_to(Vector2(goal.x, goal.z)) < radius:
		clear_target()
		arrived.emit()
		return
	_timer += delta
	if _timer > 0.7:
		_timer = 0.0
		_recalc()


## Wohin es wirklich geht: mit dem Boot zum Anleger des Hangars statt zu seiner Landseite
func _goal() -> Vector3:
	if player is Boat and Gfx.has_harbor and Vector2(target.x - Hangar.CENTER.x, target.z - Hangar.CENTER.z).length() < HANGAR_NEAR:
		return Hangar.DOCK
	return target


func _recalc() -> void:
	if player == null:
		return
	if player is Boat and fixed_route.is_empty():
		if _water == null:
			_water = WaterNav.new()
		route = _water.find_path(player.global_position, _goal())
		_build_ribbon()
		return
	route = _rest_of_route(player.global_position) if fixed_route.size() > 1 else find_path(player.global_position, target)
	# Linie beginnt am Auto
	if route.size() > 0:
		route[0] = Vector3(player.global_position.x, route[0].y, player.global_position.z)
	_build_ribbon()


## Der Teil des vorgegebenen Wegs, der noch vor dem Spieler liegt. Nur ein Stück voraus suchen,
## sonst springt die Linie, wenn der Weg später noch einmal in der Nähe vorbeikommt
func _rest_of_route(p: Vector3) -> PackedVector3Array:
	var best := 0
	var bd := INF
	var ahead := 0.0
	for k in fixed_route.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, fixed_route[k].y, p.z), fixed_route[k], fixed_route[k + 1])
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < bd:
			bd = d
			best = k
		ahead += fixed_route[k].distance_to(fixed_route[k + 1])
		if ahead > 260.0:
			break
	var out := PackedVector3Array([p])
	out.append_array(fixed_route.slice(best + 1))
	return out


func _build_ribbon() -> void:
	_ribbon.visible = GameSettings.show_nav_line
	if route.size() < 2 or not GameSettings.show_nav_line:
		_ribbon.mesh = null
		return
	# Gesamtlänge (für "Meter bis zum Ziel", damit die Pfeile beim Neuberechnen nicht springen)
	var total := 0.0
	for k in range(1, route.size()):
		total += route[k - 1].distance_to(route[k])
	var on_water := player is Boat
	_ribbon_mat.set_shader_parameter("base_alpha", 0.65 if on_water else 0.3)
	var pts := _round_and_sample(route, RIBBON_LEN + 20.0) if on_water else _ribbon_points()
	if pts.size() < 2:
		_ribbon.mesh = null
		return
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var normals := _point_rights(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s_along := 0.0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_s := 0.0
	for k in pts.size():
		var p := pts[k]
		if k > 0:
			s_along += pts[k - 1].distance_to(p)
		var right: Vector3 = normals[k]
		var c := p
		c.y = Terrain.WATER_Y + 0.12 if on_water else _ground_y(space, c) + 0.08
		var l := c - right * RIBBON_WIDTH * 0.5
		var r := c + right * RIBBON_WIDTH * 0.5
		if k > 0:
			var w0 := total - prev_s
			var w1 := total - s_along
			for v in [[prev_l, 0.0, w0, prev_s], [prev_r, 1.0, w0, prev_s], [r, 1.0, w1, s_along],
					[prev_l, 0.0, w0, prev_s], [r, 1.0, w1, s_along], [l, 0.0, w1, s_along]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1], v[2]))
				st.set_uv2(Vector2(v[3], 0.0))
				st.add_vertex(v[0])
		prev_l = l
		prev_r = r
		prev_s = s_along
	_ribbon.mesh = st.commit()


func _point_rights(pts: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in pts.size():
		var tan := pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
		tan.y = 0.0
		out.append(tan.normalized().cross(Vector3.UP) if tan.length() > 0.001 else (out[-1] if out.size() > 0 else Vector3.RIGHT))
	return out


## Linie: vom Auto in einem Bogen auf die rechte Spur der Route, Ecken als Bögen,
## gleichmäßige Punkte, höchstens RIBBON_LEN lang
func _ribbon_points() -> Array[Vector3]:
	var start := route[0]
	# Straßenmitte neben dem Auto, dann weiter wie die Route
	var mid := route.slice(1)
	var sn := _snap(start)
	var snap: Vector3 = _point(sn.e, sn.s)
	snap.y = 0.0
	if snap.distance_to(mid[0]) > 1.0:
		mid.insert(0, snap)
	var center := _round_and_sample(mid, RIBBON_LEN + 20.0)
	if center.size() < 2:
		return center
	var rights := _point_rights(center)
	var lane: Array[Vector3] = []
	for k in center.size():
		lane.append(center[k] + rights[k] * (LANE_OFFSET if fixed_route.is_empty() else 0.0))
	# Die ersten Meter überspringen und vom Auto aus weich einfädeln
	var join := 0
	while join < lane.size() - 1 and lane[join].distance_to(start) < 10.0:
		join += 1
	var out: Array[Vector3] = []
	var a := start
	var b := lane[join]
	var ctrl := a.lerp(b, 0.5)
	if join + 1 < lane.size():
		ctrl = b - (lane[join + 1] - b).normalized() * a.distance_to(b) * 0.5
	var steps := maxi(2, int(a.distance_to(b) / RIBBON_STEP))
	for m in steps:
		var t := float(m) / steps
		out.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	out.append_array(lane.slice(join))
	return out


func _round_and_sample(path: PackedVector3Array, max_len: float) -> Array[Vector3]:
	var route := path
	if route.size() < 2:
		return []
	var corner: Array[Vector3] = [route[0]]
	for k in range(1, route.size() - 1):
		var p := route[k]
		var d0 := route[k - 1].distance_to(p)
		var d1 := p.distance_to(route[k + 1])
		if d0 < 0.01 or d1 < 0.01:
			continue
		var dir0 := (p - route[k - 1]) / d0
		var dir1 := (route[k + 1] - p) / d1
		if dir0.dot(dir1) > 0.995:
			corner.append(p)
			continue
		var r := minf(CORNER_R, minf(d0, d1) * 0.45)
		var a := p - dir0 * r
		var b := p + dir1 * r
		for m in 7:
			var t := m / 6.0
			corner.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	corner.append(route[route.size() - 1])
	var out: Array[Vector3] = [corner[0]]
	var length := 0.0
	for k in range(1, corner.size()):
		var a := corner[k - 1]
		var b := corner[k]
		var d := a.distance_to(b)
		var steps := maxi(1, int(ceil(d / RIBBON_STEP)))
		for m in range(1, steps + 1):
			out.append(a.lerp(b, float(m) / steps))
		length += d
		if length > max_len:
			break
	return out


## Höhe der Straße: Strahl nach unten (nur feste Körper), sonst Gelände
func _ground_y(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var base := maxf(Terrain.height(p.x, p.z), 0.0)
	if space == null:
		return base
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, base + 6.0, p.z), Vector3(p.x, base - 4.0, p.z))
	q.collision_mask = Terrain.SOLID
	# Nur fester Boden zählt (Straße, Brücke, Rampe). Autos (auch Verkehrsautos, die
	# AnimatableBody3D und damit StaticBody3D sind) werden übersprungen, sonst
	# macht die Linie einen Bogen über das Auto vor dir.
	var skip: Array[RID] = []
	for _k in 4:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return base
		var col: Object = hit.collider
		if col is StaticBody3D and not (col is AnimatableBody3D):
			return hit.position.y
		skip.append(hit.rid)
	return base
