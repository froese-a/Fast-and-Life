extends SceneTree
## Bilder: Auftraggeber in der Stadt, Stern-Symbol im HUD, Aufgabenliste, Ziel mit Zeit,
## Unterbodenbeleuchtung bei Nacht, Garage mit Belohnungen

var main: Node3D
var m: Missions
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


func _giver(id: String) -> Dictionary:
	for g in m.givers:
		if g.def.id == id:
			return g
	return {}


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			m = main.missions
			m.daily().tasks[0].progress = float(m.daily().tasks[0].target) * 0.6
			m.daily().tasks[1].progress = float(m.daily().tasks[1].target)
			m.daily().tasks[1].done = true
			var g := _giver("s_courier")
			# ein Stück vor den Auftraggeber stellen, Blick zur Säule
			var pose: Dictionary = main.city.nearest_road_pose(g.pos + Vector3(0, 0, -28))
			main.car.place_at(pose.pos, (g.pos - pose.pos).normalized())
			main.cam.snap()
		90:
			_save("giver_street")
			main.car.place_at(_giver("s_courier").pos, Vector3(0, 0, 1))
		130:
			_save("giver_banner")
			m.accept(_giver("s_courier"))
		200:
			_save("mission_running")
			main._open_start_menu()
		215:
			_save("pause_question")
			main._start_normal(false)
		220:
			main._open_missions()
		240:
			_save("missions_list")
			main._close_missions()
			m.cancel()
			Rewards.grant(main.save, {"glow": "pink", "paint": "gold", "coupon": {"kind": "garage", "pct": 20}})
			Rewards.grant(main.save, {"glow": "blue"})
			main.save.tune(main.save.current)["glow"] = "pink"
			Gfx.apply_time(2)
			var pose: Dictionary = main.city.nearest_road_pose(main.car.global_position)
			main._spawn_car(main.save.current, pose.pos, pose.dir)
			main.car.set_lights(true)
		300:
			_save("underglow_night")
			main.cam.rotation_degrees.y += 0.0
			main._open_garage()
		360:
			_save("garage_rewards")
			quit()
	return false


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
