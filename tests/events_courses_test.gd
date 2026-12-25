extends SceneTree
## Test: Strecken der Events über viele Wochen (Tore erreichbar, Zeiten sinnvoll, gleiche Strecke für alle).
##   godot --headless -s tests/events_courses_test.gd [-- --karte=klein]
const WEEKS := 12
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	var first := Events.week_of(int(Time.get_unix_time_from_datetime_string("2026-12-21T00:00:00")))
	_check(first == Events.week_of(int(Time.get_unix_time_from_datetime_string("2026-12-27T23:59:59"))), "Woche endet zu früh")
	_check(first + 1 == Events.week_of(int(Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00"))), "Woche wechselt nicht am Montag")
	_check(Events.of_week(first) != Events.of_week(first + 1), "nächste Woche dieselben Events")
	var built := {}
	for w in WEEKS:
		Events.week_override = first + w
		var ids := Events.of_week(first + w)
		_check(ids.size() == 4 and Events.DEFS[ids[0]].group == 0 and Events.DEFS[ids[1]].group == 1, "falsche Auswahl: %s" % [ids])
		for id: String in Events.DEFS:
			var t0 := Time.get_ticks_msec()
			var c: EventCourse = main.events.course_of(id)
			var ms := Time.get_ticks_msec() - t0
			built[id] = built.get(id, 0) + (1 if c else 0)
			if c == null:
				continue
			_check_course(id, c)
			if w < 3:
				print("%s Woche %d: %d Tore, %.0f m, Zeiten %s, %d ms" % [id, w, c.gates.size(), c.length(), c.times, ms])
			if w == 0:
				var again := EventCourse.build(main, Events.DEFS[id], hash("%s-%d" % [id, first]))
				_check(again.gates == c.gates, id + ": Strecke ist nicht für alle gleich")
	print("Gebaut in %d Wochen: %s" % [WEEKS, built])
	for id in built:
		_check(built[id] == WEEKS or (Gfx.small_map and id == "rally"), id + " fehlt in manchen Wochen")
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	quit()
	return true


func _check_course(id: String, c: EventCourse) -> void:
	for k in range(1, 5):
		_check(c.times[k] < c.times[k - 1], id + ": Zeiten nicht gestaffelt")
	_check(c.times[4] > 15.0 and c.times[0] < 420.0, "%s: Zeiten unsinnig %s" % [id, c.times])
	for g in c.gates:
		var near := INF
		for p in c.line:
			near = minf(near, p.distance_to(g))
		# Münzen: der Weg dient nur der Zeit, beim Wenden kürzt er ab
		_check(near < (16.0 if c.kind == "coins" else c.radius), "%s: Tor liegt %.0f m neben dem Weg" % [id, near])
	if c.kind == "water":
		for p in c.line:
			_check(Terrain.boat_depth(p.x, p.z) > 0.8, "%s: Weg über flaches Wasser (%.0f, %.0f)" % [id, p.x, p.z])
	if c.kind == "air":
		var space := main.get_world_3d().direct_space_state
		for k in range(1, c.line.size()):
			var q := PhysicsRayQueryParameters3D.create(c.line[k - 1] + Vector3.DOWN * 3.0, c.line[k] + Vector3.DOWN * 3.0)
			_check(space.intersect_ray(q).is_empty(), id + ": Haus im Weg")


func _check(ok: bool, text: String) -> void:
	if not ok and not fails.has(text):
		fails.append(text)
