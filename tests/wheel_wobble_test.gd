extends SceneTree
## Prüft, ob die sichtbaren Räder beim Fahren eiern (taumeln):
##   godot --headless --fixed-fps 120 -s tests/wheel_wobble_test.gd
## Für jedes Automodell wird geradeaus gefahren und gemessen, wie weit die Achse
## jedes Rad-Meshes von der Querachse des Autos abweicht und wie weit die Mitte
## des Rad-Meshes um die Drehachse kreist.

var main: Node3D
var models: Array = []
var idx := -1
var t := 0.0
var worst := {}
var fails: Array[String] = []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for id in CarData.MODELS.keys():
		if not String(id).begins_with("t_"):
			models.append(id)


func _mesh_center(wn: Node3D) -> Vector3:
	# Mitte aller Rad-Meshes (ohne Bremssattel) in Welt-Koordinaten
	var pts := []
	for mi in wn.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("caliper") or String(mi.get_parent().name).begins_with("caliper"):
			continue
		var bb: AABB = (mi as MeshInstance3D).get_aabb()
		for i in 8:
			pts.append((mi as Node3D).global_transform * bb.get_endpoint(i))
	var s := Vector3.ZERO
	for p in pts:
		s += p
	return s / maxf(pts.size(), 1)


func _next_model() -> void:
	idx += 1
	if idx >= models.size():
		_finish()
		return
	for c in main.get_children():
		if c is Decoration or c is Traffic:
			c.queue_free()
	main.traffic = null
	main._spawn_car(models[idx], Vector3(0, 0, -260), Vector3(0, 0, -1))
	main.car.roads = null
	main.car.fuel_enabled = false
	worst[models[idx]] = {"tilt": 0.0, "orbit": 0.0, "kmh": 0.0, "ymin": 99.0, "ymax": -99.0}
	t = 0.0


func _physics_process(delta: float) -> bool:
	if main.car == null:
		return false
	if idx < 0:
		_next_model()
		return false
	t += delta
	var car: Car = main.car
	Input.action_press("gas", 1.0)
	if t > 1.0:
		var w_: Dictionary = worst[models[idx]]
		w_.kmh = maxf(w_.kmh, car.speed_kmh)
		for w in car.front_wheels + car.rear_wheels:
			var wn: Node3D = w.get_child(0)
			# Achse des Rad-Meshes, ohne Lenkeinschlag, im Auto-Koordinatensystem
			var steer := Basis(Vector3.UP, w.steering)
			var axle: Vector3 = (steer.inverse() * (car.global_basis.inverse() * wn.global_basis.x)).normalized()
			var tilt := rad_to_deg(axle.angle_to(Vector3.RIGHT * signf(axle.x)))
			# Mitte des Meshes relativ zum Radmittelpunkt, senkrecht zur Achse
			var c := _mesh_center(wn) - w.global_position
			var ax_w: Vector3 = w.global_basis.x.normalized()
			var orbit := (c - ax_w * c.dot(ax_w)).length()
			w_.tilt = maxf(w_.tilt, tilt)
			w_.orbit = maxf(w_.orbit, orbit)
			if t > 2.0:
				var y: float = (car.global_transform.affine_inverse() * w.global_position).y
				w_.ymin = minf(w_.ymin, y)
				w_.ymax = maxf(w_.ymax, y)
	if t > 4.0:
		Input.action_release("gas")
		_next_model()
	return false


func _finish() -> void:
	for id in worst:
		var r: Dictionary = worst[id]
		var bad: bool = r.tilt > 0.3 or r.orbit > 0.005
		print("%-18s %5.0f km/h  Achse schief max %5.2f°  Mitte kreist max %6.4f m  Federweg %.3f m  %s" % [id, r.kmh, r.tilt, r.orbit, r.ymax - r.ymin, "EIERT" if bad else "ok"])
		if bad:
			fails.append(id)
	if fails.is_empty():
		print("FEHLER: keine")
	else:
		print("FEHLER: eiernde Räder bei ", fails)
	quit()
