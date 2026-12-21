extends SceneTree
## Macht Bilder von verschiedenen Orten (braucht ein Fenster, z. B. xvfb-run):
##   godot --rendering-driver opengl3 -s tests/screenshots.gd -- /pfad/zum/ordner

var main: Node3D
var frame := 0
var out_dir := "user://shots"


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
			main.hud._help.visible = false
			# Vor einem Gebäude parken, damit das Namensbanner erscheint
			var b: Dictionary = city.buildings[3]
			var r: Rect2 = b.rect
			var p := Vector3(r.get_center().x, 0, r.end.y + 6.0)
			car.place_at(p, Vector3(1, 0, 0))
			main.cam.snap()
		90:
			_save("building_banner")
			car.place_at(main.dealer_zone + Vector3(0, 0, 25), Vector3(0, 0, -1))
			main.cam.snap()
		150:
			_save("dealer_banner")
			main.save.money = 60000
			main._open_dealer()
		200:
			_save("dealer_menu")
			main.dealer_ui._select("halcyon_phantom")
		240:
			_save("dealer_menu_legendary")
			main._close_dealer()
			var s: Dictionary = main.track.sample(main.track.length * 0.5)
			car.place_at(s.pos, s.dir)
			main.cam.snap()
			main.nav.set_target(main.dealer_zone, "Autohaus Sunset Motors")
		300:
			_save("route_on_road")
			main._open_map()
		340:
			_save("world_map")
			main._close_map()
			main.save.money = 5000
			car.place_at(main.race_zone, main.track.sample(main.track.length - 60.0).dir)
			main.cam.snap()
		380:
			main._start_race()
		520:
			_save("race_minimap")
			return true
	return false


func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
