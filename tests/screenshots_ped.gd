extends SceneTree
## Bilder: Fußgänger wird angefahren (fliegt, liegt), Sprungweite neben dem Stern

var main: Node3D
var frame := 0
var out_dir := "user://shots"
var ped: Dictionary = {}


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
			var pose: Dictionary = main.city.nearest_road_pose(main.city.node_pos(6, 4))
			main.car.place_at(pose.pos, pose.dir)
		60:
			for pp in main.pedestrians.people:
				if pp.has("pos") and (pp.node as Node3D).visible:
					ped = pp
					break
			var pos: Vector3 = ped.pos
			var dir: Vector3 = (pos - main.car.global_position)
			dir.y = 0
			dir = dir.normalized()
			main.car.place_at(pos - dir * 3.0, dir)
			main.cam.snap()
		64:
			main.car.linear_velocity = (ped.pos - main.car.global_position).normalized() * 13.0
			main.pedestrians._knock(ped, main.car)
			main.car.linear_velocity = Vector3.ZERO
			var d2: Vector3 = (ped.pos - main.car.global_position)
			d2.y = 0
			var cam := Camera3D.new()
			main.add_child(cam)
			var side := d2.normalized().cross(Vector3.UP)
			cam.global_position = (ped.pos as Vector3) + side * 9.0 + d2.normalized() * 3.0 + Vector3.UP * 2.5
			cam.look_at((ped.pos as Vector3) + d2.normalized() * 3.0 + Vector3.UP * 1.0)
			cam.current = true
		70:
			print("Fußgänger: ", ped.pos, " fliegt ", ped.get("flying"))
			_save("ped_flying")
		110:
			_save("ped_down")
			main.missions._on_jump(27.4)
		115:
			_save("jump_meters")
			quit()
	return false


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
