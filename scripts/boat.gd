class_name Boat
extends Ride
## Motorboot. Fährt nur auf Wasser (am Ufer und an Stegen gleitet es entlang).
## Zusammenstöße der Boote untereinander rechnet BoatCrash.
## kind: "rental" (Leihboot für den Spieler), "civil" (fährt allein), "police" (Polizeiboot).

var kind := "rental"
## Wem es gehört: "" (frei, jeder darf), "private" (Schloss knacken), "hot" (geklaut), "mine" (aus deinem Hangar)
var owner_state := ""
var color := Color(0.9, 0.9, 0.95)
## Steuerung für Boote ohne Spieler
var ai_gas := 0.0
var ai_steer := 0.0
var siren_on := false

## Maße und Gewicht für Zusammenstöße
var mass := 1200.0
var stern := 2.6             ## Abstand Mitte bis Heck
var stun := 0.0              ## so lange (s) nimmt der Fahrer nach einem Aufprall Gas weg
var seat := Vector3(0.46, 0.74, -0.4)

var _vel := Vector3.ZERO
var _yaw_rate := 0.0         ## Drehung durchs Lenken (rad/s)
var _spin := 0.0             ## Drehung durch einen Stoß (rad/s)
var _rock := Vector2.ZERO    ## Schaukeln nach einem Stoß: Neigung vor/zurück und zur Seite
var _rock_v := Vector2.ZERO
var _roll := 0.0
var _pitch := 0.0
var _wake: BoatWake
var _t := 0.0
var _hull: Node3D
var _light_r: MeshInstance3D
var _light_b: MeshInstance3D
var _person: Node3D

var steer_now := 0.0
## Fahrwerte (Jetskis haben andere)
var gas_force := 11.0
var drag_lin := 0.35
var drag_sq := 0.012
var turn := 1.15
var bow := 3.0               ## Abstand Mitte bis Bug
var half_width := 1.1
var lean := 0.02             ## Kurvenneigung
var lean_max := 0.28
var pitch_max := 0.09        ## Bug hoch bei Tempo
var float_y := 0.0           ## Höhe über der Wasseroberfläche
const BRAKE := 7.0
const POSE := {"lean": 0.0, "thigh": Vector3(0, 0.05, 1), "shin": Vector3(0, -0.8, 0.5),
	"arm": Vector3(0, -0.75, 0.6), "hand": Vector3(0, 0.1, 1.0), "spread": 0.1, "arm_in": 0.05, "hand_in": 0.1}
const CREW_DIST := 110.0     ## weiter weg sieht man den Fahrer nicht
const SINK_MIN := 0.7        ## Wasser muss mindestens so tief sein


func enter_label() -> String:
	return "Schloss knacken" if owner_state == "private" else "Boot nehmen"


func exit_label() -> String:
	return "Aus dem Boot springen"


## Augen des Fahrers in der Ich-Perspektive
func eye() -> Vector3:
	return seat + Vector3(0, 0.78, 0.1)


func cockpit_xf() -> Transform3D:
	return _hull.global_transform * Transform3D(Basis(Vector3.UP, PI), eye())


func _ready() -> void:
	_t = randf() * 10.0
	_hull = Node3D.new()
	add_child(_hull)
	_build()
	if kind in ["civil", "police"]:
		var shirt := Color(0.05, 0.09, 0.25) if kind == "police" else Color.from_hsv(randf(), 0.55, 0.75)
		_person = PersonModel.build_rider(POSE.merged({"hip": seat}), shirt, -1)
		_hull.add_child(_person)
	_wake = BoatWake.new()
	add_child(_wake)
	_wake.setup(self)


static func _box(size: Vector3, pos: Vector3, col: Color, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.4
	if emissive:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.5
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	return mi


func _build() -> void:
	var police := kind == "police"
	var m: Node3D = load("res://assets/models/craft/%s.glb" % ("policeboat" if police else "motorboat")).instantiate()
	_hull.add_child(m)
	CarModel.real_paint(m, Color(0.92, 0.93, 0.96) if police else color)
	if not police:
		return
	mass = 2200.0
	bow = 3.95
	stern = 3.6
	half_width = 1.3
	seat = Vector3(0.42, 1.0, -0.24)
	_light_r = _box(Vector3(0.52, 0.13, 0.22), Vector3(-0.33, 2.26, 0.35), Color(1, 0.1, 0.1), true)
	_light_b = _box(Vector3(0.52, 0.13, 0.22), Vector3(0.33, 2.26, 0.35), Color(0.1, 0.3, 1), true)
	_hull.add_child(_light_r)
	_hull.add_child(_light_b)
	for side in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "POLIZEI"
		l.font_size = 96
		l.pixel_size = 0.0036
		l.modulate = Color(0.03, 0.12, 0.42)
		l.outline_size = 0
		l.position = Vector3(side * 0.965, 1.05, 0.0)
		l.rotation.y = side * PI / 2
		_hull.add_child(l)


## Spieler an Bord: sitzende Figur sichtbar machen
func set_player(on: bool) -> void:
	is_player = on
	if on and _person == null:
		_person = _make_person()
		_hull.add_child(_person)
	if _person:
		_person.visible = on
	ai_gas = 0.0
	ai_steer = 0.0


func _make_person() -> Node3D:
	return PersonModel.build_rider(POSE.merged({"hip": seat}), GameSettings.shirt_color())


## Fahrer fremder Boote nur in der Nähe zeigen und bewegen
func show_crew(on: bool) -> void:
	if _person and _person.visible != on:
		_person.visible = on
		_person.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func depth_at(p: Vector3) -> float:
	return Terrain.boat_depth(p.x, p.z)


## Punkte am Rumpf, die an dieser Stelle auf Grund oder an einem Steg wären
func grounded(pos: Vector3, yaw: float) -> Array[Vector3]:
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(fwd.z, 0, -fwd.x) * half_width
	var out: Array[Vector3] = []
	for p: Vector3 in [pos, pos + fwd * bow, pos - fwd * stern, pos + side, pos - side]:
		if depth_at(p) < SINK_MIN:
			out.append(p)
	return out


## Boot an eine neue Stelle setzen, wenn es dort nicht (noch weiter) an Land gerät
func try_move(pos: Vector3, yaw: float) -> bool:
	var bad := grounded(pos, yaw).size()
	if bad > 0 and bad > grounded(global_position, rotation.y).size():
		return false
	global_position.x = pos.x
	global_position.z = pos.z
	rotation.y = yaw
	return true


## Richtung vom Ufer (oder Steg) weg zum tiefen Wasser
func _off_shore(points: Array[Vector3]) -> Vector3:
	var n := Vector3.ZERO
	for p in points:
		for k in 8:
			var d := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
			n += d * minf(depth_at(p + d * 1.5), 2.0)
	return n.normalized()


## Stoß: Tempoänderung (m/s), Drehung (rad/s) und Schaukeln
func bump(dv: Vector3, dspin: float) -> void:
	_vel += dv
	speed = _vel.dot(global_basis.z)
	_spin = clampf(_spin + dspin, -2.5, 2.5)
	var local := global_basis.inverse() * dv
	_rock_v += Vector2(clampf(local.z * 0.12, -0.9, 0.9), clampf(-local.x * 0.22, -1.4, 1.4))


func splash(at: Vector3, hard: float) -> void:
	_wake.splash(at, hard)


func _physics_process(delta: float) -> void:
	_t += delta
	stun = maxf(stun - delta, 0.0)
	var gas := ai_gas
	var steer := ai_steer
	var brake := 0.0
	if is_player:
		var blocked: bool = main != null and main.ui_blocked()
		gas = 0.0
		steer = 0.0
		if not blocked:
			gas = Input.get_action_strength("gas")
			brake = Input.get_action_strength("brake")
			steer = steer_input()
	elif stun > 0.0:
		gas = 0.0
	elif gas < 0.0:
		brake = -gas
		gas = 0.0
	# Lenkung weich: das Ruder braucht einen Moment, und das Boot dreht träge an und aus
	steer_now = lerpf(steer_now, steer, 1.0 - exp(-delta * 7.0))
	if gas > 0.0 or brake > 0.0 or absf(speed) > 0.02 or _vel.length_squared() > 0.0004 or absf(_spin) > 0.005:
		_drive(delta, gas, brake)
	else:
		speed = 0.0
		_vel = Vector3.ZERO
		_yaw_rate = 0.0
	speed_kmh = speed * 3.6
	linear_velocity = _vel
	_float(delta)
	_wake.update(delta)


func _drive(delta: float, gas: float, brake: float) -> void:
	var thrust := gas * gas_force - brake * BRAKE
	var drag := drag_lin * speed + drag_sq * speed * absf(speed)
	speed += (thrust - drag) * delta
	reverse_mode = speed < -0.5
	_yaw_rate = lerpf(_yaw_rate, steer_now * turn * clampf(speed / 5.0, -1.0, 1.0), 1.0 - exp(-delta * 6.0))
	_spin *= exp(-delta * 1.8)
	var yaw := rotation.y + (_yaw_rate + _spin) * delta
	# Seitlich rutscht das Boot ein bisschen (Drift)
	_vel = _vel.lerp(global_basis.z * speed, 1.0 - exp(-delta * 2.2))
	if try_move(global_position + _vel * delta, yaw):
		return
	# Ufer oder Steg: das Tempo dagegen prallt ab, daran entlang geht es weiter
	var n := _off_shore(grounded(global_position + _vel * delta, yaw))
	var into := -_vel.dot(n)
	if n == Vector3.ZERO:
		_vel *= -0.3
	elif into > 0.0:
		if into > 2.0:
			_rock_v.x -= minf(into * 0.05, 0.6)
		_vel += n * into * 1.35
		_vel *= exp(-delta * 1.5)
	speed = _vel.dot(global_basis.z)
	if not is_player:
		_spin += clampf(global_basis.z.cross(n).y, -1.0, 1.0) * delta * 6.0     # Bug vom Ufer wegdrehen
	else:
		_spin *= 0.9
	_yaw_rate *= 0.9
	var out := global_position + _vel * delta + n * 0.01
	if not try_move(out, yaw):
		try_move(out, rotation.y)


## Schwimmen: auf den Wellen wippen, bei Tempo Bug hoch, in der Kurve neigen, nach einem Stoß schaukeln
func _float(delta: float) -> void:
	_rock_v += (-_rock * 30.0 - _rock_v * 2.6) * delta
	_rock += _rock_v * delta
	var soft := 1.0 - exp(-delta * 5.0)
	_pitch = lerpf(_pitch, clampf(absf(speed) / 18.0, 0.0, 1.0) * pitch_max, soft)
	_roll = lerpf(_roll, clampf(_yaw_rate * absf(speed) * lean, -lean_max, lean_max), soft)
	var size := 2.8 / maxf(bow, 2.8)      # große Boote wippen weniger
	var bob := (sin(_t * 1.7) * 0.04 + sin(_t * 2.9 + 1.0) * 0.025) * size
	global_position.y = Terrain.WATER_Y + float_y + bob
	_hull.rotation = Vector3(-_pitch + _rock.x + sin(_t * 1.3) * 0.012 * size, 0.0, -_roll + _rock.y + sin(_t * 1.9) * 0.015 * size)
	# Gleitfahrt: der Rumpf hebt sich, damit Heck und Bordkante nicht untertauchen
	_hull.position.y = _pitch * stern * 0.7 + (absf(_roll) + absf(_rock.y)) * half_width * 0.6
	if _light_r:
		var on := siren_on and fmod(_t, 0.5) < 0.25
		_light_r.visible = on or not siren_on
		_light_b.visible = (not on) or not siren_on
