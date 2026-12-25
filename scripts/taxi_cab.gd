class_name TaxiCab
extends Ride
## Ein Taxi, das man mit dem Handy ruft (siehe TaxiService). Es fährt selbst: erst zum
## Spieler, dann mit ihm auf der Rückbank zum Ziel. Der Spieler lenkt nicht.

signal arrived          ## am Ende der Strecke angekommen und steht

enum {APPROACH, WAIT, RIDE, LEAVE}

const MODEL := "t_taxi"
const PAINT := Color(0.98, 0.72, 0.05)
const LENGTH := 4.4
const CRUISE := 19.0           ## m/s
const ACCEL := 4.0
const BRAKE := 6.0
const CURVE_ACCEL := 5.0       ## so viel Seitenkraft (m/s²) in Kurven
const CURB_OFFSET := 5.7       ## Abstand zur Straßenmitte beim Halten (rechts ran)
const PULL_OVER := 16.0        ## so lang ist das Ein- und Ausfädeln

var state := APPROACH
var traffic: Traffic
var nav: Navigation
var s := 0.0                   ## gefahrene Meter auf der Strecke
var length := 0.0
var stopping := false          ## Fahrgast will aussteigen: anhalten
var _pts: Array[Vector3] = []
var _cum := PackedFloat32Array()
var _vmax := PackedFloat32Array()
var _person: Node3D
var _eye := Vector3.ZERO       ## Ich-Perspektive: Blick über die Motorhaube
var _shape: CollisionShape3D
var _blocked_t := 0.0
var _ghost := 0.0              ## Sekunden, in denen andere Autos ignoriert werden (löst Staus)
var _done := false


func _ready() -> void:
	cam_distance = 6.8
	cam_height = 2.5
	enter_radius = 5.0
	exit_side = -1.9           # rechts, zum Gehweg
	var mesh: String = CarData.get_model(MODEL).mesh
	var scene: Node3D = load(CarModel.car_path(mesh, true)).instantiate()
	var box := CarModel.aabb(scene)
	var sc := LENGTH / box.size.z
	scene.scale = Vector3.ONE * sc
	scene.position = Vector3(-box.get_center().x * sc, 0, -box.get_center().z * sc)
	add_child(scene)
	CarModel.real_paint(scene, PAINT)
	var size := box.size * sc
	_eye = CarModel.hood_eye(mesh, size.z * 0.5, size.y)
	_build_sign(size.y)
	var seat := CarModel.driver_seat(mesh)
	add_child(PersonModel.build_driver(size, Color(0.15, 0.2, 0.4), -1, seat))
	# Du sitzt hinten rechts, die Hände im Schoß
	_person = PersonModel.build_driver(size, GameSettings.shirt_color(), 0, seat)
	_person.position.x = -_person.position.x
	_person.position.z -= 0.85
	(_person.find_children("*", "SitPose", true, false)[0] as SitPose).arms_forward = 0.35
	_person.visible = false
	add_child(_person)
	# Fest nur, solange es wartet (sonst schöbe es geparkte Autos vor sich her)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, 1.3, size.z)
	_shape.shape = bs
	_shape.position.y = 0.85
	_shape.disabled = true
	body.add_child(_shape)
	add_child(body)


func cockpit_xf() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), _eye)


## Leuchtschild auf dem Dach, damit man das bestellte Taxi gleich erkennt
func _build_sign(roof: float) -> void:
	var at := Vector3(0, roof + 0.06, -0.1)
	add_child(Boat._box(Vector3(0.74, 0.24, 0.2), at, Color(1.0, 0.93, 0.7), true))
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "TAXI"
		l.font_size = 64
		l.pixel_size = 0.0034
		l.modulate = Color(0.05, 0.05, 0.05)
		l.outline_size = 0
		l.position = at + Vector3(0, 0, 0.105 * side)
		l.rotation.y = 0.0 if side > 0.0 else PI
		add_child(l)


func enter_label() -> String:
	return "Ins Taxi einsteigen"


func exit_label() -> String:
	return "Taxi anhalten und aussteigen"


func set_player(on: bool) -> void:
	is_player = on
	show_person(on)


func set_state(st: int) -> void:
	state = st
	_shape.set_deferred("disabled", st != WAIT)


func left() -> float:
	return maxf(length - s, 0.0)


## Neue Strecke auf der rechten Spur. path: Straßenmitte. from_here: das Taxi steht schon
## irgendwo und fädelt von dort ein (wendet, wenn es in die andere Richtung geht).
## pull_over: am Ende rechts ranfahren.
func follow(path: PackedVector3Array, from_here: bool, pull_over: bool) -> void:
	var center := nav._round_and_sample(path, INF)
	var rights := nav._point_rights(center)
	var n := center.size()
	var along := PackedFloat32Array()
	along.resize(n)
	for k in range(1, n):
		along[k] = along[k - 1] + center[k].distance_to(center[k - 1])
	var total := along[n - 1] if n > 0 else 0.0
	var lane: Array[Vector3] = []
	for k in n:
		var off := City.LANE
		if pull_over:
			off = lerpf(CURB_OFFSET, City.LANE, smoothstep(0.0, PULL_OVER, total - along[k]))
		var p := center[k] + rights[k] * off
		lane.append(Vector3(p.x, 0, p.z))
	_pts = []
	if from_here and n > 1:
		var here := Vector3(global_position.x, 0, global_position.z)
		var fwd := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
		var dir := rights[0].cross(Vector3.DOWN).normalized()
		if fwd.dot(dir) < -0.3:
			# Wenden: Halbkreis nach links auf die Gegenspur
			var to_left := Vector3.UP.cross(fwd)
			var r := (CURB_OFFSET + City.LANE) * 0.5
			for k in 13:
				var a := PI * k / 12.0
				_pts.append(here + fwd * sin(a) * r + to_left * (1.0 - cos(a)) * r)
			here = _pts.pop_back()
		var shift := here - lane[0]
		for k in n:
			lane[k] += shift * (1.0 - smoothstep(0.0, PULL_OVER, along[k]))
	_pts.append_array(lane)
	_measure()
	s = 0.0
	speed = 0.0
	stopping = false
	_done = false
	_blocked_t = 0.0
	if not from_here:
		_apply_pose(1.0)


## Länge der Strecke und erlaubtes Tempo an jedem Punkt (langsam in Kurven, bremsen davor)
func _measure() -> void:
	var n := _pts.size()
	_cum.resize(n)
	_vmax.resize(n)
	_cum[0] = 0.0
	for k in range(1, n):
		_cum[k] = _cum[k - 1] + _pts[k].distance_to(_pts[k - 1])
	length = _cum[n - 1]
	for k in n:
		var a := maxi(k - 2, 0)
		var b := mini(k + 2, n - 1)
		var d0 := _pts[k] - _pts[a]
		var d1 := _pts[b] - _pts[k]
		_vmax[k] = CRUISE
		if d0.length() > 0.1 and d1.length() > 0.1:
			var bend := d0.angle_to(d1) / ((d0.length() + d1.length()) * 0.5)
			_vmax[k] = clampf(sqrt(CURVE_ACCEL / maxf(bend, 0.001)), 4.0, CRUISE)
	_vmax[n - 1] = 0.0
	for k in range(n - 2, -1, -1):
		_vmax[k] = minf(_vmax[k], sqrt(_vmax[k + 1] * _vmax[k + 1] + 2.0 * BRAKE * 0.7 * (_cum[k + 1] - _cum[k])))


func _index(at: float) -> int:
	return clampi(_cum.bsearch(at, false) - 1, 0, maxi(_cum.size() - 2, 0))


func _sample(at: float) -> Vector3:
	var k := _index(at)
	var seg := maxf(_cum[k + 1] - _cum[k], 0.001)
	return _pts[k].lerp(_pts[k + 1], clampf((at - _cum[k]) / seg, 0.0, 1.0))


## Direkt kurz vor das Ziel springen ("Sofort ankommen")
func skip() -> void:
	s = maxf(s, length - 6.0)
	speed = minf(speed, 5.0)
	_apply_pose(1.0)


func _physics_process(delta: float) -> void:
	if state == WAIT or _pts.size() < 2 or _done:
		speed = 0.0
		speed_kmh = 0.0
		linear_velocity = Vector3.ZERO
		return
	var fwd := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
	var target := 0.0 if stopping else maxf(_vmax[_index(s)], 0.8)
	_ghost = maxf(_ghost - delta, 0.0)
	var free := traffic.free_distance(self, fwd) if traffic and _ghost <= 0.0 else INF
	if free < INF:
		target = minf(target, maxf((free - 7.0) * 1.2, 0.0))
	speed = move_toward(speed, target, (ACCEL if target > speed else BRAKE) * delta)
	if speed < 0.3 and free < INF and not stopping:
		_blocked_t += delta
		if _blocked_t > 2.5:
			_blocked_t = 0.0
			_ghost = 4.0
	else:
		_blocked_t = 0.0
	s = minf(s + speed * delta, length)
	speed_kmh = speed * 3.6
	_apply_pose(1.0 - exp(-delta * 12.0))
	linear_velocity = global_basis.z * speed
	if s >= length - 0.2 or (stopping and speed < 0.05):
		_done = true
		speed = 0.0
		arrived.emit()


## Auf die Strecke setzen, Neigung nach der Straße (Brücken). k: wie schnell es sich dreht (1 = sofort)
func _apply_pose(k: float) -> void:
	var p := _sample(s)
	var d := _sample(minf(s + 1.6, length)) - _sample(maxf(s - 1.6, 0.0))
	if d.length() < 0.05:
		return
	d = d.normalized()
	var space := get_world_3d().direct_space_state
	var front := p + d * 1.4
	var back := p - d * 1.4
	front.y = nav._ground_y(space, front)
	back.y = nav._ground_y(space, back)
	var want := Basis.looking_at(back - front, Vector3.UP).get_rotation_quaternion()
	var now := global_basis.get_rotation_quaternion()
	p.y = lerpf(global_position.y, (front.y + back.y) * 0.5, k)
	global_transform = Transform3D(Basis(now.slerp(want, k)), p)
