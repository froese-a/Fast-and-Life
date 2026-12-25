extends SceneTree
## Boote stoßen zusammen statt durcheinander zu fahren, prallen am Steg ab, lassen sich flüssig
## lenken, und Jetskis kann man klauen.
##   godot --headless --fixed-fps 120 -s tests/boat_crash_test.gd            (auch mit -- --karte=klein)
var main: Node3D
var fails := []
var lake := Vector3(-190, 0, -1005) if Gfx.small_map else Vector3(570, 0, -200)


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


func boat(kind: String, at: Vector3, yaw: float) -> Boat:
	var b: Boat = main.boats.add_boat(kind, lake + at, Color.RED, "")
	b.rotation.y = yaw
	return b


func shove(b: Boat, v: float) -> void:
	b.speed = v
	b._vel = b.global_basis.z * v


## Zwei Boote laufen lassen: {gap: tiefste Überschneidung am Ende eines Schritts, hits, crossed}
func run(a: Boat, b: Boat, sec: float) -> Dictionary:
	var out := {"deep": 0.0, "hits": 0}
	var count := func(_a, _b, _v): out.hits += 1
	main.boats.crashed.connect(count)
	for k in int(sec * Engine.physics_ticks_per_second):
		await physics_frame
		var c := BoatCrash.contact(a, b)
		out.deep = maxf(out.deep, c.get("depth", 0.0))
	main.boats.crashed.disconnect(count)
	return out


func _run() -> void:
	await wait(0.4)
	main.hud._help.visible = false
	main.traffic.set_physics_process(false)
	main._exit_car()
	main.walker.global_position = lake + Vector3(0, 0.5, 45)
	# Übungsfläche frei räumen
	for b in main.boats.list.duplicate():
		if b.kind in ["civil", "police"] or (b.owner_state == "" and b.global_position.distance_to(lake) < 60.0):
			main.boats.remove(b)
	await wait(0.1)

	print("--- Zusammenstöße")
	for kinds in [["jetski", "yacht"], ["speed", "rental"], ["rental", "rental"], ["yacht", "jetski"], ["speed", "speed"]]:
		for yaw in [0.0, PI / 2, PI]:
			var a := boat(kinds[0], Vector3(0, 0, -18), 0.0)
			var b := boat(kinds[1], Vector3(0.4, 0, 0), yaw)
			shove(a, 18.0)
			var r := await run(a, b, 2.0)
			var ok: bool = r.hits > 0 and r.deep < 0.35
			check(ok, "%s auf %s (%.0f°): %d Stöße, tiefste Überschneidung %.2f m, b %.1f m weg" % [kinds[0], kinds[1], rad_to_deg(yaw), r.hits, r.deep, b.global_position.distance_to(lake)])
			if kinds == ["jetski", "yacht"]:
				check(b.global_position.distance_to(lake) < 2.5, "Yacht bleibt fast stehen")
			if kinds == ["yacht", "jetski"]:
				check(b.global_position.distance_to(lake) > 4.0, "Jetski fliegt weg")
			main.boats.remove(a)
			main.boats.remove(b)
			await wait(0.05)

	print("--- Lenkung")
	var s := boat("speed", Vector3(-25, 0, -10), PI / 2)
	main.walker.global_position = s.global_position + Vector3(0, 0.5, 2)
	main._enter_boat(s)
	shove(s, 14.0)
	Input.action_press("gas")
	var jerk := 0.0
	var last := 0.0
	var yaw0 := s.rotation.y
	for k in int(1.6 * Engine.physics_ticks_per_second):
		if k == 20:
			Input.action_press("steer_left")
		if k == 110:
			Input.action_release("steer_left")
		var before := s.rotation.y
		await physics_frame
		var rate := wrapf(s.rotation.y - before, -PI, PI) * Engine.physics_ticks_per_second
		if k > 1:
			jerk = maxf(jerk, absf(rate - last))
		last = rate
	Input.action_release("gas")
	print("Drehung %.0f°, größter Sprung der Drehrate %.3f rad/s je Schritt" % [rad_to_deg(wrapf(s.rotation.y - yaw0, -PI, PI)), jerk])
	check(absf(wrapf(s.rotation.y - yaw0, -PI, PI)) > 0.4, "Boot lenkt")
	check(jerk < 0.08, "Drehung setzt weich ein und aus")
	main._exit_boat(true)
	main.boats.remove(s)

	if not Gfx.small_map:
		print("--- Am Steg entlang")
		# Schräg gegen den Steg (Kante z = -297): kein Festhängen, kein Durchfahren
		var g: Boat = main.boats.add_boat("rental", Vector3(415, 0, -288), Color.RED, "")
		g.rotation.y = PI / 2 + 0.5
		shove(g, 9.0)
		g.kind = "test"
		var inside := false
		for k in 360:
			await physics_frame
			if Terrain.boat_depth(g.global_position.x, g.global_position.z) < 0.1:
				inside = true
		check(not inside, "Boot fährt nicht in den Steg")
		check(g.global_position.x > 416.5, "Boot gleitet weiter (%.1f)" % g.global_position.x)
		main.boats.remove(g)

	print("--- Jetskis klauen")
	var private: Array = main.boats.list.filter(func(b): return b.kind == "jetski" and b.owner_state == "private" and Terrain.depth(b.global_position.x, b.global_position.z) > 1.0)
	print("Jetskis mit Schloss: %d" % private.size())
	check(private.size() >= (1 if Gfx.small_map else 6), "genug Jetskis zum Klauen")
	for b in private:
		check(b.grounded(b.global_position, b.rotation.y).is_empty(), "Jetski schwimmt frei (%.0f, %.0f)" % [b.global_position.x, b.global_position.z])
	var j: Boat = private[0]
	main.walker.global_position = j.global_position + j.global_basis.x * 1.4 + Vector3.UP * 0.3
	await wait(0.2)
	var cand: Dictionary = main._door_candidate()
	check(cand.get("node") == j and j.enter_label() == "Schloss knacken", "Jetski zum Knacken angeboten")
	main._door_pressed(cand)
	check(main.crack_ui != null, "Schloss-Minispiel offen")
	main.crack_ui.finished.emit(true, false)
	await wait(0.3)
	check(main.riding == j and j.owner_state == "hot", "sitzt auf dem geklauten Jetski")
	var from := j.global_position
	Input.action_press("gas")
	await wait(1.5)
	Input.action_release("gas")
	check(j.global_position.distance_to(from) > 5.0, "Jetski fährt (%.0f m)" % j.global_position.distance_to(from))

	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	quit(0 if fails.is_empty() else 1)
