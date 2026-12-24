extends SceneTree
## Bilder vom Autohaus Sunset Motors: Tag, Nacht, Einfahrt, Nahaufnahme, von oben
## xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_dealer.gd -- <ordner> [bild ...]
var main: Node3D
var cam: Camera3D
var frame := 0
var out := "/tmp/shots"
var shots := [["tag", 1, Vector3(-9, 5, 38), Vector3(0, 4, -8)], ["nacht", 2, Vector3(-9, 5, 38), Vector3(0, 4, -8)],
	["fassade", 1, Vector3(5, 1.8, 7), Vector3(-6, 3.4, -12)], ["fassade_nacht", 2, Vector3(5, 1.8, 7), Vector3(-6, 3.4, -12)],
	["oben", 1, Vector3(-32, 36, 40), Vector3(0, 0, -2)], ["links", 0, Vector3(-41, 4, 32), Vector3(-6, 4, 0)],
	["hinten", 1, Vector3(-18, 5, -44), Vector3(0, 4, -20)], ["autos", 1, Vector3(-6, 2.2, 27), Vector3(-15, 1, 14)]]


func _initialize() -> void:
	SaveGame.disabled = true
	var args: PackedStringArray = load("res://tests/test_args.gd").own()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		shots = shots.filter(func(x): return x[0] in args)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		var c: City = main.city
		var b: Dictionary = c.buildings.filter(func(x): return x.kind == "dealer")[0]
		var rot: float = b.rot
		var side := c._road_side(b.rect.get_center(), rot, b.rect.size.x * 0.5)
		print("Autohaus ", c.dealer_pos, " Breite ", b.rect.size, " Drehung ", rot, " Straße ", side)
		main.hud.visible = false
		var pose := c.nearest_road_pose(c.dealer_pos)
		main.car.place_at(pose.pos, pose.dir)
		cam = Camera3D.new()
		cam.fov = 60
		cam.far = 1500
		var fr := Node3D.new()
		main.add_child(fr)
		fr.position = c.dealer_pos
		var w := side.rotated(rot)
		fr.rotation.y = atan2(w.x, w.y)
		fr.add_child(cam)
	if frame >= 5:
		var k := (frame - 5) / 5
		if k >= shots.size():
			quit()
			return false
		var s: Array = shots[k]
		if (frame - 5) % 5 == 0:
			Gfx.apply_time(s[1])
			cam.position = s[2]
			cam.look_at(cam.get_parent().to_global(s[3]))
			cam.make_current()
		elif (frame - 5) % 5 == 4:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
			print(s[0], " Zeichenaufrufe ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	else:
		return false
	cam.make_current()
	return false
