extends SceneTree
var main: Node3D
var frame := 0
var boat: Boat
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("/mnt/project-files/shots_foot/%s.png" % n)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main._exit_car()
			boat = main.boats.rental_near(Vector3(560, 0, -250), 400.0)
			var p := boat.global_position
			main.walker.global_position = p + Vector3(5, 0, -4)
			main.hud._layout_touch()
		70:
			main.hud.joystick._knob = Vector2(0, -60)
			_save("water_swim")
		75:
			main.walker.global_position = boat.global_position + Vector3(1.5, 0, 0)
			main._door_pressed(main._door_candidate())
			Input.action_press("gas", 1.0)
		220:
			_save("water_boat")
			Input.action_release("gas")
			# Polizeiboot ansehen
			main.crime.set_wanted(2)
		520:
			_save("water_police")
			quit()
	return false
