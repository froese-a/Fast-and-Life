extends SceneTree
## Automatischer Fahrtest ohne Bildschirm:
##   godot --headless -s tests/drive_test.gd
## Misst Beschleunigung, Bremsweg, Rückwärtsgang, Kurvenfahrt, Drift
## und fährt mit einem einfachen Bot eine ganze Runde.

var main: Node3D
var car: Car
var track: Track
var step := 0
var t := 0.0
var phase := "accel"
var log_data := {}
var start_pos := Vector3.ZERO
var max_yaw := 0.0
var fails: Array[String] = []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _release_all() -> void:
	for a in ["gas", "brake", "steer_left", "steer_right", "handbrake"]:
		Input.action_release(a)


func _open_area() -> void:
	# Deko entfernen und Auto auf freie Fläche stellen
	for c in main.get_children():
		if c is Decoration or c is Traffic:
			c.queue_free()
	main.traffic = null
	car.roads = null
	# Freie Fläche: Häuser der Stadt für die Fahrmessungen ohne Kollision (Boden der Stadt ist eben)
	main.city.set_collision_enabled(false)
	car.place_at(Vector3(0, 0, -260), Vector3(0, 0, -1))


func _physics_process(delta: float) -> bool:
	if car == null:
		car = main.car
		track = main.track
		if car == null:
			return false
		_open_area()
		return false
	t += delta
	var kmh := car.speed_kmh
	match phase:
		"accel":
			Input.action_press("gas", 1.0)
			if kmh >= 100.0 and not log_data.has("0-100"):
				log_data["0-100"] = t
			if t >= 12.0:
				log_data["speed_12s"] = kmh
				log_data["dist_12s"] = car.global_position.distance_to(Vector3(0, 0, -260))
				_release_all()
				Input.action_press("brake", 1.0)
				start_pos = car.global_position
				_next("brake_from_top")
		"brake_from_top":
			if absf(car.speed_kmh) < 1.0:
				log_data["brake_dist_from_top"] = car.global_position.distance_to(start_pos)
				log_data["brake_time_from_top"] = t
				_release_all()
				_next("rev_release")
			if t > 20:
				fails.append("Bremsen dauert zu lange")
				_next("rev_release")
		"rev_release":
			if t > 0.3:
				car.place_at(Vector3(0, 0, -260), Vector3(0, 0, -1))
				Input.action_press("brake", 1.0)
				_next("rev_drive")
		"rev_drive":
			if t > 4.0:
				log_data["reverse_mode"] = car.reverse_mode
				log_data["reverse_kmh"] = kmh
				_release_all()
				Input.action_press("gas", 1.0)  # bremst im Rückwärtsgang
				_next("rev_stop")
		"rev_stop":
			if absf(kmh) < 0.5 and t > 0.2:
				pass
			if t > 3.0:
				log_data["forward_again"] = not car.reverse_mode
				_release_all()
				car.place_at(Vector3(0, 0, -400), Vector3(0, 0, -1))
				_next("circle")
		"circle":
			# Auf 60 km/h halten, voll einlenken
			if kmh < 60.0:
				Input.action_press("gas", 1.0)
			else:
				Input.action_release("gas")
			if t > 3.0:
				Input.action_press("steer_left", 1.0)
			if t > 3.0:
				max_yaw = maxf(max_yaw, absf(car.angular_velocity.y))
			if car.global_basis.y.dot(Vector3.UP) < 0.5 and not log_data.has("circle_flip_t"):
				log_data["circle_flip_t"] = t
				log_data["circle_flip_kmh"] = kmh
			if t > 12.0:
				log_data["circle_kmh"] = kmh
				log_data["circle_yaw_rate"] = car.angular_velocity.y
				log_data["circle_radius"] = absf(kmh / 3.6 / maxf(absf(car.angular_velocity.y), 0.001))
				log_data["circle_upright"] = car.global_basis.y.dot(Vector3.UP)
				_release_all()
				car.place_at(Vector3(0, 0, -400), Vector3(0, 0, -1))
				_next("drift_prep")
		"drift_prep":
			Input.action_press("gas", 1.0)
			if kmh > 85.0:
				Input.action_press("steer_left", 1.0)
				Input.action_press("handbrake")
				_next("drift")
		"drift":
			var vel := car.linear_velocity
			vel.y = 0
			if vel.length() > 1.0:
				var ang := rad_to_deg(car.global_basis.z.signed_angle_to(vel.normalized(), Vector3.UP))
				log_data["drift_max_angle"] = maxf(log_data.get("drift_max_angle", 0.0), absf(ang))
			if t > 0.8:
				Input.action_release("handbrake")
			if t > 1.2:
				Input.action_release("steer_left")
			if t > 3.5:
				log_data["drift_upright"] = car.global_basis.y.dot(Vector3.UP)
				_release_all()
				_start_lap()
				_next("lap")
		"lap":
			_bot_drive()
			if main._laps >= 1:
				log_data["bot_lap_time"] = main._last_lap
				log_data["bot_total_t"] = t
				log_data["bot_offroad_frames"] = log_data.get("bot_offroad_frames", 0)
				main.save.money = 1000
				var before: int = main.save.money
				main._start_race()
				log_data["race_fee_paid"] = before - main.save.money
				_next("race")
			if car.off_road:
				log_data["bot_offroad_frames"] = log_data.get("bot_offroad_frames", 0) + 1
			if t > 240.0:
				fails.append("Bot hat keine Runde geschafft")
				return _finish()
		"stvo_red":
			# geradeaus über die rote Ampel
			if car.speed_kmh < 45.0:
				Input.action_press("gas", 1.0)
			else:
				Input.action_release("gas")
			if t > 5.0:
				_release_all()
				log_data["stvo_fines"] = _fines.duplicate()
				log_data["stvo_points"] = main.save.points
				var red_ok := _fines.any(func(f): return f[0].begins_with("Rote Ampel"))
				if not red_ok:
					fails.append("Rote Ampel wurde nicht erkannt")
				main.save.stvo_on = false
				# Diebstahl testen: Auto knacken mit Alarm, stehen bleiben, Polizei muss kommen
				var crime: Crime = main.crime
				var target: Car = crime.parked[0]
				car.place_at(target.global_position + Vector3(0, 0, 0) + target.global_basis.x * 3.0, target.global_basis.z)
				_own_model = car.model_id
				_money_before_bust = main.save.money
				crime.steal(target, true)
				log_data["crime_wanted_after_steal"] = crime.wanted
				log_data["crime_cops"] = crime.cops.size()
				_next("crime_wait")
		"crime_wait":
			var crime: Crime = main.crime
			if crime.wanted == 0:
				log_data["crime_busted_after_s"] = t
				log_data["crime_fine_paid"] = _money_before_bust - main.save.money
				log_data["crime_back_in_own_car"] = main.car.model_id == _own_model and main.car.is_player
				if crime.busts < 1:
					fails.append("Fahndung endete ohne Festnahme")
				if _money_before_bust - main.save.money < 500:
					fails.append("Strafe bei Festnahme fehlt")
				# Zweiter Diebstahl, diesmal ohne Fahndung direkt zum Hehler
				var target2: Car = crime.parked[0]
				crime.steal(target2, false)
				crime.set_wanted(0)
				var before: int = main.save.money
				var pay := crime.sell_to_fence()
				log_data["crime_fence_pay"] = pay
				log_data["crime_fence_value"] = Crime.car_value(target2.model_id)
				if pay <= 0:
					fails.append("Hehler hat nichts gezahlt")
				_economy_test()
				return _finish()
			if t > 150.0:
				fails.append("Polizei hat nicht zugegriffen (Fahndung %d, Polizisten %d)" % [crime.wanted, crime.cops.size()])
				return _finish()
		"race":
			_bot_drive()
			if main.race.state == Race.State.DONE:
				log_data["race_time"] = t
				log_data["race_money_after"] = main.save.money
				log_data["race_bots_alive"] = main.race.racers.size()
				_release_all()
				_stvo_setup()
				_next("stvo_red")
			if t > 400.0:
				fails.append("Rennen wurde nicht beendet (Zustand %d)" % main.race.state)
				return _finish()
	return false


var _fines := []
var _own_model := ""
var _money_before_bust := 0


func _stvo_setup() -> void:
	# StVO an, Ampel Nord-Süd auf Rot, Auto fährt von Süden mit 60 km/h auf die Kreuzung zu
	main.save.stvo_on = true
	main.save.points = 0
	main.stvo.fined.connect(func(text, amount, pts): _fines.append([text, amount, pts]))
	var c: City = main.city
	if not c.get_meta("frozen", false):
		c.set_process(false)
		c.set_meta("frozen", true)
	c.light_phase = 2
	# Eine Ampelkreuzung mit gerader Zufahrt in Nord-Süd-Richtung suchen
	var ap := {}
	for n in c.light_nodes:
		for ei in c.node_edges[n]:
			var e: Dictionary = c.edges[ei]
			if e.kind != "street" or e.len < 70.0 or e.bridge.x >= 0.0:
				continue
			var a: Dictionary = c.approach_pose(n, ei, 40.0)
			var near: Dictionary = c.approach_pose(n, ei, 12.0)
			if a.axis == "ns" and a.dir.dot(near.dir) > 0.98 and absf(a.dir.z) > 0.9:
				ap = a
				break
		if not ap.is_empty():
			break
	car.place_at(ap.pos, ap.dir)
	log_data["stvo_limit_city"] = main.stvo.limit_at(ap.pos)
	log_data["stvo_limit_track"] = main.stvo.limit_at(track.sample(10.0).pos)
	log_data["stvo_fine_26_over"] = StVO.speeding_fine(26)


func _start_lap() -> void:
	main.city.set_collision_enabled(true)
	car.roads = main
	var s := track.sample(track.length - 30.0)
	car.place_at(s.pos, s.dir)
	main._last_offset = track.length - 30.0
	main._lap_running = false


func _bot_drive() -> void:
	# Einfacher Bot: schaut 18 m voraus, bremst vor engen Kurven
	var off := track.offset_of(car.global_position)
	var look := 10.0 + absf(car.speed_kmh) * 0.12
	var target: Vector3 = track.sample(off + look).pos
	var to := car.to_local(target)
	var angle := atan2(to.x, to.z)  # positiv = links
	var steer := clampf(angle * 2.5, -1.0, 1.0)
	_release_all()
	if steer > 0:
		Input.action_press("steer_left", steer)
	else:
		Input.action_press("steer_right", -steer)
	# Kurvenstärke voraus
	var a: Vector3 = track.sample(off + 10.0).dir
	var b: Vector3 = track.sample(off + 45.0).dir
	var curv := absf(a.signed_angle_to(b, Vector3.UP))
	var target_kmh := clampf(200.0 - curv * 260.0, 55.0, 200.0)
	if car.speed_kmh < target_kmh:
		Input.action_press("gas", 1.0)
	elif car.speed_kmh > target_kmh + 8.0:
		Input.action_press("brake", 1.0)


func _next(p: String) -> void:
	phase = p
	t = 0.0


func _finish() -> bool:
	print("=== Fahrtest ===")
	for k in log_data:
		print("%-22s %s" % [k, str(log_data[k])])
	if fails.is_empty():
		print("FEHLER: keine")
	else:
		print("FEHLER: ", fails)
	return true


func _economy_test() -> void:
	# Börse: kaufen, Kurs bewegen, verkaufen
	var m: Market = main.market
	main.save.money = 100000
	var p0 := m.price("VRTX")
	if not m.buy("VRTX", 10):
		fails.append("Aktienkauf ging nicht")
	log_data["stock_bought_cost"] = 100000 - main.save.money
	for i in 50:
		m.tick()
	log_data["stock_price_before_after"] = [snappedf(p0, 0.01), snappedf(m.price("VRTX"), 0.01)]
	log_data["index_price"] = snappedf(m.price(Market.INDEX), 0.01)
	m.sell("VRTX", 10)
	if m.owned("VRTX") != 0:
		fails.append("Aktienverkauf ging nicht")
	m.deposit(10000)
	var before: float = main.save.savings
	m._process(60.0)
	log_data["savings_interest"] = snappedf(main.save.savings - before, 0.01)
	if main.save.savings <= before:
		fails.append("Keine Zinsen")
	# Eigenes Autohaus: zweites Auto kaufen und wieder verkaufen
	var n: int = main.save.owned.size()
	main._on_buy("vortex_gt")
	var sell := HomeUI.sell_price(main.save, "pico") if main.save.current != "pico" else 0
	log_data["home_sell_price_pico"] = sell
	main._open_home()
	main.home_ui.selected = "pico"
	main.home_ui._on_sell()
	main._close_home()
	log_data["home_owned_after"] = main.save.owned
	if main.save.owned.size() != n:
		fails.append("Verkauf im eigenen Autohaus ging nicht")
