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
			var t := Terrain.new()
			print("height lake1 ", Terrain.height(560, -250), " flat ", Terrain.height(0, 0), " hill ", Terrain.height(900, 900), " depth ", Terrain.depth(560, -250))
			_view(Vector3(380, 8, -250), Vector3(560, -2, -250))
		12:
			_save("world_lake")
			_view(Vector3(100, 220, 400), Vector3(-300, 0, 800))
		20:
			_save("world_wide")
			_view(Vector3(-600, 120, 80), Vector3(-560, -2, 250))
		28:
			_save("world_lake2")
			quit()
	return false
