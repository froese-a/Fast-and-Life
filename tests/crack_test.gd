extends SceneTree
## Schloss knacken: Welt hält an, der Zeiger läuft gleichmäßig, Treffer zählen,
## danach läuft die Welt weiter.
var main: Node3D
var frame := 0
var fails := []
var last_pos := -1.0
var steps: Array = []
var traffic_pos := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		main.hud._help.visible = false
		main._exit_car()
		main._steal_target = main.crime.parked[0]
		main._open_crack()
		traffic_pos = main.traffic.cars[0].global_position
		if not paused:
			fails.append("Welt läuft beim Knacken weiter")
	elif frame > 12 and frame < 60:
		var p: float = main.crack_ui._pos
		if last_pos >= 0.0:
			steps.append(absf(p - last_pos))
		last_pos = p
	elif frame == 60:
		var moved: float = main.traffic.cars[0].global_position.distance_to(traffic_pos)
		print("Verkehr bewegt beim Knacken: %.2f m" % moved)
		if moved > 0.05:
			fails.append("Verkehr fährt beim Knacken weiter")
		steps.sort()
		print("Zeigerschritte min %.4f max %.4f" % [steps[0], steps[-1]])
		if steps[-1] <= 0.0:
			fails.append("Zeiger bewegt sich nicht")
		# Drei Treffer: Zeiger in die Zone setzen und Enter drücken
		for i in 3:
			var cu: CrackUI = main.crack_ui
			if cu == null:
				break
			cu._pos = (cu._zone.x + cu._zone.y) * 0.5
			var e := InputEventAction.new()
			e.action = "interact"
			e.pressed = true
			root.push_input(e)
	elif frame == 65:
		if main.crack_ui != null:
			fails.append("Knacken mit drei Treffern nicht fertig")
		if paused:
			fails.append("Welt bleibt nach dem Knacken angehalten")
		if main.get_viewport().disable_3d:
			fails.append("3D-Ansicht bleibt aus")
		if main.crime.stolen_car == null:
			fails.append("Auto wurde nicht geklaut")
		print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
		quit(1 if fails.size() > 0 else 0)
	return false
