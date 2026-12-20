extends SceneTree
## Macht Bilder von verschiedenen Orten (braucht ein Fenster, z. B. xvfb-run):
##   godot --rendering-driver opengl3 -s tests/screenshots.gd -- /pfad/zum/ordner

var main: Node3D
var frame := 0
var shots := []
var out_dir := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	var car: Car = main.car
	var city: City = main.city
	match frame:
		5:
			main.hud._help.visible = false
			var c := city.node_pos(1, 2)
			car.place_at(c + Vector3(-3.5, 0, 30), Vector3(0, 0, -1))
			main.cam.snap()
		90:
			_save("city_street")
			car.place_at(main.dealer_zone + Vector3(0, 0, 25), Vector3(0, 0, -1))
			main.cam.snap()
		160:
			_save("dealer_outside")
			main._open_dealer()
		200:
			_save("dealer_menu")
			main._close_dealer()
			var c2 := city.node_pos(2, 1)
			car.place_at(c2 + Vector3(25, 0, -3.5), Vector3(-1, 0, 0))
			main.cam.snap()
		280:
			_save("intersection")
			main.save.money = 5000
			car.place_at(main.race_zone, main.track.sample(main.track.length - 60.0).dir)
			main.cam.snap()
		330:
			_save("race_zone")
			main._start_race()
		420:
			_save("race_grid")
		560:
			_save("race_running")
			return true
	return false


func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
