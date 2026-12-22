extends SceneTree
## Eigener Hangar und Boote klauen: knacken, Alarm, behalten, verkaufen, losfahren, zurückstellen,
## Fluggeräte abstellen, Verhaftung, Spielstand.
var main: Node3D
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func check(ok: bool, text: String) -> void:
	print(("ok    " if ok else "FEHLT ") + text)
	if not ok:
		fails.append(text)


func wait(sec: float) -> void:
	for k in int(sec * Engine.physics_ticks_per_second):
		await physics_frame


func press(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func private_boat(kind: String) -> Boat:
	for e in main.theft.berths:
		if e.kind == kind and e.boat != null:
			return e.boat
	return null


## Neben das Boot stellen, Schloss knacken, danach am Steuer
func steal(kind: String, alarm: bool) -> Boat:
	var b := private_boat(kind)
	main.walker.global_position = b.global_position + b.global_basis.x * (b.half_width + 1.5) + Vector3.UP * 0.3
	await wait(0.2)
	var cand: Dictionary = main._door_candidate()
	check(cand.get("node") == b, "Boot zum Knacken angeboten: " + kind)
	check(b.enter_label() == "Schloss knacken", "Beschriftung")
	main._door_pressed(cand)
	check(main.crack_ui != null and main.riding == null, "Schloss-Minispiel offen")
	main.crack_ui.finished.emit(true, alarm)
	await wait(0.2)
	check(main.riding == b and b.owner_state == "hot", "sitzt im geklauten Boot")
	return b


func to_dock(b: Boat) -> void:
	b.global_position = Vector3(Hangar.DOCK.x, b.global_position.y, Hangar.DOCK.z)
	b._vel = Vector3.ZERO
	await wait(0.2)


func _run() -> void:
	await wait(0.5)
	main.hud._help.visible = false
	main.traffic.set_physics_process(false)
	main._exit_car()
	var save: SaveGame = main.save
	check(main.theft.berths.size() >= 10, "Liegeplätze: %d" % main.theft.berths.size())
	for e in main.theft.berths:
		var y := Terrain.height(e.pos.x, e.pos.z)
		check(y < Terrain.WATER_Y - 0.6, "Liegeplatz %s im Wasser (%.0f, %.0f) Grund %.1f" % [e.kind, e.pos.x, e.pos.z, y])
	check(Terrain.height(Hangar.DOCK.x, Hangar.DOCK.z) < Terrain.WATER_Y - 1.0, "Anleger im tiefen Wasser")

	print("--- Yacht verkaufen")
	var money: int = save.money
	var yacht := await steal("yacht", false)
	check(main.crime.wanted >= 1, "Yacht hat Alarm")
	await to_dock(yacht)
	check(main._update_hangar_ride(), "Banner am Anleger")
	await press("interact")
	check(main.hangar_ui == null, "mit Polizei im Nacken geschlossen")
	main.crime.set_wanted(0)
	await wait(0.1)
	await press("interact")
	check(main.hangar_ui != null and main.hangar_ui.hot == yacht, "Menü offen")
	money = save.money   # fürs Abhängen der Polizei gab es schon eine Prämie
	main.hangar_ui._on_sell()
	await wait(0.2)
	check(save.money == money + 48000, "48.000 bekommen: %d" % (save.money - money))
	check(not is_instance_valid(yacht) and main.theft.hot == null, "Yacht ist weg")
	check(main.riding == null and main.on_foot, "steht an Land")
	main._close_hangar()

	print("--- Sportboot behalten")
	var speed := await steal("speed", false)
	main.crime.set_wanted(0)
	var col := speed.color
	await to_dock(speed)
	main._open_hangar()
	main.hangar_ui._on_go()
	await wait(0.2)
	check(save.hangar.boats.size() == 1 and save.hangar.boats[0].kind == "speed", "steht im Hangar")
	check(main.hangar._stalls[0].get_child_count() == 1, "im Hangar zu sehen")
	check(main.walker.global_position.y > -0.5, "Spieler an Land (%.1f)" % main.walker.global_position.y)
	main.hangar_ui._on_go()
	await wait(0.5)
	var mine: Boat = main.riding
	check(mine != null and mine.owner_state == "mine" and mine.color.is_equal_approx(Color.html(col.to_html(false))), "eigenes Boot fährt los")
	check(main.hangar._stalls[0].get_child_count() == 0, "Stellplatz leer")
	var z0 := mine.global_position
	Input.action_press("gas")
	await wait(4.0)
	Input.action_release("gas")
	check(mine.global_position.distance_to(z0) > 25.0, "kommt vom Anleger weg (%.0f m)" % mine.global_position.distance_to(z0))
	await to_dock(mine)
	await press("interact")
	await wait(0.2)
	check(main.riding == null and main.hangar.boat_out == null, "wieder eingestellt")
	check(main.hangar._stalls[0].get_child_count() == 1, "steht wieder da")
	var out: Boat = main.hangar.launch(0)
	out.global_position.x += 40.0
	main.walker.global_position = Vector3(0, 0.5, 0)
	await wait(2.5)
	check(main.hangar.boat_out == null, "verlassenes Boot kommt zurück")

	print("--- Lichtsäule an Land")
	main.walker.global_position = Vector3(Hangar.LAND_SPOT.x, 0.3, Hangar.LAND_SPOT.y)
	main.walker.velocity = Vector3.ZERO
	await wait(0.5)
	check(main._zone == "hangar", "Zone Hangar: " + main._zone)
	await press("interact")
	check(main.hangar_ui != null, "Menü zu Fuß")
	save.money = 100000
	var slots: int = save.hangar.slots
	main.hangar_ui._buy_slot()
	check(int(save.hangar.slots) == slots + 1 and save.money == 70000, "Bootsplatz gekauft: %d" % save.money)
	main.hangar_ui._on_sell()
	check(save.money == 82000 and save.hangar.boats.is_empty(), "eigenes Boot verkauft")
	main._close_hangar()

	print("--- Hubschrauber abstellen")
	for kind in ["heli", "seaplane"]:
		var a: Aircraft
		for x in main.fleet.list:
			if x.kind == kind:
				a = x
		main._enter_boat(a)
		a.global_position = Hangar.CRAFT_SPOTS[kind].pos + Vector3(4, a.global_position.y if kind == "seaplane" else 0.6, 14)
		await wait(1.5)
		await press("interact")
		await wait(0.2)
		check(save.hangar.craft.has(kind) and main.hangar.crafts[kind] != a, "gehört dir: " + kind)
		check(main.riding == null and a.global_position.distance_to(a.home.origin) < 3.0, "geliehenes steht wieder daheim")
		await wait(1.0)
		var own: Aircraft = main.hangar.crafts[kind]
		check(own.global_position.distance_to(Hangar.CRAFT_SPOTS[kind].pos) < 4.0, "steht am Hangar: %s" % own.global_position)
		main._open_hangar()
		main.hangar_ui.craft_requested.emit(kind)
		await wait(0.2)
		check(main.riding == own, "eingestiegen")
		main._exit_boat(true)

	print("--- Alarm, Fehlschlag, Verhaftung")
	var js := await steal("jetski", true)
	check(main.crime.wanted == 1, "Alarm: 1 Stern")
	check(main._door_candidate().get("node") != private_boat("speed"), "kein zweites Knacken auf der Flucht")
	main.force_exit_boat()
	await wait(0.1)
	check(not is_instance_valid(js), "nach Verhaftung ist das Boot weg")
	main.crime.set_wanted(0)
	main._open_boat_crack(private_boat("speed"))
	main.crack_ui.finished.emit(false, true)
	await wait(0.1)
	check(main.crack_ui == null and main.riding == null and main.crime.wanted == 1, "erwischt beim Knacken")
	for e in main.theft.berths:
		e.empty = 999.0
	main.walker.global_position = Vector3(0, 0.5, 0)
	await wait(0.2)
	check(main.theft.berths.all(func(e): return e.boat != null), "Liegeplätze wieder besetzt")

	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	quit(0 if fails.is_empty() else 1)
