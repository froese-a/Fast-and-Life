class_name Aircraft
extends Ride
## Flugzeuge und Hubschrauber mit einfacher, gutmütiger Steuerung.
## Rechts der Schubhebel (lever): stellt nur das Tempo ein und bleibt stehen, wo man ihn loslässt.
## Links der Joystick: hoch = steigen, runter = sinken, zur Seite = Kurve, loslassen = Höhe halten.
## Der Knoten selbst dreht sich nur um die Hochachse, Nicken und Rollen macht _hull.

const KINDS := {
	"jet": {"name": "Kampfjet", "mesh": "jet", "max": 130.0, "stall": 45.0, "accel": 22.0, "turn": 0.8, "climb": 0.75, "roll": 1.25,
		"half": 7.0, "span": 5.5, "cam": 17.0, "cam_h": 5.0, "seat": Vector3(0, 2.75, 3.0), "exit": 3.0},
	"bizjet": {"name": "Privatjet", "mesh": "bizjet", "max": 105.0, "stall": 40.0, "accel": 10.0, "turn": 0.55, "climb": 0.45, "roll": 0.8,
		"half": 7.0, "span": 7.3, "cam": 19.0, "cam_h": 5.6, "seat": Vector3(0, 2.75, 5.0), "exit": 3.2},
	"seaplane": {"name": "Wasserflugzeug", "mesh": "seaplane", "max": 58.0, "stall": 21.0, "accel": 6.5, "turn": 0.75, "climb": 0.45, "roll": 0.75,
		"half": 4.0, "span": 6.6, "cam": 13.5, "cam_h": 4.2, "seat": Vector3(0, 2.6, 1.0), "eye": Vector3(0, 3.05, 2.2), "exit": 2.6},
	"heli": {"name": "Hubschrauber", "mesh": "heli", "max": 60.0, "stall": 0.0, "accel": 14.0, "turn": 1.25, "climb": 11.0, "roll": 0.4,
		"half": 3.6, "span": 1.5, "cam": 13.0, "cam_h": 4.4, "seat": Vector3(0, 1.9, 1.5), "eye": Vector3(0.45, 1.95, 1.5), "exit": 2.6},
}
const MAX_ALT := 420.0
const FLOAT_DEPTH := 0.45     ## so tief liegen die Schwimmer im Wasser
const LEVER_RATE := 0.7        ## so schnell wandert der Schubhebel mit Tasten oder Controller (pro Sekunde)
const BORDER := 170.0         ## ab hier dreht das Flugzeug von allein zurück

var kind := "jet"
var color := Color.WHITE
var cfg: Dictionary
var home := Transform3D()
var lever := 0.0              ## Stellung des Schubhebels 0..1
var throttle := 0.0           ## Schub der Triebwerke, folgt dem Hebel
var airborne := false
var crashed := false
var altitude := 0.0           ## Höhe über Boden oder Wasser
var stall_kmh := 0.0
var body: StaticBody3D

var _hull: Node3D
var _gear_node: Node3D
var _flame: Node3D
var _rotor: Node3D
var _tail: Node3D
var _prop: Node3D
var _person: Node3D
var _spin := 0.0              ## Drehzahl von Rotor oder Propeller 0..1
var _gamma := 0.0             ## Steigwinkel
var _roll := 0.0
var _pitch := 0.0
var _vy := 0.0
var _side_tilt := 0.0
var _on_water := false
var _warn_t := 0.0
var _touched := 0.0


func is_heli() -> bool:
	return kind == "heli"


func _ready() -> void:
	cfg = KINDS[kind]
	stall_kmh = cfg.stall * 3.6
	cam_distance = cfg.cam
	cam_height = cfg.cam_h
	exit_side = cfg.exit
	_hull = Node3D.new()
	add_child(_hull)
	var m: Node3D = load("res://assets/models/craft/%s.glb" % cfg.mesh).instantiate()
	_hull.add_child(m)
	CarModel.real_paint(m, color)
	_gear_node = m.find_child("gear", true, false)
	_flame = m.find_child("flame", true, false)
	_rotor = m.find_child("rotor", true, false)
	_tail = m.find_child("tailrotor", true, false)
	_prop = m.find_child("prop", true, false)
	if _flame:
		_flame.visible = false
	body = StaticBody3D.new()
	var h: float = cfg.half
	_add_shape(Vector3(1.7, 1.8, h * 1.9), Vector3(0, 1.7, 0))
	if not is_heli():
		_add_shape(Vector3(cfg.span * 1.9, 0.3, 1.6), Vector3(0, 2.6 if kind == "seaplane" else 1.6, -1.0 if kind != "seaplane" else 0.6))
	add_child(body)
	home = global_transform
	reset_home()


func _add_shape(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)


func enter_label() -> String:
	return KINDS[kind].name + " nehmen"


func exit_label() -> String:
	return "Mit Fallschirm abspringen" if altitude > 5.0 else "Aussteigen"


func hint(touch: bool) -> String:
	if is_heli():
		return "Joystick hoch: abheben. Schubhebel: vorwärts fliegen." if touch \
			else "W: abheben und steigen, S: sinken. Pfeil hoch/runter: Schub."
	return "Schubhebel nach oben, dann Joystick hoch: abheben." if touch \
		else "Pfeil hoch: mehr Schub, dann W: abheben. S: sinken, Pfeil runter: weniger Schub."


## Hebelstellung, ab der das Flugzeug sicher in der Luft bleibt (Hubschrauber: 0)
func min_lever() -> float:
	return cfg.stall * 1.1 / cfg.max


## Abstand von p zum Rumpf (für das Einsteigen)
func distance_from(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	var d := Vector3(maxf(absf(l.x) - (4.5 if kind == "seaplane" else 1.5), 0.0), maxf(absf(l.y) - 2.0, 0.0), maxf(absf(l.z) - cfg.half, 0.0))
	return d.length()


func set_player(on: bool) -> void:
	super(on)
	lever = 0.0
	if on and _person == null and kind != "bizjet":
		_person = PersonModel.build_rider({"hip": cfg.seat + Vector3(0, -0.75, -0.15), "lean": 0.0, "thigh": Vector3(0, 0.1, 1), "shin": Vector3(0, -0.8, 0.5),
			"arm": Vector3(0, -0.8, 0.5), "hand": Vector3(0, 0.0, 1.0), "spread": 0.1, "arm_in": 0.05, "hand_in": 0.1}, GameSettings.shirt_color())
		_hull.add_child(_person)
	if _person:
		_person.visible = on
	# In der Luft wäre der feste Körper nur ein Hindernis für Autos
	for c in body.get_children():
		c.disabled = on


## Zurück auf den Standplatz (nach Absturz, Absprung oder wenn es weit weg vergessen wurde)
func reset_home() -> void:
	global_transform = home
	crashed = false
	visible = true
	lever = 0.0
	throttle = 0.0
	speed = 0.0
	speed_kmh = 0.0
	linear_velocity = Vector3.ZERO
	airborne = false
	_gamma = 0.0
	_roll = 0.0
	_pitch = 0.0
	_vy = 0.0
	_side_tilt = 0.0
	_spin = 0.0
	altitude = 0.0
	var g := _ground(home.origin)
	global_position.y = g.y
	_on_water = g.water
	_look(0.0)


func cockpit_xf() -> Transform3D:
	return _hull.global_transform * Transform3D(Basis(Vector3.UP, PI), cfg.get("eye", cfg.seat))


# ---------------------------------------------------------------- Boden und Hindernisse

## Boden unter p: {y, n, water}. Für das Wasserflugzeug zählt die Wasseroberfläche als Boden.
func _ground(p: Vector3) -> Dictionary:
	var y := Terrain.height(p.x, p.z)
	var n := Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 60, 0))
	q.collision_mask = Terrain.SOLID
	q.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		y = hit.position.y
		n = hit.normal
	if y < Terrain.WATER_Y and Terrain.is_water(p.x, p.z):
		return {"y": Terrain.WATER_Y - (FLOAT_DEPTH if kind == "seaplane" else 0.0), "n": Vector3.UP, "water": true}
	return {"y": y, "n": n, "water": false}


## Steckt das Flugzeug an dieser Stelle in einem Haus, Auto, Kran ...?
func _blocked(p: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var bs := BoxShape3D.new()
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = Terrain.SOLID
	q.shape = bs
	q.exclude = [body.get_rid()]
	var parts := [[Vector3(1.4, 1.2, cfg.half * 1.8), Vector3(0, 1.7, 0)]]
	if not is_heli():
		parts.append([Vector3(cfg.span * 1.7, 0.4, 1.4), Vector3(0, 2.6 if kind == "seaplane" else 1.7, 0)])
	for e in parts:
		bs.size = e[0]
		q.transform = Transform3D(_hull.global_basis.orthonormalized(), p + _hull.global_basis * e[1])
		for r in space.intersect_shape(q, 6):
			var c: Object = r.collider
			if c is CharacterBody3D or c == null:
				continue
			if c is Node and (c as Node).get_parent() is Terrain:
				continue
			return true
	return false


# ---------------------------------------------------------------- Fliegen

func _physics_process(delta: float) -> void:
	if crashed:
		return
	if not is_player:
		if _spin > 0.0:
			_look(delta)
		return
	var stick := Vector2.ZERO     # x: rechts, y: hoch
	if main == null or not main.ui_blocked():
		stick.x = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
		stick.y = Input.get_action_strength("nose_up") - Input.get_action_strength("nose_down")
		if main != null and main.hud != null and main.hud.joystick != null and main.hud.joystick.value.length() > 0.08:
			stick = main.hud.joystick.value
		var push := Input.get_action_strength("thrust_up") - Input.get_action_strength("thrust_down")
		lever = clampf(lever + push * LEVER_RATE * delta, 0.0, 1.0)
	stick = stick.clamp(-Vector2.ONE, Vector2.ONE)
	fly(stick, delta)


func fly(stick: Vector2, delta: float) -> void:
	_touched = maxf(_touched - delta, 0.0)
	var old := global_position
	if is_heli():
		_fly_heli(stick, delta)
	else:
		_fly_plane(stick, delta)
	if crashed:
		return
	if _blocked(global_position) and not _blocked(old):
		var v := linear_velocity.length()
		if v > 9.0:
			_crash()
			return
		global_position = old
		speed = -signf(speed) * minf(absf(speed) * 0.3, 1.5)
		_vy = minf(_vy, 0.0)
		linear_velocity = Vector3.ZERO
	speed_kmh = speed * 3.6 if not is_heli() else Vector2(linear_velocity.x, linear_velocity.z).length() * 3.6
	reverse_mode = speed < -0.5
	_look(delta)


## Sanfte Grenze: am Rand der Welt zurück zur Mitte lenken. Liefert den Zusatz zur Kurve
func _border_turn() -> float:
	var p := global_position
	var out := maxf(maxf(Terrain.X0 + BORDER - p.x, p.x - Terrain.X1 + BORDER), maxf(Terrain.Z0 + BORDER - p.z, p.z - Terrain.Z1 + BORDER))
	if out <= 0.0:
		return 0.0
	var c := Vector3((Terrain.X0 + Terrain.X1) * 0.5 - p.x, 0, (Terrain.Z0 + Terrain.Z1) * 0.5 - p.z)
	var diff := wrapf(atan2(c.x, c.z) - rotation.y, -PI, PI)
	if absf(diff) < 0.6:
		return 0.0
	return signf(diff) * clampf(out / 60.0, 0.3, 1.0)


func _keep_inside() -> void:
	global_position.x = clampf(global_position.x, Terrain.X0 + 25.0, Terrain.X1 - 25.0)
	global_position.z = clampf(global_position.z, Terrain.Z0 + 25.0, Terrain.Z1 - 25.0)


func _fly_plane(stick: Vector2, delta: float) -> void:
	var vmax: float = cfg.max
	var stall: float = cfg.stall
	if airborne:
		# Das Tempo kommt nur vom Schubhebel. Ganz ohne Schub gleitet es langsam zu Boden
		throttle = move_toward(throttle, lever, delta * 1.5)
		var goal := maxf(throttle * vmax, stall * 0.8)
		speed = move_toward(speed, goal, cfg.accel * (1.0 if goal > speed else 0.7) * delta)
		speed -= sin(_gamma) * 5.0 * delta
		var want: float = stick.y * cfg.climb
		var lift := clampf(speed / stall, 0.0, 1.3)
		if lift < 1.0:
			# Zu langsam: die Nase sinkt, das Flugzeug sackt durch
			want = minf(want, lerpf(-0.55, 0.0, clampf((lift - 0.6) / 0.4, 0.0, 1.0)))
		if global_position.y > MAX_ALT - 60.0:
			want = minf(want, (MAX_ALT - global_position.y) / 60.0 * cfg.climb)
		_gamma = lerpf(_gamma, want, 1.0 - exp(-delta * 2.6))
		var border := _border_turn()
		var turn := clampf(-stick.x + border, -1.0, 1.0)
		_roll = lerpf(_roll, -turn * cfg.roll, 1.0 - exp(-delta * 3.5))
		rotation.y += -_roll / cfg.roll * cfg.turn * clampf(lift, 0.4, 1.0) * delta
		var fwd := Basis(Vector3.UP, rotation.y).z
		var vel := fwd * cos(_gamma) * speed + Vector3.UP * (sin(_gamma) * speed - maxf(1.0 - lift, 0.0) * 9.0)
		var g := _ground(global_position)
		var h: float = global_position.y - g.y
		# Kurz vor dem Boden von selbst abfangen, damit die Landung gelingt
		if h < 30.0 and vel.y < 0.0:
			vel.y = maxf(vel.y, -(1.6 + maxf(h, 0.0) * 0.55))
		linear_velocity = vel
		global_position += vel * delta
		_keep_inside()
		_pitch = lerpf(_pitch, -_gamma - (0.09 if h < 15.0 else 0.03), 1.0 - exp(-delta * 4.0))
		g = _ground(global_position)
		altitude = maxf(global_position.y - g.y, 0.0)
		if global_position.y <= g.y + 0.02 and (vel.y <= 0.0 or g.y > global_position.y + 0.5):
			_touch_down(g)
		else:
			_warn(vel, delta)
	else:
		# Auf dem Boden oder dem Wasser rollen
		# Etwas Schub = langsam rollen, viel Schub = Startlauf, kein Schub = ausrollen.
		# Ohne Schub bremst der Joystick nach unten, im Stand rollt es damit rückwärts
		throttle = move_toward(throttle, lever, delta * 1.5)
		var goal := throttle * vmax
		if lever > 0.0:
			speed = move_toward(speed, goal, (cfg.accel if goal > speed else 8.0) * delta)
		elif stick.y < -0.1:
			speed = move_toward(speed, -3.0, (16.0 if speed > 0.0 else 2.0) * delta)
		else:
			speed = move_toward(speed, 0.0, (3.5 if _on_water else 8.0) * delta)
		var tight := clampf(absf(speed) / 4.0, 0.0, 1.0) / (1.0 + maxf(absf(speed) - 12.0, 0.0) * 0.05)
		rotation.y += -stick.x * 0.9 * tight * signf(speed) * delta
		var fwd := global_basis.z
		linear_velocity = fwd * speed
		var next := global_position + linear_velocity * delta
		var g := _ground(next)
		# Zu steil oder ins Wasser: anhalten (Wasserflugzeuge dürfen beides befahren)
		if g.y - global_position.y > 0.7 or (g.water and kind != "seaplane"):
			if speed > 14.0:
				_crash()
				return
			speed = 0.0
			linear_velocity = Vector3.ZERO
		else:
			global_position.x = next.x
			global_position.z = next.z
			global_position.y = lerpf(global_position.y, g.y, 1.0 - exp(-delta * 14.0))
			_on_water = g.water
			if speed > stall * 0.6 and global_position.y - g.y > 0.6:
				airborne = true      # über eine Kante gerollt
		_keep_inside()
		_roll = lerpf(_roll, 0.0, 1.0 - exp(-delta * 5.0))
		_gamma = 0.0
		altitude = 0.0
		var nose := 0.0
		if speed > stall * 0.75:
			nose = -0.08 * clampf(stick.y, 0.0, 1.0)
		var slope := 0.0 if g.water else -asin(clampf(-fwd.dot(g.n), -0.4, 0.4))
		_pitch = lerpf(_pitch, nose + slope, 1.0 - exp(-delta * 5.0))
		if speed >= stall and (stick.y > 0.15 or (speed > stall * 1.7 and stick.y > -0.1)):
			airborne = true
			_gamma = 0.06
			global_position.y += 0.1


func _touch_down(g: Dictionary) -> void:
	var into := -linear_velocity.dot(g.n)
	if (g.water and kind != "seaplane") or into > 13.0 or g.n.y < 0.8:
		_crash()
		return
	global_position.y = g.y
	airborne = false
	_on_water = g.water
	_touched = 0.5
	altitude = 0.0
	_vy = 0.0


## Berg oder Haus voraus: Warnung
func _warn(vel: Vector3, delta: float) -> void:
	_warn_t -= delta
	if _warn_t > 0.0 or altitude < 12.0 or main == null or not is_player:
		return
	_warn_t = 0.35
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), global_position + Vector3(0, 1.5, 0) + vel * 2.6)
	q.collision_mask = Terrain.SOLID
	q.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and -vel.dot(hit.normal) > 13.0:
		_warn_t = 1.2
		main.hud.show_toast("HOCHZIEHEN!", 1.2, Color(1, 0.35, 0.25))


func _fly_heli(stick: Vector2, delta: float) -> void:
	var up := stick.y
	throttle = move_toward(throttle, lever, delta * 1.5)
	_spin = minf(_spin + delta / 1.6, 1.0)
	var ready := _spin >= 0.95
	if not airborne:
		_vy = 0.0
		linear_velocity = Vector3.ZERO
		speed = 0.0
		altitude = 0.0
		_pitch = lerpf(_pitch, 0.0, 1.0 - exp(-delta * 5.0))
		_roll = lerpf(_roll, 0.0, 1.0 - exp(-delta * 5.0))
		if ready and up > 0.1:
			airborne = true
		return
	# Der Schubhebel stellt das Tempo nach vorn ein, ohne Schub schwebt er auf der Stelle.
	# Der Joystick steigt und sinkt senkrecht. Dicht über dem Boden wird nicht beschleunigt,
	# und wer aufsetzt, bremst ab
	var goal: float = throttle * cfg.max
	if altitude < 0.5 and up <= 0.0:
		speed = move_toward(speed, 0.0, 22.0 * delta)
	elif goal > speed:
		speed = move_toward(speed, goal, cfg.accel * clampf((altitude - 2.0) / 6.0, 0.0, 1.0) * delta)
	else:
		speed = move_toward(speed, goal, 16.0 * delta)
	var vy_goal: float = up * cfg.climb
	if global_position.y > MAX_ALT - 40.0:
		vy_goal = minf(vy_goal, (MAX_ALT - global_position.y) * 0.25)
	_vy = lerpf(_vy, vy_goal, 1.0 - exp(-delta * 2.4))
	var turn := clampf(-stick.x + _border_turn(), -1.0, 1.0)
	_side_tilt = lerpf(_side_tilt, turn, 1.0 - exp(-delta * 4.0))
	rotation.y += _side_tilt * cfg.turn * delta
	var g := _ground(global_position)
	var floor_y: float = g.y + (1.0 if g.water else 0.0)
	var h: float = global_position.y - floor_y
	if _vy < 0.0:
		_vy = maxf(_vy, -(1.2 + maxf(h, 0.0) * 0.8))
	var want := Basis(Vector3.UP, rotation.y).z * speed
	var flat := Vector3(linear_velocity.x, 0, linear_velocity.z).lerp(want, 1.0 - exp(-delta * 2.2))
	linear_velocity = flat + Vector3.UP * _vy
	global_position += linear_velocity * delta
	_keep_inside()
	_pitch = lerpf(_pitch, clampf(speed / cfg.max, -0.4, 1.0) * 0.32, 1.0 - exp(-delta * 3.0))
	_roll = -_side_tilt * cfg.roll * clampf(absf(speed) / 25.0, 0.15, 1.0)
	g = _ground(global_position)
	floor_y = g.y + (1.0 if g.water else 0.0)
	altitude = maxf(global_position.y - floor_y, 0.0)
	if global_position.y <= floor_y + 0.02:
		var into := -linear_velocity.dot(g.n)
		if into > 14.0:
			_crash()
			return
		global_position.y = floor_y
		_vy = maxf(_vy, 0.0)
		if not g.water and g.n.y > 0.85 and up <= 0.0 and flat.length() < 4.0:
			airborne = false
	else:
		_warn(linear_velocity, delta)


func _crash() -> void:
	crashed = true
	visible = false
	speed = 0.0
	speed_kmh = 0.0
	linear_velocity = Vector3.ZERO
	if main != null and is_player:
		main.on_aircraft_crash(self)
	else:
		reset_home()


# ---------------------------------------------------------------- Aussehen

func _look(delta: float) -> void:
	var bob := sin(Time.get_ticks_msec() * 0.0016) * 0.03 if _on_water and not airborne else 0.0
	_hull.position.y = bob
	_hull.rotation = Vector3(_pitch, 0.0, _roll)
	if not is_heli():
		_spin = move_toward(_spin, (0.35 + throttle * 0.65) if is_player else 0.0, delta * 0.8)
	elif not is_player:
		_spin = move_toward(_spin, 0.0, delta * 0.3)
	if _rotor:
		_rotor.rotate_object_local(Vector3.UP, _spin * 26.0 * delta)
	if _tail:
		_tail.rotate_object_local(Vector3.RIGHT, _spin * 40.0 * delta)
	if _prop:
		_prop.rotate_object_local(Vector3.BACK, _spin * 34.0 * delta)
	if _gear_node:
		_gear_node.visible = not airborne or (altitude < 28.0 and speed < cfg.stall * 1.9)
	if _flame:
		_flame.visible = is_player and throttle > 0.75
		var f := 0.8 + 0.4 * randf()
		_flame.scale = Vector3(1, 1, f)
