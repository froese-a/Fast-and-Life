extends SceneTree
## Test: Startmenü (Auto steht auf dem Boden), Spawn in der Stadt, Lenkrad
var main: Node3D
var frame := 0
var fails := []
var _t := 0.0
func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	# Beim Start landet das Auto erst noch (höchstens 2 s), dann hält das Menü das Spiel an
	_t += _d
	if frame == 30 and not paused and _t < 3.0:
		frame -= 1
	match frame:
		30:
			if not paused:
				fails.append("Menü hält das Spiel nicht an")
			if main.start_menu == null or not main.ui_blocked():
				fails.append("Menü fehlt")
			if main.track.is_on_road(main.car.global_position) and main.track.distance_to_center(main.car.global_position) < 40.0:
				fails.append("Spawn noch an der Rennstrecke")
			if main.hud._help.visible:
				fails.append("Hilfe offen")
			if not main.car.front_wheels[0].is_in_contact() or not main.car.rear_wheels[0].is_in_contact():
				fails.append("Auto schwebt im Startmenü (y=%.2f)" % main.car.global_position.y)
			print("Spawn: ", main.car.global_position)
			main.start_menu.play.emit()
		40:
			if main.start_menu != null or not main.car.controls_enabled:
				fails.append("Spielen geht nicht")
			if paused:
				fails.append("Spiel bleibt angehalten")
			GameSettings.steer_mode = "wheel"
			main.hud.apply_steer_mode()
			main.hud.wheel._touch = -1
			main.hud.wheel._angle = -main.hud.wheel._half_range() * 0.5
			Input.action_press("gas", 1.0)
		100:
			if main.car.touch_steer < 0.3:
				fails.append("Lenkrad lenkt nicht: %s" % main.car.touch_steer)
			Input.action_release("gas")
			main.hud.pause_pressed.emit()
		110:
			if main.start_menu == null:
				fails.append("Pause öffnet das Menü nicht")
			if not paused:
				fails.append("Spiel ist nicht angehalten")
			if main.start_menu.map_button.visible:
				fails.append("Karte wählen gibt es nur im Browser")
			if main._lost_on_map_change() != "":
				fails.append("Kartenwechsel warnt ohne Grund")
			main.missions.active = {"type": "taxi"}
			if main._lost_on_map_change() == "":
				fails.append("Kartenwechsel warnt nicht vor dem Abbruch des Auftrags")
			main.missions.active = {}
			main.start_menu.choose_map.emit()
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
