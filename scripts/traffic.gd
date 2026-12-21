class_name Traffic
extends Node3D
## Stadtverkehr: KI-Autos fahren auf ihrer Spur durch das Straßenraster,
## halten an roten Ampeln, biegen ab und halten Abstand zum Vordermann.

const COUNT := 40
const STOP_DIST := 10.0      # Haltelinie: Abstand von der Kreuzungsmitte

var city: City
var player: Node3D
var cars: Array = []
var _rng := RandomNumberGenerator.new()
var _driver_timer := 0.0
const DRIVER_NEAR := 60.0      ## Fahrer sichtbar bis zu dieser Entfernung
const DRIVER_FAR := 75.0
const DRIVER_MAX := 14
const WRECK_TIME := 18.0       ## So lange liegt ein weggeschleudertes Auto herum
## Sparmodus fürs Handy: Autos fahren nur, wenn der Spieler sie sehen kann
const ACTIVE_NEAR := 55.0      ## so nah fährt jedes Auto, auch hinter der Kamera
const ACTIVE_FAR := 230.0      ## bis hierhin fahren Autos, die im Bild sind
const HIDE_FAR := 260.0        ## weiter weg: Auto ausgeblendet und eingefroren
var _lod_timer := 0.0


func _ready() -> void:
	_rng.seed = 4242
	var used := {}
	var tries := 0
	while cars.size() < COUNT and tries < 400:
		tries += 1
		var i := _rng.randi_range(0, City.NX - 1)
		var j := _rng.randi_range(0, City.NZ - 1)
		var dirs := _dirs_from(i, j)
		if dirs.is_empty():
			continue
		var d: Vector3 = dirs[_rng.randi() % dirs.size()]
		var key := "%d_%d_%s" % [i, j, str(d)]
		if used.has(key):
			continue
		used[key] = true
		_spawn(i, j, d)


func _spawn(i: int, j: int, d: Vector3) -> TrafficCar:
	var car := TrafficCar.new()
	car.traffic = self
	car.setup(_rng, i, j, d)
	add_child(car)
	cars.append(car)
	return car


## Ein neues Auto weit weg vom Spieler (Ersatz für ein weggeschleudertes)
func _respawn_far() -> void:
	for t in 30:
		var i := _rng.randi_range(0, City.NX - 1)
		var j := _rng.randi_range(0, City.NZ - 1)
		var dirs := _dirs_from(i, j)
		if dirs.is_empty():
			continue
		if player and city.node_pos(i, j).distance_to(player.global_position) < 140.0:
			continue
		_spawn(i, j, dirs[_rng.randi() % dirs.size()])
		return


## Autos weit weg oder außerhalb des Bildes ruhen lassen (spart Rechenzeit auf dem Handy).
## Fahrer nur in Autos nahe beim Spieler.
func _process(delta: float) -> void:
	_lod_timer -= delta
	if _lod_timer <= 0.0 and player != null:
		_lod_timer = 0.25
		update_activity()
	_driver_timer -= delta
	if _driver_timer > 0.0 or player == null:
		return
	_driver_timer = 0.4
	var p := player.global_position
	var active := 0
	for c in cars:
		if is_instance_valid(c) and c.driver != null:
			active += 1
	for c in cars:
		if not is_instance_valid(c):
			continue
		var d: float = c.global_position.distance_to(p)
		if c.driver == null and d < DRIVER_NEAR and active < DRIVER_MAX:
			c.set_driver(true)
			active += 1
		elif c.driver != null and d > DRIVER_FAR:
			c.set_driver(false)
			active -= 1


## Welche Autos fahren gerade? Nah am Spieler oder im Blickfeld der Kamera.
func update_activity() -> void:
	var p := player.global_position
	var cam := get_viewport().get_camera_3d()
	for c in cars:
		if not is_instance_valid(c):
			continue
		var d: float = c.global_position.distance_to(p)
		var on := d < ACTIVE_NEAR
		if not on and d < ACTIVE_FAR:
			on = cam == null or cam.is_position_in_frustum(c.global_position + Vector3.UP) \
				or cam.is_position_in_frustum(c.global_position + c.global_basis.z * 2.5) \
				or cam.is_position_in_frustum(c.global_position - c.global_basis.z * 2.5)
		c.set_active(on, d < HIDE_FAR)


## Ein Verkehrsauto wird angefahren: es wird zum echten Physik-Körper und fliegt weg
func knock(tc: TrafficCar, push: Vector3) -> void:
	if not is_instance_valid(tc) or not cars.has(tc):
		return
	cars.erase(tc)
	var rb := RigidBody3D.new()
	rb.mass = 1000.0
	rb.angular_damp = 0.4
	add_child(rb)
	rb.global_transform = tc.global_transform
	for c in tc.get_children():
		var xf: Transform3D = c.transform if c is Node3D else Transform3D()
		tc.remove_child(c)
		rb.add_child(c)
		if c is Node3D:
			c.transform = xf
	var flat := Vector3(push.x, 0, push.z)
	var power := clampf(flat.length(), 4.0, 40.0)
	rb.linear_velocity = flat.normalized() * power * 0.7 + Vector3.UP * clampf(power * 0.18, 1.5, 6.0)
	rb.angular_velocity = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-2.5, 2.5), _rng.randf_range(-1, 1)) * clampf(power / 12.0, 0.3, 1.6)
	tc.driver = null
	tc.queue_free()
	var t := get_tree().create_timer(WRECK_TIME)
	t.timeout.connect(func():
		if is_instance_valid(rb):
			rb.queue_free()
		_respawn_far())


## Mögliche Fahrtrichtungen ab einer Kreuzung (es muss eine Nachbarkreuzung geben)
func _dirs_from(i: int, j: int) -> Array:
	var res := []
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var ni := i + int(d.x)
		var nj := j + int(d.z)
		if ni >= 0 and ni < City.NX and nj >= 0 and nj < City.NZ:
			res.append(d)
	return res


static func lane_right(d: Vector3) -> Vector3:
	return d.cross(Vector3.UP).normalized()


## Wie weit ist frei vor einem Auto? (andere KI-Autos und der Spieler)
func free_distance(me: Node3D, fwd: Vector3) -> float:
	var best := INF
	var me_pos := me.global_position
	for k in cars.size() + 1:
		var o: Node3D = player if k == cars.size() else cars[k]
		if o == null or o == me:
			continue
		var rel: Vector3 = o.global_position - me_pos
		rel.y = 0.0
		# Schneller Vorab-Test: weiter als 25 m weg zählt nie
		if rel.x * rel.x + rel.z * rel.z > 625.0:
			continue
		var ahead := rel.dot(fwd)
		if ahead <= 0.0 or ahead > 25.0:
			continue
		var lateral := (rel - fwd * ahead).length()
		if lateral < 2.6:
			# Querverkehr in der Kreuzung blockiert nicht gegenseitig (sonst Stillstand)
			var oh: Vector3 = o.global_basis.z
			oh.y = 0.0
			var same := oh.normalized().dot(fwd)
			if absf(same) < 0.6 and ahead > 4.5 and o != player:
				continue
			best = minf(best, ahead)
	return best


class TrafficCar extends AnimatableBody3D:
	var traffic: Traffic
	var node_i := 0          # Kreuzung, auf die das Auto zufährt
	var node_j := 0
	var dir := Vector3(1, 0, 0)
	var path: Array[Vector3] = []
	var s := 0.0             # gefahrene Strecke auf dem Pfad
	var path_len := 0.0
	var turn_len := 0.0      # Länge des Abbiege-Teils am Pfad-Anfang
	var waiting_at_light := true
	var speed := 0.0
	var cruise := 12.0
	var _rng: RandomNumberGenerator
	var model_id := "t_sedan"
	var paint := Color(0, 0, 0, 0)
	var _stuck := 0.0         ## Sekunden, die das Auto ohne Grund stillsteht
	var driver: Node3D = null
	var size := Vector3(1.8, 1.4, 4.4)
	var _ghost := 0.0         ## Sekunden, in denen es andere Autos ignoriert (löst Staus)
	var active := true        ## false: Auto ruht (außer Sicht), fährt nicht weiter

	## Fahren an/aus, sichtbar an/aus. Ein ruhendes Auto bleibt einfach stehen.
	func set_active(on: bool, show: bool) -> void:
		if visible != show:
			visible = show
		if on == active:
			return
		active = on
		set_physics_process(on)
		if driver and is_instance_valid(driver):
			var ap: AnimationPlayer = driver.get_meta("anim", null)
			if ap:
				ap.active = on

	func setup(rng: RandomNumberGenerator, i: int, j: int, d: Vector3) -> void:
		_rng = rng
		sync_to_physics = false
		cruise = rng.randf_range(10.0, 13.5)
		# Start: mitten auf dem Straßenstück von (i, j) Richtung d
		dir = d
		node_i = i + int(d.x)
		node_j = j + int(d.z)
		var start := _city().node_pos(i, j) + d * (Traffic.STOP_DIST + rng.randf_range(0.0, 40.0)) + Traffic.lane_right(d) * City.LANE
		var stop := _stop_point(node_i, node_j, d)
		path = [start, stop]
		turn_len = 0.0
		_recalc_len()
		_build_visual(rng)
		transform = Transform3D(Basis.looking_at(-d, Vector3.UP), start)   # Modell schaut in +Z

	func _city() -> City:
		return traffic.city

	func _stop_point(i: int, j: int, d: Vector3) -> Vector3:
		return _city().node_pos(i, j) - d * Traffic.STOP_DIST + Traffic.lane_right(d) * City.LANE

	func _recalc_len() -> void:
		path_len = 0.0
		for k in range(1, path.size()):
			path_len += path[k - 1].distance_to(path[k])

	## Verkehrsautos: Modell, Grundfarbe ("" = Originalfarbe), Länge in Metern
	const KINDS := [
		["taxi", "", 4.4, 0.2, "t_taxi"],
		["sedan", "e86147", 4.3, 0.2, "t_sedan"],
		["sedan-sports", "e6e6ef", 4.4, 0.12, "t_sports"],
		["hatchback-sports", "5ac487", 4.2, 0.1, "t_hatch"],
		["suv", "82879d", 4.6, 0.12, "t_suv"],
		["suv-luxury", "ffcf60", 5.0, 0.1, "t_suvl"],
		["van", "658ed6", 4.8, 0.08, "t_van"],
		["delivery", "", 5.4, 0.04, "t_delivery"],
		["truck", "", 5.0, 0.04, "t_truck"],
	]

	func _build_visual(rng: RandomNumberGenerator) -> void:
		var r := rng.randf()
		var kind: Array = KINDS[0]
		for k in KINDS:
			r -= k[3]
			if r <= 0.0:
				kind = k
				break
		model_id = kind[4]
		var scene: Node3D = load(CarModel.car_path(CarData.get_model(kind[4]).mesh, false)).instantiate()
		var box := CarModel.aabb(scene)
		var sc: float = kind[2] / box.size.z
		scene.scale = Vector3.ONE * sc
		scene.position = Vector3(-box.get_center().x * sc, 0, -box.get_center().z * sc)
		add_child(scene)
		# Lackfarben wie im echten Stadtverkehr: viel Weiß, Schwarz, Silber, Grau, ab und zu Farbe
		var col := Color(0.85, 0.85, 0.86)
		match kind[0]:
			"taxi":
				col = Color(0.98, 0.72, 0.05)
			"delivery":
				col = Color(0.93, 0.93, 0.92)
			"truck":
				col = Color(0.2, 0.22, 0.25)
			_:
				var real_cols := [Color(0.92, 0.92, 0.92), Color(0.03, 0.03, 0.035), Color(0.55, 0.56, 0.58),
					Color(0.25, 0.26, 0.28), Color(0.5, 0.04, 0.05), Color(0.06, 0.14, 0.35), Color(0.42, 0.36, 0.28)]
				col = real_cols[rng.randi() % real_cols.size()]
		paint = col
		CarModel.real_paint(scene, col)
		size = box.size * sc
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(size.x, 1.3, size.z)
		cs.shape = shape
		cs.position = Vector3(0, 0.85, 0)
		add_child(cs)

	func set_driver(on: bool) -> void:
		if driver and is_instance_valid(driver):
			driver.queue_free()
		driver = null
		if on:
			var shirts := [Color(0.85, 0.85, 0.82), Color(0.15, 0.2, 0.4), Color(0.6, 0.15, 0.15), Color(0.2, 0.4, 0.25), Color(0.3, 0.3, 0.32)]
			driver = PersonModel.build_driver(size, shirts[_rng.randi() % shirts.size()], -1, CarModel.driver_seat(CarData.get_model(model_id).mesh))
			add_child(driver)
			var ap: AnimationPlayer = driver.get_meta("anim", null)
			if ap and not active:
				ap.active = false

	func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		add_child(mi)

	func _physics_process(delta: float) -> void:
		if traffic == null or traffic.city == null:
			return
		var fwd := global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var target := cruise
		if s < turn_len:
			target = 6.0
		# Vor der Haltelinie: bei Rot oder Gelb anhalten
		var to_end := path_len - s
		var axis := "ns" if dir.x == 0 else "ew"
		var green := traffic.city.is_green(axis)
		if not green and to_end < 45.0:
			target = minf(target, sqrt(maxf(to_end - 0.5, 0.0) * 2.0 * 4.0))
		# Abstand zum Vordermann
		var free := traffic.free_distance(self, fwd) if _ghost <= 0.0 else INF
		_ghost = maxf(_ghost - delta, 0.0)
		if free < INF:
			target = minf(target, maxf((free - 7.0) * 1.2, 0.0))
		var acc := 3.0 if target > speed else 7.0
		speed = move_toward(speed, target, acc * delta)
		# Steht das Auto bei Grün oder mitten auf der Kreuzung still? Dann nach 3 s durchfahren lassen.
		var at_red := not green and to_end < 45.0
		if speed < 0.4 and not at_red and (free < INF):
			_stuck += delta
			if _stuck > 3.0 and traffic.player != null and global_position.distance_to(traffic.player.global_position) > 6.0:
				_ghost = 4.0
				_stuck = 0.0
		else:
			_stuck = 0.0
		s += speed * delta
		if s >= path_len:
			if green:
				_next_leg(s - path_len)
			else:
				s = path_len
				speed = 0.0
		_apply_pose()

	func _next_leg(overflow: float) -> void:
		var c := _city()
		# An der Kreuzung (node_i, node_j) abbiegen oder geradeaus
		var options := traffic._dirs_from(node_i, node_j)
		var choices := []
		for d in options:
			if d.is_equal_approx(-dir):
				continue
			choices.append(d)
			if d.is_equal_approx(dir):
				choices.append(d)   # geradeaus etwas häufiger
		var d_out: Vector3 = -dir if choices.is_empty() else choices[_rng.randi() % choices.size()]
		var n := c.node_pos(node_i, node_j)
		var entry := n - dir * Traffic.STOP_DIST + Traffic.lane_right(dir) * City.LANE
		var exit := n + d_out * Traffic.STOP_DIST + Traffic.lane_right(d_out) * City.LANE
		var pts: Array[Vector3] = []
		if d_out.is_equal_approx(dir):
			pts = [entry, exit]
		else:
			var ctrl := Vector3(exit.x, 0, entry.z) if dir.x != 0 else Vector3(entry.x, 0, exit.z)
			if d_out.is_equal_approx(-dir):
				ctrl = n + dir * 6.0
			for k in 9:
				var t := k / 8.0
				pts.append(entry.lerp(ctrl, t).lerp(ctrl.lerp(exit, t), t))
		var tl := 0.0
		for k in range(1, pts.size()):
			tl += pts[k - 1].distance_to(pts[k])
		node_i += int(d_out.x)
		node_j += int(d_out.z)
		dir = d_out
		pts.append(_stop_point(node_i, node_j, dir))
		path = pts
		turn_len = tl
		_recalc_len()
		s = overflow

	func _apply_pose() -> void:
		var acc := 0.0
		for k in range(1, path.size()):
			var seg := path[k - 1].distance_to(path[k])
			if acc + seg >= s or k == path.size() - 1:
				var t := clampf((s - acc) / maxf(seg, 0.001), 0.0, 1.0)
				var p := path[k - 1].lerp(path[k], t)
				var d := (path[k] - path[k - 1]).normalized()
				if d.length() < 0.5:
					return
				global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), p)
				return
			acc += seg
