extends SceneTree
## Bilder: Tür-Symbol, Spielfigur, Auto klauen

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
	match frame:
		5:
			main.hud._help.visible = false
		60:
			_save("door_in_car")
			main._exit_car()
		120:
			_save("on_foot")
			var tc: Node3D = main.traffic.cars[0]
			tc.set("speed", 0.0)
			main.walker.global_position = tc.global_position + tc.global_basis.x * 2.5
		170:
			_save("carjack_prompt")
		180:
			main.crime.set_wanted(3)
		210:
			_save("wanted_map")
			main.crime.set_wanted(0)
			main._leave_foot_mode()
			main.hud.set_on_foot(false)
			main._set_player_refs()
			main.car.damage = 70.0
			main.car.global_position = main.car.global_position
		240:
			_save("damage_ring")
			main._open_dealer()
		300:
			_save("dealer_list")
			quit()
	return false


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
