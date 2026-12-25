extends SceneTree
## Test: Ein Bot fährt oder fliegt ein Event der Woche bis ins Ziel. Damit sind die Zeiten in
## Events.DEFS eingestellt ("five"): Der Bot fährt sauber und zügig, soll 5 Sterne aber höchstens knapp schaffen.
##   godot --headless --fixed-fps 60 -s tests/events_drive_test.gd -- jet [Woche ab heute] [eigenes Auto]
## Mit der Umgebungsvariablen SKILL=1.2 fährt der Bot 20 % schneller in die Kurven.
var main: Node3D
var frame := 0
var id := "sprint"
var fails := []
var speeds := PackedFloat32Array()
var line := PackedVector3Array()
var at := 0
var skill := 1.0
var stuck := 0.0
var resets := 0
var replan := 0.0
var result := {}
var money := 0
var traffic_before := 0
var top := 0.0


func _initialize() -> void:
	SaveGame.disabled = true
	seed(3)
	if OS.has_environment("SKILL"):
		skill = float(OS.get_environment("SKILL"))
	var args := preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		id = args[0]
	if args.size() > 1:
		Events.week_override = Events.week_of(Events._local_now()) + int(args[1])
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _physics_process(delta: float) -> bool:
	frame += 1
	var ev: Events = main.events
	if frame == 10:
		var args := preload("res://tests/test_args.gd").own()
		if args.size() > 2:
			main.save.owned.append(args[2])
			main._on_select(args[2])
		main.hud._help.visible = false
		traffic_before = main.traffic.cars.size()
		ev.finished.connect(func(r): result = r)
		if ev.course_of(id) == null:
			print("Event gibt es hier nicht")
			return true
		money = main.save.money
		if not ev.start(id):
			fails.append("Start abgelehnt: " + ev.refusal())
			return _done()
		if not main.traffic.cars.is_empty() or main.pedestrians.visible:
			fails.append("Straßen sind nicht frei")
		line = ev.course.line
		speeds = EventCourse.speeds(line, ev.def().pace, ev.craft != null)
	if frame <= 10:
		return false
	if not result.is_empty():
		return _done()
	for a in ["gas", "brake", "steer_left", "steer_right", "nose_up", "nose_down"]:
		Input.action_release(a)
	if ev.state != Events.State.RUNNING:
		if ev.t > 1.0 and ev.t < 1.1 and ev.craft == null and main.car.speed_kmh > 3.0:
			fails.append("Auto rollt beim Countdown")
		return false
	if ev.course.kind == "coins":
		replan -= delta
		if replan <= 0.0:
			replan = 0.25
			_plan_coins()
	_steer(ev, delta)
	return false


func _plan_coins() -> void:
	var ev: Events = main.events
	var todo := []
	for i in ev.course.gates.size():
		if ev._nodes[i] != null:
			todo.append(ev.course.gates[i])
	var p: Vector3 = main.car.global_position
	var pts := PackedVector3Array([p])
	for g in todo.slice(0, 2):
		pts.append_array(main.nav.find_path(pts[-1], g).slice(1))
		pts.append(g)
	line = EventCourse.smooth(EventCourse.resample(pts), 1, 2)
	speeds = EventCourse.speeds(line, ev.def().pace, true)
	at = 0


func _steer(ev: Events, delta: float) -> void:
	var av: Node3D = main.avatar
	var p := av.global_position
	# Nächster Punkt des Wegs, nur vorwärts suchen
	var best := INF
	for k in range(at, mini(at + 25, line.size())):
		var d := Vector2(line[k].x - p.x, line[k].z - p.z).length()
		if d < best:
			best = d
			at = k
	var v := absf(av.speed_kmh) / 3.6
	top = maxf(top, v * 3.6)
	var air := ev.craft is Aircraft
	var look := 6.0 + v * (0.35 if not air else 0.55)
	var aim := mini(at + int(look / EventCourse.STEP) + 1, line.size() - 1)
	# Das nächste Tor nie auslassen
	var goal := line[aim]
	var to := av.to_local(goal)
	to.y = 0.0
	var err := atan2(to.x, to.z)
	var steer := clampf(err * (2.2 if not air else 3.0), -1.0, 1.0)
	Input.action_press("steer_left" if steer > 0.0 else "steer_right", absf(steer))
	var want: float = speeds[mini(at + 2, speeds.size() - 1)] * skill
	if at >= line.size() - 6:
		want = maxf(want, 25.0)
	if ev.craft is Aircraft:
		var a: Aircraft = ev.craft
		a.lever = clampf(want / a.cfg.max * (1.0 if absf(err) < 0.5 else 0.7), 0.3, 1.0)
		var g := ev.course.gates[ev.gate]
		var dy := (g.y if _flat(p, g) < 60.0 else goal.y) - 1.7 - p.y
		var up := clampf(dy / (12.0 if a.kind == "jet" else 5.0), -1.0, 1.0)
		Input.action_press("nose_up" if up > 0.0 else "nose_down", absf(up))
		return
	if absf(err) > 1.6:
		want = minf(want, 7.0)      # wenden
	if v < want:
		Input.action_press("gas", 1.0)
	elif v > want + 1.5:
		Input.action_press("brake", 1.0)
	# Hängt fest oder hat ein Tor verpasst: zurücksetzen wie mit der Taste R
	stuck = stuck + delta if v < 1.0 else 0.0
	if stuck > 2.5 and ev.craft == null:
		stuck = 0.0
		resets += 1
		main.car.reset_to_track()
		at = 0
		if ev.course.kind != "coins" and ev.gate > 0:
			for k in line.size():
				if line[k].distance_to(main.car.global_position) < line[at].distance_to(main.car.global_position):
					at = k


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _done() -> bool:
	var ev: Events = main.events
	print("%s: %s  Zeiten %s  Höchsttempo %.0f  Resets %d" % [id, result, ev.course.times if ev.course else [], top, resets])
	if result.get("stars", 0) < 1:
		fails.append("Bot kommt nicht ins Ziel (Tor %d von %d)" % [ev.gate, ev.course.gates.size()])
	elif result.prize != Events.PRIZES[result.stars - 1] or main.save.money < money + result.prize:
		fails.append("Preisgeld falsch")
	elif skill == 1.0 and result.stars == 5:
		fails.append("5 Sterne sind zu leicht")
	if main.traffic.cars.size() < traffic_before * 0.9 or not main.pedestrians.visible:
		fails.append("Verkehr kommt nicht zurück")
	if main.riding != null or main.on_foot or main.car.model_id != main.save.current:
		fails.append("Spieler sitzt nach dem Event nicht im eigenen Auto")
	if main.events_ui == null:
		fails.append("kein Ergebnis-Fenster")
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	return true
