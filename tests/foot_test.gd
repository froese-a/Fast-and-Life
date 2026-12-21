extends SceneTree
## Aussteigen, Laufen, Einsteigen und Autos mit Fahrer klauen.
var main: Node3D
var frame := 0
var fails := []
var start := Vector3.ZERO
var traffic_before := 0


var car_start := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			main._exit_car()
			if not main.on_foot or main.walker == null:
				fails.append("Aussteigen ging nicht")
			start = main.walker.global_position
			car_start = main.car.global_position
			Input.action_press("gas", 1.0)
		150:
			Input.action_release("gas")
			var d: float = main.walker.global_position.distance_to(start)
			var roll: float = main.car.global_position.distance_to(car_start)
			print("Auto gerollt: %.2f m" % roll)
			if roll > 1.0:
				fails.append("Auto rollt nach dem Aussteigen weg (%.1f m)" % roll)
			print("gelaufen: %.1f m" % d)
			if d < 4.0:
				fails.append("Spielfigur bewegt sich nicht (%.1f m)" % d)
			if main.cam.target != main.walker or main.hud.minimap.player != main.walker:
				fails.append("Kamera oder Karte folgen der Figur nicht")
			# zurück zum Auto
			main.walker.global_position = main.car.global_position + main.car.global_basis.x * 2.5
		160:
			var cand: Dictionary = main._door_candidate()
			if cand.get("type", "") != "own":
				fails.append("Eigenes Auto wurde nicht erkannt: %s" % str(cand))
			main._door_pressed(cand)
			if main.on_foot or not main.car.is_player:
				fails.append("Einsteigen ging nicht")
		170:
			# Auto mit Fahrer klauen: ein Verkehrsauto anhalten und daneben aussteigen
			var tc: Node3D = main.traffic.cars[0]
			traffic_before = main.traffic.cars.size()
			tc.set("speed", 0.0)
			main.car.place_at(tc.global_position + tc.global_basis.x * 6.0, tc.global_basis.z)
		172:
			main._exit_car()
			if main.walker == null:
				fails.append("Aussteigen (2) ging nicht")
		175:
			var tc2: Node3D = main.traffic.cars[0]
			tc2.set("speed", 0.0)
			main.walker.global_position = tc2.global_position + tc2.global_basis.x * 2.5
		180:
			var cand2: Dictionary = main._door_candidate()
			if cand2.get("type", "") != "traffic":
				fails.append("Verkehrsauto wurde nicht erkannt: %s" % str(cand2))
			else:
				main._door_pressed(cand2)
		200:
			var ok: bool = not main.on_foot and main.car.model_id.begins_with("t_") and main.car.is_player
			print("Gestohlen: %s  Fahndung %d  Verkehr %d -> %d" % [main.car.model_id, main.crime.wanted, traffic_before, main.traffic.cars.size()])
			if not ok:
				fails.append("Carjacking hat nicht funktioniert")
			if main.crime.wanted < 2:
				fails.append("Keine Fahndungsstufe 2")
			if main.traffic.cars.size() != traffic_before - 1:
				fails.append("Verkehrsauto wurde nicht entfernt")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			return true
	return false
