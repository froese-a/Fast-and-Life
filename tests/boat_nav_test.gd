extends SceneTree
## Route im Boot: bleibt auf dem Wasser, erscheint nach dem Abhängen der Polizei von selbst,
## und ein Boot kommt auf ihr wirklich bis zum Anleger. An Land führt sie wieder über die Straße.
## Mit Bildschirm (ohne --headless) entstehen auch Bilder: ... -- --bilder=/ordner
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


## Kleinste Wassertiefe auf dem Weg (ab dem ersten Wegpunkt, das Boot selbst kann am Steg liegen)
func min_depth(path: PackedVector3Array) -> float:
	var d := INF
	for k in range(2, path.size()):
		for m in 21:
			var p := path[k - 1].lerp(path[k], m / 20.0)
			d = minf(d, Terrain.boat_depth(p.x, p.z))
	return d


func dock_dist(p: Vector3) -> float:
	return Vector2(p.x - Hangar.DOCK.x, p.z - Hangar.DOCK.z).length()


## Der Route nachfahren, bis das Navi das Ziel meldet
func follow(b: Boat, sec: float) -> void:
	b.is_player = false
	main.boats.set_physics_process(false)
	var t := 0.0
	while t < sec and main.nav.has_target:
		var to := Vector3.ZERO
		for p in main.nav.route:
			to = b.to_local(p)
			if Vector2(to.x, to.z).length() > 8.0:
				break
		var ang := atan2(to.x, to.z)
		b.ai_steer = clampf(ang * 2.0, -1.0, 1.0)
		b.ai_gas = 0.15 if absf(ang) > 0.6 else 0.6
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	b.ai_gas = 0.0
	b.is_player = true
	main.boats.set_physics_process(true)
	print("      %.0f s gefahren, noch %.0f m" % [t, dock_dist(b.global_position)])


func shot(name: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png(a.trim_prefix("--bilder=") + "/" + name + ".png")


func _run() -> void:
	await wait(0.5)
	main.hud._help.visible = false
	main.traffic.set_physics_process(false)
	main._exit_car()
	var nav: Navigation = main.nav

	print("--- Von jedem Liegeplatz zum Hangar")
	var t0 := Time.get_ticks_msec()
	var water := WaterNav.new()
	print("      Raster in %d ms" % (Time.get_ticks_msec() - t0))
	for e in main.theft.berths:
		t0 = Time.get_ticks_usec()
		var path := water.find_path(e.pos, Hangar.DOCK)
		var us := Time.get_ticks_usec() - t0
		check(path.size() > 1 and dock_dist(path[-1]) < 1.0 and min_depth(path) >= Boat.SINK_MIN,
			"%s (%.0f, %.0f): %d Punkte, Tiefe mind. %.1f, %.1f ms" % [e.kind, e.pos.x, e.pos.z, path.size(), min_depth(path), us / 1000.0])

	print("--- Geklaut mit Alarm: Route erst nach dem Abhängen")
	# Sportboot im Stadtsee: der Weg führt den ganzen Fluss durch die Stadt hinunter
	var b: Boat = main.theft.berths.filter(func(e): return e.kind == "speed" and e.pos.z < -900.0)[0].boat
	main.theft.steal(b, true)
	main._enter_boat(b)
	main.crime.set_wanted(1)
	await wait(0.3)
	check(not nav.has_target, "auf der Flucht keine Route")
	for c in main.crime.cops:
		c.global_position += Vector3(0, 0, 3000)
	for x in main.boats.list.duplicate():
		if x.kind == "police":
			main.boats.remove(x)
	main.crime._seen = true
	main.crime._out_of_sight = 100.0
	await wait(0.2)
	check(main.crime.wanted == 0, "abgehängt")
	check(nav.has_target and nav.target_name == "Mein Hangar", "Route zum Hangar ist da")
	check(nav.route.size() > 1 and min_depth(nav.route) >= Boat.SINK_MIN, "Route bleibt auf dem Wasser")
	check(nav._ribbon.mesh != null and absf(nav._ribbon.mesh.get_aabb().end.y - Terrain.WATER_Y) < 0.3, "Linie liegt auf dem Wasser")
	await wait(1.0)
	await shot("route-im-boot")
	main._open_map()
	await wait(0.2)
	await shot("route-karte")
	main._close_map()
	await follow(b, 400.0)
	check(main.hangar.at_dock(b), "Boot kommt am Anleger an")
	check(not nav.has_target, "Route ist fertig")

	print("--- Hangar auf der Karte gewählt")
	b.global_position = Vector3(560, b.global_position.y, -200)
	nav.set_target(Hangar.CENTER, "Mein Hangar", 27.0)
	check(dock_dist(nav.route[-1]) < 1.0 and min_depth(nav.route) >= Boat.SINK_MIN, "führt zum Anleger")
	nav.set_target(main._building_pos("home"), "Zuhause")
	check(nav.route.size() > 1 and min_depth(nav.route) >= Boat.SINK_MIN, "Ziel an Land: Route endet am Ufer")
	nav.clear_target()

	print("--- Eigenes und geliehenes Boot")
	b.owner_state = ""
	main.theft.route_to_hangar()
	check(not nav.has_target, "Leihboot: keine Route")
	b.owner_state = "mine"
	main.theft.route_to_hangar()
	check(nav.has_target, "eigenes Boot: Route")
	nav.set_target(Vector3(560, 0, -330), "Punkt")
	main.theft.route_to_hangar()
	check(nav.target_name == "Punkt", "eigenes Ziel bleibt")

	print("--- An Land wieder über die Straße")
	nav.set_target(Hangar.CENTER, "Mein Hangar", 27.0)
	main._exit_boat(true)
	main.walker.global_position = Vector3(0, 0.5, -600)
	nav._recalc()
	check(nav.route == _road(nav), "zu Fuß Straßenroute")

	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	quit(0 if fails.is_empty() else 1)


func _road(nav: Navigation) -> PackedVector3Array:
	var r := nav.find_path(main.walker.global_position, nav.target)
	r[0] = Vector3(main.walker.global_position.x, r[0].y, main.walker.global_position.z)
	return r
