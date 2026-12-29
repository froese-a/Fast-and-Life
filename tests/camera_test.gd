extends SceneTree
## Kamera: freie Sicht in der Ich-Perspektive (alle Autos), nie unter Hügeln oder hinter Wänden,
## Drehen mit einem zweiten Finger beim Fahren und Laufen.
var main: Node3D
var frame := 0
var fails := []
var spots: Array[Vector3] = []
var spot := 0
var low := INF          ## kleinster Abstand der Kamera zum Boden
var hidden := 0         ## Bilder, in denen ein Hügel das Auto verdeckt
var view := Vector3.ZERO
const SPOT_FRAMES := 24
var swipe_from := 0
var steps: Array[float] = []    ## Drehung pro Bild beim Wischen (Grad)
var last_view := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _touch(i: int, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = on
	root.push_input(e, true)


## relative ist wie im Browser unbrauchbar, wenn sich mehrere Finger bewegen: absichtlich falsch
func _drag(i: int, p: Vector2, rel := Vector2(300, -200)) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	root.push_input(e, true)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _view() -> Vector3:
	var v: Vector3 = -main.cam.global_basis.z
	v.y = 0.0
	return v.normalized()


## Nächstes Teil des Autos auf den Strahlen nach vorn, in Metern
func _free_view(car: Car) -> float:
	var eye := car.cockpit_xf()
	var best := INF
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var tm := mi.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := mi.global_transform.affine_inverse()
		for yaw in [-30.0, -15.0, 0.0, 15.0, 30.0]:
			for pitch in [-6.0, 0.0, 10.0, 20.0]:
				var dir := eye.basis * (Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Vector3.FORWARD)
				var hit := tm.intersect_ray(inv * eye.origin, (inv.basis * dir).normalized())
				if not hit.is_empty():
					best = minf(best, eye.origin.distance_to(mi.global_transform * hit.position))
	return best


func _check_cockpits() -> void:
	for id: String in CarData.MODELS:
		var c := Car.new()
		c.model_id = id
		c.high_detail = true
		c.freeze = true
		main.add_child(c)
		var d := _free_view(c)
		if d < INF:
			fails.append("%s: Sicht nach vorn verdeckt (%.2f m)" % [id, d])
		c.free()


## Steile Stellen im Gelände
func _find_spots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	while spots.size() < 12:
		var x := rng.randf_range(Terrain.X0 + 60, Terrain.X1 - 60)
		var z := rng.randf_range(Terrain.Z0 + 60, Terrain.Z1 - 60)
		var slope := Vector2(Terrain.height(x + 6, z) - Terrain.height(x - 6, z), Terrain.height(x, z + 6) - Terrain.height(x, z - 6)).length() / 12.0
		if slope > 0.45 and not Terrain.is_water(x, z):
			spots.append(Vector3(x, Terrain.surface(x, z), z))
	if Gfx.has_mine:
		spots.append(Vector3(Terrain.PIT_C.x, Terrain.surface(Terrain.PIT_C.x, Terrain.PIT_C.y), Terrain.PIT_C.y))


func _measure_hill() -> void:
	var c: Vector3 = main.cam.global_position
	low = minf(low, c.y - Terrain.surface(c.x, c.z))
	var roof: Vector3 = main.car.global_position + Vector3.UP * 1.5
	for i in range(1, 10):
		var q := roof.lerp(c, i / 10.0)
		if q.y < Terrain.surface(q.x, q.z):
			hidden += 1
			return


func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main.hud._help.visible = false
		main.hud._show_touch = true
		main.hud._touch_root.visible = true
		main.hud._layout_touch()
		_check_cockpits()
		_find_spots()
		main.car.freeze = true
	if frame < 10:
		return false
	if spot < spots.size() * 4:
		# Auto an jeder Stelle in vier Richtungen, die Kamera folgt
		var k := (frame - 10) % SPOT_FRAMES
		if k == 0:
			main.car.global_transform = Transform3D(Basis(Vector3.UP, spot * PI * 0.5 + 0.3), spots[spot / 4] + Vector3.UP * 0.5)
			main.cam.snap_behind()
		elif k > 2:
			_measure_hill()
		if k == SPOT_FRAMES - 1:
			spot += 1
			if spot == spots.size() * 4:
				print("Hügel: Kamera mindestens %.2f m über dem Boden, Auto verdeckt in %d Bildern" % [low, hidden])
				_check(low > 0.4, "Kamera unter dem Berg (%.2f m)" % low)
				_check(hidden == 0, "Hügel verdeckt das Auto (%d Bilder)" % hidden)
				swipe_from = frame
		return false
	return _wall_and_swipe(frame - swipe_from)


func _wall_and_swipe(f: int) -> bool:
	var cam: ChaseCamera = main.cam
	match f:
		1:
			# Wand 3 m hinter dem Auto
			var p := Vector3(-50, 0.5, 60) if Gfx.has_track else Vector3(-50, 0.5, -310)
			main.car.global_transform = Transform3D(Basis(), p)
			var wall := StaticBody3D.new()
			wall.name = "Wand"
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(20, 12, 1)
			cs.shape = sh
			wall.add_child(cs)
			main.add_child(wall)
			wall.global_position = p + Vector3(0, 5, -3.5)
			cam.snap_behind()
		30:
			var gap: float = cam.global_position.z - main.get_node("Wand").global_position.z - 0.5
			print("Wand: Kamera %.2f m davor" % gap)
			_check(gap > 0.1, "Kamera steckt in der Wand (%.2f m)" % gap)
			main.get_node("Wand").free()
			main.car.freeze = false
		60:
			main.car.global_position.y += 0.2
			_touch(0, main.hud._touch_buttons["gas"].global_position + Vector2(50, 100), true)
		90:
			_check(Input.is_action_pressed("gas"), "Gas mit dem Finger geht nicht")
			_touch(1, Vector2(640, 300), true)
		200:
			print("Fahren mit %.0f km/h, Finger liegt noch: Drehung %.2f" % [main.car.speed_kmh, cam.look_yaw])
			_check(main.car.speed_kmh > 10.0, "Auto fährt beim Wischen nicht")
			_check(absf(cam.look_yaw - 1.2) < 0.05, "Kamera bleibt beim Halten nicht gedreht (%.2f)" % cam.look_yaw)
			_check(Input.is_action_pressed("gas"), "Wischen lässt das Gas los")
			var mean: float = steps.reduce(func(x, y): return x + y) / steps.size()
			print("Beim Wischen pro Bild %.1f° (%.1f bis %.1f)" % [mean, steps.min(), steps.max()])
			_check(steps.min() > mean * 0.5 and steps.max() < mean * 1.5, "Kamera ruckelt beim Wischen")
			# Sprung: in der Luft weiter wischen
			main.car.global_position.y += 8.0
			main.car.linear_velocity += Vector3.UP * 4.0
		240:
			var turned := rad_to_deg(_view().angle_to(Car.heading_of(main.car)))
			print("Im Sprung (%.1f m hoch): Kamera %.0f° gedreht" % [main.car.global_position.y, turned])
			_check(main.car.global_position.y > 2.5, "Auto ist nicht in der Luft")
			_check(turned > 95.0, "Kamera dreht sich im Sprung nicht (%.0f°)" % turned)
			# Loslassen über der Pause-Taste: darf nicht verloren gehen
			var on_button: Vector2 = main.hud._pause_btn.get_global_rect().get_center()
			_drag(1, on_button)
			_touch(1, on_button, false)
		241:
			_check(not cam._dragging, "Loslassen über einem Knopf ging verloren")
			cam.look_yaw = 1.0
		420:
			_check(absf(cam.look_yaw) < 0.1, "Kamera gleitet nicht zurück (%.2f)" % cam.look_yaw)
			cam.cockpit = true
			_touch(5, Vector2(640, 300), true)
			_drag(5, Vector2(600, 300))
		434:
			var off := rad_to_deg(_view().angle_to(main.car.global_basis.z))
			print("Ich-Perspektive: Blick um %.0f° gedreht" % off)
			_check(off > 15.0, "Wischen geht in der Ich-Perspektive nicht")
			_touch(5, Vector2(600, 300), false)
			_touch(0, Vector2(900, 300), false)
			cam.cockpit = false
			cam.snap_behind()
		436:
			main._exit_car()
		440:
			# Laufen mit dem Joystick, mit der anderen Hand wischen: die Figur dreht sich mit
			var js: Control = main.hud.joystick
			_touch(0, js.global_position + js.size * 0.5, true)
			_drag(0, js.global_position + js.size * 0.5 + Vector2(0, -80))
			view = main.walker.global_basis.z
		470:
			_check(main.walker.speed_kmh > 5.0, "Figur läuft nicht (%.1f km/h)" % main.walker.speed_kmh)
			_touch(1, Vector2(700, 300), true)
		530:
			var turned := rad_to_deg(view.angle_to(main.walker.global_basis.z))
			var off := rad_to_deg(_view().angle_to(main.walker.global_basis.z))
			print("Laufen: Figur um %.0f° mitgedreht, Abweichung zur Kamera %.0f°" % [turned, off])
			_check(turned > 60.0, "Figur dreht sich beim Laufen nicht mit (%.0f°)" % turned)
			_check(off < 12.0, "Kamera und Figur schauen verschieden (%.0f°)" % off)
			_touch(1, Vector2(550, 300), false)
			_touch(0, Vector2(100, 600), false)
		600:
			# Im Stehen dreht sich nur die Kamera
			view = main.walker.global_basis.z
			_touch(1, Vector2(700, 300), true)
			_drag(1, Vector2(600, 300))
		630:
			var turned := rad_to_deg(view.angle_to(main.walker.global_basis.z))
			_check(turned < 1.0, "Figur dreht sich im Stehen (%.0f°)" % turned)
			_check(absf(cam.look_yaw) > 0.7, "Kamera dreht sich im Stehen nicht")
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	var gas_at: Vector2 = main.hud._touch_buttons["gas"].global_position + Vector2(50, 100)
	if f > 90 and f <= 120:
		# Beide Finger bewegen sich, der Daumen zittert auf dem Gas
		_drag(0, gas_at + Vector2(f % 3, f % 2))
		_drag(1, Vector2(640 - (f - 90) * 5, 300))
	if f > 100 and f <= 120:
		steps.append(rad_to_deg(last_view.angle_to(_view())))
	if f > 200 and f <= 215:
		_drag(1, Vector2(490 - (f - 200) * 6, 300))
	last_view = _view()
	if f > 470 and f <= 490:
		_drag(1, Vector2(700 - (f - 470) * 10, 300))
	return false
