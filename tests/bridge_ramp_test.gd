extends SceneTree
## Schnell auf alle Brückenauffahrten fahren (108 und 162 km/h): das Auto darf nicht
## zurückprallen (vorher blieb die Front an Knicken der Auffahrt hängen).
var main: Node3D
var frame := 0
var runs: Array = []
var ri := -1
var t := 0.0
var prev_v := 0.0
var worst := 0.0
var worst_info := ""
var bad := 0

func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _next() -> void:
	if ri >= 0:
		var r0: Dictionary = runs[ri]
		var vend: float = main.car.linear_velocity.length() / r0.v
		if vend < 0.25:
			bad += 1
			print("PRALL edge %d %s %.0f km/h: Verlust %.0f %%, am Ende %.0f %% %s" % [r0.ei, r0.side, r0.v * 3.6, worst * 100.0, vend * 100.0, worst_info])
	ri += 1
	if ri >= runs.size():
		print("Prall-Fahrten: %d von %d" % [bad, runs.size()])
		print("FEHLER: ", "keine" if bad == 0 else "Auto prallt %d-mal an Brückenauffahrten zurück" % bad)
		quit(1 if bad > 0 else 0); return
	var r: Dictionary = runs[ri]
	main.car.place_at(r.p, r.d)
	main.car.linear_velocity = r.d * r.v
	t = 0.0
	prev_v = r.v
	worst = 0.0
	worst_info = ""

func _process(d: float) -> bool:
	frame += 1
	if frame == 10:
		main.hud._help.visible = false
		main._spawn_car("halcyon_phantom", main.car.global_position, main.car.global_basis.z)
	if frame == 15:
		main.car.contact_monitor = true
		main.car.max_contacts_reported = 8
		var city: City = main.city
		for ei in city.edges.size():
			var br: Vector2 = city.edges[ei].bridge
			if br.x < 0.0: continue
			for spd in [30.0, 45.0]:
				var a: Dictionary = city.pose_at(ei, br.x - City.BRIDGE_RAMP - 10.0)
				var a2: Dictionary = city.pose_at(ei, br.x)
				runs.append({"p": a.pos, "d": (a2.pos - a.pos).normalized() * Vector3(1, 0, 1), "v": spd, "ei": ei, "side": "A", "end": a2.pos})
				var b: Dictionary = city.pose_at(ei, br.y + City.BRIDGE_RAMP + 10.0)
				var b2: Dictionary = city.pose_at(ei, br.y)
				runs.append({"p": b.pos, "d": (b2.pos - b.pos).normalized() * Vector3(1, 0, 1), "v": spd, "ei": ei, "side": "B", "end": b2.pos})
		for r in runs: r.d = r.d.normalized()
		Input.action_press("gas")
		_next()
		return false
	if ri < 0: return false
	t += d
	var r: Dictionary = runs[ri]
	var v: float = main.car.linear_velocity.dot(r.d)
	var rv: float = r.v
	var drop: float = (rv - v) / rv
	prev_v = v
	if drop > worst:
		worst = drop
		var st := PhysicsServer3D.body_get_direct_state(main.car.get_rid())
		var pp: Vector3 = main.car.global_position
		worst_info = "bei y=%.2f, noch %.1f m bis Brücke," % [pp.y, (r.end - pp).dot(r.d)]
		for i in st.get_contact_count():
			worst_info += " n=%s" % str(st.get_contact_local_normal(i).snapped(Vector3.ONE * 0.01))
	var p: Vector3 = main.car.global_position
	if (r.end - p).dot(r.d) < -15.0 or t > 3.0:
		_next()
	return false
