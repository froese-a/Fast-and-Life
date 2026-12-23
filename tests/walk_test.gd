extends SceneTree
## Joystick, Rennen mit Ausdauer und Klettern für die Figur.
var main: Node3D
var frame := 0
var fails := []
var start := Vector3.ZERO
var wall_z := 0.0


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
			main.walker.global_position = Vector3(-50, 0.5, 60) if Gfx.has_track else Vector3(-50, 0.5, -310)   # freie Fläche
			main.walker.rotation.y = 0.0
		30:
			start = main.walker.global_position
			main.hud.joystick.value = Vector2(0, 1.0)
		90:
			var d: float = main.walker.global_position.distance_to(start)
			print("Joystick: %.1f m" % d)
			if d < 2.5:
				fails.append("Joystick bewegt die Figur nicht (%.1f m)" % d)
			# Rennen: Ausdauer sinkt
			Input.action_press("run", 1.0)
		180:
			print("Ausdauer nach Rennen: %.2f" % main.walker.stamina)
			if main.walker.stamina > 0.9:
				fails.append("Ausdauer sinkt beim Rennen nicht")
			Input.action_release("run")
			main.hud.joystick.value = Vector2.ZERO
			# Mauer 1 m hoch vor die Figur stellen
			var wall := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(6, 1.0, 1.0)
			cs.shape = sh
			wall.add_child(cs)
			main.add_child(wall)
			var wp: Vector3 = main.walker.global_position + main.walker.global_basis.z * 1.0
			wall_z = wp.z
			wall.global_position = Vector3(wp.x, 0.5 + main.walker.global_position.y - 0.0, wp.z)
		200:
			if not main.walker.can_climb:
				fails.append("Klettern wurde nicht erkannt")
			Input.action_press("climb", 1.0)
		204:
			Input.action_release("climb")
		260:
			var y: float = main.walker.global_position.y
			var z: float = main.walker.global_position.z
			print("Nach Klettern: y=%.2f z=%.2f (Mauer %.2f)" % [y, z, wall_z])
			if y < main.walker.global_position.y - 1.0 or z < wall_z - 0.1:
				fails.append("Klettern ging nicht")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			return true
	return false
