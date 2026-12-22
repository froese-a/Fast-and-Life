extends SceneTree
## Test: Taxi per Handy (Zielliste, Preis nach Entfernung, Anfahrt, Einsteigen, Fahrt, Bezahlen,
## vorzeitig aussteigen, sofort ankommen, abbestellen, Absagen). Mit Ordner als Argument: Bilder.
var main: Node3D
var t: TaxiService
var step := 0
var wait := 0
var fails := []
var money0 := 0
var dest := {}
var total := 0.0
var out_dir := ""
var max_jump := 0.0
var last := Vector3.INF
var ride_ticks := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
		DirAccess.make_dir_recursive_absolute(out_dir)
		RenderingServer.render_loop_enabled = false     # nur die Bilder zeichnen, das geht viel schneller
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _shot(name: String) -> void:
	if out_dir != "":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _next() -> void:
	step += 1
	wait = 0


func _press(action: String) -> void:
	Input.action_press(action)
	create_timer(0.1).timeout.connect(func(): Input.action_release(action))


## Neben das wartende Taxi stellen
func _to_cab() -> void:
	main.walker.global_position = t.cab.global_position - t.cab.global_basis.x * 2.2 + Vector3.UP * 0.3


func _process(_d: float) -> bool:
	wait += 1
	if t and t.riding():
		var p := t.cab.global_position
		if last.is_finite():
			max_jump = maxf(max_jump, p.distance_to(last))
		last = p
		ride_ticks += 1
	else:
		last = Vector3.INF
	match step:
		0:
			if wait < 10:
				return false
			t = main.taxi
			main.hud._help.visible = false
			if out_dir != "":
				main.hud._show_touch = true
				main.hud._touch_root.visible = true
				main.hud._layout_touch()
			var pose: Dictionary = main.city.nearest_road_pose(main._building_pos("home"))
			main.car.place_at(pose.pos, pose.dir)
			_check(TaxiService.fare(0.0) == 20 and TaxiService.fare(950.0) == 120, "Preisformel")
			_next()
		1:
			if wait < 60:
				return false
			main._exit_car()
			main.walker.global_position += -main.car.global_basis.x * 8.0
			_next()
		2:
			if wait < 90:
				return false
			main.hud.phone.toggle()
			var t0 := Time.get_ticks_usec()
			var ds := t.destinations()
			print("Zielliste: %d Orte in %.1f ms" % [ds.size(), (Time.get_ticks_usec() - t0) / 1000.0])
			_check(ds.size() > 8, "zu wenige Ziele")
			for d in ds:
				# Entfernung der Liste muss zum Weg des Navis passen
				var len := TaxiService._path_len(t._road_path(main.avatar.global_position, d.pos))
				_check(absf(len - d.dist) < 2.0, "Entfernung falsch: %s %.0f statt %.0f" % [d.name, d.dist, len])
				if d.dist > 500.0 and dest.is_empty() and d.fare < 3000:
					dest = d
			_next()
		3:
			if wait < 20:
				return false
			_shot("1_handy")
			main.save.money = 30
			_check(not t.call_taxi(dest), "Taxi ohne Geld")
			main.save.money = 3000
			main.crime.set_wanted(2)
			_check(not t.call_taxi(dest), "Taxi trotz Fahndung")
			main.crime.set_wanted(0)
			_check(t.call_taxi(dest), "Taxi kommt nicht")
			main.hud.phone.toggle()
			print("Ziel: %s, %.0f m, %d $" % [dest.name, dest.dist, dest.fare])
			_next()
		4:
			if wait == 300:
				main.hud.phone.open_app("taxi")
				_shot("2_anfahrt")
			if t.cab.state == TaxiCab.WAIT:
				var d: float = t.cab.global_position.distance_to(main.walker.global_position)
				print("Taxi da nach %d Bildern, %.1f m entfernt" % [wait, d])
				_check(d < 25.0, "Taxi hält zu weit weg")
				_next()
			elif wait > 120 * 60:
				fails.append("Taxi kommt nicht an")
				return _end()
		5:
			if wait == 1:
				_to_cab()
			if wait == 40:
				_shot("3_wartet")
				money0 = main.save.money
				_press("door")
			if wait == 60:
				_check(t.riding() and main.riding == t.cab, "nicht eingestiegen")
				total = t.cab.length
				_check(absf(total - dest.dist) < 60.0, "Strecke %.0f statt %.0f" % [total, dest.dist])
				_check(not main.hud._touch_buttons["gas"].visible, "Gas-Pedal im Taxi sichtbar")
				if not t.riding():
					return _end()
				_next()
		6:
			if wait == 700:
				_shot("4_fahrt")
			if main.riding == null:
				var paid: int = money0 - main.save.money
				var off := Vector2(main.walker.global_position.x - dest.pos.x, main.walker.global_position.z - dest.pos.z).length()
				print("Angekommen nach %d Bildern, bezahlt %d $, %.0f m bis zum Ziel, größter Sprung %.2f m" % [ride_ticks, paid, off, max_jump])
				_check(paid == TaxiService.fare(total), "falscher Preis: %d" % paid)
				_check(max_jump < 0.5, "Taxi springt")
				_check(main.on_foot and main.walker.visible and main.avatar == main.walker, "nicht zu Fuß")
				_next()
			elif wait > 120 * 240:
				fails.append("Taxi kommt nicht am Ziel an (%.0f m übrig)" % t.cab.left())
				return _end()
		7:
			if wait == 40:
				_shot("5_angekommen")
				_check(main.hud._run_icon.visible, "Lauf-Knopf fehlt nach der Fahrt")
				_check(absf(main.walker.global_position.y) < 1.5, "Figur nicht am Boden")
				# Zweites Taxi: abbestellen, neu rufen, dann unterwegs aussteigen
				var ds := t.destinations()
				_check(String(ds[0].name) == "Zu deinem Auto", "Auto fehlt als Ziel")
				_check(t.call_taxi(ds[0]), "zweites Taxi kommt nicht")
				t.cancel()
				_check(t.status() == "", "Abbestellen geht nicht")
				_check(t.call_taxi(ds[0]), "drittes Taxi kommt nicht")
			if wait > 40 and t.cab.state == TaxiCab.WAIT:
				_to_cab()
				_next()
			elif wait > 120 * 60:
				fails.append("drittes Taxi kommt nicht an")
				return _end()
		8:
			if wait == 40:
				money0 = main.save.money
				_press("door")
			if wait == 700:
				_check(t.riding(), "Fahrt 2 läuft nicht")
				_press("door")
			if wait > 700 and main.riding == null:
				var paid: int = money0 - main.save.money
				print("Unterwegs ausgestiegen: %d $" % paid)
				_check(paid >= 30 and paid < 200, "Teilpreis falsch: %d" % paid)
				_check(t.call_taxi(t.destinations()[0]), "viertes Taxi kommt nicht")
				_next()
			elif wait > 1600:
				fails.append("Aussteigen unterwegs geht nicht")
				return _end()
		9:
			if t.cab.state == TaxiCab.WAIT:
				_to_cab()
				_next()
			elif wait > 120 * 60:
				fails.append("viertes Taxi kommt nicht an")
				return _end()
		10:
			if wait == 40:
				money0 = main.save.money
				_press("door")
			if wait == 200:
				total = t.cab.length
				_press("interact")
			if wait > 200 and main.riding == null:
				_check(money0 - main.save.money == TaxiService.fare(total), "Preis bei Sofort ankommen")
				var d: float = main.walker.global_position.distance_to(main.car.global_position)
				print("Sofort angekommen, %.0f m bis zum Auto" % d)
				_check(d < 30.0, "zu weit vom Auto")
				_next()
			elif wait > 1200:
				fails.append("Sofort ankommen geht nicht")
				return _end()
		11:
			if wait == 30:
				_shot("6_am_auto")
				main._enter_own_car()
			if wait == 60:
				_check(main.hud._touch_buttons["gas"].visible and main.avatar == main.car, "Auto fahren geht nach dem Taxi nicht")
			if t.cab == null:
				return _end()
			if wait > 120 * 40:
				fails.append("Taxi verschwindet nicht")
				return _end()
	return false


func _end() -> bool:
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	quit()
	return true
