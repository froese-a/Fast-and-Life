extends SceneTree
## Test: Aufklapp-Menü (Auto aufstellen, Taschenlampe zu Fuß), Helligkeit der Scheinwerfer
var main: Node3D
var frame := 0
var fails := []
var before := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			if main.hud._menu_light.visible or not main.hud._menu_unstuck.visible:
				fails.append("im Auto falsche Knöpfe")
			GameSettings.headlight = 2.0
			main.car.set_lights(true)
			for sp in main.car._head_lights:
				if absf(sp.light_energy - Car.HEADLIGHT_ENERGY * 2.0) > 0.01:
					fails.append("Scheinwerfer-Helligkeit wirkt nicht")
			GameSettings.headlight = 1.0
			main.car.set_lights(false)
			# Auto liegt auf der Seite
			before = main.car.global_position
			main.car.global_transform = Transform3D(Basis(Vector3(0, 0, 1), 1.6), before + Vector3.UP * 0.8)
		12:
			main.hud._menu_unstuck.pressed.emit()
		40:
			var up: float = main.car.global_basis.y.y
			var moved: float = Vector2(main.car.global_position.x - before.x, main.car.global_position.z - before.z).length()
			print("aufgestellt: up.y=%.2f verschoben=%.1f m" % [up, moved])
			if up < 0.95:
				fails.append("Auto nicht aufgestellt")
			if moved > 3.0:
				fails.append("Auto woanders hingestellt")
			main._exit_car()
		50:
			if not main.hud._menu_light.visible or main.hud._menu_unstuck.visible:
				fails.append("zu Fuß falsche Knöpfe")
			main.hud._menu_light.pressed.emit()
			if not main.walker.flashlight_on or main.hud._menu_light.text != "Taschenlampe aus":
				fails.append("Taschenlampe geht nicht an")
			main.hud._menu_light.pressed.emit()
			if main.walker.flashlight_on:
				fails.append("Taschenlampe geht nicht aus")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
