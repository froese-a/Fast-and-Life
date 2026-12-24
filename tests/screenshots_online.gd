extends SceneTree
## Bilder der Online-Karten (ohne Verbindung)
##   xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_online.gd -- --karte=online-stadt <ordner>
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
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, Gfx.online, n])


func _look(from: Vector3, to: Vector3) -> void:
	cam.current = true
	cam.global_position = from
	cam.look_at(to)


func _process(_d: float) -> bool:
	frame += 1
	var c := Vector3(-100, 0, -775) if Gfx.online == "stadt" else Vector3.ZERO
	match frame:
		5:
			cam = Camera3D.new()
			cam.far = 3000.0
			main.add_child(cam)
			_look(c + Vector3(0, 330, 430), c)
		10:
			_save("oben")
			_look(c + Vector3(-170, 45, 130), c)
		15:
			_save("schraeg")
			main.cam.current = true
		40:
			_save("start")
			main._open_map()
		50:
			_save("karte")
			quit()
	return false
