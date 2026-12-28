extends SceneTree
## Test der Lackiererei (ohne Bildschirm):
##   godot --headless --fixed-fps 60 -s tests/paint_test.gd
## Einfahren bei Polizeijagd: neuer Lack, Polizei weg. Alter Lack kommt beim Pausieren zurück,
## aber erst wenn die Jagd vorbei ist. Ohne Jagd, zu schnell oder zu Fuß passiert nichts.
## Mit "-- <Ordner>" und Bildschirm macht der Test auch Bilder.

var main: Node3D
var f := 0
var fails: Array[String] = []
var own := Color()
var spot := Vector3.ZERO
var out_dir := ""
var money := 0


func _initialize() -> void:
	var args := preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		out_dir = args[0]
		DirAccess.make_dir_recursive_absolute(out_dir)
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _paint_now() -> Color:
	return main.car._paint.get_shader_parameter("paint")


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


## Auto in die Lichtsäule stellen
func _drive_in() -> void:
	var pose: Dictionary = main.city.nearest_road_pose(spot)
	main.car.place_at(spot, pose.dir)
	main.cam.snap()


func _away() -> void:
	var pose: Dictionary = main.city.nearest_road_pose(spot + Vector3(60, 0, 60))
	main.car.place_at(pose.pos, pose.dir)


func _shot(name: String) -> void:
	if out_dir != "":
		root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _physics_process(_delta: float) -> bool:
	f += 1
	var crime: Crime = main.crime
	match f:
		10:
			if main.start_menu:
				main._start_normal(false)
			main.hud._help.visible = false
			for b in main.city.buildings:
				if b.kind == "paint":
					spot = Vector3(b.pillar.x, 0, b.pillar.y)
			_check(spot != Vector3.ZERO, "Lackiererei fehlt")
			_check(main.markers.any(func(m): return m.kind == "paint"), "Lackiererei fehlt auf der Karte")
			own = _paint_now()
			_drive_in()
		100:
			_shot("ohne_jagd")
			_check(_paint_now() == own, "Lack ohne Polizeijagd geändert")
			_away()
			crime.set_wanted(2)
			# Preis: je seltener, desto teurer
			for i in range(1, CarData.PAINT_PRICES.size()):
				_check(CarData.PAINT_PRICES[i] > CarData.PAINT_PRICES[i - 1], "Lackpreis steigt nicht mit der Seltenheit")
			_check(CarData.paint_price("pico") < CarData.paint_price("vortex_falcon"), "legendäres Auto nicht teurer")
			# Ohne genug Geld geht es nicht
			var price := CarData.paint_price(main.car.model_id)
			main.save.money = price - 1
			_check(not main.can_respray(), "Lackieren ohne genug Geld möglich")
			_check(main._building_subtitle({"kind": "paint"}).begins_with("Zu wenig Geld"), "kein Hinweis bei zu wenig Geld")
			main.save.money = 50000
			money = 50000
		110:
			# Pausieren mitten in der Jagd ändert nichts, dann einfahren
			_drive_in()
		135:
			_shot("wolke")
		230:
			_shot("neuer_lack")
			_check(_paint_now() != own, "kein neuer Lack bei Polizeijagd")
			_check(crime.wanted == 0, "Polizei jagt trotz neuem Lack")
			_check(main.save.money == money - CarData.paint_price(main.car.model_id), "falscher Preis bezahlt")
			_check(not main.save.tune(main.save.current).has("color"), "Tarnlack ist im Spielstand gelandet")
			# Auto neu aufbauen (z. B. nach der Garage): Tarnlack bleibt
			_away()
			main._spawn_car(main.save.current, main.car.global_position, main.car.global_basis.z)
			_check(_paint_now() != own, "Tarnlack nach Neuaufbau weg")
			# Neue Jagd: Pausieren bringt den alten Lack noch nicht zurück
			crime.set_wanted(1)
			main._open_start_menu()
			_check(_paint_now() != own, "alter Lack schon während der Jagd zurück")
			main._start_normal(false)
			crime.set_wanted(0)
			_check(_paint_now() != own, "alter Lack ohne Pause zurück")
			main._open_start_menu()
			_check(_paint_now() == own, "alter Lack nach der Jagd beim Pausieren nicht zurück")
			main._start_normal(false)
		240:
			# Schnell durchrauschen und zu Fuß zählen nicht
			crime.set_wanted(1)
			main.car.linear_velocity = main.car.global_basis.z * 25.0
		245:
			_check(not main.can_respray(), "Lackieren bei hohem Tempo möglich")
			main.car.linear_velocity = Vector3.ZERO
			main._exit_car()
		250:
			_check(main.on_foot and not main.can_respray(), "Lackieren zu Fuß möglich")
			crime.set_wanted(0)
			if out_dir != "":
				main._open_map()
				main.world_map.zoom_at(main.world_map._to_screen(Vector2(spot.x, spot.z)), 3.0)
		270:
			_shot("karte")
			if main.world_map:
				main._close_map()
			# Geklautes Auto vom selben Modell wie das eigene
			main._enter_own_car()
			var c := Car.new()
			c.model_id = main.save.current
			c.is_player = false
			c.roads = main
			c.paint_override = Color(0.9, 0.9, 0.2)
			main.add_child(c)
			c.place_at(main.car.global_position + Vector3(0, 0, 8), Vector3.FORWARD)
			c.freeze = true
			crime.parked.append(c)
			crime.steal(c, true)
			own = _paint_now()
			crime.set_wanted(2)
			money = main.save.money
			_drive_in()
		390:
			_shot("geklaut")
			_check(crime.stolen_car == main.car, "geklautes Auto verloren")
			_check(_paint_now() != own, "kein neuer Lack mit geklautem Auto")
			_check(main.save.money == money - CarData.paint_price(main.car.model_id), "geklautes Auto: falscher Preis bezahlt")
			_check(crime.wanted == 0, "Polizei jagt das umlackierte geklaute Auto")
			_check(crime.own_car.disguise.a == 0.0 and main._disguises.is_empty(), "eigenes Auto hat den Tarnlack abbekommen")
			_check(main.nav.has_target, "keine Route zum Hehler")
			main._open_start_menu()
			_check(_paint_now() == own, "geklautes Auto: alter Lack beim Pausieren nicht zurück")
			main._start_normal(false)
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			return true
	return false
