extends SceneTree
## Test: Geld für Sprünge, Aufgaben und Missionen mit Motorrad, Jetski, Hubschrauber,
## Fallschirm und Wasserflugzeug.
var main: Node3D
var m: Missions
var frame := 0
var fails := []
var heli: Aircraft
var gate_i := 0
var land_wait := 0
var land_check := 0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _story(id: String) -> Dictionary:
	for d in Missions.STORY:
		if d.id == id:
			return d
	return {}


func _process(_d: float) -> bool:
	frame += 1
	# Fallschirm: warten, bis die Figur gelandet ist (unabhängig von der Bildrate, höchstens 15 s)
	if land_wait > 0 and (not main.walker.parachute or frame > land_wait):
		land_wait = 0
		land_check = frame + 10     # Missionen kurz rechnen lassen
	if land_check > 0 and frame >= land_check:
		land_check = 0
		_check_landing()
		frame = 600
		return false
	match frame:
		10:
			main.hud._help.visible = false
			m = main.missions
			# Geld für Sprünge
			var money0: int = main.save.money
			m._on_jump(20.0)
			if main.save.money != money0 + 200:
				fails.append("Sprung über 20 m bringt nicht 200 $: %d" % (main.save.money - money0))
			m._on_jump(3.0)
			if main.save.money != money0 + 200:
				fails.append("kurzer Sprung bringt Geld")
			# Neue Missionen sind in der Geschichte
			for id in ["s_bike", "s_jetski", "s_heli", "s_skydive", "s_seaplane"]:
				if _story(id).is_empty():
					fails.append("Mission fehlt: " + id)
			for t in ["bike_km", "jetski_km", "fly_km", "heli_km", "jet_speed", "landing", "sea_landing", "parachute", "bike_jump"]:
				if Missions.template(t).is_empty():
					fails.append("Tagesaufgabe fehlt: " + t)
			m.daily().tasks = [
				{"id": "landing", "target": 1, "progress": 0.0, "done": false, "reward": {"money": 300}},
				{"id": "parachute", "target": 1, "progress": 0.0, "done": false, "reward": {"money": 300}},
				{"id": "jet_speed", "target": 300, "progress": 0.0, "done": false, "reward": {"money": 300}},
			]
			# In den Hubschrauber steigen
			for a in main.fleet.list:
				if a.is_heli():
					heli = a
					break
			main._exit_car()
			main.walker.global_position = heli.global_position + Vector3(3, 0.5, 0)
			main._enter_boat(heli)
			if main.riding != heli:
				fails.append("Einsteigen in den Hubschrauber ging nicht")
			var d := _story("s_heli")
			m.accept({"def": d, "pos": heli.global_position})
			if m.time_left() >= 0.0:
				fails.append("Rundflug: Zeit läuft schon vor dem Start")
		12:
			Input.action_press("nose_up", 1.0)
		410:
			Input.action_release("nose_up")
			print("Heli Höhe: %.0f m, in der Luft: %s" % [heli.altitude, heli.airborne])
			if int(m.active.get("phase", 0)) != 1:
				fails.append("Rundflug startet nicht nach dem Abheben")
		411, 416, 421, 426, 431, 436:
			if not m.active.is_empty() and m.active.has("gates"):
				var gp: Vector3 = m.active.gates[m.active.gate]
				heli.global_position = gp
		442:
			if not m.active.is_empty():
				fails.append("Rundflug nicht geschafft (Ring %d)" % int(m.active.get("gate", -1)))
			if not Rewards.has_glow(main.save, "white"):
				fails.append("Unterboden Weiß nicht freigeschaltet")
			# Fallschirmsprung
			m.accept({"def": _story("s_skydive"), "pos": heli.global_position})
			heli.global_position += Vector3(0, 100, 0)
		450:
			print("Höhe: %.0f" % heli.altitude)
			if int(m.active.get("phase", 0)) != 1:
				fails.append("Fallschirmsprung: Höhe nicht erkannt")
			main._exit_boat()
		455:
			if not main.walker.parachute:
				fails.append("kein Fallschirm")
			if int(m.active.get("phase", 0)) != 2:
				fails.append("Absprung nicht erkannt")
			if not m.tasks()[1].done:
				fails.append("Fallschirm-Aufgabe zählt nicht")
			var dest: Vector3 = m.active.get("dest", Vector3.ZERO)
			main.walker.global_position = dest + Vector3(5, 3, 0)
			land_wait = frame + int(15.0 * Engine.physics_ticks_per_second)
		610:
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false


func _check_landing() -> void:
		if not m.active.is_empty():
			fails.append("Fallschirmsprung nicht geschafft: Fallschirm %s, Abstand %.0f" % [main.walker.parachute,
				Vector2(main.walker.global_position.x, main.walker.global_position.z).distance_to(Vector2(m.active.dest.x, m.active.dest.z)) if m.active.has("dest") else -1.0])
		if not Rewards.has_paint(main.save, "violet"):
			fails.append("Sonderlack Nachtviolett fehlt")
		# Landung zählt
		m._prev_craft = heli
		m._prev_airborne = true
