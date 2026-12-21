extends SceneTree
var main: Node3D
var frame := 0
var cam: Camera3D
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("/mnt/project-files/shots_foot/%s.png" % n)
func _view(pos: Vector3, look: Vector3) -> void:
	cam.global_position = pos
	cam.look_at(look)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			cam = Camera3D.new()
			cam.far = 3000
			main.add_child(cam)
			cam.current = true
			main.cam.set_process(false)
			_view(Vector3(-420, 70, -520), Vector3(-650, 0, -600))
		12:
			_save("world_mine")
			_view(Vector3(-650, 45, -700), Vector3(-650, -35, -880))
		20:
			_save("world_pit")
			var c: Vector3 = main.city.node_pos(1, 1)
			for b in main.city.buildings:
				if b.kind == "park":
					var rc: Vector2 = b.rect.get_center()
					_view(Vector3(rc.x + 45, 25, rc.y + 45), Vector3(rc.x, 3, rc.y))
					break
		28:
			_save("world_park")
			_view(Vector3(-100, 150, -300), Vector3(-100, 0, -600))
		36:
			_save("world_cityedge")
			quit()
	return false
