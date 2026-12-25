class_name Traffic
extends Node3D
## Stadtverkehr: KI-Autos fahren auf ihrer Spur durch das Straßennetz der Stadt,
## halten an roten Ampeln, biegen ab und halten Abstand zum Vordermann.

const COUNT := 60
const COUNT_SMALL := 28      # kleine Karte
const STOP_DIST := City.STOP_DIST      # Haltelinie: Abstand von der Kreuzungsmitte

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
## Wird aufgerufen, wenn ein Auto weggeschleudert wird: (Modell, Lack, Transform, Tempo, Drehung).
## Die Verbrecher-Logik macht daraus ein echtes Auto, das man danach noch klauen kann.
var wreck_handler: Callable


static func count() -> int:
	if not Gfx.has_city:
		return 0
	return COUNT_SMALL if Gfx.small_map else COUNT


func _ready() -> void:
	_rng.seed = 4242
	fill()


## Alle Autos von der Straße nehmen (gesperrte Stadt bei den Events), fill() bringt neue
func clear() -> void:
	for c in cars:
		if is_instance_valid(c):
			c.queue_free()
	cars.clear()


func fill() -> void:
	var used := {}
	var tries := 0
	while cars.size() < count() and tries < 600:
		tries += 1
		var ei := _rng.randi() % city.edges.size()
		if not city.is_traffic_edge(ei):
			continue
		var forward := _rng.randf() < 0.5
		var key := "%d_%s" % [ei, forward]
		if used.has(key) and _rng.randf() < 0.7:
			continue
		used[key] = true
		_spawn(ei, forward)


func _spawn(ei: int, forward: bool) -> TrafficCar:
	var car := TrafficCar.new()
	car.traffic = self
	car.setup(_rng, ei, forward)
	add_child(car)
	cars.append(car)
	return car


## Ein neues Auto weit weg vom Spieler (Ersatz für ein weggeschleudertes)
func _respawn_far() -> void:
	for t in 30:
		var ei := _rng.randi() % city.edges.size()
		if not city.is_traffic_edge(ei):
			continue
		var mid: Dictionary = city.pose_at(ei, city.edges[ei].len * 0.5)
		if player and mid.pos.distance_to(player.global_position) < 140.0:
			continue
		_spawn(ei, _rng.randf() < 0.5)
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
	var simple_from := CarLod.distance(30.0, 45.0, 75.0)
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
		if d < HIDE_FAR:
			# Motorräder später: ohne Fahrer sähen sie seltsam aus
			c.set_simple(d > (maxf(simple_from, 90.0) if CarData.is_bike(c.model_id) else simple_from))


## Ein Verkehrsauto wird angefahren: es wird zum echten Physik-Körper und fliegt weg
func knock(tc: TrafficCar, push: Vector3, strength := 1.0) -> void:
	if not is_instance_valid(tc) or not cars.has(tc):
		return
	cars.erase(tc)
	tc.drop_simple()
	var fl := Vector3(push.x, 0, push.z)
	var pw := clampf(fl.length(), 4.0, 40.0) * strength
	var lin := fl.normalized() * pw * 0.7 + Vector3.UP * clampf(pw * 0.18, 1.5, 6.0 * strength)
	var ang := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-2.5, 2.5), _rng.randf_range(-1, 1)) * clampf(pw / 12.0, 0.3, 1.6 * strength)
	if wreck_handler.is_valid():
		wreck_handler.call(tc.model_id, tc.paint, tc.global_transform, lin, ang)
		tc.driver = null
		tc.queue_free()
		_respawn_far()
		return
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
	rb.linear_velocity = lin
	rb.angular_velocity = ang
	tc.driver = null
	tc.queue_free()
	var t := get_tree().create_timer(WRECK_TIME)
	t.timeout.connect(func():
		if is_instance_valid(rb):
			rb.queue_free()
		_respawn_far())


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
	var node := 0            # Kreuzung, auf die das Auto zufährt
	var edge := 0            # Straße, auf der es gerade fährt
	var dir := Vector3(1, 0, 0)   # Fahrtrichtung an der Haltelinie
	var axis := "ew"         # Ampel-Achse der Zufahrt
	var path: PackedVector3Array = PackedVector3Array()
	var s := 0.0             # gefahrene Strecke auf dem Pfad
	var path_len := 0.0
	var turn_len := 0.0      # Länge des Abbiege-Teils am Pfad-Anfang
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

	var _model: Node3D
	var _simple: CarLod

	## In der Ferne nur das einfache Ersatzmodell zeigen
	func set_simple(on: bool) -> void:
		if _simple == null:
			if not on:
				return
			_simple = CarLod.create(self, _model, CarData.get_model(model_id).mesh, paint)
		_simple.use_simple(on)

	## Ersatzmodell wegwerfen (bevor das Auto zum Wrack wird)
	func drop_simple() -> void:
		if _simple:
			_simple.use_simple(false)
			remove_child(_simple)
			_simple.free()
			_simple = null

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

	func setup(rng: RandomNumberGenerator, ei: int, forward: bool) -> void:
		_rng = rng
		sync_to_physics = false
		cruise = rng.randf_range(10.0, 13.5)
		var c := _city()
		var from: int = c.edges[ei].a if forward else c.edges[ei].b
		edge = ei
		node = c.other_node(ei, from)
		var lane := c.lane_from(ei, from)
		path = lane
		turn_len = 0.0
		_recalc_len()
		s = rng.randf_range(0.0, path_len * 0.7)
		_update_arrival()
		_build_visual(rng)
		_apply_pose()

	func _city() -> City:
		return traffic.city

	func _recalc_len() -> void:
		path_len = 0.0
		for k in range(1, path.size()):
			path_len += path[k - 1].distance_to(path[k])

	## Richtung und Ampel-Achse am Ende des Pfads (vor der nächsten Kreuzung)
	func _update_arrival() -> void:
		var n := path.size()
		dir = Vector3(path[n - 1].x - path[n - 2].x, 0, path[n - 1].z - path[n - 2].z).normalized()
		axis = City.light_axis(dir)

	## Hat die Kreuzung, auf die das Auto zufährt, eine Ampel?
	func _has_light() -> bool:
		return _city().node_edges[node].size() >= 3

	## Verkehrsautos: Modell, Grundfarbe ("" = Originalfarbe), Länge in Metern
	const KINDS := [
		["taxi", "", 4.4, 0.17, "t_taxi"],
		["sedan", "e86147", 4.3, 0.17, "t_sedan"],
		["sedan-sports", "e6e6ef", 4.4, 0.12, "t_sports"],
		["hatchback-sports", "5ac487", 4.2, 0.1, "t_hatch"],
		["suv", "82879d", 4.6, 0.1, "t_suv"],
		["suv-luxury", "ffcf60", 5.0, 0.1, "t_suvl"],
		["van", "658ed6", 4.8, 0.08, "t_van"],
		["delivery", "", 5.4, 0.04, "t_delivery"],
		["truck", "", 5.0, 0.04, "t_truck"],
		["bike", "", 0.0, 0.03, "b_wasp"],
		["bike", "", 0.0, 0.03, "b_drifter"],
		["bike", "", 0.0, 0.02, "b_dune"],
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
		var sc: float = kind[2] / box.size.z if kind[2] > 0.0 else 1.0
		scene.scale = Vector3.ONE * sc
		scene.position = Vector3(-box.get_center().x * sc, 0, -box.get_center().z * sc)
		add_child(scene)
		_model = scene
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
			var shirt: Color = shirts[_rng.randi() % shirts.size()]
			var mesh: String = CarData.get_model(model_id).mesh
			if CarData.is_bike(model_id):
				driver = PersonModel.build_rider(CarModel.rider_pose(mesh), shirt, -1)
			else:
				driver = PersonModel.build_driver(size, shirt, -1, CarModel.driver_seat(mesh))
			add_child(driver)
			if _simple and _simple.visible:
				_simple.hide_also(driver)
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
		var green := traffic.city.is_green(axis) or not _has_light()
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
		# An der Kreuzung abbiegen oder geradeaus (nicht zurück, außer in einer Sackgasse)
		var choices := []
		var best_straight := -1
		var best_dot := -2.0
		for ei in c.node_edges[node]:
			if ei == edge or not c.is_traffic_edge(ei):
				continue
			choices.append(ei)
			var lane := c.lane_from(ei, node)
			var d_out := Vector3(lane[1].x - lane[0].x, 0, lane[1].z - lane[0].z).normalized()
			if d_out.dot(dir) > best_dot:
				best_dot = d_out.dot(dir)
				best_straight = ei
		if best_straight >= 0 and best_dot > 0.7:
			choices.append(best_straight)    # geradeaus etwas häufiger
		var next: int = edge if choices.is_empty() else choices[_rng.randi() % choices.size()]
		var out_lane := c.lane_from(next, node)
		var entry := path[path.size() - 1]
		var exit := out_lane[0]
		var d_out := Vector3(out_lane[1].x - exit.x, 0, out_lane[1].z - exit.z).normalized()
		var n := c.nodes[node]
		var pts := PackedVector3Array()
		var cross := dir.cross(d_out).y
		if d_out.dot(dir) > 0.97:
			pts = PackedVector3Array([entry, exit])
		else:
			var ctrl := Vector3(n.x, 0, n.z)
			if d_out.dot(dir) < -0.8:
				ctrl = n + dir * 6.0
			else:
				var hit = Geometry2D.line_intersects_line(Vector2(entry.x, entry.z), Vector2(dir.x, dir.z), Vector2(exit.x, exit.z), Vector2(-d_out.x, -d_out.z))
				if hit != null and Vector2(hit.x, hit.y).distance_to(Vector2(n.x, n.z)) < 25.0 and absf(cross) > 0.05:
					ctrl = Vector3(hit.x, 0, hit.y)
			for k in 9:
				var t := k / 8.0
				pts.append(entry.lerp(ctrl, t).lerp(ctrl.lerp(exit, t), t))
		var tl := 0.0
		for k in range(1, pts.size()):
			tl += pts[k - 1].distance_to(pts[k])
		edge = next
		node = c.other_node(next, node)
		for k in range(1, out_lane.size()):
			pts.append(out_lane[k])
		path = pts
		turn_len = tl
		_recalc_len()
		_update_arrival()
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
				transform = Transform3D(Basis.looking_at(-d, Vector3.UP), p)   # Traffic liegt im Ursprung
				return
			acc += seg
