extends SceneTree
## Test: Nitro-Flaschen einsammeln, Vorrat voll, zünden, Schub, Wiederkommen, zu Fuß nicht einsammeln.
## Mit Bildschirm und "-- bilder=ORDNER" entstehen dabei auch Bilder.
var main: Node3D
var frame := 0
var fails := []
var shots := ""
var plain := 0.0      ## Tempo nach 2,5 s Vollgas ohne Nitro
var air := 0.0        ## Tempo beim Zünden in der Luft
var bottle: Dictionary


func _initialize() -> void:
	SaveGame.disabled = true
	for a in preload("res://tests/test_args.gd").own():
		if a.begins_with("bilder="):
			shots = a.trim_prefix("bilder=")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _shot(n: String) -> void:
	if shots != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, n])


func _to_start() -> void:
	var s: Dictionary = main.track.sample(main.track.length - 60.0) if Gfx.has_track else main._outside_pose()
	main.car.place_at(s.pos, s.dir)
	main.car.linear_velocity = Vector3.ZERO


func _press(on: bool) -> void:
	# Echte Leertaste statt der Aktion, damit auch die Tastenbelegung geprüft wird
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = on
	Input.parse_input_event(ev)


func _process(_d: float) -> bool:
	frame += 1
	var car: Car = main.car
	var ni: Nitros = main.nitros
	match frame:
		5:
			main.hud._help.visible = false
			_check(ni.bottles.size() == Nitros.city_count() + main.city.nitro_spots.size(), "Anzahl Flaschen: %d" % ni.bottles.size())
			for b in ni.bottles:
				_check(main.is_on_road(b.pos), "Flasche liegt neben der Straße: %s" % b.pos)
				_check(main.track.distance_to_center(b.pos) >= Nitros.TRACK_GAP, "Flasche auf der Rennstrecke: %s" % b.pos)
			_press(true)       # ohne Vorrat passiert nichts
		8:
			_press(false)
			_check(car.nitro_left == 0.0, "Nitro ohne Flasche gezündet")
			# Mit hohem Tempo über eine Flasche: ein Bild davor, ein Bild dahinter
			bottle = ni.bottles[0]
			var pose: Dictionary = main.city.nearest_road_pose(bottle.pos)
			car.place_at(bottle.pos - pose.dir * 9.0, pose.dir)
		12:
			main.cam.snap()
		40:
			_shot("flasche")
			car.global_position += car.global_basis.z * 18.0
		43:
			_check(main.save.nitros == 1, "Nicht eingesammelt: %d" % main.save.nitros)
			_check(bottle.wait > 0.0 and not bottle.node.visible, "Flasche liegt noch da")
			main._set_nitros(Nitros.MAX)
			car.global_position = ni.bottles[1].pos
		46:
			_check(main.save.nitros == Nitros.MAX, "Mehr als voll: %d" % main.save.nitros)
			_check(ni.bottles[1].wait == 0.0, "Flasche weg, obwohl der Vorrat voll ist")
			bottle.wait = 0.01
		49:
			_check(bottle.node.visible and bottle.wait == 0.0, "Flasche kommt nicht wieder")
			_to_start()
		110:
			car.touch_gas = 1.0
		410:
			plain = car.speed_kmh
			car.touch_gas = 0.0
			_to_start()
		470:
			car.touch_gas = 1.0
			_press(true)
		473:
			_press(false)
			_check(main.save.nitros == Nitros.MAX - 1, "Zünden kostet keine Flasche: %d" % main.save.nitros)
			_check(car.nitro_left > 0.0, "Nitro läuft nicht")
			_check(not car._handbrake_now, "Leertaste zieht noch die Handbremse")
			_press(true)       # zweites Zünden, solange es läuft, kostet nichts
		476:
			_press(false)
			_check(main.save.nitros == Nitros.MAX - 1, "Doppelt gezündet")
		600:
			_shot("schub")
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main.hud._layout_touch()
		604:
			_shot("schub_touch")
		770:
			print("Tempo ohne / mit Nitro: %.0f / %.0f km/h" % [plain, car.speed_kmh])
			_check(car.speed_kmh > plain + 25.0, "Kaum Schub")
			_check(car.global_basis.y.y > 0.8, "Auto umgekippt")
		850:
			_check(car.nitro_left == 0.0 and not car._nitro_fx[0].emitting, "Nitro hört nicht auf")
			car.touch_gas = 0.0
			_to_start()
			# Hoch in der Luft zünden: das Auto muss auch ohne Bodenkontakt schneller werden
			main._set_nitros(1)
			car.global_position.y += 40.0
			car.linear_velocity = car.global_basis.z * 15.0
			air = 15.0 * 3.6
			_press(true)
		853:
			_press(false)
			_check(car.nitro_left > 0.0, "Nitro zündet in der Luft nicht")
		940:
			_check(not car.rear_wheels.any(func(w): return w.is_in_contact()), "Auto ist schon gelandet")
			print("Tempo in der Luft: %.0f auf %.0f km/h" % [air, car.speed_kmh])
			_check(car.speed_kmh > air + 12.0, "Kein Schub in der Luft")
			_to_start()
		990:
			main._exit_car()
			main._set_nitros(0)
			main.walker.global_position = ni.bottles[2].pos
		995:
			_check(main.save.nitros == 0, "Zu Fuß eingesammelt")
			_check(not main.hud._nitro_bar.visible, "Nitro-Anzeige zu Fuß sichtbar")
			main._enter_own_car()
			main.save.money = 5000
			main._set_nitros(1)
			main._start_race(1)
			_check(main.race.is_active(), "Rennen startet nicht")
		1540:
			# Im Rennen darf man gesammelte Flaschen zünden
			_check(main.race.state == Race.State.RUNNING, "Rennen läuft nicht")
			_press(true)
		1543:
			_press(false)
			_check(main.save.nitros == 0 and main.car.nitro_left > 0.0, "Nitro geht im Rennen nicht")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
