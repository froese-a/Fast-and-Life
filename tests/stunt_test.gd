extends SceneTree
## Test: Stunt-Park in der Wüste ist eben und frei, jede Rampe hat Anlauf, und man landet noch im Park.
## Halfpipe, Looping und Nitro-Flaschen sind da (gefahren werden sie in tests/flip_test.gd).
##   godot --headless --fixed-fps 60 -s tests/stunt_test.gd   (ebenso mit -- --karte=klein und -- --grafik=einfach)
var main: Node3D
var frame := 0
var fails := []
var k := 0
var t := 0.0
var top := 0.0
var air_end := Vector3.ZERO
var was_air := false


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(d: float) -> bool:
	frame += 1
	var c: City = main.city
	if frame < 5:
		return false
	if frame == 5:
		var h := City.STUNT_HALF
		for x in range(-int(h.x), int(h.x) + 1, 6):
			for z in range(-int(h.y), int(h.y) + 1, 6):
				var q := City.STUNT_C + Vector2(x, z).rotated(City.STUNT_ROT)
				if absf(Terrain.height(q.x, q.y)) > 0.01:
					fails.append("Boden nicht eben bei %s" % q)
				var n := c.building_near(Vector3(q.x, 0, q.y), 0.1)
				if not n.is_empty() and n.kind != "stunt":
					fails.append("%s steht im Park" % n.name)
				if c._nearest_all(q)[0] < City.ROAD_W * 0.5:
					fails.append("Straße im Park")
		_check_new_parts(c)
		for i in 7:
			for j in i:
				var gap: float = c.ramps[i].pos.distance_to(c.ramps[j].pos)
				if gap < 30.0:
					fails.append("Rampen %d und %d nur %.0f m auseinander" % [i, j, gap])
	if frame == 5 or t > 7.0:
		if frame > 5:
			print("Rampe %d: Höhe %.1f m, gelandet bei %s" % [k, top, air_end])
			if top < 1.0:
				fails.append("Rampe %d: kein Sprung" % k)
			if not c.in_stunt_park(Vector2(air_end.x, air_end.z)):
				fails.append("Rampe %d: Landung außerhalb" % k)
			k += 1
		if k >= 7:
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
			return false
		t = 0.0
		top = 0.0
		was_air = false
		var r: Dictionary = c.ramps[k]
		main.car.place_at(r.pos - r.dir * 34.0, r.dir)
		air_end = main.car.global_position
	t += d
	Input.action_press("gas", 1.0)
	var y: float = main.car.global_position.y
	top = maxf(top, y)
	if y > 1.0:
		was_air = true
	elif was_air and y < 0.8:
		was_air = false
		air_end = main.car.global_position
	return false


func _check_new_parts(c: City) -> void:
	var h := City.STUNT_PIPE_HALF
	for x in range(-int(h.x), int(h.x) + 1, 6):
		for z in range(-int(h.y), int(h.y) + 1, 6):
			var q := City._stunt_at(City.STUNT_PIPE + Vector2(x, z))
			if absf(Terrain.height(q.x, q.y)) > 0.01:
				fails.append("Boden der Halfpipe nicht eben bei %s" % q)
			var n := c.building_near(Vector3(q.x, 0, q.y), 0.1)
			if n.is_empty() or n.kind != "halfpipe":
				fails.append("bei der Halfpipe steht: %s" % [n.get("name", "nichts")])
			if c._nearest_all(q)[0] < City.ROAD_W * 0.5:
				fails.append("Straße in der Halfpipe")
	for p in c.palm_spots:
		if c.in_stunt_park(Vector2(p.x, p.z)):
			fails.append("Palme im Park bei %s" % p)
	for kind in ["loop", "halfpipe", "stunt"]:
		if main.markers.filter(func(m): return m.kind == kind).size() != 1:
			fails.append("nicht genau einmal auf der Karte: " + kind)
	if LoopTrack.all.size() != 1:
		fails.append("Loopings: %d" % LoopTrack.all.size())
	var fixed: Array = main.nitros.bottles.filter(func(b): return b.fixed)
	if fixed.size() != City.STUNT_NITROS.size():
		fails.append("Nitro-Flaschen im Park: %d" % fixed.size())
	for b in fixed:
		if not c.in_stunt_park(Vector2(b.pos.x, b.pos.z)):
			fails.append("Nitro-Flasche außerhalb: %s" % b.pos)
	# Einsammeln: Die Flasche kommt an derselben Stelle wieder
	var one: Dictionary = fixed[0]
	var at: Vector3 = one.pos
	main.nitros.player.global_position = at + Vector3.UP * 0.5
	main.nitros._process(0.01)
	if main.save.nitros != 1 or one.wait <= 0.0:
		fails.append("Nitro im Park nicht eingesammelt")
	main.nitros.player.global_position = at + Vector3(30, 0.5, 0)
	main.nitros._process(Nitros.RESPAWN + 1.0)
	if one.wait != 0.0 or one.pos != at or not one.node.visible:
		fails.append("Nitro im Park kommt nicht an derselben Stelle wieder")
