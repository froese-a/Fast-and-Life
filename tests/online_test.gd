extends SceneTree
## Test: Online-Karten mit nachgestellten Mitspielern (ohne Netz, die Leitung ist ein Ersatz)
##   godot --headless --fixed-fps 60 -s tests/online_test.gd -- --karte=online-rennbahn
## Ebenso mit online-stunt und online-stadt.

var main: Node3D
var frame := 0
var fails := []
var link := FakeLink.new()
var at_start := 0.0
var money := 0


## Ersatz für window.Online (web/online.js): merkt sich, was das Spiel schickt
class FakeLink:
	extends RefCounted
	var post := []
	var sent: Array[String] = []
	var look := {}
	var start := 0.0
	var joined := 0.0
	var goal := 0.0
	var chats := 0

	func hole() -> String:
		var t := "" if post.is_empty() else JSON.stringify(post)
		post = []
		return t

	func sende(t: String) -> void:
		sent.append(t)

	func ich(t: String) -> void:
		look = JSON.parse_string(t)

	func rennen(s: float) -> void:
		start = s
		post.append(["rennen", s, 2])

	func mitfahren(s: float) -> void:
		joined = s
		post.append(["fahrer", 2, s, 0])

	func ziel(z: float) -> void:
		goal = z

	func chat() -> void:
		chats += 1


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Lage eines Mitspielers schicken
func _pose(slot: int, pos: Vector3, yaw := 0.0, v := 0.0, foot := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	link.post.append(["pos", slot, RemotePlayer.pack(RemotePlayer.Mode.FOOT if foot else RemotePlayer.Mode.CAR, xf, v, 0.0, -0.3, RemotePlayer.LIGHTS, frame / 60.0, xf)])


func _process(_d: float) -> bool:
	frame += 1
	var o: OnlinePlay = main.online
	match frame:
		2:
			_check(o != null and o.state == "fehler", "ohne Browser nicht als offline gemeldet")
			o.link = link
			o.state = ""
			_map()
		5:
			link.post.append(["ich", 2, 1])
			link.post.append(["da", 0, {"n": "Anna", "a": "ranger_hauler", "f": "00ff00", "h": 1, "g": "blue"}])
			link.post.append(["da", 1, {"n": "Kaputt", "a": "gibtsnicht", "f": "xyz", "h": 999, "g": "?"}])
			link.post.append(["da", 3, "Unsinn"])
		8:
			_check(o.state == "da" and o.my_slot == 2 and o.remotes.size() == 2, "Mitspieler: %d" % o.remotes.size())
			_check(_flat(main.car.global_position).distance_to(_flat(main.city.spawn_pose(2).pos)) < 1.0, "nicht auf dem eigenen Startplatz")
			_check(o.remotes[0].car.model_id == "ranger_hauler" and o.remotes[0].car.own_paint().is_equal_approx(Color(0, 1, 0)), "Auto oder Lack des Mitspielers falsch")
			_check(o.remotes[1].car.model_id == CarData.ORDER[0], "unbekanntes Auto nicht ersetzt")
			_check(not o.remotes[0].car.visible, "Mitspieler ohne Lage sichtbar")
		60:
			_check(link.look.get("a") == main.car.model_id, "eigenes Auto nicht gemeldet")
			_check(not link.sent.is_empty() and not RemotePlayer.parse(link.sent[-1]).is_empty(), "keine eigene Lage geschickt")
			for bad in ["", "0,1,2", "0,nan,0,0,0,0,0,0,0,0,0,1", "7,0,0,0,0,0,0,0,0,0,0,1", "0,1e30,0,0,0,0,0,0,0,0,0,1", "1,0,0,0,0,0,0,0,0,0,0,1"]:
				_check(RemotePlayer.parse(bad).is_empty(), "falsche Lage angenommen: " + bad)
			link.post.append(["chat", 0, "Anna", "Hallo!"])
			link.post.append(["pos", 1, "quatsch"])
		110:
			var hl: OnlineHud = main.hud.online_hud
			_check(hl._lines.get_child_count() == 1 and hl._lines.get_child(0).text.contains("Hallo!"), "Chat steht nicht im Bild")
			_check(hl._btn.visible and not main.hud.phone.visible, "Sprechblase fehlt oder Handy da")
			_check(main.hud._stvo_label.visible and main.hud._stvo_label.text.contains("3 Spieler"), "Spielerzahl fehlt: " + main.hud._stvo_label.text)
			Input.action_press("chat")
		111:
			Input.action_release("chat")
		112:
			_check(link.chats == 1, "Chat-Fenster geht mit der Taste nicht auf")
	# Anna fährt mit 20 m/s an uns vorbei, achtmal in der Sekunde eine Lage
	if frame >= 120 and frame <= 240:
		var p: Vector3 = main.city.spawn_pose(2).pos + Vector3(-30 + (frame - 120) / 3.0, 0.5, 20)
		if frame % 8 == 0:
			_pose(0, p, PI / 2.0, 20.0)
		if frame == 200:
			var r: RemotePlayer = o.remotes[0]
			var lag: float = p.x - r.global_position.x
			_check(r.car.visible and r.mode == RemotePlayer.Mode.CAR and r.car.lights_on, "fahrender Mitspieler nicht zu sehen")
			_check(lag > 0.0 and lag < 12.0 and absf(r.car.global_position.z - p.z) < 0.1, "Mitspieler am falschen Ort: %.1f m zurück" % lag)
			_check(absf(r.car.speed_kmh - 72.0) < 2.0, "Tempo %.0f" % r.car.speed_kmh)
			at_start = r.global_position.x
		if frame == 230:
			_check(absf(o.remotes[0].global_position.x - at_start - 10.0) < 1.0, "fährt nicht gleichmäßig: %.1f m" % (o.remotes[0].global_position.x - at_start))
	match frame:
		250:
			_pose(0, main.car.global_position + Vector3(8, 0, 3), 0.0, 0.0, true)
		290:
			var r: RemotePlayer = o.remotes[0]
			_check(r.mode == RemotePlayer.Mode.FOOT and r.figure != null and r.figure.visible and r.car.visible, "Mitspieler zu Fuß nicht zu sehen")
			# In unser Auto hinein: es wird weggeschoben, ohne hochzufliegen
			at_start = main.car.global_position.y
			_pose(1, main.car.global_position + main.car.global_basis.x * 0.9, main.car.rotation.y)
		380:
			var d: float = _flat(main.car.global_position).distance_to(_flat(o.remotes[1].global_position))
			_check(d > 1.3 and d < 6.0 and absf(main.car.global_position.y - at_start) < 0.3, "nicht sanft auseinander geschoben: %.2f m" % d)
			main._exit_car()
		420:
			var mine := RemotePlayer.parse(link.sent[-1])
			_check(mine.get("mode", -1) == RemotePlayer.Mode.FOOT, "Aussteigen nicht gemeldet")
			main._enter_own_car()
			link.post.append(["weg", 1])
		425:
			_check(o.remotes.size() == 1, "Mitspieler geht nicht weg")
			_jitter()
			_scaling(o)
			if Gfx.online != "rennbahn":
				return _done()
			main.car.place_at(main.track.sample(main.track.length - 60.0).pos, main.track.sample(main.track.length - 60.0).dir)
		440:
			_check(main._zone == "race" and main.hud._banner_name.text.contains("gegen andere"), "kein Rennen an der Startlinie")
			Input.action_press("interact")
		441:
			Input.action_release("interact")
		445:
			_check(link.start > 0.0 and link.joined == link.start and o.race.joined(), "Rennen nicht angesagt")
			_check(main.race_ui == null and main.hud._banner_name.text.begins_with("Rennen in"), "falsches Banner: " + main.hud._banner_name.text)
			link.post.append(["fahrer", 0, link.start, 0])
			o._clock_gap += (o.race.seconds_left() - 4.0) * 1000.0        # Wartezeit überspringen
		450:
			_check(o.race.is_grid() and o.race.field() == [0, 2], "keine Startaufstellung")
			_check(_flat(main.car.global_position).distance_to(_flat(Race.grid_pose(main.track, 1).pos)) < 1.5, "falscher Startplatz")
			_check(not main.car.controls_enabled, "Frühstart möglich")
			_pose(0, Race.grid_pose(main.track, 0).pos)
		600:
			o._clock_gap += o.race.seconds_left() * 1000.0
		620:
			_check(o.race.state == OnlineRace.State.RUNNING and main.car.controls_enabled, "Rennen läuft nicht")
			money = main.save.money
	# Drei schnelle Runden: das eigene Auto springt um die Strecke, Anna bleibt stehen
	# von Checkpoint zu Checkpoint, jeweils knapp davor und dann knapp dahinter
	if frame > 620 and frame < 620 + 400 and frame % 5 in [0, 2]:
		var gate := (frame - 625) / 5
		var s: Dictionary = main.track.sample(gate * main.race.gates.step + (-4.0 if frame % 5 == 0 else 4.0))
		main.car.place_at(s.pos, s.dir)
		if frame == 757:
			_check(o.race.status_text().contains("Runde 2/3") and o.race.status_text().contains("Platz 1/2"), "Stand im Rennen: " + o.race.status_text())
	if frame == 960:
		_check(link.goal > link.start and o.race.state == OnlineRace.State.DONE, "Zieleinlauf nicht gemeldet")
	if frame == 1060:
		_check(main.save.money == money + OnlineRace.PRIZES[0] and main.save.races_won == 1, "Preisgeld: %d" % (main.save.money - money))
	if frame == 1500:
		_check(not o.race.is_racing() and main.save.best_lap < 0.0, "Rennen endet nicht oder Bestzeit der anderen Strecke geändert")
		return _done()
	return false


## Lagen kommen ungleichmäßig an (bis 0,2 s Unterschied): Der Mitspieler muss trotzdem glatt fahren
func _jitter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var r := RemotePlayer.new()
	r.slot = 5
	r.info = {"n": "Test", "a": "pico", "f": "", "h": 0, "g": ""}
	main.add_child(r)
	r.set_process(false)
	var way: Array = []          # [Ankunft, Zeit beim Absender]
	var last := 0.0
	for k in 200:
		last = maxf(last, k * 0.1 + 0.05 + rng.randf() * 0.2)
		way.append([last, k * 0.1])
	var prev := 0.0
	var worst := 0.0
	for f in range(1, 18 * 60):
		while not way.is_empty() and way[0][0] <= f / 60.0:
			r.push(RemotePlayer.pack(RemotePlayer.Mode.CAR, Transform3D(Basis(), Vector3(0, 0, way[0][1] * 25.0)), 25.0, 0.0, 0.0, 0, way[0][1]))
			way.pop_front()
		r._process(1.0 / 60.0)
		if f > 6 * 60:
			worst = maxf(worst, absf((r.position.z - prev) * 60.0 - 25.0))
		prev = r.position.z
	_check(worst < 5.0, "Mitspieler ruckelt bei ungleichmäßigem Netz: %.1f m/s daneben" % worst)
	r.queue_free()


## Gröberes Bild nur, solange es etwas bringt
func _scaling(o: OnlinePlay) -> void:
	root.scaling_3d_scale = 1.0
	o.adapt_scale(55.0)
	_check(root.scaling_3d_scale == 1.0, "Bild wird ohne Grund gröber")
	o.adapt_scale(25.0)
	o.adapt_scale(32.0)
	_check(is_equal_approx(root.scaling_3d_scale, 0.7), "Bild wird bei wenig Bildern nicht gröber: %.2f" % root.scaling_3d_scale)
	o.adapt_scale(32.0)
	o.adapt_scale(32.0)
	_check(is_equal_approx(root.scaling_3d_scale, 0.85), "Bild bleibt gröber, obwohl es nichts bringt: %.2f" % root.scaling_3d_scale)


## Was es auf jeder Karte geben muss
func _map() -> void:
	_check(main.city is OnlineMap and main.traffic.cars.is_empty() and main.pedestrians.people.is_empty() and main.crime.parked.is_empty(), "Verkehr oder Fußgänger da")
	_check(main.missions.givers.is_empty(), "Auftraggeber da")
	var kinds: Array = main.markers.map(func(m): return m.kind)
	for k in {"rennbahn": ["race", "home", "garage", "bank"], "stunt": ["home", "garage", "bank"], "stadt": ["home", "garage", "dealer", "clothes", "bank", "casino"]}[Gfx.online]:
		_check(kinds.has(k), "fehlt auf der Karte: " + k)
	var spots: Array = range(8).map(func(k): return main.city.spawn_pose(k).pos)
	for a in 8:
		_check(is_zero_approx(Terrain.height(spots[a].x, spots[a].z)) and main.is_on_road(spots[a]), "Startplatz %d nicht auf der Straße" % a)
		for b in a:
			_check(spots[a].distance_to(spots[b]) > 5.0, "Startplätze %d und %d zu eng" % [a, b])
	if Gfx.online == "stunt":
		for lane: Array in OnlineMap.JUMPS:
			var j: Array = lane[0]
			var edge: float = OnlineMap.FIELD.position.x if j[1] > 0.0 else OnlineMap.FIELD.end.x
			_check(absf(j[0] - edge) >= 150.0, "zu wenig Anlauf vor einer Rampe: %.0f m" % absf(j[0] - edge))


func _done() -> bool:
	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	quit(0 if fails.is_empty() else 1)
	return true
