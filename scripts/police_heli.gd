class_name PoliceHeli
extends Node3D
## Polizei-Heli: folgt dir über den Dächern, zielt (schnelles rotes Blinken) und stürzt sich
## dann auf dich. Ausweichen hilft: Er zielt voraus und lenkt im Sturzflug nur wenig nach.
## Trifft er dabei ein Haus, zerschellt er. Nach einer Weile dreht er zum Tanken ab.

enum State {OFF, FOLLOW, AIM, DIVE, CLIMB, LEAVE}

const SPEED := 50.0            ## m/s, 180 km/h
const SPEED_AIR := 56.0        ## gegen fliegende Spieler, etwas langsamer als dein Hubschrauber
const ACCEL := 24.0
const AIM_TIME := 1.1
const DIVE_TIME := 2.6
const PAUSE := 8.0             ## Sekunden zwischen zwei Angriffen
const FUEL_TIME := 70.0
const REFUEL_TIME := 35.0
const WRECK_TIME := 25.0
const HIT_DIST := 3.2
const CAR_DAMAGE := 12.0
const PERSON_DAMAGE := 35.0

var main: Node3D
var crime: Crime
var state := State.OFF
var active := false            ## in der Luft und sichtbar
var hits := 0
var wrecks := 0
var vel := Vector3.ZERO
var spread := 6.0              ## so weit (m) zielt er höchstens daneben

var _hull: Node3D
var _rotor: Node3D
var _tail: Node3D
var _red: MeshInstance3D
var _blue: MeshInstance3D
var _spot: SpotLight3D
var _t := 0.0                  ## Zeit im aktuellen Zustand
var _pause := 0.0
var _air_time := 0.0
var _away := 0.0               ## so lange kommt er nicht wieder
var _look_t := 0.0
var _sees := false
var _roof := 0.0
var _roof_ahead := 0.0
var _clock := 0.0


func _ready() -> void:
	visible = false


## Modell erst beim ersten Einsatz laden
func _build() -> void:
	_hull = Node3D.new()
	add_child(_hull)
	var m: Node3D = load("res://assets/models/craft/heli.glb").instantiate()
	_hull.add_child(m)
	CarModel.real_paint(m, Color(0.05, 0.09, 0.24))
	_rotor = m.find_child("rotor", true, false)
	_tail = m.find_child("tailrotor", true, false)
	_red = _lamp(Color(1, 0.1, 0.08), Vector3(0.4, 0.55, 1.2))
	_blue = _lamp(Color(0.15, 0.35, 1), Vector3(-0.4, 0.55, 1.2))
	for side in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "POLIZEI"
		l.font_size = 96
		l.pixel_size = 0.005
		l.outline_size = 0
		l.position = Vector3(side * 1.12, 1.35, -0.1)
		l.rotation.y = side * PI / 2.0
		_hull.add_child(l)
	if Gfx.night:
		_spot = SpotLight3D.new()
		_spot.position = Vector3(0, 0.6, 1.8)
		_spot.spot_range = 70.0
		_spot.spot_angle = 11.0
		_spot.light_energy = 14.0
		_spot.shadow_enabled = false
		add_child(_spot)


func _lamp(col: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.22
	s.height = 0.44
	s.radial_segments = 10
	s.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	s.material = mat
	mi.mesh = s
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hull.add_child(mi)
	return mi


## Hat er dich gerade im Blick? (kein Haus, keine Brücke dazwischen)
func sees_player() -> bool:
	return active and _sees and state != State.LEAVE


func _set_state(s: State) -> void:
	state = s
	_t = 0.0


func _start(p: Vector3) -> void:
	if _hull == null:
		_build()
	var a := randf() * TAU
	global_position = p + Vector3(cos(a) * 170.0, 0, sin(a) * 170.0)
	global_position.y = maxf(_top_at(global_position) + 25.0, p.y + 25.0)
	vel = Vector3.ZERO
	_sees = false
	_air_time = 0.0
	_pause = 4.0
	active = true
	visible = true
	_set_state(State.FOLLOW)


func _stop(away: float) -> void:
	active = false
	visible = false
	_sees = false
	_away = away
	_set_state(State.OFF)


func _physics_process(delta: float) -> void:
	if main == null or main.avatar == null:
		return
	_away = maxf(_away - delta, 0.0)
	var wanted_here := crime.needs_heli()
	if not active:
		if wanted_here and _away <= 0.0:
			_start(main.avatar.global_position)
		return
	_t += delta
	_clock += delta
	_air_time += delta
	_pause = maxf(_pause - delta, 0.0)
	var p := _player_pos()
	if state != State.LEAVE and (not wanted_here or (_air_time > FUEL_TIME and state == State.FOLLOW)):
		_set_state(State.LEAVE)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.2
		_sees = _line_clear(p)
		_roof = _top_at(global_position)
		_roof_ahead = _top_at(global_position + Vector3(vel.x, 0, vel.z) * 0.9)
	match state:
		State.FOLLOW:
			_follow(p, delta)
			var flat := Vector2(p.x - global_position.x, p.z - global_position.z).length()
			if _pause <= 0.0 and _sees and flat < 45.0 and _attackable():
				_set_state(State.AIM)
				if main.hud:
					main.hud.show_toast("AUSWEICHEN!", 1.2, Color(1, 0.35, 0.25))
		State.AIM:
			_follow(p, delta)
			if not _attackable():
				_set_state(State.FOLLOW)
			elif _t > AIM_TIME:
				if _sees:
					_begin_dive(p)
				else:
					_pause = 1.5
					_set_state(State.FOLLOW)
		State.DIVE:
			_dive(p, delta)
		State.CLIMB:
			vel = vel.move_toward(Vector3(vel.x * 0.6, 17.0, vel.z * 0.6), ACCEL * 1.6 * delta)
			_move(delta)
			if active and (_t > 1.6 or global_position.y > _roof + 22.0):
				_set_state(State.FOLLOW)
		State.LEAVE:
			var away := global_position - p
			away.y = 0.0
			vel = vel.move_toward(away.normalized() * SPEED * 0.8 + Vector3.UP * 12.0, ACCEL * delta)
			_move(delta)
			if active and (_t > 7.0 or (wanted_here and _air_time < FUEL_TIME and _t > 1.0)):
				if wanted_here and _air_time < FUEL_TIME:
					_set_state(State.FOLLOW)
				else:
					_stop(REFUEL_TIME if wanted_here else 0.0)
	if active:
		_look(p, delta)


func _player_pos() -> Vector3:
	return main.avatar.global_position + Vector3.UP * (1.0 if not (main.riding is Aircraft) else 1.4)


func _player_vel() -> Vector3:
	return main.avatar.linear_velocity


## Nicht angreifen, während du gerade explodierst, abstürzt oder im Menü bist
func _attackable() -> bool:
	if main.ui_blocked() or main._crashing or main.interior != null:
		return false
	return main.on_foot or not main.car.exploded


func _top_speed() -> float:
	if main.riding is Aircraft:
		return SPEED_AIR
	# Wie die Streifenwagen: gegen ein schwaches Auto etwas langsamer als du
	if not main.on_foot and main.car != null:
		return minf(SPEED, main.car.top_speed_kmh / 3.6 * 0.92)
	return SPEED


## Höchster Punkt (Dach, Brücke, Boden) an dieser Stelle
func _top_at(p: Vector3) -> float:
	var y := maxf(Terrain.height(p.x, p.z), Terrain.WATER_Y)
	var hit := _ray(Vector3(p.x, 420.0, p.z), Vector3(p.x, y - 1.0, p.z))
	return maxf(y, hit.position.y) if not hit.is_empty() else y


## Strahl gegen feste Dinge: Autos, Boote und Menschen zählen nicht
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var ex: Array[RID] = []
	for k in 6:
		q.exclude = ex
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or (hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D and not hit.collider.get_parent() is Ride):
			return hit
		ex.append(hit.rid)
	return {}


func _line_clear(p: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.8
	var hit := _ray(from, p)
	return hit.is_empty() or (hit.position as Vector3).distance_to(p) < 1.5


func _follow(p: Vector3, delta: float) -> void:
	var pv := _player_vel()
	var flat_v := Vector3(pv.x, 0, pv.z)
	var back := flat_v.normalized() if flat_v.length() > 5.0 else Vector3(p.x - global_position.x, 0, p.z - global_position.z).normalized()
	var goal := p - back * 17.0
	goal.y = p.y + 15.0
	var need := maxf(_roof, _roof_ahead) + 7.0
	goal.y = maxf(goal.y, need)
	var want := (goal - global_position) * 1.1 + flat_v
	var flat := Vector3(want.x, 0, want.z).limit_length(_top_speed())
	# Haus voraus und noch zu tief: erst steigen
	if global_position.y < _roof_ahead + 3.0:
		flat *= 0.1
	want = flat + Vector3.UP * clampf((goal.y - global_position.y) * 1.6, -11.0, 20.0)
	vel = vel.move_toward(want, ACCEL * (2.0 if global_position.y < _roof_ahead + 3.0 else 1.0) * delta)
	_move(delta)


func _begin_dive(p: Vector3) -> void:
	var pv := _player_vel()
	var sp := clampf(pv.length() + 16.0, 30.0, 70.0)
	var t := global_position.distance_to(p) / sp
	var miss := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf() * spread
	vel = (p + pv * t + miss - global_position).normalized() * sp
	_set_state(State.DIVE)


func _dive(p: Vector3, delta: float) -> void:
	var to := p - (global_position + Vector3.UP)
	# Nur wenig nachlenken, damit Ausweichen hilft
	var sp := vel.length()
	var t := to.length() / maxf(sp, 1.0)
	var aim := (to + _player_vel() * t).normalized()
	vel = vel.normalized().lerp(aim, 1.0 - exp(-delta * 0.4)).normalized() * sp
	var hit := _ray(global_position + Vector3.UP, global_position + Vector3.UP + vel * maxf(delta, 0.02) * 2.0 + vel.normalized() * 1.5)
	if not hit.is_empty() and hit.normal.y < 0.7:
		_wreck()
		return
	_move(delta)
	to = p - (global_position + Vector3.UP)
	if to.length() < HIT_DIST:
		_ram()
	elif _t > DIVE_TIME or to.dot(vel) < 0.0 and to.length() > 6.0:
		_end_dive()


func _end_dive() -> void:
	_pause = PAUSE
	_set_state(State.CLIMB)


func _move(delta: float) -> void:
	global_position += vel * delta
	# Nie in den Boden: knapp darüber entlang
	var low := maxf(Terrain.height(global_position.x, global_position.z), Terrain.WATER_Y) + 0.7
	if global_position.y < low:
		global_position.y = low
		vel.y = maxf(vel.y, 0.0)


func _ram() -> void:
	hits += 1
	var push := Vector3(vel.x, 0, vel.z).normalized()
	if main.riding is Aircraft:
		main.riding.take_hit(push)
	elif main.riding != null:
		main.riding.speed *= 0.3
		main.hurt_person(PERSON_DAMAGE * 0.6)
	elif main.on_foot:
		main.walker.velocity += push * 9.0 + Vector3.UP * 4.0
		main.hurt_person(PERSON_DAMAGE)
	else:
		var c: Car = main.car
		c.apply_central_impulse((push * 7.0 + Vector3.UP * 1.5) * c.mass)
		c.apply_torque_impulse(Vector3.UP * c.mass * (2.0 if randf() < 0.5 else -2.0))
		c.take_damage(CAR_DAMAGE * Tuning.damage_factor(c.tune))
	vel = -push * 6.0 + Vector3.UP * 8.0
	_end_dive()


func _wreck() -> void:
	wrecks += 1
	main._explosion_fx(global_position)
	main.hud.show_toast("Der Polizei-Heli ist zerschellt!", 3.0, Color(0.5, 1, 0.55))
	_stop(WRECK_TIME)


func _look(p: Vector3, delta: float) -> void:
	var face := vel if state in [State.DIVE, State.LEAVE] else p - global_position
	if Vector2(face.x, face.z).length() > 1.0:
		rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), 1.0 - exp(-delta * 4.0))
	var local := global_basis.inverse() * vel
	_hull.rotation.x = lerpf(_hull.rotation.x, clampf(local.z / SPEED, -0.4, 1.0) * 0.4, 1.0 - exp(-delta * 4.0))
	_hull.rotation.z = lerpf(_hull.rotation.z, clampf(-local.x / 30.0, -0.5, 0.5), 1.0 - exp(-delta * 4.0))
	if _rotor:
		_rotor.rotate_object_local(Vector3.UP, 26.0 * delta)
	if _tail:
		_tail.rotate_object_local(Vector3.RIGHT, 40.0 * delta)
	if state in [State.AIM, State.DIVE]:
		_red.visible = fmod(_clock, 0.16) < 0.08
		_blue.visible = false
	else:
		_red.visible = fmod(_clock, 0.7) < 0.35
		_blue.visible = not _red.visible
	if _spot and _spot.global_position.distance_to(p) > 1.0 and absf((p - _spot.global_position).normalized().y) < 0.99:
		_spot.look_at(p)
