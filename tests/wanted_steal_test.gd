extends SceneTree
## Klauen mit Fahndung: knacken, Fahrer rauswerfen, ins abgestellte geklaute Auto wieder
## einsteigen (ohne Knacken) und direkt von einem geklauten Auto ins nächste umsteigen.
var main: Node3D
var crime: Crime
var frame := 0
var fails := []
var first: Car
var second: Car


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _beside(n: Node3D) -> void:
	main.walker.global_position = n.global_position + n.global_basis.x * 1.9 + Vector3.UP * 0.2
	main.walker.look_at(n.global_position, Vector3.UP, true)


## Drei Treffer im Knack-Spiel
func _solve() -> void:
	for i in 3:
		var cu: CrackUI = main.crack_ui
		if cu == null:
			return
		cu._pos = (cu._zone.x + cu._zone.y) * 0.5
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = true
		root.push_input(e)


func _process(_d: float) -> bool:
	frame += 1
	# Streifenwagen fernhalten, damit niemand mitten im Test verhaftet wird
	if crime != null:
		crime._bust_time = 0.0
		crime._siege_time = 0.0
		crime._out_of_sight = 0.0
	match frame:
		10:
			main.hud._help.visible = false
			crime = main.crime
			main._exit_car()
			crime.set_wanted(3)
			first = crime.parked[0]
			_beside(first)
		14:
			_check(main._zone == "steal", "Kein Knacken-Banner mit Fahndung (%s)" % main._zone)
			var cand: Dictionary = main._door_candidate()
			_check(cand.get("type", "") == "parked", "Geparktes Auto mit Fahndung nicht erkannt: %s" % str(cand))
			first = cand.get("node", first)
			main._take_parked(first)
			_check(main.crack_ui != null, "Fremdes Auto lässt sich ohne Knacken nehmen")
		16:
			_solve()
		20:
			_check(crime.stolen_car == first and main.car == first and not main.on_foot, "Knacken mit Fahndung ging nicht")
			_check(crime.wanted == 3, "Sterne nach dem Knacken: %d statt 3" % crime.wanted)
			_check(crime.thefts == 1, "Diebstahl nicht gezählt")
		30:
			main._exit_car()
			_check(main.on_foot and crime.stolen_car == null, "Aussteigen aus geklautem Auto ging nicht")
			_beside(first)
		34:
			var back: Dictionary = main._door_candidate()
			_check(back.get("node") == first, "Geklautes Auto nicht wieder erkannt: %s" % str(back))
			main._door_pressed(back)
			_check(main.crack_ui == null, "Geklautes Auto muss erneut geknackt werden")
			_check(crime.stolen_car == first and main.car == first and not main.on_foot, "Wiedereinsteigen ging nicht")
			_check(crime.wanted == 3, "Sterne nach dem Wiedereinsteigen: %d statt 3" % crime.wanted)
			_check(crime.thefts == 1, "Wiedereinsteigen zählt als neuer Diebstahl")
		60:
			# Fährt es wieder normal?
			Input.action_press("gas", 1.0)
		180:
			Input.action_release("gas")
			print("Tempo im geklauten Auto: %.0f km/h" % main.car.speed_kmh)
			_check(main.car.speed_kmh > 15.0, "Geklautes Auto fährt nach dem Wiedereinsteigen nicht")
			# Direkt umsteigen: Fahrer aus einem Verkehrsauto werfen
			crime.set_wanted(4)
			var tc: Node3D = main.traffic.cars[0]
			tc.set("speed", 0.0)
			main._door_pressed({"type": "traffic", "node": tc})
			second = main.car
			_check(second != first and crime.stolen_car == second and not main.on_foot, "Umsteigen ins Verkehrsauto ging nicht")
			_check(crime.wanted == 4, "Sterne nach dem Umsteigen: %d statt 4" % crime.wanted)
			_check(crime.parked.has(first), "Altes geklautes Auto ist weg")
			_check(is_instance_valid(crime.own_car) and crime.own_car != first and crime.own_car.model_id == main.save.current, "Eigenes Auto ging beim Umsteigen verloren")
			_check(main.walker == null, "Figur steht noch herum")
		190:
			main._exit_car()
			_check(main.car.model_id == main.save.current, "Eigenes Auto nach dem Aussteigen falsch")
			# Zu schnelles Verkehrsauto darf den Tür-Knopf nicht blockieren
			var fast: Node3D = main.traffic.cars[0]
			fast.set("speed", 15.0)
			_beside(fast)
			_check(main._door_candidate().get("node") != fast, "Zu schnelles Auto wird zum Klauen angeboten")
			main.walker.global_position = main.car.global_position + main.car.global_basis.x * 1.9
			main.walker.look_at(main.car.global_position, Vector3.UP, true)
			main._door_pressed({"type": "own", "node": main.car})
			_check(not main.on_foot and main.car.is_player, "Einsteigen ins eigene Auto ging nicht")
		200:
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	return false
