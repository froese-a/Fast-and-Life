class_name Navigation
extends Node3D
## Navi: Straßennetz als Graph (Stadtkreuzungen, Zubringer, Rennstrecke).
## Berechnet den kürzesten Weg zu einem Ziel und zeigt ihn als grüne Linie
## auf der Straße, auf der Minikarte und auf der großen Karte.

signal arrived

const RIBBON_WIDTH := 2.4
const RIBBON_LEN := 260.0       ## so weit voraus wird die Linie auf der Straße gezeichnet
const RIBBON_STEP := 2.0
const CORNER_R := 7.0           ## Abbiegungen werden zu Bögen
const LANE_OFFSET := 3.0        ## Linie liegt auf der rechten Fahrspur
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
var _ribbon_mat: ShaderMaterial
var _timer := 0.0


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
	_ribbon.visible = GameSettings.show_nav_line
	if route.size() < 2 or not GameSettings.show_nav_line:
		_ribbon.mesh = null
		return
	# Gesamtlänge (für "Meter bis zum Ziel", damit die Pfeile beim Neuberechnen nicht springen)
	var total := 0.0
	for k in range(1, route.size()):
		total += route[k - 1].distance_to(route[k])
	var pts := _ribbon_points()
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
		c.y = _ground_y(space, c) + 0.08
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
	var snap: Vector3 = _snap(start)[0]
	snap.y = 0.0
	if snap.distance_to(mid[0]) > 1.0:
		mid.insert(0, snap)
	var center := _round_and_sample(mid, RIBBON_LEN + 20.0)
	if center.size() < 2:
		return center
	var rights := _point_rights(center)
	var lane: Array[Vector3] = []
	for k in center.size():
		lane.append(center[k] + rights[k] * LANE_OFFSET)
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
	var hit := space.intersect_ray(q)
	if hit.is_empty() or not (hit.collider is StaticBody3D):
		return base
	return hit.position.y
