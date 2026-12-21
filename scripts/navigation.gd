class_name Navigation
extends Node3D
## Navi: Straßennetz als Graph (Stadtkreuzungen, Zubringer, Rennstrecke).
## Berechnet den kürzesten Weg zu einem Ziel und zeigt ihn als grüne Linie
## auf der Straße, auf der Minikarte und auf der großen Karte.

signal arrived

const RIBBON_WIDTH := 1.6
const ARRIVE_DIST := 14.0
var arrive_radius := ARRIVE_DIST

var city: City
var track: Track
var player: Node3D

var target := Vector3.ZERO
var has_target := false
var target_name := ""
var route: PackedVector3Array = PackedVector3Array()

var _nodes: Array[Vector3] = []
var _adj: Array = []            # pro Knoten: Array von [Nachbar, Länge, Kante]
var _gedges: Array = []         # {a, b, pts (PackedVector3Array), cum, len}
var _ribbon: MeshInstance3D
var _ribbon_mat: StandardMaterial3D
var _timer := 0.0


func _ready() -> void:
	_build_graph()
	_ribbon = MeshInstance3D.new()
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon_mat = StandardMaterial3D.new()
	_ribbon_mat.albedo_color = Color(0.2, 1.0, 0.35, 0.75)
	_ribbon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ribbon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ribbon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	if Vector2(pp.x, pp.z).distance_to(Vector2(target.x, target.z)) < arrive_radius:
		clear_target()
		arrived.emit()
		return
	_timer += delta
	if _timer > 0.7:
		_timer = 0.0
		_recalc()


func _recalc() -> void:
	if player == null:
		return
	route = find_path(player.global_position, target)
	# Linie beginnt am Auto
	if route.size() > 0:
		route[0] = Vector3(player.global_position.x, route[0].y, player.global_position.z)
	_build_ribbon()


func _build_ribbon() -> void:
	if route.size() < 2:
		_ribbon.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	# Punkte gleichmäßig verteilen, damit die Linie dem Boden folgt
	for k in range(1, route.size()):
		var a := route[k - 1]
		var b := route[k]
		var steps := maxi(1, int(a.distance_to(b) / 4.0))
		for m in steps:
			pts.append(a.lerp(b, float(m) / steps))
	pts.append(route[route.size() - 1])
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		var dir := (b - a)
		if dir.length() < 0.01:
			continue
		var right := dir.normalized().cross(Vector3.UP) * RIBBON_WIDTH * 0.5
		var y := Vector3.UP * 0.09
		var quad := [a - right + y, a + right + y, b + right + y, a - right + y, b + right + y, b - right + y]
		for v in quad:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mesh := st.commit()
	_ribbon.mesh = mesh
	_ribbon.material_override = _ribbon_mat
