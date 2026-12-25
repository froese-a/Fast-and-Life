extends SceneTree
## Motorräder, Jetski, Flugzeuge und Hubschrauber: einsteigen, fahren, starten, landen,
## Fallschirm, Absturz. Dazu Flughafen, Hafen und ihre Zufahrten.
## Einzelne Teile: ... -s tests/craft_test.gd -- orte|jetski|jet|bizjet|heli|seaplane|hebel|crash|bikes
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


func hold(actions: Array, sec: float) -> void:
	for a in actions:
		Input.action_press(a)
	await wait(sec)
	for a in actions:
		Input.action_release(a)


func craft(kind: String) -> Aircraft:
	for a in main.fleet.list:
		if a.kind == kind:
			return a
	return null


func board(node: Node3D, side := 3.0) -> void:
	main.walker.global_position = node.global_position + node.global_basis.x * side + Vector3.UP * 0.3
	await wait(0.2)
	var cand: Dictionary = main._door_candidate()
	check(cand.get("node") == node, "Einsteigen angeboten: %s" % node.name)
	main._enter_boat(node)
	await wait(0.1)
	check(main.riding == node, "eingestiegen")


func _run() -> void:
	await wait(0.5)
	main.hud._help.visible = false
	main._exit_car()
	var only := preload("res://tests/test_args.gd").own()
	for part in ["orte", "jetski", "jet", "bizjet", "heli", "seaplane", "hebel", "crash", "bikes"]:
		if not only.is_empty() and not only.has(part):
			continue
		print("--- ", part)
		await call("_test_" + part)
		if main.riding:
			main._exit_boat()
			await wait(0.3)
	print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
	quit(0 if fails.is_empty() else 1)


## Orte
func _test_orte() -> void:
	check(main.city.buildings.any(func(b): return b.kind == "airport"), "Flughafen eingetragen")
	check(main.city.buildings.any(func(b): return b.kind == "harbor"), "Hafen eingetragen")
	var gates := 0
	for e in main.city.edges:
		if e.kind == "site":
			gates += 1
			for p in e.pts:
				if absf(Terrain.height(p.x, p.z)) > 0.3:
					check(false, "Zufahrt uneben bei %s: %.1f" % [p, Terrain.height(p.x, p.z)])
					break
	check(gates == 2, "zwei Zufahrten")
	for r in [Airport.RUNWAY, Airport.TAXI, Airport.APRON]:
		var worst := 0.0
		for ix in 30:
			for iz in 8:
				worst = maxf(worst, absf(Terrain.height(r.position.x + r.size.x * ix / 29.0, r.position.y + r.size.y * iz / 7.0)))
		check(worst < 0.02, "Fläche eben (%.2f)" % worst)
	for s in main.harbor.jetski_spots + main.harbor.boat_spots:
		check(Terrain.boat_depth(s.pos.x, s.pos.z) > 1.0, "Liegeplatz im Wasser %s" % s.pos)
	# Navigation findet den Weg zu beiden
	for m in main.markers:
		if m.kind in ["airport", "harbor"]:
			main.nav.set_target(m.pos)
			await wait(0.5)
			check(main.nav.route.size() > 3, "Route nach %s" % m.name)
			main.nav.clear_target()


## Jetski
func _test_jetski() -> void:
	var js: Boat = null
	for b in main.boats.list:
		if b.kind == "jetski":
			js = b
			break
	await board(js, 1.0)
	js.global_position = Vector3(480, js.global_position.y, -205)      # freies Wasser, am Steg liegen andere Boote im Weg
	await hold(["gas"], 5.0)
	check(js.speed_kmh > 70.0, "Jetski schnell: %d km/h" % js.speed_kmh)
	var yaw0 := js.rotation.y
	await hold(["gas", "steer_left"], 0.8)
	check(wrapf(js.rotation.y - yaw0, -PI, PI) > 0.4, "Jetski lenkt links")
	js.global_position = Vector3(424, js.global_position.y, -256.6)
	main._exit_boat()
	await wait(0.5)
	check(main.walker.global_position.y > 0.3 and not main.walker.swimming, "auf den Steg gestiegen: %s" % main.walker.global_position)


## Jet
func _test_jet() -> void:
	var jet := craft("jet")
	await board(jet)
	check(main.hud._flying and main.hud.joystick.flight and not main.hud._touch_buttons["gas"].visible, "Joystick und Schubhebel statt Pedale")
	jet.global_position = Vector3(-770, 0, -245)
	jet.rotation.y = PI / 2
	await hold(["nose_up"], 1.0)
	check(jet.speed == 0.0, "ohne Schub rollt der Jet nicht los")
	await hold(["thrust_up", "nose_up"], 6.0)
	check(jet.lever == 1.0, "Schub bleibt nach dem Loslassen stehen")
	check(jet.speed_kmh > 162.0, "Jet schnell: %d" % jet.speed_kmh)
	check(jet.airborne and jet.altitude > 30.0, "Jet hebt ab: %d m" % jet.altitude)
	await wait(1.0)
	var yaw0 := jet.rotation.y
	await hold(["steer_right"], 1.5)
	check(wrapf(jet.rotation.y - yaw0, -PI, PI) < -0.5, "Jet dreht rechts")
	check(not jet.crashed, "Jet heil")
	await hold(["nose_up"], 3.0)   # über die Berge
	var top := 0.0
	for k in 40:
		await wait(1.0)
		if jet.crashed or main.riding != jet:
			break
		top = maxf(top, jet.speed_kmh)
	print("Jet nach 40 s geradeaus: ", jet.global_position, " v=", top)
	check(top > 380.0, "Jet Spitze %d km/h" % top)
	if main.riding == jet:
		# Fallschirm
		jet.global_position = Vector3(-300, 150, -200)
		await wait(0.1)
		main._exit_boat()
		await wait(1.5)
		check(main.walker.parachute, "Fallschirm offen")
		check(main.walker.velocity.y > -7.0, "sinkt langsam")
		check(jet.global_position.distance_to(jet.home.origin) < 1.0, "Jet zurück am Platz")
		await wait(30.0)
		check(not main.walker.parachute and main.walker.global_position.y < 60.0, "gelandet: %s" % main.walker.global_position)
		check(main.person_health > 99.0, "unverletzt")


## Privatjet: starten und wieder landen
func _test_bizjet() -> void:
	var biz := craft("bizjet")
	await board(biz)
	biz.global_position = Vector3(-770, 0, -245)
	biz.rotation.y = PI / 2
	await hold(["thrust_up", "nose_up"], 6.5)
	check(biz.airborne, "Privatjet hebt ab nach %d m" % (biz.global_position.x + 770))
	# Schub etwas über den Strich zurück: fliegt langsam und hält die Höhe
	biz.lever = biz.min_lever() + 0.05
	await wait(10.0)
	var h0 := biz.global_position.y
	await wait(2.0)
	check(biz.airborne and absf(biz.global_position.y - h0) < 2.0, "langsam geradeaus: %d km/h" % biz.speed_kmh)
	await hold(["thrust_down"], 1.5)
	check(biz.lever == 0.0, "Schub weg")
	for k in 25:
		await hold(["nose_down"], 1.0)
		if not biz.airborne:
			break
	check(not biz.airborne and not biz.crashed and main.riding == biz, "Privatjet gelandet %s" % biz.global_position)
	await hold(["nose_down"], 4.0)
	await wait(1.5)
	check(biz.speed < 1.0, "Privatjet steht")
	main._exit_boat()
	await wait(0.3)
	check(main.person_health > 99.0, "Aussteigen ohne Verletzung")


## Hubschrauber
func _test_heli() -> void:
	var heli := craft("heli")
	await board(heli)
	await hold(["nose_up"], 6.0)
	check(heli.airborne and heli.altitude > 30.0, "Heli steigt: %d m" % heli.altitude)
	var p0 := heli.global_position
	var h0 := heli.altitude
	check(Vector2(p0.x - heli.home.origin.x, p0.z - heli.home.origin.z).length() < 1.0, "Heli steigt senkrecht")
	await hold(["thrust_up"], 2.0)
	await wait(4.0)
	check(absf(heli.global_position.y - p0.y) < 12.0, "Heli hält die Höhe: %d zu %d m" % [h0, heli.altitude])
	check((heli.global_position - p0).dot(heli.global_basis.z) > 60.0, "Heli fliegt vorwärts")
	await hold(["steer_left"], 1.0)
	await wait(3.0)
	await hold(["thrust_down"], 2.0)
	await wait(5.0)
	check(heli.airborne and heli.speed_kmh < 3.0, "Heli schwebt ohne Schub")
	await hold(["nose_down"], 25.0)
	check(not heli.airborne and not heli.crashed, "Heli gelandet %s" % heli.global_position)
	main._exit_boat()
	await wait(0.3)
	main.crime.set_wanted(5)
	check(main.crime.wanted == 5 and main.crime.cops.size() == 5, "5 Sterne: 5 Streifenwagen, kein Heli")
	main.crime.set_wanted(0)


## Wasserflugzeug: vom Wasser starten, auf dem Wasser landen
func _test_seaplane() -> void:
	var sp := craft("seaplane")
	check(sp._on_water, "Wasserflugzeug liegt im Wasser")
	main.walker.global_position = Vector3(462, 0.7, -224)
	await wait(0.2)
	check(main._door_candidate().get("node") == sp or main._door_candidate().get("node") == main.fleet.list[-2], "Einsteigen vom Steg")
	main._enter_boat(sp)
	sp.global_position = Vector3(470, sp.global_position.y, -240)
	sp.rotation.y = PI / 2
	await hold(["thrust_up", "nose_up"], 3.0)
	check(sp._on_water and sp.speed > 12.0, "gleitet auf dem Wasser: %d" % sp.speed_kmh)
	await hold(["nose_up"], 3.0)
	check(sp.airborne, "Wasserflugzeug hebt ab bei x=%d" % sp.global_position.x)
	sp.global_position = Vector3(470, 12, -250)
	sp.rotation.y = PI / 2
	sp.lever = 0.0
	for k in 15:
		await hold(["nose_down"], 1.0)
		if not sp.airborne:
			break
	check(not sp.airborne and sp._on_water and not sp.crashed, "auf dem Wasser gelandet %s" % sp.global_position)


## Mit zwei Fingern: rechts der Schubhebel, links der Joystick
func _test_hebel() -> void:
	var jet := craft("jet")
	await board(jet)
	jet.global_position = Vector3(-770, 0, -245)
	jet.rotation.y = PI / 2
	var js: Joystick = main.hud.joystick
	var lv: ThrottleLever = main.hud.thrust_lever
	_finger(5, Vector2(600, 300), true)      # blendet die Touch-Steuerung ein
	_finger(5, Vector2(600, 300), false)
	await wait(0.2)
	var mid: float = root.get_visible_rect().size.x * 0.5
	check(js.visible and js.get_global_rect().end.x < mid, "Joystick links")
	check(lv.visible and lv.global_position.x > mid, "Schubhebel rechts")
	for b in main.hud._touch_buttons.values():
		if b.visible and b.texture_normal:
			var r := Rect2(b.global_position, b.texture_normal.get_size())
			check(not r.intersects(lv.get_global_rect()) and not r.intersects(js.get_global_rect()), "Taste %s frei" % b.action)
	# Schub hoch und loslassen
	var grip := lv.global_position + Vector2(65, lv._grip_y(0.0))
	_finger(0, grip, true)
	_slide(0, grip + Vector2(0, -400))
	await wait(0.1)
	check(jet.lever == 1.0, "Hebel oben = voller Schub")
	_finger(0, grip + Vector2(0, -400), false)
	await wait(3.0)
	check(jet.lever == 1.0 and jet.speed > 40.0 and not jet.airborne, "Hebel bleibt oben, Jet rollt an")
	# Joystick hoch, dann zusätzlich den Schub zurück
	var c := js.global_position + js.size * 0.5
	_finger(1, c, true)
	_slide(1, c + Vector2(0, -80))
	await wait(2.0)
	check(jet.airborne and jet.altitude > 10.0, "Joystick hoch: hebt ab (%d m)" % jet.altitude)
	var top := lv.global_position + Vector2(65, lv._grip_y(1.0))
	_finger(2, top + Vector2(0, 8), true)
	await wait(0.1)
	check(jet.lever == 1.0, "Griff springt beim Anfassen nicht")
	_slide(2, lv.global_position + Vector2(65, lv._grip_y(0.5) + 8))
	await wait(0.2)
	check(absf(jet.lever - 0.5) < 0.02 and js.value.y > 0.9, "beide Hände gleichzeitig: Schub %.2f" % jet.lever)
	_finger(2, top, false)
	# nach links
	var yaw0 := jet.rotation.y
	_slide(1, c + Vector2(-80, 0))
	await wait(1.0)
	check(wrapf(jet.rotation.y - yaw0, -PI, PI) > 0.3 and absf(jet.lever - 0.5) < 0.02, "Joystick links: Linkskurve, Schub bleibt")
	_finger(1, c, false)
	await wait(0.1)
	check(js.value == Vector2.ZERO, "Joystick springt zurück")


func _finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _slide(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * p
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Absturz in ein Haus
func _test_crash() -> void:
	var jet := craft("jet")
	await board(jet)
	jet.airborne = true
	jet.speed = 80.0
	jet.lever = 0.7
	jet.throttle = 0.7
	jet.global_position = Vector3(-452, 15, -330)
	jet.rotation.y = PI
	await wait(3.5)
	check(main.riding == null and main.on_foot and jet.global_position.distance_to(jet.home.origin) < 1.0, "Absturz am Tower: Figur am Straßenrand")
	check(main.person_health > 99.0 and main.is_on_road(main.walker.global_position), "Figur wieder gesund: %s" % main.walker.global_position)
	check(not main.hud.joystick.flight and not main.hud.thrust_lever.visible, "Joystick wieder normal, Schubhebel weg")


## Motorrad kaufen und fahren
func _test_bikes() -> void:
	for id in CarData.BIKES:
		main._spawn_car(id, Vector3(-700, 0.2, -245), Vector3(1, 0, 0))
		await wait(0.6)
		await hold(["gas"], 4.0)
		var c: Car = main.car
		check(c.speed_kmh > 45.0 and c.global_basis.y.y > 0.85, "%s fährt %d km/h" % [id, c.speed_kmh])
		var yaw0 := atan2(c.global_basis.z.x, c.global_basis.z.z)
		await hold(["gas", "steer_left"], 0.8)
		check(wrapf(atan2(c.global_basis.z.x, c.global_basis.z.z) - yaw0, -PI, PI) > 0.15, "%s lenkt links" % id)
		await hold(["brake"], 3.5)
		check(c.global_basis.y.y > 0.85, "%s bleibt aufrecht" % id)
