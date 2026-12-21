extends SceneTree
## Bilder zum Vergleich der Grafik (braucht ein Fenster, z. B. xvfb-run):
##   godot --rendering-driver opengl3 -s tests/screenshots_gfx.gd -- /pfad/zum/ordner

var main: Node3D
var frame := 0
var out_dir := "user://shots_gfx"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	var car: Car = main.car
	var city: City = main.city
	match frame:
		5:
			main.hud.visible = false
			var c: Vector3 = city.node_pos(2, 2)
			car.place_at(c + Vector3(0, 0, 30), Vector3(0, 0, -1))
			main.cam.snap()
		60:
			_save("street")
			var c: Vector3 = city.node_pos(3, 3)
			car.place_at(c + Vector3(20, 0, 0), Vector3(-1, 0, 0))
			main.cam.snap()
		120:
			_save("street2")
			var cam := Camera3D.new()
			cam.name = "ShotCam"
			main.add_child(cam)
			cam.far = 3000.0
			var c: Vector3 = city.node_pos(1, 2)
			cam.global_position = c + Vector3(-60, 70, -70)
			cam.look_at(c + Vector3(40, 30, 40))
			cam.make_current()
		160:
			_save("overview")
			var s: Dictionary = main.track.sample(main.track.length * 0.3)
			car.place_at(s.pos, s.dir)
			main.cam.make_current()
			main.cam.snap()
		220:
			_save("track")
			var cam: Camera3D = main.get_node("ShotCam")
			var c: Vector3 = city.node_pos(2, 2)
			car.place_at(c + Vector3(0, 0, 30), Vector3(0, 0, -1))
			cam.global_position = car.global_position + Vector3(4.5, 1.6, -5.0)
			cam.look_at(car.global_position + Vector3(0, 0.6, 0))
			cam.make_current()
		260:
			_save("car_close")
			return true
	return false


func _save(n: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("saved ", n)
