class_name Dealership
extends Node3D
## Autohaus „Sunset Motors“: Glas-Pavillon mit beleuchteter Ausstellung, geschwungenem Dach und
## Sonnen-Logo, daneben der Auslieferungsbau. Davor Vorplatz mit Drehscheibe und Neuwagen.
## Lokale Achsen: +Z zeigt zur Straße, der Mittelpunkt des Grundstücks (0, 0) bleibt frei.

const SHADER := preload("res://scripts/dealership.gdshader")
const FULL_CARS := 65.0        ## bis hierhin volle Automodelle, dahinter die einfachen
const BLOCK_W := 10.0          ## Breite des Auslieferungsbaus
const CREAM := Color(0.93, 0.89, 0.82)
const CORAL := Color(0.86, 0.36, 0.25)
const PLUM := Color(0.17, 0.1, 0.19)
const BERRY := Color(0.42, 0.2, 0.36)      ## Rückwand der Ausstellung
const DARK := Color(0.1, 0.1, 0.12)
const YELLOW := Color(1.0, 0.82, 0.3)
const ORANGE := Color(1.0, 0.45, 0.16)
const PINK := Color(0.98, 0.18, 0.46)
const WARM := Color(1.0, 0.93, 0.8)

## Neuwagen: auf der Drehscheibe, im Pavillon (von links), draußen (von links)
const STAR := "halcyon_phantom"
const INSIDE := ["vortex_gt", "halcyon_mirage", "voltline_spark", "vortex_classic"]
const OUTSIDE := ["marlin_s", "kestrel_sprint", "pico", "mesa_trail", "crest_classic", "bulldog_v8"]

var half := 25.0                         ## halbe Seitenlänge des Grundstücks
var palm_spots: Array[Vector2] = []      ## Palmen (lokal), gepflanzt von City
var shapes: Array = []                   ## Kollision (lokal): [Shape3D, Transform3D]

var _st := SurfaceTool.new()
var _glass := SurfaceTool.new()
var _floor := SurfaceTool.new()
var _mat: ShaderMaterial
var _car_mat: ShaderMaterial
var _at := Transform3D()     # Lage des Bauteils, das gerade entsteht (gedrehtes Schild)
var _table: Node3D
var _x0: float           # Pavillon: links, rechts, hinten, vorne
var _x1: float
var _zb: float
var _zf: float


func _ready() -> void:
	# Drehscheibe dreht sich langsam, eine Runde in 24 Sekunden
	create_tween().set_loops().tween_property(_table, "rotation:y", TAU, 24.0).from(0.0)


## Alles aufbauen, bevor der Knoten in die Welt kommt. h: halbe Seitenlänge des Grundstücks
func build(h: float) -> void:
	half = h
	_x0 = -h + 3.5
	_x1 = h - 2.0 - BLOCK_W
	_zb = -h + 2.0
	_zf = _zb + minf(17.0, h - 8.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_car_mat = _mat.duplicate()
	_car_mat.set_shader_parameter("lift", 0.22)
	for st in [_st, _glass, _floor]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_floor()
	_build_pavilion()
	_build_roof()
	_build_sun(Vector3(_x0 + 8.0, _roof_y(_zf - 0.5), _zf - 0.5), 5.6, 0.0)
	_build_interior()
	_build_block()
	_build_forecourt()
	# Schild an der Ecke, leicht zur Seitenstraße gedreht
	_at = Transform3D(Basis(Vector3.UP, -0.5), Vector3(-h + 3.0, 0, h - 3.0))
	_build_pylon(Vector3.ZERO)
	_at = Transform3D()
	_commit()


# ---------------------------------------------------------------- Bausteine

func _face(st: SurfaceTool, pts: Array, n: Vector3, col: Color, glow := 0.0, rough := 0.7, metal := 0.0) -> void:
	# Godot zeichnet Vorderseiten im Uhrzeigersinn
	var flip: bool = (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(n) > 0.0
	for k in range(1, pts.size() - 1):
		for v in ([pts[0], pts[k + 1], pts[k]] if flip else [pts[0], pts[k], pts[k + 1]]):
			st.set_color(Color(col, glow))
			st.set_uv(Vector2(rough, metal))
			st.set_normal(_at.basis * n)
			st.add_vertex(_at * v)


## Quader: Mitte der Grundfläche, Größe, Drehung
func _box(base: Vector3, size: Vector3, col: Color, glow := 0.0, yaw := 0.0, rough := 0.7, metal := 0.0) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size.y * 0.5, 0))
	var h := size * 0.5
	for ax in 3:
		var u := Vector3.ZERO
		u[(ax + 1) % 3] = h[(ax + 1) % 3]
		var v := Vector3.ZERO
		v[(ax + 2) % 3] = h[(ax + 2) % 3]
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var o := n * h[ax]
			_face(_st, [xf * (o - u - v), xf * (o + u - v), xf * (o + u + v), xf * (o - u + v)], xf.basis * n, col, glow, rough, metal)


func _beam(a: Vector3, b: Vector3, w: float, col: Color, glow := 0.0) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * w * 0.5
	var v := d.cross(u).normalized() * w * 0.5
	for q in [[u, v], [v, -u], [-u, -v], [-v, u]]:
		_face(_st, [a + q[1] + q[0], a + q[1] - q[0], b + q[1] - q[0], b + q[1] + q[0]], q[1].normalized(), col, glow, 0.4)


## Senkrechter Zylinder oder Kegel mit Deckel
func _cyl(base: Vector3, r0: float, r1: float, h: float, col: Color, glow := 0.0, n := 32, rough := 0.5, metal := 0.0) -> void:
	var top := base + Vector3(0, h, 0)
	for k in n:
		var a := Vector3(cos(k * TAU / n), 0, sin(k * TAU / n))
		var b := Vector3(cos((k + 1) * TAU / n), 0, sin((k + 1) * TAU / n))
		_face(_st, [base + a * r0, base + b * r0, top + b * r1, top + a * r1], (a + b).normalized(), col, glow, rough, metal)
		if r1 > 0.0:
			_face(_st, [top, top + a * r1, top + b * r1], Vector3.UP, col, glow, rough, metal)


func _ring(c: Vector3, r0: float, r1: float, up: Vector3, col: Color, glow: float, n := 32) -> void:
	for k in n:
		var a := Vector3(cos(k * TAU / n), 0, sin(k * TAU / n))
		var b := Vector3(cos((k + 1) * TAU / n), 0, sin((k + 1) * TAU / n))
		_face(_st, [c + a * r0, c + b * r0, c + b * r1, c + a * r1], up, col, glow)


## Bodenfläche mit der Struktur der Straßen und Gehwege
func _pave(r: Rect2, y: float, col: Color) -> void:
	_face(_floor, [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)], Vector3.UP, col, 1.0)


func _collide_box(base: Vector3, size: Vector3, yaw := 0.0) -> void:
	var s := BoxShape3D.new()
	s.size = size
	shapes.append([s, _at * Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size.y * 0.5, 0))])


func _collide_cyl(base: Vector3, r: float, h: float) -> void:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	shapes.append([s, Transform3D(Basis(), base + Vector3(0, h * 0.5, 0))])


## Linker Umriss: hinten rechts, hinten links (Radius rb), vorne links (Radius rf), vorne rechts
static func _outline(x0: float, x1: float, zb: float, zf: float, rb: float, rf: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(x1, zb)])
	for k in 7:
		out.append(Vector2(x0 + rb, zb + rb) + Vector2.from_angle(-PI * 0.5 - PI * 0.5 * k / 6.0) * rb)
	for k in 13:
		out.append(Vector2(x0 + rf, zf - rf) + Vector2.from_angle(PI - PI * 0.5 * k / 12.0) * rf)
	out.append(Vector2(x1, zf))
	return out


## Farbverlauf des Sonnenuntergangs: t = 0 unten (pink) bis 1 oben (gelb)
static func _sunset(t: float) -> Color:
	return PINK.lerp(ORANGE, t * 2.0) if t < 0.5 else ORANGE.lerp(YELLOW, t * 2.0 - 1.0)


## Unterkante des Dachs: steigt zur Straße hin an
func _roof_y(z: float) -> float:
	return remap(z, _zb, _zf, 5.4, 7.2)


# ---------------------------------------------------------------- Gebäude

func _build_floor() -> void:
	var h := half
	_pave(Rect2(-h, -h, h * 2, h * 2), 0.05, Color(0.27, 0.27, 0.285))
	# Helle Platten vor dem Pavillon und unter den Neuwagen
	_pave(Rect2(-h + 0.6, -h + 0.6, h * 2 - 1.2, _zf + 3.6 + h - 0.6), 0.075, Color(0.6, 0.57, 0.53))
	for s in [-1.0, 1.0]:
		var x: float = -h + 0.6 if s < 0.0 else 9.0
		_pave(Rect2(x, h - 13.5, h - 9.6, 11.9), 0.075, Color(0.6, 0.57, 0.53))
		_pave(Rect2(x, h - 13.8, h - 9.6, 0.3), 0.08, CORAL)
	_pave(Rect2(-h + 0.6, _zf + 4.2, h * 2 - 1.2, 0.3), 0.08, CORAL)


func _build_pavilion() -> void:
	var o := _outline(_x0, _x1, _zb, _zf, 2.5, 7.0)
	var pts := PackedVector3Array()
	for k in o.size() - 1:
		var a := o[k]
		var b := o[k + 1]
		var d := (b - a).normalized()
		var n := Vector3(d.y, 0, -d.x)
		if n.dot(Vector3(a.x + b.x - _x0 - _x1, 0, a.y + b.y - _zb - _zf)) < 0.0:
			n = -n
		# Rückwand und hintere Ecke geschlossen, der Rest ist Glas
		var solid := k <= 6
		var parts := 1
		if not solid:
			parts = maxi(1, roundi(a.distance_to(b) / 3.0))
		for i in parts:
			var p := a.lerp(b, float(i) / parts)
			var q := a.lerp(b, float(i + 1) / parts)
			var p0 := Vector3(p.x, 0, p.y)
			var q0 := Vector3(q.x, 0, q.y)
			var pt := Vector3(p.x, _roof_y(p.y), p.y)
			var qt := Vector3(q.x, _roof_y(q.y), q.y)
			if solid:
				_face(_st, [p0, q0, qt, pt], n, CREAM)
				_face(_st, [p0 - n * 0.3, q0 - n * 0.3, qt - n * 0.3, pt - n * 0.3], -n, BERRY, 0.4)
				continue
			_face(_glass, [p0, q0, qt, pt], n, Color.WHITE)
			# Sockel, Querriegel und schlanke Pfosten (in der Rundung nur jeder dritte)
			for y in [0.0, 4.6]:
				var th := 0.25 if y == 0.0 else 0.09
				var out := n * 0.09
				_face(_st, [p0 + out + Vector3.UP * y, q0 + out + Vector3.UP * y, q0 + out + Vector3.UP * (y + th), p0 + out + Vector3.UP * (y + th)], n, DARK, 0.0, 0.4, 0.4)
				_face(_st, [p0 + Vector3.UP * (y + th), q0 + Vector3.UP * (y + th), q0 + out + Vector3.UP * (y + th), p0 + out + Vector3.UP * (y + th)], Vector3.UP, DARK, 0.0, 0.4, 0.4)
				_face(_st, [p0 - out + Vector3.UP * y, q0 - out + Vector3.UP * y, q0 - out + Vector3.UP * (y + th), p0 - out + Vector3.UP * (y + th)], -n, DARK, 0.0, 0.4, 0.4)
			if parts > 1 or k % 3 == 0:
				_beam(p0, pt, 0.16, DARK)
	# Breiter Eingang in der Mitte des Glases: Rahmen und Vordach-Leuchte
	var ex := (_x0 + 7.0 + _x1) * 0.5
	for s in [-1.0, 1.0]:
		_box(Vector3(ex + s * 1.75, 0, _zf + 0.12), Vector3(0.3, 3.1, 0.4), ORANGE, 0.75)
	_box(Vector3(ex, 3.0, _zf + 0.12), Vector3(3.8, 0.3, 0.4), ORANGE, 0.75)
	_box(Vector3(ex, 0, _zf + 0.1), Vector3(0.1, 3.0, 0.2), DARK)
	# Rückseite an der hinteren Straße: Streifen im Verlauf der Abendsonne
	for k in 5:
		var w := (_x1 - _x0 - 4.0)
		_box(Vector3(_x1 - w * 0.5, 0.7 + k * 0.42, _zb - 0.04), Vector3(w, 0.26, 0.1), _sunset(k / 4.0), 0.35)
	# Kollision: ein gewölbter Körper nach dem Umriss
	for p in o:
		pts.append(Vector3(p.x, 0, p.y))
		pts.append(Vector3(p.x, 7.0, p.y))
	var cs := ConvexPolygonShape3D.new()
	cs.points = pts
	shapes.append([cs, Transform3D()])


func _build_roof() -> void:
	var o := _outline(_x0 - 1.4, _x1 + 0.2, _zb - 0.6, _zf + 3.0, 3.4, 9.0)
	var th := 0.75
	var top := func(p: Vector2) -> Vector3: return Vector3(p.x, _roof_y(p.y) + th, p.y)
	var bot := func(p: Vector2) -> Vector3: return Vector3(p.x, _roof_y(p.y), p.y)
	var slope := (_roof_y(1.0) - _roof_y(0.0))
	var up := Vector3(0, 1, -slope).normalized()
	var tri := Geometry2D.triangulate_polygon(o)
	for k in range(0, tri.size(), 3):
		var a := o[tri[k]]
		var b := o[tri[k + 1]]
		var c := o[tri[k + 2]]
		_face(_st, [top.call(a), top.call(b), top.call(c)], up, Color(0.8, 0.78, 0.74), 0.0, 0.9)
		_face(_st, [bot.call(a), bot.call(b), bot.call(c)], -up, Color(0.95, 0.88, 0.78), 0.3, 0.8)
	for k in o.size() - 1:
		var a := o[k]
		var b := o[k + 1]
		var d := (b - a).normalized()
		var n := Vector3(-d.y, 0, d.x)
		if n.dot(Vector3(a.x + b.x - _x0 - _x1, 0, a.y + b.y - _zb - _zf)) < 0.0:
			n = -n
		var parts := maxi(1, int(a.distance_to(b) / 2.0))
		for i in parts:
			var p := a.lerp(b, float(i) / parts)
			var q := a.lerp(b, float(i + 1) / parts)
			_face(_st, [bot.call(p), bot.call(q), top.call(q), top.call(p)], n, Color(0.97, 0.95, 0.91))
			# Leuchtband im Verlauf, läuft um die ganze Dachkante
			var t := clampf(((p.x + q.x) * 0.5 - _x0) / (_x1 - _x0), 0.0, 1.0)
			var e := n * 0.06
			_face(_st, [bot.call(p) + e + Vector3.UP * 0.12, bot.call(q) + e + Vector3.UP * 0.12,
				bot.call(q) + e + Vector3.UP * 0.34, bot.call(p) + e + Vector3.UP * 0.34], n, _sunset(1.0 - t), 0.95)
	# V-Stützen unter dem Vordach
	var zc := _zf + 2.0
	var n_v := 4
	for k in n_v:
		var x := lerpf(_x0 + 9.0, _x1 - 2.5, float(k) / (n_v - 1))
		for s in [-1.0, 1.0]:
			_beam(Vector3(x, 0, zc), Vector3(x + s * 1.3, _roof_y(zc) + 0.1, zc), 0.26, Color(0.97, 0.95, 0.91))
		_cyl(Vector3(x, 0, zc), 0.45, 0.4, 0.3, DARK, 0.0, 12)
		_collide_cyl(Vector3(x, 0, zc), 0.45, 5.0)
	# Schriftzug auf der Dachkante
	var lx0 := _x0 + 15.0
	var w := _x1 - 0.6 - lx0
	_text("SUNSET MOTORS", Vector3(lx0 + w * 0.5, _roof_y(_zf + 2.2) + th + 0.35, _zf + 2.2), 0.0, w, Color(1.0, 0.9, 0.7), true, 2.9)
	_box(Vector3(lx0 + w * 0.5, _roof_y(_zf + 2.2) + th + 0.08, _zf + 2.2), Vector3(w, 0.14, 0.2), DARK)
	_text("SUNSET MOTORS", Vector3((_x0 + _x1) * 0.5, 3.4, _zb - 0.12), PI, minf(16.0, (_x1 - _x0) * 0.6), PLUM, false)


## Untergehende Sonne aus waagerechten Streifen, nach unten hin mit immer breiteren Lücken
func _build_sun(at: Vector3, r: float, y_off: float, thick := 0.4) -> void:
	var bands := [[0.0, 0.07], [0.15, 0.24], [0.31, 0.42], [0.48, 1.0]]
	for b in bands:
		var steps := maxi(1, ceili((b[1] - b[0]) * r / 0.22))
		for k in steps:
			var t0 := lerpf(b[0], b[1], float(k) / steps)
			var t1 := lerpf(b[0], b[1], float(k + 1) / steps)
			var w0 := sqrt(maxf(0.0, 1.0 - t0 * t0)) * r
			var w1 := sqrt(maxf(0.0, 1.0 - t1 * t1)) * r
			var col := _sunset((t0 + t1) * 0.5)
			for s in [-1.0, 1.0]:
				var z := Vector3(0, 0, thick * 0.5 * s)
				_face(_st, [at + z + Vector3(-w0, y_off + t0 * r, 0), at + z + Vector3(w0, y_off + t0 * r, 0),
					at + z + Vector3(w1, y_off + t1 * r, 0), at + z + Vector3(-w1, y_off + t1 * r, 0)], Vector3(0, 0, s), col, 0.9)
				_face(_st, [at + Vector3(w0 * s, y_off + t0 * r, -thick * 0.5), at + Vector3(w0 * s, y_off + t0 * r, thick * 0.5),
					at + Vector3(w1 * s, y_off + t1 * r, thick * 0.5), at + Vector3(w1 * s, y_off + t1 * r, -thick * 0.5)], Vector3(s, 0.2, 0).normalized(), CREAM, 0.3)
	# Träger zwischen den Streifen
	for s in [-0.5, 0.5]:
		_box(at + Vector3(s * r, 0, 0), Vector3(0.18, y_off + r * 0.7, thick * 0.5), DARK)


func _build_interior() -> void:
	var cx := (_x0 + _x1) * 0.5
	var o := _outline(_x0 + 0.1, _x1, _zb + 0.1, _zf - 0.1, 2.5, 7.0)
	var tri := Geometry2D.triangulate_polygon(o)
	for k in range(0, tri.size(), 3):
		var p: Array = []
		for i in 3:
			p.append(Vector3(o[tri[k + i]].x, 0.12, o[tri[k + i]].y))
		_face(_st, p, Vector3.UP, Color(0.84, 0.8, 0.74), 0.3, 0.12)
	# Rückwand innen: großes Sonnenmotiv und Lichtleisten
	var zi := _zb + 0.36
	_build_sun(Vector3(cx, 0.9, zi + 0.1), 3.7, 0.0, 0.1)
	for s in [-1.0, 1.0]:
		var bw := (_x1 - _x0) * 0.5 - 7.0
		for k in 4:
			_box(Vector3(cx + s * (4.4 + bw * 0.5), 0.95 + k * 0.62, zi), Vector3(bw, 0.16, 0.12), _sunset(k / 3.0), 0.8)
	# Wand zum Auslieferungsbau
	_box(Vector3(_x1 - 0.1, 0, (_zb + _zf) * 0.5), Vector3(0.2, 5.4, _zf - _zb), CREAM, 0.25)
	# Empfang
	var dx := (_x0 + 7.0 + _x1) * 0.5
	_box(Vector3(dx, 0.12, _zb + 3.4), Vector3(4.6, 1.05, 0.9), PLUM, 0.1, 0.0, 0.3)
	_box(Vector3(dx, 1.17, _zb + 3.4), Vector3(4.9, 0.08, 1.15), CREAM, 0.3, 0.0, 0.2)
	_box(Vector3(dx, 0.3, _zb + 3.88), Vector3(4.6, 0.1, 0.06), ORANGE, 1.0)
	_box(Vector3(dx - 1.2, 1.25, _zb + 3.4), Vector3(0.7, 0.45, 0.06), DARK, 0.0, 0.0, 0.2)
	# Neuwagen auf flachen Podesten, darüber Ringleuchten
	var n := INSIDE.size() if _x1 - _x0 > 29.0 else INSIDE.size() - 1
	for k in n:
		var x := lerpf(_x0 + 5.4, _x1 - 4.2, float(k) / (n - 1))
		var z := _zf - 4.6 - (1.2 if k % 2 == 1 else 0.0)
		if k == 0:
			z -= 1.2
		_cyl(Vector3(x, 0.12, z), 2.9, 2.9, 0.16, Color(0.95, 0.93, 0.9), 0.15, 40, 0.2)
		_ring(Vector3(x, 0.29, z), 2.7, 2.85, Vector3.UP, _sunset(1.0 - float(k) / n), 1.0, 40)
		_car(INSIDE[k], self, Vector3(x, 0.28, z), 0.45 if k % 2 == 0 else -0.45)
		_ring(Vector3(x, _roof_y(z) - 0.5, z), 1.5, 1.8, Vector3.DOWN, WARM, 1.0)
		_ring(Vector3(x, _roof_y(z) - 0.42, z), 1.4, 1.9, Vector3.UP, DARK, 0.0)


func _build_block() -> void:
	var c := Vector3((_x1 + half - 2.0) * 0.5, 0, (_zb + _zf + 1.4) * 0.5)
	var size := Vector3(BLOCK_W, 9.6, _zf + 1.4 - _zb)
	var zf := _zf + 1.4
	_box(c, size, CORAL, 0.0, 0.0, 0.85)
	_box(c + Vector3(0, size.y, 0), Vector3(size.x + 0.5, 0.35, size.z + 0.5), Color(0.97, 0.95, 0.91))
	_collide_box(c, size)
	# Tor zur Auslieferung
	_box(Vector3(c.x, 0, zf + 0.02), Vector3(6.0, 4.5, 0.2), PLUM)
	for k in 8:
		_box(Vector3(c.x, 0.08 + k * 0.51, zf + 0.1), Vector3(5.2, 0.45, 0.14), Color(0.78, 0.76, 0.74), 0.0, 0.0, 0.35, 0.5)
	_box(Vector3(c.x, 2.15, zf + 0.12), Vector3(5.2, 0.4, 0.14), WARM, 0.8)
	_box(Vector3(c.x, 4.5, zf + 0.35), Vector3(6.6, 0.16, 0.9), Color(0.97, 0.95, 0.91))
	_box(Vector3(c.x, 4.42, zf + 0.35), Vector3(5.8, 0.08, 0.5), WARM, 1.0)
	_text("AUSLIEFERUNG", Vector3(c.x, 5.0, zf + 0.12), 0.0, 5.4, Color(1.0, 0.95, 0.85), true)
	# Senkrechte Lamellen über dem Tor und an der Seite
	for k in 13:
		_box(Vector3(c.x - 4.5 + k * 0.75, 6.4, zf + 0.12), Vector3(0.2, 2.7, 0.3), CREAM)
	for k in int(size.z / 1.6):
		_box(Vector3(half - 1.95, 1.0, _zb + 1.2 + k * 1.6), Vector3(0.24, 7.6, 0.22), CREAM)
	# Hinten: Fensterband
	_box(Vector3(c.x, 5.6, _zb - 0.02), Vector3(7.6, 1.5, 0.14), Color(0.2, 0.26, 0.32), 0.25, 0.0, 0.1, 0.5)
	_box(Vector3(c.x, 0, _zb - 0.02), Vector3(1.4, 2.4, 0.12), PLUM)
	# Lüftung auf dem Dach
	for k in 2:
		_box(c + Vector3(-1.8 + k * 3.4, size.y + 0.35, -2.0), Vector3(2.0, 1.1, 1.6), Color(0.6, 0.6, 0.62), 0.0, 0.0, 0.5, 0.5)
		_cyl(c + Vector3(-1.8 + k * 3.4, size.y + 1.45, -2.0), 0.6, 0.6, 0.1, DARK, 0.0, 16)


# ---------------------------------------------------------------- Vorplatz

func _build_forecourt() -> void:
	var h := half
	# Drehscheibe mit dem Spitzenmodell
	var pc := Vector3(0, 0, h - 12.5)
	_cyl(pc, 3.7, 3.5, 0.5, PLUM, 0.0, 48)
	_ring(pc + Vector3(0, 0.51, 0), 3.2, 3.42, Vector3.UP, ORANGE, 1.0, 48)
	_cyl(pc + Vector3(0, 0.12, 0), 3.72, 3.7, 0.12, PINK, 0.95, 48)
	_collide_cyl(pc, 3.7, 0.5)
	_collide_cyl(pc + Vector3(0, 0.5, 0), 2.3, 1.1)
	var table := Node3D.new()
	table.name = "Drehscheibe"
	table.position = pc + Vector3(0, 0.52, 0)
	add_child(table)
	_car(STAR, table, Vector3.ZERO, 0.5)
	_table = table
	# Neuwagen links und rechts der Einfahrt, schräg zur Straße
	# (auf einem kleinen Grundstück nur zwei je Seite)
	var row := 3 if h > 23.0 else 2
	for k in OUTSIDE.size():
		var s := -1.0 if k < 3 else 1.0
		var i := k % 3
		if i >= row:
			continue
		var x := s * lerpf(11.2, h - 4.0 - (1.6 if s < 0.0 else 0.0), float(i) / (row - 1))
		var z := h - 7.6
		var yaw := -s * 0.42
		_car(OUTSIDE[k], self, Vector3(x, 0.08, z), yaw)
		_collide_box(Vector3(x, 0, z), Vector3(1.8, 1.4, 4.4), yaw)
	# Beete am Gehweg mit Agaven und Bodenstrahlern
	for s in [-1.0, 1.0]:
		var x0 := 9.2
		var x1 := h - 0.8 if s > 0.0 else h - 5.0
		var c := Vector3(s * (x0 + x1) * 0.5, 0, h - 1.5)
		_box(c, Vector3(x1 - x0, 0.45, 1.5), CREAM)
		_box(c + Vector3(0, 0.45, 0), Vector3(x1 - x0 - 0.3, 0.03, 1.2), Color(0.55, 0.36, 0.26), 0.0, 0.0, 1.0)
		_box(c + Vector3(0, 0.16, 0.0), Vector3(x1 - x0 + 0.06, 0.1, 1.56), ORANGE, 0.9)
		_collide_box(c, Vector3(x1 - x0, 0.6, 1.5))
		var n := int((x1 - x0) / 2.2)
		for k in n:
			_agave(Vector3(s * lerpf(x0 + 0.9, x1 - 0.9, (k + 0.5) / n), 0.46, h - 1.5), 0.75 + 0.2 * float(k % 2), k * 1.3)
	palm_spots = [Vector2(h - 1.6, h - 4.4), Vector2(h - 1.8, _zf + 6.0)]
	# Lichterketten über den Neuwagen, wie bei alten amerikanischen Autohändlern
	for s in [-1.0, 1.0]:
		var a := Vector3(s * 8.7, 6.2, h - 2.6)
		var b := Vector3(s * (h - 1.2 - (3.6 if s < 0.0 else 0.0)), 6.2, h - 2.6)
		var c := Vector3(s * 8.7, 6.2, h - 13.4)
		var d := Vector3(s * (h - 1.2), 6.2, h - 13.4)
		for p: Vector3 in [a, b, c, d]:
			_cyl(Vector3(p.x, 0, p.z), 0.1, 0.07, p.y + 0.15, DARK, 0.0, 8)
			_collide_cyl(Vector3(p.x, 0, p.z), 0.14, p.y)
		for l in [[a, b], [c, d], [a, d], [b, c]]:
			_string(l[0], l[1])


## Durchhängende Lichterkette mit Glühlampen
func _string(a: Vector3, b: Vector3) -> void:
	var n := maxi(4, int(a.distance_to(b) / 1.5))
	var last := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.9, 0)
		_beam(last, p, 0.03, DARK)
		if k < n:
			_cyl(p - Vector3(0, 0.26, 0), 0.05, 0.12, 0.2, Color(1.0, 0.85, 0.5), 1.0, 6)
		last = p


func _agave(p: Vector3, s: float, turn: float) -> void:
	for k in 11:
		var a := turn + k * 2.4
		var lean := 0.35 + 0.75 * float(k % 3) / 2.0
		var d := Vector3(cos(a) * sin(lean), cos(lean), sin(a) * sin(lean))
		var side := d.cross(Vector3.UP).normalized() * 0.11 * s
		var tip := p + d * 0.95 * s
		var mid := p + d * 0.4 * s
		var n := side.cross(d).normalized()
		var col := Color(0.36, 0.52, 0.4) if k % 2 == 0 else Color(0.43, 0.58, 0.42)
		for f in [1.0, -1.0]:
			_face(_st, [p, mid - side, tip, mid + side], n * f, col, 0.0, 0.8)


## Hohes Schild an der Straße, von beiden Seiten lesbar
func _build_pylon(at: Vector3) -> void:
	_box(at, Vector3(3.8, 0.5, 1.5), CREAM)
	for s in [-1.0, 1.0]:
		_box(at + Vector3(s * 1.1, 0.5, 0), Vector3(0.36, 9.2, 0.36), DARK)
	_collide_box(at, Vector3(3.8, 9.0, 1.2))
	_box(at + Vector3(0, 5.0, 0), Vector3(4.6, 3.2, 0.6), PLUM, 0.12)
	_box(at + Vector3(0, 4.86, 0), Vector3(4.7, 0.14, 0.7), PINK, 1.0)
	_box(at + Vector3(0, 8.2, 0), Vector3(4.7, 0.14, 0.7), YELLOW, 1.0)
	_build_sun(at + Vector3(0, 8.5, 0), 2.3, 0.0, 0.4)
	for yaw in [0.0, PI]:
		var f := Vector3(0, 0, 0.33).rotated(Vector3.UP, yaw)
		_text("SUNSET", at + f + Vector3(0, 7.15, 0), yaw, 3.9, Color(1.0, 0.9, 0.7), true)
		_text("MOTORS", at + f + Vector3(0, 6.1, 0), yaw, 3.9, Color(1.0, 0.62, 0.35), true)
		_text("NEUWAGEN", at + f + Vector3(0, 5.35, 0), yaw, 3.0, Color(1.0, 0.9, 0.7), true)


# ---------------------------------------------------------------- Schrift, Autos, Licht

static var _font: FontVariation


## Erhabene Schrift: Unterkante in der Mitte bei pos, auf die Breite w gebracht (höchstens max_h hoch)
func _text(t: String, pos: Vector3, yaw: float, w: float, col: Color, glow: bool, max_h := 99.0) -> void:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_transform = Transform2D(Vector2(1, 0.18), Vector2(0, 1), Vector2.ZERO)
	var tm := TextMesh.new()
	tm.font = _font
	tm.text = t
	tm.font_size = 48
	tm.pixel_size = 0.02
	tm.depth = 0.12
	tm.curve_step = 3.0
	var box := tm.get_aabb()
	var sc := minf(w / box.size.x, max_h / box.size.y)
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.5
	if glow:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0 if w < 6.0 else 260.0
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
	mi.transform = _at * Transform3D(b, pos - b * Vector3(box.get_center().x, box.position.y, 0))
	add_child(mi)


static var _car_meshes := {}


## Ausstellungsauto ohne Fahrphysik: das volle Modell in einem einzigen Netz (plus Glas),
## in der Ferne und bei einfacher Grafik das einfache Modell.
func _car(id: String, parent: Node3D, pos: Vector3, yaw: float) -> void:
	var m := CarData.get_model(id)
	var simple: Mesh = load(CarLod.path(m.mesh))
	var full: Mesh = simple if Gfx.low else _car_mesh(m.mesh, m.color)
	var box := full.get_aabb()
	var sc: float = m.size.z / box.size.z
	var c := box.get_center()
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
	var xf := Transform3D(b, pos - b * Vector3(c.x, box.position.y, c.z))
	var far := MeshInstance3D.new()
	far.mesh = simple
	var fm := ShaderMaterial.new()
	fm.shader = CarLod.SHADER
	fm.set_shader_parameter("paint", m.color)
	far.material_override = fm
	far.transform = xf
	far.visibility_range_end = 300.0
	parent.add_child(far)
	if Gfx.low:
		return
	var dist := CarLod.distance(0.0, 35.0, FULL_CARS)
	far.visibility_range_begin = dist
	var near := MeshInstance3D.new()
	near.mesh = full
	near.set_surface_override_material(0, _car_mat)
	near.transform = xf
	near.visibility_range_end = dist
	parent.add_child(near)


## Alle Teile eines Automodells in ein Netz mit Vertexfarben, Glas als zweite Fläche
static func _car_mesh(mesh_id: String, paint: Color) -> ArrayMesh:
	var key := mesh_id + paint.to_html()
	if _car_meshes.has(key):
		return _car_meshes[key]
	var src := CarModel.merged_mesh(CarModel.car_path(mesh_id, false))
	var solid := SurfaceTool.new()
	var glass := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in src.get_surface_count():
		var sm := src.surface_get_material(si) as BaseMaterial3D
		var arr := src.surface_get_arrays(si)
		var n: int = arr[Mesh.ARRAY_VERTEX].size()
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		for a in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
			out[a] = arr[a]
		var col := sm.albedo_color
		var rm := Vector2(sm.roughness, sm.metallic)
		if sm.resource_name == "Paint":
			col = paint
			rm = Vector2(0.16, 0.35)
		var is_glass := col.a < 0.9 or sm.resource_name in ["Glass", "Body_Glass"]
		var cols := PackedColorArray()
		cols.resize(n)
		cols.fill(Color(col, 0.0))
		var uvs := PackedVector2Array()
		uvs.resize(n)
		uvs.fill(rm)
		out[Mesh.ARRAY_COLOR] = cols
		out[Mesh.ARRAY_TEX_UV] = uvs
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		(glass if is_glass else solid).append_from(one, 0, Transform3D())
	var mesh := solid.commit()
	glass.commit(mesh)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.05, 0.07, 0.09, 0.72)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.metallic = 0.3
	if mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, gm)
	_car_meshes[key] = mesh
	return mesh


func _commit() -> void:
	var fl := MeshInstance3D.new()
	fl.mesh = _floor.commit()
	fl.material_override = Gfx.surface_material(true)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	mi.material_override = _mat
	add_child(mi)
	var gl := MeshInstance3D.new()
	gl.mesh = _glass.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.72, 0.8, 0.16)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.04
	m.metallic = 0.2
	m.metallic_specular = 0.8
	gl.material_override = m
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gl)
	if Gfx.low or Gfx.is_mobile():
		return
	# Warmes Licht im Pavillon, unter dem Vordach und über den Neuwagen
	for l in [[Vector3(lerpf(_x0, _x1, 0.25), 4.6, _zf - 5.0), 16.0, 4.0], [Vector3(lerpf(_x0, _x1, 0.75), 4.6, _zf - 5.0), 16.0, 4.0],
			[Vector3(-half * 0.6, 5.6, half - 7.5), 15.0, 3.5], [Vector3(half * 0.6, 5.6, half - 7.5), 15.0, 3.5],
			[Vector3(0, 6.5, _zf + 5.0), 16.0, 3.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = Color(1.0, 0.82, 0.6)
		o.omni_range = l[1]
		o.light_energy = l[2]
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = 90.0
		o.distance_fade_length = 30.0
		add_child(o)
