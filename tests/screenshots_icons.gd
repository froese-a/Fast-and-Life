extends SceneTree
## Screenshots der Aktions-Symbole und des HUD (Touch-Ansicht)
## xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_icons.gd -- <ordner>
var main: Node3D
var frame := 0
var out := "/tmp/shots"
var climb := false
func _initialize() -> void:
	SaveGame.disabled = true
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _put_car(kind: String) -> void:
	var p: Vector3 = main.fuel.nearest(main.car.global_position) if kind == "fuel" else main._building_pos(kind)
	var pose: Dictionary = main.city.nearest_road_pose(p)
	main.car.place_at(p if kind == "fuel" else pose.pos, pose.dir)
func _spot(i: int) -> void:
	var sp: Dictionary = main.interior.spots[i]
	main.walker.global_position = main.interior.to_global(sp.pos) + Vector3.UP * 0.1
	main.walker.velocity = Vector3.ZERO
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main.hud._layout_touch()
			main.hud.set_money(123456)
			_put_car("fuel")
			main.car.fuel = 10.0
		60:
			_save("icon_fuel")
			_put_car("casino")
		120:
			_save("icon_casino")
			_put_car("dealer")
		180:
			_save("icon_dealer")
			main._exit_car()
		230:
			_save("icon_run")
			main.set_process(false)
			main.hud.set_climb(true)
		240:
			_save("icon_climb")
			main.set_process(true)
			main._enter_interior("casino")
		260:
			_spot(1)
		290:
			_save("icon_poker")
			_spot(2)
		320:
			_save("icon_bj")
			_spot(3)
		350:
			_save("icon_slot")
			_spot(0)
		380:
			_save("icon_exit")
			quit()
	return false
