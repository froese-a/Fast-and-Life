extends SceneTree
## Bilder der Karte nur mit der Rennstrecke
##   xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_track_map.gd -- --karte=strecke <ordner>
var main: Node3D
var frame := 0
var cam: Camera3D
var out: String


func _initialize() -> void:
	SaveGame.disabled = true
	out = preload("res://tests/test_args.gd").own()[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _save(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _look(from: Vector3, to: Vector3) -> void:
	cam.current = true
	cam.global_position = from
	cam.look_at(to)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			cam = Camera3D.new()
			cam.far = 3000.0
			main.add_child(cam)
			var pose: Dictionary = main.city.nearest_road_pose(Vector3(-50, 0, -180))
			main.car.place_at(pose.pos, pose.dir)
			main.cam.snap_behind()
		40:
			_save("boxengasse")
			_look(Vector3(60, 22, -110), Vector3(-30, 0, -170))
		45:
			_save("start_ziel")
			_look(Vector3(0, 330, 420), Vector3(0, 0, 0))
		50:
			_save("ueberblick")
			main.cam.current = true
			main._open_map()
		60:
			_save("karte")
			main._close_map()
			main.save.money = 5000
			main._start_race(3)
		80:
			_save("rennen")
			_look(Vector3(-2, 3.2, -143), Vector3(-40, 1, -148))
		85:
			main.hud.visible = false
		88:
			_save("startseite")
			quit()
	return false
