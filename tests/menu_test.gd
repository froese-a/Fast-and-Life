extends SceneTree
## Test: Startmenü, Spawn in der Stadt, Lenkrad
var main: Node3D
var frame := 0
var fails := []
func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		30:
			if main.start_menu == null or not main.ui_blocked():
				fails.append("Menü fehlt")
			if main.track.is_on_road(main.car.global_position) and main.track.distance_to_center(main.car.global_position) < 40.0:
				fails.append("Spawn noch an der Rennstrecke")
			if main.hud._help.visible:
				fails.append("Hilfe offen")
			print("Spawn: ", main.car.global_position)
			main.start_menu.play.emit()
		40:
			if main.start_menu != null or not main.car.controls_enabled:
				fails.append("Spielen geht nicht")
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
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
