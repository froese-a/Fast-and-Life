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
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main._exit_car()
			main.hud._layout_touch()
			main.walker.global_position = Vector3(500, 0.5, 500)
			var wall := StaticBody3D.new()
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(6, 1.0, 1.0)
			mi.mesh = bm
			wall.add_child(mi)
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = bm.size
			cs.shape = sh
			wall.add_child(cs)
			main.add_child(wall)
			wall.global_position = Vector3(500, 0.5, 501.0)
		40:
			main.hud.joystick._knob = Vector2(30, -50)
			main.walker.stamina = 0.6
		60:
			_save("walk_hud")
			quit()
	return false
