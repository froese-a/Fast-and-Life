extends SceneTree
## Bilder von Halfpipe, Looping und Salto:
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 -s tests/screenshots_flip.gd -- --karte=stunt <ordner> [0|2|3|4]
## Die Zahl beginnt bei einem späteren Teil: 0 Übersicht und Looping, 2 Backflip, 3 Monstertruck, 4 Karte
var main: Node3D
var frame := 0
var cam: Camera3D
var out: String
var step := 0
var wait := 0
var only := false


func _initialize() -> void:
	SaveGame.disabled = true
	var args := preload("res://tests/test_args.gd").own()
	out = args[0]
	if args.size() > 1:
		step = int(args[1])
		only = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _save(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _look(from: Vector3, to: Vector3) -> void:
	cam.current = true
	cam.global_position = from
	cam.look_at(to)


func _start(id: String, pos: Vector3, vel: Vector3) -> void:
	main._spawn_car(id, Vector3.ZERO, Vector3.RIGHT)
	main.car.controls_enabled = true
	main.car.place_at(pos, vel.normalized())
	main.car.linear_velocity = vel
	main.cam.current = true
	main.cam.snap()


func _process(_d: float) -> bool:
	frame += 1
	wait += 1
	# Nur zeichnen, was gebraucht wird: die Software-Grafik ist langsam
	RenderingServer.render_loop_enabled = _wanted()
	var car: Car = main.car
	if only and frame == 20 and step in [2, 3]:
		Input.action_press("gas")
		_begin(step)
	match step:
		0:
			if wait == 10:
				cam = Camera3D.new()
				cam.far = 3000.0
				main.add_child(cam)
				main.hud.visible = false
				_look(Vector3(-115, 45, OnlineMap.PIPE_Z - 75), Vector3(0, 0, OnlineMap.PIPE_Z))
			elif wait == 14:
				_save("halfpipe")
				_look(Vector3(5, 13, OnlineMap.LOOP_Z + 32), Vector3(OnlineMap.LOOP_X, 12, OnlineMap.LOOP_Z))
			elif wait == 18:
				_save("looping")
				main.hud.visible = true
				_start("vortex_gt", Vector3(0, 0, OnlineMap.LOOP_Z - LoopTrack.SHIFT * 0.5), Vector3(38, 0, 0))
				Input.action_press("gas")
				_next()
		1:
			if car.in_loop():
				var th: float = car._loop.th
				for k in 5:
					if th > 0.6 + k * 1.25 and not car.has_meta("s%d" % k):
						car.set_meta("s%d" % k, true)
						_save("looping_fahrt_%d" % k)
			elif car.has_meta("s4"):
				car.set_meta("after", int(car.get_meta("after", 0)) + 1)
				if car.get_meta("after") in [8, 30]:
					_save("looping_danach_%d" % car.get_meta("after"))
				if car.get_meta("after") == 31:
					_next()
		2:
			if car._flip != 0:
				for k in 4:
					if car._flip_angle > 0.9 + k * 1.5 and not car.has_meta("s%d" % k):
						car.set_meta("s%d" % k, true)
						_save("backflip_%d" % k)
			elif car.has_meta("s3") and car._any_wheel_down():
				car.set_meta("after", int(car.get_meta("after", 0)) + 1)
				if car.get_meta("after") == 25:
					_save("backflip_geld")
					_next()
		3:
			if car._flip != 0 and car._flip_angle > 2.6 and not car.has_meta("s"):
				car.set_meta("s", true)
				_save("monstertruck_halfpipe")
			if car.has_meta("s") and car._any_wheel_down():
				Input.action_release("gas")
				main._open_map()
				_next()
		4:
			if only and wait == 30:
				main._open_map()
			if wait == (60 if only else 10):
				_save("karte")
				quit()
	if frame > 3000:
		print("zu lange in Schritt %d" % step)
		quit(1)
	return false


func _wanted() -> bool:
	var c: Car = main.car
	return step in [0, 4] or (frame < 25) or c.in_loop() or c.in_flip() or c.has_meta("after") or frame % 10 == 0


func _begin(n: int) -> void:
	if n == 2:
		_start("b_phoenix", Vector3(66, 0, OnlineMap.PIPE_Z), Vector3(30, 0, 0))
	elif n == 3:
		_start("grizzly_titan", Vector3(0, 0, OnlineMap.PIPE_Z - 9), Vector3(0, 0, 8))


func _next() -> void:
	step += 1
	wait = 0
	if only and step != 1:
		quit()
	else:
		_begin(step)
