class_name Events
extends Node3D
## Events der Woche: vier Zeitrennen, die von Montag bis Sonntag online sind. Je schneller man
## durch alle Tore kommt, desto mehr Sterne und Geld gibt es. Danach wechseln Events und Strecken.
##
## Während eines Events sind die Straßen frei: kein Verkehr, keine Fußgänger, keine Polizei.
## Fahrzeuge aus DEFS ("craft", "loan") sind geliehen, Schaden daran kostet nichts.

signal finished(result: Dictionary)      ## {id, stars, time, prize, record}; stars 0 = nicht geschafft

## Geld für 1 bis 5 Sterne
const PRIZES := [1000, 2500, 5000, 10000, 20000]
const GOLD := Color(1.0, 0.86, 0.12)
const DIM := Color(1.0, 0.76, 0.06)
const COUNTDOWN := 3.0

## group: aus jeder Gruppe ist jede Woche etwas dabei (Gruppe 2: zwei Events).
## pace: Werte für EventCourse.ideal_time, five = Zeit für 5 Sterne im Verhältnis dazu
## (eingestellt mit tests/events_drive_test.gd)
const DEFS := {
	"jet": {"group": 0, "type": "air", "craft": "jet", "icon": "plane", "title": "Ringflug",
		"desc": "Mit dem Kampfjet durch alle gelben Neonringe über der Stadt.", "vehicle": "Kampfjet",
		"gates": 18, "ring": 15.0, "spread": 0.22, "low": 70.0, "high": 140.0, "steep": 0.3, "run_up": 320.0, "speed": 70.0,
		"pace": {"vmax": 130.0, "lat": 200.0, "turn": 0.8, "acc": 20.0, "brake": 15.0, "five": 0.9}},
	"heli": {"group": 0, "type": "air", "craft": "heli", "icon": "heli", "title": "Hubschrauber-Slalom",
		"desc": "Mit dem Hubschrauber dicht über den Dächern durch alle Neonringe.", "vehicle": "Hubschrauber",
		"gates": 18, "ring": 12.0, "spread": 0.42, "low": 30.0, "high": 60.0, "steep": 0.13, "run_up": 150.0, "speed": 25.0,
		"pace": {"vmax": 60.0, "lat": 200.0, "turn": 1.25, "acc": 14.0, "brake": 16.0, "five": 0.98}},
	"sprint": {"group": 1, "type": "road", "icon": "race", "title": "Straßenrennen",
		"desc": "Quer durch die gesperrte Stadt, so schnell du kannst. Ein schnelles Auto hilft.", "vehicle": "dein Auto",
		"pace": {"vmax": 75.0, "lat": 14.0, "acc": 9.0, "brake": 11.0, "five": 0.96}},
	"super": {"group": 1, "type": "road", "loan": "vortex_falcon", "icon": "speed", "title": "Rennwagen-Sprint",
		"desc": "Im geliehenen Vortex Falcon RS durch die leere Stadt.", "vehicle": "Vortex Falcon RS (geliehen)",
		"pace": {"vmax": 85.0, "lat": 18.0, "acc": 11.0, "brake": 13.0, "five": 0.93}},
	"bike": {"group": 1, "type": "road", "loan": "b_blade", "icon": "bike", "title": "Motorrad-Sprint",
		"desc": "Mit dem geliehenen Superbike durch die leere Stadt. Vorsicht in den Kurven.", "vehicle": "Vortex Blade R (geliehen)",
		"pace": {"vmax": 75.0, "lat": 13.0, "acc": 9.0, "brake": 10.0, "five": 0.94}},
	"coins": {"group": 2, "type": "coins", "icon": "gift", "title": "Goldrausch",
		"desc": "Sammle alle Riesenmünzen in der Innenstadt ein. Die Reihenfolge bestimmst du.", "vehicle": "dein Auto",
		"pace": {"vmax": 70.0, "lat": 13.0, "acc": 9.0, "brake": 11.0, "five": 1.2}},
	"jetski": {"group": 2, "type": "water", "craft": "jetski", "icon": "boat", "title": "Jetski-Rennen",
		"desc": "Mit dem Jetski im Slalom durch alle Tore auf dem See.", "vehicle": "Jetski (geliehen)",
		"pace": {"vmax": 28.0, "lat": 60.0, "turn": 1.0, "acc": 9.0, "brake": 7.0, "five": 1.0}},
	"rally": {"group": 2, "type": "land", "loan": "vortex_baja", "icon": "offroad", "title": "Wüstenrallye",
		"desc": "Im geliehenen Wüsten-Rennwagen über Dünen und Hügel.", "vehicle": "Vortex Baja (geliehen)",
		"pace": {"vmax": 42.0, "lat": 9.0, "acc": 5.0, "brake": 8.0, "hills": true, "five": 1.15}},
}

enum State { IDLE, COUNTDOWN, RUNNING }

static var week_override := -1       ## Tests: feste Woche

var main: Node3D
var save: SaveGame
var state := State.IDLE
var id := ""                         ## laufendes Event
var course: EventCourse
var t := 0.0
var gate := 0                        ## nächstes Tor (bei Münzen: Anzahl der gesammelten)
var craft: Ride                      ## geliehenes Flugzeug, Hubschrauber oder Jetski

var _courses := {}                   ## Event -> EventCourse der aktuellen Woche
var _courses_week := -1
var _nodes: Array = []               ## Tor -> Ring oder Münze (null = geschafft)
var _home := {}                      ## hier steht dein Auto nach dem Event wieder
var _stvo_before := false
var _last := Vector3.ZERO
var _shown := 0
var _wet := 0.0
var _prepare_t := 3.0
var _arrow: MeshInstance3D
var _marker := {}
var _gate_mats := {}


static func available() -> bool:
	return Gfx.has_city


func active() -> bool:
	return state != State.IDLE


func def() -> Dictionary:
	return DEFS[id]


# ---------------------------------------------------------------- Welche Woche?

static func _local_now() -> int:
	return int(Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system()))


## Nummer der Woche. Sie beginnt montags um 0 Uhr (der 1.1.1970 war ein Donnerstag)
static func week_of(unix: int) -> int:
	return floori((unix / 86400 + 3) / 7.0)


static func week() -> int:
	return week_override if week_override >= 0 else week_of(_local_now())


static func seconds_left() -> int:
	var now := _local_now()
	return ((week_of(now) + 1) * 7 - 3) * 86400 - now


static func left_text() -> String:
	var s := seconds_left()
	var d := s / 86400
	var h := s / 3600 % 24
	if d > 0:
		return "Noch %d %s und %d Std." % [d, "Tag" if d == 1 else "Tage", h]
	return "Noch %d Std. und %d Min." % [h, s / 60 % 60]


static func _group(g: int) -> Array:
	return DEFS.keys().filter(func(k): return DEFS[k].group == g)


## Die vier Events einer Woche: ein Flug, ein Straßenrennen und zwei andere
static func of_week(w: int) -> Array:
	var air := _group(0)
	var road := _group(1)
	var other := _group(2)
	other.remove_at(posmod(w, other.size()))
	return [air[posmod(w, air.size())], road[posmod(w, road.size())]] + other


## Events dieser Woche, die es auf dieser Karte gibt
func current() -> Array:
	var out := of_week(week()).filter(func(k): return course_of(k) != null)
	# Ohne Wüste (kleine Karte) springt das dritte Event der letzten Gruppe ein
	for k in _group(2):
		if out.size() < 4 and not out.has(k) and course_of(k) != null:
			out.append(k)
	return out


func course_of(event_id: String) -> EventCourse:
	if _courses_week != week():
		_courses.clear()
		_courses_week = week()
	if not _courses.has(event_id):
		_courses[event_id] = EventCourse.build(main, DEFS[event_id], hash("%s-%d" % [event_id, _courses_week]))
	return _courses[event_id]


## Bestes Ergebnis dieser Woche: {stars, time} oder leer. Alte Wochen werden vergessen
func best(event_id: String) -> Dictionary:
	return _results().get(event_id, {})


func _results() -> Dictionary:
	var q := Rewards.data(save)
	if int(q.get("events", {}).get("week", -1)) != week():
		q["events"] = {"week": week(), "best": {}}
	return q.events.best


static func fmt(sec: float) -> String:
	var z := int(sec * 10.0)
	return "%d:%02d,%d" % [z / 600, z / 10 % 60, z % 10]


# ---------------------------------------------------------------- Start

## Warum gerade kein Event geht (leer = es geht)
func refusal() -> String:
	if active():
		return "Es läuft schon ein Event."
	if main.racing():
		return "Erst das Rennen beenden."
	if main.crime.stolen_car != null or main.crime.wanted > 0:
		return "Nicht mit geklautem Auto oder Fahndung."
	if not main.missions.active.is_empty():
		return "Erst den laufenden Auftrag beenden."
	if main.interior != null:
		return "Geh erst nach draußen."
	if main.riding != null or main._crashing or (main.walker != null and main.walker.parachute):
		return "Steig erst aus."
	if main.car.exploded:
		return "Dein Auto ist kaputt."
	return ""


func start(event_id: String) -> bool:
	if refusal() != "" or not DEFS.has(event_id):
		return false
	var c := course_of(event_id)
	if c == null:
		return false
	id = event_id
	course = c
	state = State.COUNTDOWN
	t = 0.0
	gate = 0
	_shown = 4
	_wet = 0.0
	_home = main.city.nearest_road_pose(main.avatar.global_position)
	_stvo_before = save.stvo_on
	save.stvo_on = false
	_close_streets(true)
	main.nav.clear_target()
	var d := def()
	if d.has("craft"):
		_board(d)
	else:
		main._spawn_car(d.get("loan", save.current), course.start.pos, course.start.dir, d.has("loan"))
		main.car.controls_enabled = false
	_last = main.avatar.global_position
	main.cam.snap_behind()
	main.hud.set_banner("")
	_build_gates()
	_aim()
	return true


## Ins geliehene Flugzeug oder auf den Jetski setzen, es wartet bis zum Start
func _board(d: Dictionary) -> void:
	if not main.on_foot:
		main.car.linear_velocity = Vector3.ZERO
		main.car.speed_kmh = 0.0
		main._exit_car()
	if d.craft == "jetski":
		craft = main.boats.add_boat("jetski", course.start.pos, GOLD, "")
	else:
		var a := Aircraft.new()
		a.kind = d.craft
		a.color = GOLD
		a.main = main
		add_child(a)
		craft = a
	craft.global_position = course.start.pos
	craft.rotation.y = atan2(course.start.dir.x, course.start.dir.z)
	main._enter_boat(craft)
	if craft is Aircraft:
		var a: Aircraft = craft
		a.airborne = true
		a._spin = 1.0
		a.speed = d.speed
		a.speed_kmh = a.speed * 3.6
		a.lever = 0.6
		a.throttle = 0.6
		a.altitude = 50.0
		a._look(0.0)
	craft.set_physics_process(false)


func _go() -> void:
	state = State.RUNNING
	t = 0.0
	if craft:
		craft.set_physics_process(true)
	else:
		main.car.controls_enabled = true


## Straßen sperren: kein Verkehr und keine Fußgänger, danach alles wieder da
func _close_streets(on: bool) -> void:
	if on:
		main.traffic.clear()
	else:
		main.traffic.fill()
	main.pedestrians.visible = not on
	main.pedestrians.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


# ---------------------------------------------------------------- Ablauf

func _physics_process(delta: float) -> void:
	if state == State.IDLE:
		return
	t += delta
	if state == State.COUNTDOWN:
		var left := ceili(COUNTDOWN - t)
		if left != _shown:
			_shown = left
			main.hud.show_toast(str(left) if left > 0 else "LOS!", 1.0)
		if t >= COUNTDOWN:
			_go()
		return
	var p := _probe()
	_check_gates(_last, p)
	_last = p
	if state != State.RUNNING:
		return
	if t > course.times[0]:
		fail("Zeit abgelaufen")
		return
	if craft == null:
		_check_water(delta)


## Punkt des Fahrzeugs, der durchs Tor muss
func _probe() -> Vector3:
	return main.avatar.global_position + Vector3.UP * (1.7 if craft is Aircraft else 0.0)


## Strecke a -> b seit dem letzten Schritt: Bei hohem Tempo springt man sonst über ein Tor hinweg
func _hits(a: Vector3, b: Vector3, g: Vector3) -> bool:
	if course.kind != "air":
		if absf(b.y - g.y) > 12.0:
			return false
		a.y = g.y
		b.y = g.y
	return Geometry3D.get_closest_point_to_segment(g, a, b).distance_to(g) <= course.radius


func _check_gates(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) > 30.0:
		return      # zurückgesetzt, nicht gefahren
	if course.kind == "coins":
		for i in course.gates.size():
			if _nodes[i] != null and _hits(a, b, course.gates[i]):
				_take(i)
	elif _hits(a, b, course.gates[gate]):
		_take(gate)
	if gate >= course.gates.size():
		_finish()


func _take(i: int) -> void:
	var n: Node3D = _nodes[i]
	_nodes[i] = null
	gate += 1
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 1.5, 0.12)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(n.queue_free)
	main.audio.gate(float(gate) / course.gates.size())
	if gate < course.gates.size():
		_aim()


## Auto im Wasser: zurück zum letzten Tor
func _check_water(delta: float) -> void:
	_wet = _wet + delta if Terrain.depth_at(main.car.global_position) > 0.4 else 0.0
	if _wet > 0.8:
		_wet = 0.0
		main.car.reset_to_track()


## Wohin "Reset" (R) das Auto stellt: ans letzte Tor, mit Blick zum nächsten
func reset_pose() -> Dictionary:
	if course.kind == "coins" or craft != null:
		return main.city.nearest_road_pose(main.avatar.global_position)
	if gate == 0:
		return course.start
	return {"pos": course.gates[gate - 1], "dir": course.gate_dir(gate - 1), "d": 0.0}


## Sterne, die man mit dieser Zeit bekommt (0 = Zeit abgelaufen)
static func stars_for(c: EventCourse, sec: float) -> int:
	var n := 0
	for limit in c.times:
		if sec <= limit:
			n += 1
	return n


func _finish() -> void:
	var stars := stars_for(course, t)
	var prize: int = PRIZES[stars - 1]
	var b := best(id)
	var record: bool = b.is_empty() or t < float(b.time)
	if record:
		_results()[id] = {"stars": stars, "time": t}
	save.money += prize
	Stats.add(save, "events")
	if stars == 5:
		Stats.add(save, "events_5")
	var r := {"id": id, "stars": stars, "time": t, "prize": prize, "record": record}
	_end()
	save.save_game()
	main.hud.set_money(save.money)
	main.missions.rewarded.emit({"money": prize})
	finished.emit(r)


func fail(reason: String) -> void:
	if not active():
		return
	var r := {"id": id, "stars": 0, "time": t, "prize": 0, "record": false, "reason": reason}
	_end()
	finished.emit(r)


func abort() -> void:
	if not active():
		return
	_end()
	main.hud.show_toast("Event abgebrochen", 2.0)


## Geliehenes Fahrzeug zurückgeben, Straßen wieder öffnen, eigenes Auto an den alten Platz
func _end() -> void:
	state = State.IDLE
	for n in _nodes:
		if n != null:
			n.queue_free()
	_nodes.clear()
	if _arrow:
		_arrow.queue_free()
		_arrow = null
	main.markers.erase(_marker)
	_marker = {}
	main.nav.fixed_route = PackedVector3Array()
	main.nav.clear_target()
	save.stvo_on = _stvo_before
	if craft:
		main._release_boat()
		if craft is Boat:
			main.boats.remove(craft)
		else:
			craft.queue_free()
		craft = null
	main._spawn_car(save.current, _home.pos, _home.dir)
	main.car.controls_enabled = true
	main.cam.snap_behind()
	main.hud.set_race_text("")
	_close_streets(false)


# ---------------------------------------------------------------- Anzeige

func _process(delta: float) -> void:
	if state == State.IDLE:
		_prepare(delta)
		return
	for i in _nodes.size():
		if _nodes[i] != null and course.kind == "coins":
			_nodes[i].rotate_y(delta * 2.5)
	main.hud.set_race_text(status_text())
	var n := _next_gate()
	if _arrow and n >= 0:
		var up := 5.2 if craft is Aircraft else 3.0
		_arrow.global_position = main.avatar.global_position + Vector3.UP * up
		var to := course.gates[n] - _arrow.global_position
		if course.kind != "air":
			to.y = 0.0
		if to.length() > 1.0:
			var side := Vector3.UP if absf(to.normalized().y) < 0.95 else Vector3.RIGHT
			_arrow.global_basis = Basis.looking_at(to, side)
	if course.kind == "coins" and n >= 0:
		_marker.pos = course.gates[n]


## Strecken der Woche nach und nach im Voraus bauen, dann öffnet sich das Fenster ohne Ruckler
func _prepare(delta: float) -> void:
	_prepare_t -= delta
	if _prepare_t > 0.0:
		return
	_prepare_t = 2.0
	for k in of_week(week()):
		if _courses_week != week() or not _courses.has(k):
			course_of(k)
			return


## Nächstes Tor, bei den Münzen die nächstgelegene
func _next_gate() -> int:
	if course.kind != "coins":
		return gate if gate < course.gates.size() else -1
	var p: Vector3 = main.avatar.global_position
	var out := -1
	for i in course.gates.size():
		if _nodes[i] != null and (out < 0 or course.gates[i].distance_squared_to(p) < course.gates[out].distance_squared_to(p)):
			out = i
	return out


func status_text() -> String:
	var what: String = {"air": "Ring", "coins": "Münze"}.get(course.kind, "Tor")
	var now := t if state == State.RUNNING else 0.0
	var s := maxi(stars_for(course, now), 1)
	return "%s  ·  %s %d/%d\n%s bis %s" % [fmt(now), what, gate, course.gates.size(), Race.stars_text(s), fmt(course.times[s - 1])]


## Nächstes Tor hervorheben, Karte und Navi darauf zeigen lassen
func _aim() -> void:
	if course.kind != "coins":
		for i in _nodes.size():
			if _nodes[i] != null:
				_paint(_nodes[i], i == gate)
	var n := _next_gate()
	if _marker.is_empty():
		_marker = {"pos": course.gates[n], "color": GOLD, "name": def().title, "kind": "mission"}
		main.markers.append(_marker)
	_marker.pos = course.gates[n]
	if course.kind == "road":
		var from := 0 if gate == 0 else course.gate_index[gate - 1]
		main.nav.fixed_route = course.route.slice(maxi(from - 1, 0))
		main.nav.set_target(course.gates[-1], def().title, 0.0)


func _build_gates() -> void:
	_nodes.clear()
	for i in course.gates.size():
		var n := _coin() if course.kind == "coins" else _ring()
		add_child(n)
		n.global_position = course.gates[i] + Vector3.UP * (2.6 if course.kind == "coins" else 0.0)
		if course.kind != "coins":
			n.look_at(n.global_position + course.gate_dir(i), Vector3.UP)
		_nodes.append(n)
	_arrow = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.38
	cone.height = 1.1
	cone.radial_segments = 4
	cone.rings = 1
	var m := _glow(GOLD, 1.0, false)
	m.no_depth_test = true
	m.render_priority = 3
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Kegel zeigt nach vorn (-Z), gedreht wird der Halter
	var arr := cone.get_mesh_arrays()
	var turned := ArrayMesh.new()
	var turn := Basis(Vector3.RIGHT, -PI / 2.0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for k in vs.size():
		vs[k] = turn * vs[k]
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TANGENT] = null
	turned.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	turned.surface_set_material(0, m)
	_arrow.mesh = turned
	add_child(_arrow)


static func _glow(col: Color, alpha: float, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.disable_fog = true
	if add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Neonring: helle Röhre mit weichem Schein. Auf Straße und Wasser steht er halb im Boden, wie ein Bogen
func _ring() -> Node3D:
	var root := Node3D.new()
	var r := course.radius
	var tube := 0.35 if course.kind != "air" else 0.55
	for layer in [[tube, "core"], [tube * 2.2, "halo"], [tube * 4.0, "halo2"]]:
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r - layer[0]
		tm.outer_radius = r + layer[0]
		tm.rings = 48
		tm.ring_segments = 10
		mi.mesh = tm
		mi.name = layer[1]
		mi.rotation.x = PI / 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	_paint(root, false)
	return root


## Das nächste Tor leuchtet hell, die anderen schwächer
func _paint(ring: Node3D, next: bool) -> void:
	if _gate_mats.is_empty():
		_gate_mats = {
			true: {"core": _glow(Color(1.0, 0.95, 0.45), 1.0, false), "halo": _glow(GOLD, 0.5), "halo2": _glow(GOLD, 0.22)},
			false: {"core": _glow(DIM, 1.0, false), "halo": _glow(DIM, 0.16), "halo2": _glow(DIM, 0.05)},
		}
	for mi: MeshInstance3D in ring.get_children():
		mi.material_override = _gate_mats[next][String(mi.name)]


## Große goldene Münze, dreht sich über der Straße
func _coin() -> Node3D:
	var root := Node3D.new()
	for e in [[1.7, 0.3, GOLD], [1.3, 0.36, Color(1.0, 0.95, 0.5)]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = e[0]
		cm.bottom_radius = e[0]
		cm.height = e[1]
		cm.radial_segments = 28
		cm.material = _glow(e[2], 1.0, false)
		mi.mesh = cm
		mi.rotation.x = PI / 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# Lichtsäule, damit man sie von weitem sieht
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.5
	bm.bottom_radius = 0.5
	bm.height = 26.0
	bm.cap_top = false
	bm.cap_bottom = false
	bm.material = _glow(GOLD, 0.22)
	beam.mesh = bm
	beam.position.y = 12.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	return root
