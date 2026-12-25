class_name LoopTrack
extends Node3D
## Looping im Stuntpark. Wer schnell genug hineinfährt, wird auf der Bahn geführt und kommt oben herum.
## Wer zu langsam ist, rollt zurück oder fällt oben heraus. Die Führung ersetzt solange die Fahrphysik:
## Mit Federung und Reifen allein bliebe das Ergebnis bei jedem Fahrzeug Glückssache.
##
## Lokal läuft die Bahn in +X hinein. th = Winkel im Kreis: 0 = Einfahrt unten, PI = oben, TAU = Ausfahrt.
## Die Ausfahrt liegt um SHIFT neben der Einfahrt, sonst stünde der Anstieg im Weg.

const R := 14.0              ## Radius (m)
const WIDTH := 9.0           ## Breite der Bahn
const SHIFT := 11.0          ## Versatz der Ausfahrt nach +Z
const GRAVITY := 11.0        ## bremst beim Hochfahren: nötig sind unten sqrt(5 * GRAVITY * R), etwa 100 km/h
const PUSH := 4.0            ## so viel hilft Vollgas (m/s²)
const V_MAX := 42.0          ## schneller geht es nicht herum, sonst sieht man nichts davon
const SEGMENTS := 72

static var all: Array[LoopTrack] = []

var _body := StaticBody3D.new()


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	add_child(_body)
	_build()


## Punkt der Bahn: side = Abstand zur Mitte der Bahn, h = Höhe über der Fahrbahn (zur Kreismitte hin)
static func point(th: float, side := 0.0, h := 0.0) -> Vector3:
	var r := R - h
	return Vector3(sin(th) * r, R - cos(th) * r, SHIFT * (smoothstep(0.0, TAU, th) - 0.5) + side)


## Nase entlang der Bahn (face 1 = von der Einfahrt, -1 = von der Ausfahrt), Dach zur Kreismitte
static func frame(th: float, face: float) -> Basis:
	var fwd := (point(th + 0.02) - point(th - 0.02)).normalized() * face
	var up := Vector3(-sin(th), cos(th), 0.0)
	var left := up.cross(fwd).normalized()
	return Basis(left, fwd.cross(left), fwd)


## Fährt das Auto gerade unten in den Looping hinein? Dann die Werte für guide(), sonst leer.
func enter(car: Car, delta: float) -> Dictionary:
	var p := to_local(car.global_position)
	var v := global_basis.inverse() * car.linear_velocity
	if absf(p.x) > absf(v.x) * delta + 0.5 or absf(v.x) < 4.0 or p.y > 3.0:
		return {}
	var face := signf(v.x)
	var side := p.z + SHIFT * 0.5 * face
	if absf(side) > WIDTH * 0.5 - 0.5 or (global_basis.inverse() * car.global_basis.z).x * face < 0.85 or car.global_basis.y.y < 0.8:
		return {}
	car.add_collision_exception_with(_body)
	return {"track": self, "th": 0.0 if face > 0.0 else TAU, "face": face, "side": side, "v": minf(absf(v.x), V_MAX),
		"v_in": absf(v.x), "h": p.y}


## Einen Schritt weiter. Rückgabe: "" = noch drin, "done" = geschafft, "back" = zurückgerollt, "fall" = heruntergefallen
func guide(car: Car, s: Dictionary, gas: float, delta: float) -> String:
	var face: float = s.face
	s.v += (-GRAVITY * sin(s.th) * face + PUSH * gas) * delta
	s.v = minf(s.v, V_MAX)
	s.th += s.v * face * delta / R
	s.side = move_toward(s.side, clampf(s.side, -WIDTH * 0.25, WIDTH * 0.25), delta * 3.0)
	var th: float = clampf(s.th, 0.0, TAU)
	var xf := global_transform * Transform3D(frame(th, face), point(th, s.side, s.h))
	# Genau dorthin, wo das Auto nach diesem Schritt sein soll
	car.linear_velocity = (xf.origin - car.global_position).limit_length(1.5) / delta
	var turn := (xf.basis * car.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if turn.w < 0.0:
		turn = -turn
	car.angular_velocity = turn.get_axis() * minf(turn.get_angle(), 0.3) / delta if turn.get_angle() > 0.0001 else Vector3.ZERO
	if s.v * s.v < -GRAVITY * cos(s.th) * R:
		car.linear_velocity = xf.basis.z * s.v
		car.angular_velocity = Vector3.ZERO
		return "fall"
	if s.th >= 0.0 and s.th <= TAU:
		return ""
	var done: bool = (s.th > TAU) == (face > 0.0)
	# Was oben an Tempo weggenommen wurde, gibt es unten zurück
	car.linear_velocity = global_basis.x * face * (maxf(s.v, s.v_in) if done else s.v)
	car.angular_velocity = Vector3.ZERO
	return "done" if done else "back"


## Ist das Auto weit genug weg, um wieder mit der Bahn zusammenzustoßen?
func is_clear_of(car: Car) -> bool:
	return absf(to_local(car.global_position).x) > R + 6.0


func release(car: Car) -> void:
	car.remove_collision_exception_with(_body)


func _build() -> void:
	var sb := SiteBuilder.new()
	var road := Color(0.24, 0.24, 0.27)
	var orange := Color(1.0, 0.55, 0.15)
	var back := Color(0.62, 0.62, 0.66)
	var neon := Color(0.2, 0.85, 1.0)
	var faces := PackedVector3Array()
	var hw := WIDTH * 0.5
	for k in SEGMENTS:
		var a := TAU * k / SEGMENTS
		var b := TAU * (k + 1) / SEGMENTS
		var n := Vector3(-sin((a + b) * 0.5), cos((a + b) * 0.5), 0.0)
		# Fahrbahn innen, Rückseite außen, leuchtende Kanten. 4 cm über dem Boden, sonst flimmert es unten.
		var y := 0.05
		sb._quad(sb._solid, point(a, -hw, y), point(b, -hw, y), point(b, hw, y), point(a, hw, y), n, orange if k % 6 == 0 else road)
		sb._quad(sb._solid, point(a, -hw, -0.3), point(b, -hw, -0.3), point(b, hw, -0.3), point(a, hw, -0.3), -n, back)
		for s in [-1.0, 1.0]:
			sb._quad(sb._light, point(a, s * hw, -0.3), point(b, s * hw, -0.3), point(b, s * hw, 0.3), point(a, s * hw, 0.3), Vector3(0, 0, s), neon)
			sb._quad(sb._light, point(a, s * (hw - 0.15), y), point(b, s * (hw - 0.15), y), point(b, s * (hw - 0.15), 0.3), point(a, s * (hw - 0.15), 0.3), Vector3(0, 0, -s), neon)
		for q in [point(a, -hw), point(b, -hw), point(b, hw), point(a, -hw), point(b, hw), point(a, hw)]:
			faces.append(q)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	# Stützen neben den Fahrspuren, mit Streben an die Bahn
	var steel := Color(0.3, 0.31, 0.36)
	var out := SHIFT * 0.5 + hw + 2.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * (R + 1.5)
			sb.box(Vector3(x, 0, sz * out), Vector3(0.7, R + 6.0, 0.7), steel, true)
			for th: float in [0.3 * PI, 0.5 * PI, 0.68 * PI]:
				var t := th if sx > 0.0 else TAU - th
				var at := point(t, sz * hw, -0.2)
				sb.beam(Vector3(x, clampf(at.y + 2.0, 0.0, R + 5.5), sz * out), at, 0.3, steel)
	sb.commit(self)
	for face: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "LOOPING\nab 100 km/h"
		l.font_size = 140
		l.outline_size = 22
		l.pixel_size = 0.022
		l.modulate = Color(1.0, 0.6, 0.2)
		l.outline_modulate = Color(0.15, 0.05, 0)
		l.double_sided = false
		l.position = Vector3(-face * (R + 1.9), R + 3.0, 0)
		l.rotation.y = -face * PI / 2.0
		add_child(l)
