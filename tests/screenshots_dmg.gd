extends SceneTree
var main: Node3D
var frame := 0
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("/mnt/project-files/shots_foot/%s.png" % n)
func _cam() -> void:
	var cam: Camera3D = main.get_node_or_null("DmgCam")
	if cam == null:
		cam = Camera3D.new()
		cam.name = "DmgCam"
		main.add_child(cam)
		cam.make_current()
	cam.global_position = main.car.global_position + Vector3(4.2, 2.2, 4.8)
	cam.look_at(main.car.global_position + Vector3(0, 0.6, 0))
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.hud.visible = false
			main.car.damage = 0.0
			main.car._update_damage_look()
		30:
			_cam()
			_save("dmg_0")
			main.car.damage = 45.0
			main.car._update_damage_look()
		40:
			_cam()
			_save("dmg_45")
			main.car.damage = 90.0
			main.car._update_damage_look()
		50:
			_cam()
			_save("dmg_90")
			quit()
	return false
