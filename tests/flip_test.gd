extends SceneTree
## Test: Halfpipe, Looping und Saltos im Stuntpark
##   godot --headless --fixed-fps 60 -s tests/flip_test.gd -- --karte=stunt [Teil]
## Ohne --karte=stunt (auch mit --karte=klein oder --grafik=einfach) prüft er dasselbe im Stunt-Park bei der Stadt.
## Teile: flips, sturz, autos, loop, pipe (ohne Angabe alle nacheinander)
## Prüft: Punkte auf der Karte; jedes Motorrad und der Monstertruck schaffen Backflip (Gas) und Frontflip
## (Bremse) über die Salto-Rampe, wenn man rechtzeitig loslässt, landen auf den Rädern und bekommen Geld; ohne Pedal kein Salto; wer mitten im
## Salto loslässt, stürzt ohne Geld und steht wieder auf; normale
## Autos können keinen; Looping mit genug Tempo aus beiden Richtungen, zu langsam nicht; Halfpipe hin und her.

var main: Node3D
var car: Car
var fails: Array[String] = []
var frame := 0
var jobs: Array[Dictionary] = []
var job: Dictionary = {}
var t := 0.0
var money := 0
var tricks: Array[String] = []
var saw_loop_top := false
var low := 1.0
var flew := false
var saw_crash := false
var jump_pay := 0
var up_time := 0.0
var top_y := 0.0
var touch := Vector3.INF      ## hier kam das Fahrzeug nach dem Sprung auf


func _initialize() -> void:
	SaveGame.disabled = true
	var parts := preload("res://tests/test_args.gd").own()
	var all := parts.is_empty()
	if all or parts.has("flips"):
		for id: String in CarData.BIKES + ["grizzly_titan"]:
			jobs.append({"id": id, "do": "gas"})
			jobs.append({"id": id, "do": "brake"})
			jobs.append({"id": id, "do": ""})
	if all or parts.has("sturz"):
		for id: String in CarData.BIKES + ["grizzly_titan"]:
			jobs.append({"id": id, "do": "halb"})
			jobs.append({"id": id, "do": "halb vor"})
	if all or parts.has("autos"):
		for id in ["vortex_gt", "grizzly_obsidian"]:
			jobs.append({"id": id, "do": "gas"})
	if all or parts.has("loop"):
		for id in ["vortex_gt", "pico", "halcyon_phantom", "grizzly_titan", CarData.BIKES[0], CarData.BIKES[4], "b_aether"]:
			if not CarData.MODELS.has(id):
				continue
			jobs.append({"id": id, "loop": 1.0, "v": 31.0, "ok": true})
			jobs.append({"id": id, "loop": -1.0, "v": 80.0, "ok": true})
			jobs.append({"id": id, "loop": 1.0, "v": 14.0, "ok": false})
			jobs.append({"id": id, "loop": 1.0, "v": 23.5, "ok": false})
	if all or parts.has("pipe"):
		for id: String in CarData.BIKES + ["grizzly_titan"]:
			jobs.append({"id": id, "pipe": true})
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _keys(gas: float, brake: float) -> void:
	for e in [["gas", gas], ["brake", brake]]:
		if e[1] > 0.0:
			Input.action_press(e[0], e[1])
		else:
			Input.action_release(e[0])


## Stelle und Richtung im Stuntpark der gewählten Karte: "loop", "pipe" (Mitte, Rinne in x-Richtung)
## oder "kick" (Beginn der Salto-Rampe, Absprung in x-Richtung)
func _spot(what: String) -> Transform3D:
	if Gfx.site == "stunt":
		var at: Vector3 = {"loop": Vector3(OnlineMap.LOOP_X, 0, OnlineMap.LOOP_Z), "pipe": Vector3(0, 0, OnlineMap.PIPE_Z), "kick": Vector3(OnlineMap.KICK_X, 0, OnlineMap.PIPE_Z)}[what]
		return Transform3D(Basis(), at)
	var v: Vector2 = City._stunt_at({"loop": City.STUNT_LOOP, "pipe": City.STUNT_PIPE, "kick": City.STUNT_KICK}[what])
	var turn: float = {"loop": 0.0, "pipe": PI / 2.0, "kick": PI}[what]
	return Transform3D(Basis(Vector3.UP, turn - City.STUNT_ROT), Vector3(v.x, 0, v.y))


func _put(what: String, at: Vector3, dir: Vector3, v: float) -> void:
	var xf := _spot(what)
	car.place_at(xf * at, xf.basis * dir)
	car.linear_velocity = xf.basis * dir * v


func _next() -> bool:
	_keys(0, 0)
	if jobs.is_empty():
		print("FEHLER: ", "keine" if fails.is_empty() else "\n".join(fails))
		quit(0 if fails.is_empty() else 1)
		return true
	job = jobs.pop_front()
	main._spawn_car(job.id, Vector3(0, 0, 0), Vector3.RIGHT)
	car = main.car
	car.controls_enabled = true
	t = 0.0
	tricks.clear()
	money = main.save.money
	saw_loop_top = false
	flew = false
	saw_crash = false
	jump_pay = 0
	car.damage = 0.0
	low = 1.0
	up_time = 0.0
	top_y = 0.0
	touch = Vector3.INF
	if job.has("loop"):
		var f: float = job.loop
		_put("loop", Vector3(-f * 45.0, 0, -f * LoopTrack.SHIFT * 0.5 + 2.0), Vector3(f, 0, 0), job.v)
	elif job.has("pipe"):
		_put("pipe", Vector3(0, 0, -9.0), Vector3.BACK, 0.0)
	else:
		# Mit dem Tempo, das jedes Fahrzeug auf dem Anlauf erreicht
		_put("kick", Vector3(-26, 0, 0), Vector3.RIGHT, minf(car.top_speed_kmh / 3.6 * 0.85, 36.0))
	return false


func _process(d: float) -> bool:
	frame += 1
	if frame < 10:
		return false
	if frame == 10:
		var kinds: Array = main.markers.map(func(m): return m.kind)
		_check(kinds.has("halfpipe") and kinds.has("loop"), "Punkte fehlen auf der Karte: %s" % [kinds])
		main.missions.jumped.connect(func(_m: float, pay: int): jump_pay += pay)
		main.missions.trick.connect(func(text: String, _pay: int): tricks.append(text))
		return false
	if frame < 30:
		return false
	if frame == 30:
		return _next()
	t += d
	if job.has("loop"):
		return _loop()
	if job.has("pipe"):
		return _pipe(d)
	return _flip()


## So fährt ein geübter Spieler: Pedal halten, kurz vor der ganzen Drehung loslassen
func _pilot(dir: int) -> void:
	var hold := not car.in_flip() or car._flip_angle * dir < TAU - 1.1
	_keys(1.0 if hold and dir > 0 else 0.0, 1.0 if hold and dir < 0 else 0.0)


func _flip() -> bool:
	var air := not car._any_wheel_down()
	flew = flew or (air and car.global_position.y > 3.5)
	saw_crash = saw_crash or car.has_crashed()
	if flew and not air and touch == Vector3.INF:
		touch = car.global_position
	low = minf(low, car.global_basis.y.y if saw_crash else 1.0)
	var bad: bool = String(job.do).begins_with("halb")
	if not flew:
		_keys(1, 0)
	elif saw_crash:
		_keys(0, 0)
		if not car.has_crashed():
			up_time += 1.0
	elif air and bad:
		# Mitten im Salto loslassen
		var dir := -1.0 if job.do == "halb vor" else 1.0
		var hold := not car.in_flip() or car._flip_angle * dir < 2.2
		_keys(1.0 if hold and dir > 0.0 else 0.0, 1.0 if hold and dir < 0.0 else 0.0)
	elif air:
		if job.do == "":
			_keys(0, 0)
		else:
			_pilot(1 if job.do == "gas" else -1)
	else:
		up_time += 1.0
		_keys(0, 0)
	if up_time < 90.0 and t < 16.0:
		return false
	var can: bool = CarData.is_bike(job.id) or CarData.is_monster(job.id)
	var got := "".join(tricks)
	var name: String = "%s %s" % [job.id, job.do if job.do != "" else "ohne Pedal"]
	print("%s: %s, +%d $, Schaden %.0f, x %.0f%s" % [name, tricks, main.save.money - money, car.damage, (_spot("kick").affine_inverse() * car.global_position).x, ", Sturz (Neigung %.1f, %.1f s)" % [low, t] if saw_crash else ""])
	if can:
		_check(car.global_basis.y.y > 0.8 and not car.has_crashed(), name + ": steht am Ende nicht auf den Rädern")
	if bad:
		_check(saw_crash and low < 0.3, name + ": kein Sturz")
		_check(got == "" and jump_pay == 0, name + ": Geld trotz Sturz")
		_check(car.damage > 0.0 and car.damage < 60.0, name + ": Schaden %.0f" % car.damage)
		return _next()
	var want := "" if not can else {"gas": "Backflip", "brake": "Frontflip", "": ""}[job.do] as String
	_check(got == want, "%s: %s statt %s" % [name, got, want])
	if can:
		_check(not saw_crash and car.damage < 5.0, name + ": Sturz oder Schaden %.0f" % car.damage)
	_check(main.is_on_road(touch), name + ": Landung neben dem Stuntpark")
	if want != "":
		_check(main.save.money - money >= Missions.FLIP_PAY, name + ": kein Geld")
	return _next()


func _loop() -> bool:
	_keys(1.0 if job.ok else 0.0, 0)
	if car.in_loop() and car.global_basis.y.y < -0.95:
		saw_loop_top = true
	if t < (4.5 if job.ok else 9.5):
		return false
	var name := "Looping %s %+d %.0f km/h" % [job.id, job.loop, job.v * 3.6]
	print("%s: %s oben %s, Schaden %.0f" % [name, tricks, saw_loop_top, car.damage])
	_check((tricks == ["Looping"]) == job.ok, name + ": %s" % [tricks])
	_check(not car.in_loop() and car.gravity_scale == 1.0, name + ": hängt noch in der Bahn")
	if job.ok:
		_check(saw_loop_top, name + ": war nicht oben")
		_check(main.save.money - money >= Missions.LOOP_PAY, name + ": kein Geld")
		_check(car.damage < 1.0 and car.global_basis.y.y > 0.8 and car.global_position.y < 3.0, name + ": danach nicht heil am Boden")
	return _next()


## Quer durch die Rinne: Vollgas die Wand hinauf, oben oder dahinter auf den Rädern landen
func _pipe(d: float) -> bool:
	var air := not car._any_wheel_down()
	top_y = maxf(top_y, car.global_position.y)
	flew = flew or (air and car.global_position.y > 5.5)
	if flew and air:
		_pilot(1)
	else:
		_keys(0.0 if flew else 1.0, 0)
	if flew and not air:
		up_time += d
	if up_time < 1.5 and t < 12.0:
		return false
	print("Halfpipe %s: %.0f m hoch, %s, Schaden %.0f" % [job.id, top_y, tricks, car.damage])
	_check(flew, "Halfpipe %s: nicht über die Kante" % job.id)
	_check(car.global_basis.y.y > 0.8 and car.damage < 1.0, "Halfpipe %s: Landung missglückt (Schaden %.0f)" % [job.id, car.damage])
	return _next()
