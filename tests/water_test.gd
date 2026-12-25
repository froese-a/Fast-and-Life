extends SceneTree
## Gelände, Schwimmen, Boote, Polizeiboote und Auto im Wasser.
var main: Node3D
var frame := 0
var last_tf := -1
var fails := []
var boat: Boat
var start := Vector3.ZERO
var lake := Vector3(-190, 0, -1005) if Gfx.small_map else Vector3(560, 0, -250)


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _ray_h(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 300, z), Vector3(x, -50, z))
	q.collision_mask = Terrain.SOLID
	var r := space.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0


func _process(_d: float) -> bool:
	frame += 1
	# Zeitpunkte gelten für 60 Bilder pro Sekunde, egal mit welcher Rate getestet wird
	var tf := int(frame * 60.0 / Engine.physics_ticks_per_second)
	if tf == last_tf:
		return false
	last_tf = tf
	match tf:
		5:
			main.hud._help.visible = false
			main._exit_car()
			main.walker.global_position = lake + Vector3(0, 1.0, 0)
		30:
			# Kollision stimmt mit der Höhenfunktion überein
			var pts := [Vector2(0, 0), Vector2(700, 700), Vector2(-700, 500), Vector2(-560, 250), Vector2(900, -900), Vector2(-800, -1000)]
			if Gfx.small_map:
				pts = [Vector2(-300, -600), Vector2(600, -700), Vector2(200, -120), Vector2(470, -480), Vector2(-300, -150), Vector2(545, -400)]
			for pt in pts:
				var hc := _ray_h(pt.x, pt.y)
				var hf := Terrain.height(pt.x, pt.y)
				print("Gelände %s: Kollision %.2f  Funktion %.2f" % [str(pt), hc, hf])
				if absf(hc - hf) > 1.0:
					fails.append("Kollision passt nicht zum Gelände bei %s (%.1f / %.1f)" % [str(pt), hc, hf])
		60:
			print("Schwimmen: %s  y=%.2f" % [str(main.walker.swimming), main.walker.global_position.y])
			if not main.walker.swimming:
				fails.append("Figur schwimmt nicht im See")
			start = main.walker.global_position
			main.hud.joystick.value = Vector2(0, 1.0)
		150:
			var d: float = main.walker.global_position.distance_to(start)
			print("Geschwommen: %.1f m" % d)
			if d < 2.0:
				fails.append("Figur kommt schwimmend nicht voran")
			main.hud.joystick.value = Vector2.ZERO
			# Leihboot daneben und einsteigen
			boat = main.boats.rental_near(lake, 400.0, false)
			if boat == null:
				fails.append("kein Leihboot")
			else:
				main.walker.global_position = boat.global_position + Vector3(2, 0, 0)
		170:
			var cand: Dictionary = main._door_candidate()
			if cand.get("type", "") != "boat":
				fails.append("Boot wird nicht erkannt: %s" % str(cand))
			else:
				main._door_pressed(cand)
			Input.action_press("gas", 1.0)
			start = boat.global_position
		330:
			Input.action_release("gas")
			var d2: float = boat.global_position.distance_to(start)
			print("Boot gefahren: %.1f m  %.0f km/h  riding=%s" % [d2, boat.speed_kmh, str(main.riding != null)])
			if main.riding == null:
				fails.append("Einsteigen ins Boot ging nicht")
			if d2 < 8.0:
				fails.append("Boot fährt nicht")
			if Terrain.depth(boat.global_position.x, boat.global_position.z) < 0.5:
				fails.append("Boot ist an Land gefahren")
			main.hud.set_boat(true)
		400:
			main._exit_boat(true)
			if main.riding != null:
				fails.append("Aussteigen aus dem Boot ging nicht")
			# Polizei: gesucht im Wasser, Polizeiboote kommen
			main.crime.set_wanted(2)
			main.walker.global_position = lake + Vector3(30, 0, 0)
		1500:
			var nd: float = main.boats.nearest_police(main.walker.global_position)
			print("Polizeiboot Abstand: %.1f m, Festnahmen %d, Fahndung %d, Festnahme-Fortschritt %.2f" % [nd, main.crime.busts, main.crime.wanted, main.crime.busted_progress()])
			if main.crime.busts == 0 and nd > 40.0:
				fails.append("Polizeiboot kommt nicht heran (%.0f m)" % nd)
			main.crime.set_wanted(0)
			# Auto im See
			main._enter_own_car()
			main.car.place_at(lake + Vector3(-20, 0, 0), Vector3(0, 0, 1))
		1900:
			# Im Wasser fliegt man aus dem Auto und schwimmt
			print("Auto im Wasser: zu Fuß %s, schwimmt %s" % [str(main.on_foot), str(main.walker != null and main.walker.swimming)])
			if not main.on_foot:
				fails.append("Im Wasser nicht aus dem Auto geworfen")
			elif not main.walker.swimming:
				fails.append("Figur schwimmt nach dem Rauswurf nicht")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			return true
	return false
