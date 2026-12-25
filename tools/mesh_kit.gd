class_name MeshKit
extends RefCounted
## Kleiner Baukasten für Modelle aus Code (für tools/build_vehicles.gd): Körper aus
## Querschnitten, Rohre, Räder, Kästen. Alle Teile sammeln sich je Material, die Normalen
## sind weich, scharfe Kanten (über crease Grad) bleiben scharf.

const SEG := 20

var _parts := {}        ## Material -> [Punkte, Normalen]


# ---------------------------------------------------------------- Formen (Dreieckslisten)

## Querschnitt als Super-Ellipse in der Ebene z. s = [z, y Mitte, halbe Breite, Höhe oben, Höhe unten, Form (2 = rund, 4 = kantig)]
static func ring(s: Array, x := 0.0, seg := SEG) -> PackedVector3Array:
	var out := PackedVector3Array()
	var e: float = 2.0 / (s[5] if s.size() > 5 else 2.0)
	for k in seg:
		var a := TAU * k / seg
		var c := cos(a)
		var sn := sin(a)
		var px: float = signf(c) * pow(absf(c), e) * s[2]
		var py: float = signf(sn) * pow(absf(sn), e) * (s[3] if sn >= 0.0 else s[4])
		out.append(Vector3(x + px, s[1] + py, s[0]))
	return out


## Körper aus mehreren Querschnitten (siehe ring), dazwischen weich verbunden
static func loft(secs: Array, x := 0.0, smooth := 3, seg := SEG) -> PackedVector3Array:
	var rings := []
	for i in secs.size() - 1:
		for j in smooth:
			var t := float(j) / smooth
			var s := []
			for q in 6:
				s.append(cubic_interpolate(_v(secs, i, q), _v(secs, i + 1, q), _v(secs, maxi(i - 1, 0), q), _v(secs, mini(i + 2, secs.size() - 1), q), t))
			for q in [2, 3, 4]:
				s[q] = maxf(s[q], 0.002)
			s[5] = maxf(s[5], 1.5)
			rings.append(ring(s, x, seg))
	var last := []
	for q in 6:
		last.append(_v(secs, secs.size() - 1, q))
	rings.append(ring(last, x, seg))
	return skin(rings)


static func _v(secs: Array, i: int, q: int) -> float:
	return secs[i][q] if secs[i].size() > q else 2.0


## Ringe mit gleich vielen Punkten verbinden und an den Enden schließen
static func skin(rings: Array) -> PackedVector3Array:
	var t := PackedVector3Array()
	var n: int = rings[0].size()
	for i in rings.size() - 1:
		for k in n:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][(k + 1) % n]
			var c: Vector3 = rings[i + 1][(k + 1) % n]
			var d: Vector3 = rings[i + 1][k]
			t.append_array([a, b, c, a, c, d])
	for e in [0, rings.size() - 1]:
		var m := Vector3.ZERO
		for p in rings[e]:
			m += p
		m /= n
		for k in n:
			var a2: Vector3 = rings[e][k]
			var b2: Vector3 = rings[e][(k + 1) % n]
			t.append_array([m, b2, a2] if e == 0 else [m, a2, b2])
	return t


## Tragfläche: von der Wurzel zur Spitze. r/t = [Vorderkante (Vector3), Tiefe, Dicke]
static func wing(r: Array, t: Array) -> PackedVector3Array:
	var rings := []
	var dir: Vector3 = (t[0] - r[0])
	dir.z = 0.0
	dir = dir.normalized()
	var up := Vector3(-dir.y, dir.x, 0.0)      # senkrecht zur Fläche
	for s in [r, t]:
		var pts := PackedVector3Array()
		for q in [[0.0, 0.0], [0.04, 0.55], [0.25, 1.0], [0.6, 0.7], [1.0, 0.06], [1.0, -0.06], [0.6, -0.5], [0.25, -0.6], [0.04, -0.4]]:
			pts.append(s[0] + Vector3(0, 0, -s[1] * q[0]) + up * s[2] * 0.5 * q[1])
		rings.append(pts)
	return skin(rings)


## Rohr entlang von Punkten
static func tube(pts: Array, r: float, seg := 8) -> PackedVector3Array:
	var rings := []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var d := (b - a).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := d.cross(u)
		var pr := PackedVector3Array()
		for k in seg:
			var an := TAU * k / seg
			pr.append(pts[i] + (u * cos(an) + w * sin(an)) * r)
		rings.append(pr)
	return skin(rings)


## Kegelstumpf von a nach b
static func cone(a: Vector3, b: Vector3, ra: float, rb: float, seg := 16) -> PackedVector3Array:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var rings := []
	for e in [[a, ra], [b, rb]]:
		var pr := PackedVector3Array()
		for k in seg:
			var an := TAU * k / seg
			pr.append(e[0] + (u * cos(an) + w * sin(an)) * maxf(e[1], 0.001))
		rings.append(pr)
	return skin(rings)


## Kasten (optional gedreht), leicht schmaler oben mit taper
static func box(size: Vector3, pos: Vector3, rot := Vector3.ZERO, taper := 1.0) -> PackedVector3Array:
	var h := size * 0.5
	var b := Basis.from_euler(rot)
	var rings := []
	for y in [-1.0, 1.0]:
		var f := 1.0 if y < 0.0 else taper
		var pr := PackedVector3Array()
		for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			pr.append(pos + b * Vector3(h.x * q[0] * f, h.y * y, h.z * q[1] * f))
		rings.append(pr)
	return skin(rings)


## Ring (Reifen, Felge) um die x-Achse: großer Radius, Dicke radial, Dicke in x
static func torus(c: Vector3, rad: float, tr: float, tx: float, seg := 28, sub := 10, form := 2.0) -> PackedVector3Array:
	var t := PackedVector3Array()
	var grid := []
	for i in seg:
		var a := TAU * i / seg
		var row := PackedVector3Array()
		for j in sub:
			var b := TAU * j / sub
			var cb := signf(cos(b)) * pow(absf(cos(b)), 2.0 / form)
			var sb := signf(sin(b)) * pow(absf(sin(b)), 2.0 / form)
			var r := rad + cb * tr
			row.append(c + Vector3(sb * tx, sin(a) * r, cos(a) * r))
		grid.append(row)
	for i in seg:
		for j in sub:
			var p0: Vector3 = grid[i][j]
			var p1: Vector3 = grid[(i + 1) % seg][j]
			var p2: Vector3 = grid[(i + 1) % seg][(j + 1) % sub]
			var p3: Vector3 = grid[i][(j + 1) % sub]
			t.append_array([p0, p1, p2, p0, p2, p3])
	return t


## Kugel bzw. Ellipsoid
static func ball(c: Vector3, r: Vector3, seg := 14) -> PackedVector3Array:
	var rings := []
	var n := 8
	for i in range(1, n):
		var a := PI * i / n
		var pr := PackedVector3Array()
		for k in seg:
			var b := TAU * k / seg
			pr.append(c + Vector3(sin(a) * cos(b) * r.x, -cos(a) * r.y, sin(a) * sin(b) * r.z))
		rings.append(pr)
	return skin(rings)


static func mirror(t: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for v in t:
		out.append(Vector3(-v.x, v.y, v.z))
	return out


# ---------------------------------------------------------------- Sammeln

## Teil hinzufügen. both: auch auf der anderen Seite (gespiegelt an x = 0)
func add(mat: Material, tris: PackedVector3Array, both := false, crease := 38.0) -> void:
	_put(mat, tris, crease)
	if both:
		_put(mat, mirror(tris), crease)


func _put(mat: Material, src: PackedVector3Array, crease: float) -> void:
	var tris := src.duplicate()
	# Außenseite bestimmen: Vorzeichen des Volumens (alle Teile sind geschlossen)
	var vol := 0.0
	for i in range(0, tris.size(), 3):
		vol += tris[i].dot(tris[i + 1].cross(tris[i + 2]))
	if vol > 0.0:           # Godot: Vorderseite im Uhrzeigersinn
		for i in range(0, tris.size(), 3):
			var tmp := tris[i + 1]
			tris[i + 1] = tris[i + 2]
			tris[i + 2] = tmp
	_shade(mat, tris, crease)


## Offene Fläche (Bordwand, Deck, Scheibe) hinzufügen. out: Punkt -> ungefähre Richtung nach außen
func add_open(mat: Material, src: PackedVector3Array, out: Callable, both := false, crease := 38.0) -> void:
	var tris := src.duplicate()
	for i in range(0, tris.size(), 3):
		var n := (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i])
		if n.dot(out.call((tris[i] + tris[i + 1] + tris[i + 2]) / 3.0)) > 0.0:
			var tmp := tris[i + 1]
			tris[i + 1] = tris[i + 2]
			tris[i + 2] = tmp
	_shade(mat, tris, crease)
	if both:
		add_open(mat, mirror(src), func(p: Vector3) -> Vector3:
			var d: Vector3 = out.call(Vector3(-p.x, p.y, p.z))
			return Vector3(-d.x, d.y, d.z), false, crease)


## Fläche zwischen Linien mit gleich vielen Punkten
static func sheet(lines: Array) -> PackedVector3Array:
	var t := PackedVector3Array()
	for i in lines.size() - 1:
		for k in lines[i].size() - 1:
			t.append_array([lines[i][k], lines[i][k + 1], lines[i + 1][k + 1], lines[i][k], lines[i + 1][k + 1], lines[i + 1][k]])
	return t


## Normalen berechnen (weich bis crease Grad) und beim Material ablegen
func _shade(mat: Material, tris: PackedVector3Array, crease: float) -> void:
	var fn := PackedVector3Array()
	var at := {}
	for i in range(0, tris.size(), 3):
		var n := (tris[i + 2] - tris[i]).cross(tris[i + 1] - tris[i])
		fn.append(n)
		for j in 3:
			var key := Vector3i((tris[i + j] * 5000.0).round())
			at.get_or_add(key, []).append(i / 3)
	var lim := cos(deg_to_rad(crease))
	if not _parts.has(mat):
		_parts[mat] = [PackedVector3Array(), PackedVector3Array()]
	for i in range(0, tris.size(), 3):
		var me := fn[i / 3]
		if me.length_squared() < 1e-14:
			continue
		var mn := me.normalized()
		for j in 3:
			var sum := Vector3.ZERO
			for f: int in at[Vector3i((tris[i + j] * 5000.0).round())]:
				if fn[f].length_squared() > 1e-14 and fn[f].normalized().dot(mn) > lim:
					sum += fn[f]
			_parts[mat][0].append(tris[i + j])
			_parts[mat][1].append(sum.normalized())


## Fertiger Knoten. frame: Lage des Knotens (Drehpunkt), die Teile sind in Modell-Koordinaten gebaut
func node(name: String, frame := Transform3D()) -> MeshInstance3D:
	var inv := frame.affine_inverse()
	var mesh := ArrayMesh.new()
	for mat: Material in _parts:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in _parts[mat][0].size():
			st.set_normal((inv.basis * _parts[mat][1][i]).normalized())
			st.add_vertex(inv * _parts[mat][0][i])
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	_parts.clear()
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.transform = frame
	return mi
