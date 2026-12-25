class_name HalfPipe
extends Node3D
## Halfpipe zum Hinstellen: runde Wände, oben Plattformen, außen Schrägen zum Hochfahren und Landen.
## Lokal läuft die Rinne in x-Richtung, die Enden sind offen. Dazu die gebogene Salto-Rampe (kicker),
## die man auch ohne Halfpipe bauen kann.

const HALF_LEN := 60.0
const FLOOR := 12.0        ## halbe Breite des flachen Bodens
const R := 14.0            ## Radius der Wände
const LIP := 0.96          ## Winkel an der Kante (rad, 55 Grad)
const DECK := 13.0         ## Plattform oben
const SLOPE := 23.0        ## Schräge hinter der Plattform bis zum Boden
const SIDE := FLOOR + 11.47 + DECK + SLOPE   ## halbe Breite von allem
const PINK := Color(0.95, 0.12, 0.5)
## Salto-Rampe: Radius, Winkel, Breite, Länge am Boden
const KICK_R := 40.0
const KICK_LIP := 0.5
const KICK_W := 11.0
const KICK_LEN := 19.18


func _ready() -> void:
	var sb := SiteBuilder.new()
	for s in [1.0, -1.0]:
		var pts: Array[Vector2] = _curve(R, LIP, 14)
		var lip: Vector2 = pts[-1]
		pts.append(lip + Vector2(DECK, 0))
		pts.append(Vector2(lip.x + DECK + SLOPE, 0))
		var xf := Transform3D(Basis(Vector3(0, 0, s), Vector3.UP, Vector3(-s, 0, 0)), Vector3(0, 0, s * FLOOR))
		_profile(sb, xf, pts, HALF_LEN)
		# Leuchtende Kante, an ihr sieht man den Absprung
		sb.box(xf * Vector3(lip.x + 0.25, lip.y - 0.02, 0), Vector3(HALF_LEN * 2.0, 0.06, 0.3), PINK, false, 0.0, "light")
	sb.commit(self)


## Linien für die Karten, in lokalen Koordinaten (x, z)
static func map_lines() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var lip := sin(LIP) * R
	for s in [1.0, -1.0]:
		for e: float in [FLOOR, FLOOR + lip, FLOOR + lip + DECK, SIDE]:
			out.append(PackedVector2Array([Vector2(-HALF_LEN, s * e), Vector2(HALF_LEN, s * e)]))
	return out


## Gebogene Rampe für Saltos: beginnt bei base, steigt in x-Richtung dir (1 oder -1)
static func kicker(sb: SiteBuilder, base: Vector3, dir: float) -> void:
	var pts: Array[Vector2] = _curve(KICK_R, KICK_LIP, 10)
	pts.append(Vector2(pts[-1].x + 0.05, 0))
	_profile(sb, Transform3D(Basis(Vector3(dir, 0, 0), Vector3.UP, Vector3(0, 0, dir)), base), pts, KICK_W * 0.5)


## Kreisbogen vom Boden aus: Punkte (Weite, Höhe)
static func _curve(r: float, lip: float, n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in n + 1:
		var a := lip * k / n
		out.append(Vector2(sin(a) * r, (1.0 - cos(a)) * r))
	return out


## Körper mit dem Querschnitt pts (Weite, Höhe), nach beiden Seiten half breit (lokal z), mit Kollision
static func _profile(sb: SiteBuilder, xf: Transform3D, pts: Array[Vector2], half: float) -> void:
	var grey := Color(0.3, 0.3, 0.35)
	var side := Color(0.2, 0.14, 0.26)
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var n := (xf.basis * Vector3(a.y - b.y, b.x - a.x, 0)).normalized()
		sb._quad(sb._solid, xf * Vector3(a.x, a.y, -half), xf * Vector3(b.x, b.y, -half), xf * Vector3(b.x, b.y, half), xf * Vector3(a.x, a.y, half), n,
			grey if k % 2 == 0 else grey.lerp(PINK, 0.45))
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
		sb.body.add_child(cs)
