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
var _edges: Array = []          # pro Knoten: Array von [Nachbar, Länge]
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
	_nodes.append(Vector3(p.x, 0, p.z))
	_edges.append([])
	return _nodes.size() - 1


func _link(a: int, b: int) -> void:
	var d := _nodes[a].distance_to(_nodes[b])
	_edges[a].append([b, d])
	_edges[b].append([a, d])


func _build_graph() -> void:
	# Stadtkreuzungen
	var grid := {}
	for i in City.NX:
		for j in City.NZ:
			grid[Vector2i(i, j)] = _add_node(city.node_pos(i, j))
	for i in City.NX:
		for j in City.NZ:
			if i + 1 < City.NX:
				_link(grid[Vector2i(i, j)], grid[Vector2i(i + 1, j)])
			if j + 1 < City.NZ:
				_link(grid[Vector2i(i, j)], grid[Vector2i(i, j + 1)])
	# Rennstrecke als Ring aus Punkten
	var n := int(track.length / 15.0)
	var first := -1
	var prev := -1
	var conn_end := Vector3(City.CONNECTOR_X, 0, City.CONNECTOR_Z_END)
	var best_track := -1
	var best_d := INF
	for k in n:
		var id := _add_node(track.sample(track.length * k / n).pos)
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
	# Zubringer: unterste Kreuzung auf der Zubringer-Achse bis zur Strecke
	var ci := int(round((City.CONNECTOR_X - City.ORIGIN.x) / City.SPACING))
	var c_end := _add_node(conn_end)
	_link(grid[Vector2i(ci, City.NZ - 1)], c_end)
	_link(c_end, best_track)


## Nächster Punkt auf einer Kante: [Punkt, Kante a, Kante b]
func _snap(p: Vector3) -> Array:
	p.y = 0.0
	var best := [Vector3.ZERO, 0, 0]
	var best_d := INF
	for a in _nodes.size():
		for e in _edges[a]:
			var b: int = e[0]
			if b < a:
				continue
			var q := Geometry3D.get_closest_point_to_segment(p, _nodes[a], _nodes[b])
			var d := q.distance_to(p)
			if d < best_d:
				best_d = d
				best = [q, a, b]
	return best


## Kürzester Weg von p nach q (Dijkstra). Gibt Punktliste zurück.
func find_path(p: Vector3, q: Vector3) -> PackedVector3Array:
	var s := _snap(p)
	var t := _snap(q)
	var count := _nodes.size()
	var start := count
	var goal := count + 1
	var pos := _nodes.duplicate()
	pos.append(s[0])
	pos.append(t[0])
	var extra := {}   # zusätzliche Kanten für Start und Ziel
	extra[start] = [[s[1], pos[start].distance_to(pos[s[1]])], [s[2], pos[start].distance_to(pos[s[2]])]]
	extra[goal] = []
	for k in [t[1], t[2]]:
		if not extra.has(k):
			extra[k] = []
		extra[k].append([goal, pos[k].distance_to(pos[goal])])
	# Start und Ziel auf derselben Kante: direkt verbinden
	if (s[1] == t[1] and s[2] == t[2]) or (s[1] == t[2] and s[2] == t[1]):
		extra[start].append([goal, pos[start].distance_to(pos[goal])])
	var dist := {}
	var prev := {}
	dist[start] = 0.0
	var open := [start]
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
		if u == goal:
			break
		var nbrs: Array = []
		if u < count:
			nbrs.append_array(_edges[u])
		if extra.has(u):
			nbrs.append_array(extra[u])
		for e in nbrs:
			var v: int = e[0]
			var nd: float = dist[u] + e[1]
			if not dist.has(v) or nd < dist[v]:
				dist[v] = nd
				prev[v] = u
				open.append(v)
	var out := PackedVector3Array()
	if not prev.has(goal):
		return out
	var cur := goal
	while cur != start:
		out.insert(0, pos[cur])
		cur = prev[cur]
	out.insert(0, pos[start])
	out.append(Vector3(q.x, 0, q.z))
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
		route[0] = Vector3(player.global_position.x, 0, player.global_position.z)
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
