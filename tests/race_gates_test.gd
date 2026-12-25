extends SceneTree
## Test: Checkpoints im Rennen. Eine Runde zählt nur mit allen Streifen, daneben vorbei, rückwärts
## und Abkürzen zählen nicht, und Zurücksetzen bringt nie nach vorn.
##   godot --headless --fixed-fps 60 -s tests/race_gates_test.gd
## Mit Fenster und Ordner dahinter ("-- /pfad") entstehen dabei auch Bilder.

var main: Node3D
var g: RaceGates
var frame := 0
var fails := []
var shots := ""


func _initialize() -> void:
	var args := preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		shots = args[0]
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	var race: Race = main.race
	match frame:
		5:
			g = race.gates
			_check(not g.visible, "Streifen ohne Rennen zu sehen")
			_rules()
			main.save.money = 5000
			main._start_race(1)
			_check(g.visible, "Streifen im Rennen nicht zu sehen")
		60:
			_shot("start")
		200:
			_put(0.0, -4.0, 20.0)
		225:
			_check(_me().gate == 0 and _me().lap == 1, "Start über die Ziellinie zählt nicht")
			_put(1.0, -22.0, 0.0)
		235:
			_shot("naechster")
			_put(1.0, -4.0, 20.0)
		260:
			_check(_me().gate == 1, "Checkpoint 1 zählt nicht")
			# Abkürzung: am zweiten Checkpoint vorbei auf die Strecke dahinter
			_put(2.0, 30.0, 0.0)
		280:
			_check(_me().missed and main._zone == "gate", "verpasster Checkpoint wird nicht gemeldet")
			_check(_me().progress <= 2.0 * g.step + main.track.length + 0.1, "Abkürzen bringt Strecke")
			_shot("verpasst")
			_tap("reset_car")
		300:
			_check(absf(main.track.offset_of(main.car.global_position) - g.step) < 6.0 and not _me().missed, "Zurücksetzen landet nicht am letzten Checkpoint")
			_check(main._zone != "gate", "Hinweis bleibt nach dem Zurücksetzen")
			_put(3.0, 30.0, 0.0)
		320:
			_tap("interact")
		340:
			_check(absf(main.track.offset_of(main.car.global_position) - g.step) < 6.0, "Knopf am Hinweis setzt nicht zurück")
			# Totalschaden hinter einem verpassten Checkpoint
			_put(4.0, 30.0, 0.0)
		360:
			main.car.explode.emit()
		600:
			_check(absf(main.track.offset_of(main.car.global_position) - g.step) < 8.0, "Neues Auto steht hinter dem verpassten Checkpoint")
			race.abort()
			_check(not g.visible, "Streifen bleiben nach dem Rennen liegen")
		605:
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
			return true
	return false


## Zählregeln ohne Auto, in Schritten von 2 m
func _rules() -> void:
	var L: float = main.track.length
	_check(_drive(-14.0, L * Race.LAPS + 2.0, func(_o): return 0.0).home, "ganze Runden zählen nicht")
	_check(not _drive(-14.0, L * Race.LAPS - 2.0, func(_o): return 0.0).home, "zu früh im Ziel")
	_check(_drive(-14.0, L + 2.0, func(_o): return 7.5).lap == 2, "am Rand der Fahrspur zählt es nicht")
	# An einem einzigen Streifen vorbei: ohne ihn endet keine Runde
	for k in range(1, g.count):
		var r := _drive(-14.0, L * 2.0, func(o): return 12.0 if absf(fposmod(o, L) - k * g.step) < 12.0 else 0.0)
		_check(r.lap == 1 and r.gate == k - 1 and (r.missed or k == 1), "Checkpoint %d lässt sich auslassen" % k)
	# Über der Ziellinie hin und her
	var r := _drive(-14.0, 10.0, func(_o): return 0.0)
	for k in 5:
		_go(r, 10.0, -10.0, func(_o): return 0.0)
		_go(r, -10.0, 10.0, func(_o): return 0.0)
	_check(r.lap == 1, "Hin und her über die Ziellinie zählt als Runde")


func _drive(from: float, to: float, side: Callable) -> Dictionary:
	var r := {"lap": 0, "last": 0.0, "progress": 0.0, "home": false}
	g.begin(r)
	_go(r, from, to, side)
	return r


func _go(r: Dictionary, from: float, to: float, side: Callable) -> void:
	for i in int(absf(to - from) / 2.0) + 1:
		var o := move_toward(from, to, i * 2.0)
		var s: Dictionary = main.track.sample(o)
		r.home = g.advance(r, s.pos + s.dir.cross(Vector3.UP).normalized() * side.call(o))


func _me() -> Dictionary:
	return main.race.racers.filter(func(r): return r.bot == null)[0]


## Auto an einen Checkpoint stellen (Abstand davor oder dahinter), mit Tempo in m/s
func _put(k: float, off: float, v: float) -> void:
	var s: Dictionary = main.track.sample(k * g.step + off)
	main.car.place_at(s.pos, s.dir)
	main.car.linear_velocity = s.dir * v
	main.cam.snap_behind()


func _tap(action: String) -> void:
	Input.action_press(action)
	create_timer(0.05).timeout.connect(func(): Input.action_release(action))


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _shot(name: String) -> void:
	if shots != "":
		root.get_texture().get_image().save_png(shots.path_join(name + ".png"))
