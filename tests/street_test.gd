extends SceneTree
## Fußgänger, Fahrer, wegfliegende Verkehrsautos, Aussteigen aus geklauten Autos:
##   godot --headless --fixed-fps 120 -s tests/street_test.gd

var main: Node3D
var f := 0
var fails: Array[String] = []
var n_cars := 0
var wreck: RigidBody3D
var tc_knocked: Node
var own_id := ""


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		print("FALSCH: ", what)


func _process(_d: float) -> bool:
	f += 1
	match f:
		5:
			var c: Vector3 = main.city.node_pos(3, 3)
			main.car.place_at(c + Vector3(0, 0, 30), Vector3(0, 0, -1))
		150:
			var peds: Pedestrians = main.pedestrians
			_check(peds != null and peds.people.size() == Pedestrians.COUNT, "Fußgänger sind da")
			var near := 0
			for p in peds.people:
				if (p.node as Node3D).visible and (p.node as Node3D).global_position.distance_to(main.car.global_position) < Pedestrians.NEAR:
					near += 1
			var want := Pedestrians.wanted_count(main.car.global_position)
			_check(near >= want / 2, "Fußgänger laufen in deiner Nähe (%d von %d)" % [near, want])
			_check(Pedestrians.wanted_count(Vector3(City.DOWNTOWN.x, 0, City.DOWNTOWN.y)) > Pedestrians.wanted_count(Vector3(City.DOWNTOWN.x + 600, 0, City.DOWNTOWN.y)),
				"In der Innenstadt mehr Fußgänger als am Rand")
			var drivers := 0
			for tc in main.traffic.cars:
				if tc.driver != null:
					drivers += 1
			_check(drivers > 0, "Verkehrsautos in der Nähe haben Fahrer")
			_check(main.car.driver != null, "Du sitzt sichtbar im Auto")
			# Verkehrsauto anfahren
			n_cars = main.traffic.cars.size()
			var tc0 = main.traffic.cars[0]
			tc_knocked = tc0
			main.traffic.knock(tc0, Vector3(18, 0, 0))
		152:
			_check(not main.traffic.cars.has(tc_knocked), "Angefahrenes Auto fährt nicht mehr im Verkehr")
			# Es bleibt als echtes Auto ohne Fahrer liegen, das man knacken kann
			for c in main.crime.parked:
				if is_instance_valid(c) and c.has_meta("wreck"):
					wreck = c
			_check(wreck != null, "Angefahrenes Auto wird zum Physik-Körper (und lässt sich klauen)")
			if wreck:
				_check(wreck.linear_velocity.length() > 5.0, "Angefahrenes Auto fliegt weg")
		200:
			# Auto klauen und einfach wieder aussteigen
			own_id = main.car.model_id
			var target: Car = null
			for c in main.crime.parked:
				if is_instance_valid(c):
					target = c
					break
			_check(target != null, "Geparktes Auto zum Klauen gefunden")
			if target:
				main.crime.steal(target, false)
		260:
			_check(main.crime.stolen_car != null, "Geklautes Auto wird gefahren")
			main.car.linear_velocity = Vector3.ZERO
			main._exit_car()
		280:
			_check(main.on_foot, "Aus dem geklauten Auto ausgestiegen")
			_check(main.crime.stolen_car == null, "Kein geklautes Auto mehr aktiv")
			_check(main.car.model_id == own_id, "Dein eigenes Auto ist wieder dein Auto")
			main._enter_own_car()
		300:
			_check(not main.on_foot, "Wieder ins eigene Auto eingestiegen")
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails.size()))
			quit(1 if fails.size() > 0 else 0)
	return false
