extends SceneTree
## Quer durch alle Parks fahren: das Auto darf nicht am Gelände (Hügeln) hängen bleiben.
## Palmen, Mauern und Brunnen sind echte Hindernisse und zählen nicht.
var main: Node3D
var frame := 0
var runs: Array = []
var ri := -1
var t := 0.0
var stuck_t := 0.0
var nst := 0
var nobs := 0
var maxtilt := 0.0

func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _l2w(pk: Array, l: Vector2) -> Vector2:
	return pk[0] + l.rotated(pk[2])

func _next() -> void:
	ri += 1
	if ri >= runs.size():
		print("STECKEN (Gelände): %d von %d, an Palme/Mauer/Brunnen: %d, steilste Neigung %.0f°" % [nst, runs.size(), nobs, maxtilt])
		var fails: Array = []
		if nst > 0: fails.append("Auto bleibt %d-mal an Hügeln im Park hängen" % nst)
		if maxtilt > 40.0: fails.append("Auto kippt im Park zu stark (%.0f°)" % maxtilt)
		print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
		quit(1 if fails.size() > 0 else 0); return
	var r: Dictionary = runs[ri]
	main.car.place_at(r.p, r.d)
	t = 0.0; stuck_t = 0.0

func _process(d: float) -> bool:
	frame += 1
	if frame == 10:
		main.hud._help.visible = false
		for pk in Terrain.PARKS:
			var h: float = pk[1]
			for ax in 4:
				for off in [-0.42, 0.42]:
					var a := Vector2(-0.97 * h, off * h).rotated(ax * PI / 2.0)
					var b := Vector2(0.97 * h, off * h).rotated(ax * PI / 2.0)
					var s := _l2w(pk, a); var e := _l2w(pk, b)
					var dir := (e - s).normalized()
					runs.append({"p": Vector3(s.x, Terrain.height(s.x, s.y) + 0.8, s.y), "d": Vector3(dir.x, 0, dir.y), "e": e, "len": s.distance_to(e)})
		main.car.contact_monitor = true
		main.car.max_contacts_reported = 8
		Input.action_press("gas", 0.6)
		_next()
		return false
	if ri < 0: return false
	t += d
	var r: Dictionary = runs[ri]
	var v: float = main.car.linear_velocity.length()
	maxtilt = maxf(maxtilt, rad_to_deg(acos(clampf(main.car.global_basis.y.y, -1, 1))))
	if t > 2.0:
		if v < 1.0: stuck_t += d
		else: stuck_t = 0.0
	var p: Vector3 = main.car.global_position
	var prog: float = (Vector2(p.x, p.z) - Vector2(r.p.x, r.p.z)).dot((r.e - Vector2(r.p.x, r.p.z)).normalized())
	if stuck_t > 2.0 or prog > r.len - 2.0 or t > 12.0:
		var obstacle := false
		var st0 := PhysicsServer3D.body_get_direct_state(main.car.get_rid())
		for i in st0.get_contact_count():
			var co0: Object = st0.get_contact_collider_object(i)
			if co0 is CollisionObject3D:
				var sh0: Shape3D = co0.shape_owner_get_owner(co0.shape_find_owner(st0.get_contact_collider_shape(i))).shape
				if not (sh0 is ConcavePolygonShape3D or sh0 is HeightMapShape3D):
					obstacle = true
		if obstacle:
			nobs += 1
		elif prog < r.len - 2.0:
			nst += 1
			print("steckt nach %.1f von %.1f m, y=%.1f, Boden %.1f" % [prog, r.len, p.y, Terrain.height(p.x, p.z)])
		_next()
	return false
