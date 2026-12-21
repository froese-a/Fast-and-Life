extends SceneTree
## Bilder für Phase 3: Garage, Knacken, Fahndung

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
	match frame:
		5:
			main.hud._help.visible = false
			main.save.money = 80000
			main._open_garage()
		60:
			_save("garage")
			main._close_garage()
			var crime: Crime = main.crime
			var target: Car = crime.parked[2]
			main.car.place_at(target.global_position + target.global_basis.x * 3.5 - target.global_basis.z * 4.0, target.global_basis.z)
			main.cam.snap()
		100:
			_save("steal_banner")
			main._steal_target = main.crime.parked[2]
			main._open_crack()
		140:
			_save("crack")
			main.crack_ui.finished.emit(true, true)
		260:
			_save("wanted")
			main.crime.set_wanted(0)
			main.save.owned = ["pico", "vortex_gt", "halcyon_phantom"]
			main.save.tune("vortex_gt")["engine"] = 2
			main._open_home()
			main.home_ui._select("halcyon_phantom")
		320:
			_save("home")
			main._close_home()
			main.market.buy("VOLT", 40)
			main.market.buy("VG6", 20)
			main._open_exchange()
			main.exchange_ui._pick("VOLT")
		370:
			_save("exchange")
			main.market.deposit(20000)
			main.exchange_ui._show_page(false)
		400:
			_save("bank")
			main._close_exchange()
			if main.crime.stolen_car:
				main.crime.sell_to_fence()
			var st: Vector3 = main.fuel.stations[1]
			main.car.fuel = 12.0
			main.car.place_at(st + Vector3(0, 0, -6), Vector3(0, 0, 1))
			main.cam.snap()
		460:
			_save("fuel_station")
			main._open_map()
			main.world_map.zoom_at(main.world_map._to_screen(Vector2(main.car.global_position.x, main.car.global_position.z)), 3.0)
		500:
			_save("map_zoom")
			return true
	return false


func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)
