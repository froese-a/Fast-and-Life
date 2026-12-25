class_name SiteBuilder
extends RefCounted
## Baut Anlagen wie Flughafen und Hafen aus einfachen Körpern. Alles landet in vier Netzen
## (Boden, Bauteile, Glas, Lichter), damit das Handy nur wenige Zeichenaufrufe braucht.

var _floor := SurfaceTool.new()
var _solid := SurfaceTool.new()
var _glass := SurfaceTool.new()
var _light := SurfaceTool.new()
var _used := {}
var body := StaticBody3D.new()
var labels: Array[Label3D] = []


func _init() -> void:
	for st in [_floor, _solid, _glass, _light]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_used[st] = true
	# Godot zeichnet Vorderseiten im Uhrzeigersinn
	var order := [a, c, b, a, d, c] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c, a, c, d]
	for v in order:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


## Ebene Fläche auf dem Boden (Rollfeld, Markierung)
func floor_rect(r: Rect2, y: float, col: Color) -> void:
	_quad(_floor, Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP, col)


## Pfeil auf dem Boden, zeigt in x-Richtung dir (1 oder -1)
func arrow(x: float, z: float, dir: float, col: Color) -> void:
	for s in [-1.0, 1.0]:
		var tip := Vector3(x + dir * 5.0, 0.05, z)
		var back := Vector3(x, 0.05, z + s * 3.2)
		_quad(_floor, tip, back, back - Vector3(dir * 1.8, 0, 0), tip - Vector3(dir * 1.8, 0, 0), Vector3.UP, col)


func floor_ring(c: Vector2, r0: float, r1: float, y: float, col: Color, n := 28) -> void:
	for k in n:
		var a := Vector2.from_angle(k * TAU / n)
		var b := Vector2.from_angle((k + 1) * TAU / n)
		var p := [c + a * r0, c + b * r0, c + b * r1, c + a * r1]
		_quad(_floor, Vector3(p[0].x, y, p[0].y), Vector3(p[1].x, y, p[1].y), Vector3(p[2].x, y, p[2].y), Vector3(p[3].x, y, p[3].y), Vector3.UP, col)


## Quader: Mitte der Grundfläche, Größe, Drehung. solid = mit Kollision. what: "", "glass", "light"
func box(base: Vector3, size: Vector3, col: Color, solid := false, yaw := 0.0, what := "") -> void:
	var st: SurfaceTool = {"": _solid, "glass": _glass, "light": _light}[what]
	var xf := Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size.y * 0.5, 0))
	var h := size * 0.5
	for ax in 3:
		for s in [-1.0, 1.0]:
			if ax == 1 and s < 0.0 and base.y < 0.1:
				continue     # Unterseite sieht niemand
			var n := Vector3.ZERO
			n[ax] = s
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o := n * h[ax]
			_quad(st, xf * (o - u - v), xf * (o + u - v), xf * (o + u + v), xf * (o - u + v), xf.basis * n, col)
	if solid:
		collide(base, size, yaw)


func collide(base: Vector3, size: Vector3, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size.y * 0.5, 0))
	body.add_child(cs)


## Balken von a nach b (Kranarme, Streben)
func beam(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * w * 0.5
	var v := d.cross(u).normalized() * w * 0.5
	for q in [[u, v], [v, -u], [-u, -v], [-v, u]]:
		var s: Vector3 = q[0]
		var n: Vector3 = q[1]
		_quad(_solid, a + n + s, a + n - s, b + n - s, b + n + s, n.normalized(), col)


## Zylinder oder Kegelstumpf, senkrecht
func cyl(base: Vector3, r0: float, r1: float, h: float, col: Color, solid := false, n := 16, what := "") -> void:
	var st: SurfaceTool = {"": _solid, "glass": _glass, "light": _light}[what]
	var top := base + Vector3(0, h, 0)
	for k in n:
		var a := Vector3(cos(k * TAU / n), 0, sin(k * TAU / n))
		var b := Vector3(cos((k + 1) * TAU / n), 0, sin((k + 1) * TAU / n))
		_quad(st, base + a * r0, base + b * r0, top + b * r1, top + a * r1, (a + b).normalized(), col)
		_quad(st, top, top + a * r1, top + (a + b).normalized() * r1, top + b * r1, Vector3.UP, col)
	if solid:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r0, r1)
		sh.height = h
		cs.shape = sh
		cs.position = base + Vector3(0, h * 0.5, 0)
		body.add_child(cs)


## Halle mit rundem Dach, vorn (+Z) offen: Mitte der Grundfläche, Breite, Tiefe, Wandhöhe, Dachhöhe
func hangar(c: Vector3, w: float, d: float, wall: float, rise: float, col: Color, inner: Color) -> void:
	var t := 0.5
	for s in [-1.0, 1.0]:
		box(c + Vector3(s * (w - t) * 0.5, 0, 0), Vector3(t, wall, d), col, true)
	box(c + Vector3(0, 0, -(d - t) * 0.5), Vector3(w, wall, t), col, true)
	var n := 12
	var z0 := c.z - d * 0.5
	var z1 := c.z + d * 0.5
	for k in n:
		var a := PI * k / n
		var b := PI * (k + 1) / n
		var p := Vector3(c.x - cos(a) * w * 0.5, wall + sin(a) * rise, 0)
		var q := Vector3(c.x - cos(b) * w * 0.5, wall + sin(b) * rise, 0)
		var m := Vector3(-(cos(a) + cos(b)), sin(a) + sin(b), 0).normalized()
		_quad(_solid, Vector3(p.x, p.y, z0), Vector3(q.x, q.y, z0), Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1), m, col.lightened(0.15))
		_quad(_solid, Vector3(p.x, p.y - 0.15, z0), Vector3(q.x, q.y - 0.15, z0), Vector3(q.x, q.y - 0.15, z1), Vector3(p.x, p.y - 0.15, z1), -m, inner)
		# Rückwand unter dem Bogen
		for f in [[z0, Vector3.FORWARD], [z0 + t, Vector3.BACK]]:
			_quad(_solid, Vector3(p.x, wall - 0.1, f[0]), Vector3(q.x, wall - 0.1, f[0]), Vector3(q.x, q.y, f[0]), Vector3(p.x, p.y, f[0]), f[1], col.darkened(0.1))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(p.distance_to(q), 0.3, d)
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.BACK, atan2(q.y - p.y, q.x - p.x)), Vector3((p.x + q.x) * 0.5, (p.y + q.y) * 0.5, c.z))
		body.add_child(cs)


## Schiffsrumpf: Umriss (x, z) im Uhrzeigersinn, von y0 bis y1
func hull(poly: Array, y0: float, y1: float, col: Color, deck: Color) -> void:
	var c := Vector2.ZERO
	for p in poly:
		c += p / poly.size()
	for k in poly.size():
		var p: Vector2 = poly[k]
		var q: Vector2 = poly[(k + 1) % poly.size()]
		var e := (q - p).normalized()
		var n := Vector3(e.y, 0, -e.x)
		if n.dot(Vector3(p.x + q.x - 2 * c.x, 0, p.y + q.y - 2 * c.y)) < 0.0:
			n = -n
		_quad(_solid, Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y), n, col)
		_quad(_solid, Vector3(c.x, y1 - 0.02, c.y), Vector3(p.x, y1 - 0.02, p.y), Vector3((p.x + q.x) * 0.5, y1 - 0.02, (p.y + q.y) * 0.5), Vector3(q.x, y1 - 0.02, q.y), Vector3.UP, deck)


func label(text: String, pos: Vector3, yaw: float, size: int, col: Color, flat := false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 0
	l.pixel_size = 0.02
	l.modulate = col
	l.position = pos
	l.rotation = Vector3(-PI / 2 if flat else 0.0, yaw, 0)
	l.double_sided = false
	labels.append(l)


func commit(parent: Node3D) -> void:
	parent.add_child(body)
	for l in labels:
		parent.add_child(l)
	if _used.has(_floor):
		var mi := MeshInstance3D.new()
		mi.mesh = _floor.commit()
		mi.material_override = Gfx.surface_material(true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	if _used.has(_solid):
		var mi := MeshInstance3D.new()
		mi.mesh = _solid.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.75
		mi.set_surface_override_material(0, m)
		parent.add_child(mi)
	if _used.has(_glass):
		var mi := MeshInstance3D.new()
		mi.mesh = _glass.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.metallic = 0.6
		m.roughness = 0.12
		m.emission_enabled = true
		m.emission = Color(0.12, 0.16, 0.2)
		mi.set_surface_override_material(0, m)
		parent.add_child(mi)
	if _used.has(_light):
		var mi := MeshInstance3D.new()
		mi.mesh = _light.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.set_surface_override_material(0, m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
