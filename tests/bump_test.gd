extends SceneTree
## Angefahrene Autos: Verkehrsautos und geparkte Autos fliegen weg und lassen sich danach
## noch klauen. Mit Rammbügel (Tuning) fliegen sie weiter.
var main: Node3D
var frame := 0
var fails := []
var t0 := 0
var target: Node3D
var start := Vector3.ZERO
var phase := ""
var dist := {}


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


## Ein Auto auf eine lange Straße stellen und mit dem eigenen Auto (60 km/h) hineinfahren
var edge_i := 0
func _setup(kind: String, ram: int) -> void:
	phase = "%s_%d" % [kind, ram]
	main.save.tune(main.car.model_id)["ram"] = ram
	main.car.tune = main.save.tune(main.car.model_id)
	var city: City = main.city
	# lange, gerade Verkehrsstraße suchen (jedes Mal eine andere)
	var pose := {}
	while true:
		edge_i += 1
		if city.is_traffic_edge(edge_i) and city.edges[edge_i].len > 90.0:
			pose = city.pose_at(edge_i, city.edges[edge_i].len * 0.5)
			break
	var dir: Vector3 = pose.dir
	var at: Vector3 = pose.pos
	if kind == "parked":
		target = main.crime.parked[ram]
		target.freeze = true
		target.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), at + Vector3(0, 0.6, 0))
	else:
		target = main.traffic.cars[0]
		at = target.global_position
		dir = target.global_basis.z
		dir.y = 0.0
		dir = dir.normalized()
	main.car.place_at(at - dir * 14.0, dir)
	main.car.linear_velocity = dir * 16.7
	start = at


func _wreck_near(p: Vector3) -> Car:
	for c: Car in main.crime.parked:
		if is_instance_valid(c) and c.has_meta("bumped") and c.global_position.distance_to(p) < 60.0:
			return c
	return null


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			Input.action_press("gas")
			_setup("traffic", 0)
		240:
			Input.action_release("gas")
			var w := _wreck_near(start)
			if w == null:
				fails.append("Angefahrenes Verkehrsauto bleibt nicht als Auto liegen")
			else:
				dist["traffic_0"] = Vector2(w.global_position.x - start.x, w.global_position.z - start.z).length()
				# davor stellen: Klauen muss gehen
				# eigenes Auto ein Stück weg, sonst steigt man dort ein
				main.car.linear_velocity = Vector3.ZERO
				main.car.global_position = start - main.car.global_basis.z * 25.0 + Vector3.UP * 0.5
				main._exit_car()
				main.walker.global_position = w.global_position + w.global_basis.x * 2.0 + Vector3.UP * 0.3
				main.walker.look_at(w.global_position, Vector3.UP)
				main.walker.rotate_y(PI)
				main.crime.wanted = 0       # Hat die Polizei zugesehen, geht Klauen sonst nicht
				var cand: Dictionary = main._door_candidate()
				print("Kandidat am Wrack: ", cand.get("type", "keins"))
				if cand.get("node") != w:
					fails.append("Angefahrenes Verkehrsauto lässt sich nicht klauen")
				main.crime.wanted = 0
		250:
			if main.on_foot:
				main.walker.global_position = main.car.global_position + main.car.global_basis.x * 2.5
				main._door_pressed(main._door_candidate())
			_setup("parked", 0)
			Input.action_press("gas")
		480:
			if target.freeze:
				fails.append("Geparktes Auto bewegt sich nach dem Anfahren nicht")
			dist["parked_0"] = Vector2(target.global_position.x - start.x, target.global_position.z - start.z).length()
			if not main.crime.parked.has(target):
				fails.append("Angefahrenes geparktes Auto ist nicht mehr klaubar")
			_setup("parked", 3)
		720:
			dist["parked_3"] = Vector2(target.global_position.x - start.x, target.global_position.z - start.z).length()
			print("Weg geflogen (m): ", dist)
			if dist.get("parked_3", 0.0) < dist.get("parked_0", 0.0) * 1.3:
				fails.append("Rammbügel lässt Autos nicht weiter fliegen")
			if dist.get("parked_0", 0.0) < 3.0:
				fails.append("Geparktes Auto fliegt kaum weg")
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	return false
