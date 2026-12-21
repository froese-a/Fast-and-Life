extends SceneTree
var main: Node3D
var frame := 0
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
			main.hud.visible = false
			var cam := Camera3D.new()
			cam.name = "TopCam"
			main.add_child(cam)
			cam.far = 3000.0
			cam.global_position = Vector3(-40, 700, -520)
			cam.rotation_degrees = Vector3(-75, 0, 0)
			cam.make_current()
		40:
			_save("city_top")
			var cam: Camera3D = main.get_node("TopCam")
			var pl: Dictionary = main.city.parking_lots[0]
			var lot := Rect2(pl.c - Vector2(pl.half, pl.half), Vector2(pl.half, pl.half) * 2.0)
			cam.global_position = Vector3(lot.position.x - 30, 45, lot.position.y - 40)
			cam.look_at(Vector3(lot.get_center().x, 0, lot.get_center().y))
		80:
			_save("parking")
			print("LOTS ", main.city.parking_lots.size(), " slots ", main.city.parking_slots.size(), " parked ", main.crime.parked.size())
			var cam: Camera3D = main.get_node("TopCam")
			var c: Vector3 = main.city.node_pos(1, 2)
			cam.global_position = c + Vector3(-60, 70, -70)
			cam.look_at(c + Vector3(40, 30, 40))
		120:
			_save("city_mega")
			quit()
	return false
