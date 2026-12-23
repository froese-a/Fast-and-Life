extends SceneTree
## Screenshots der Lichtsäulen vor den Orten
## xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_beacons.gd -- <ordner>
var main: Node3D
var frame := 0
var out := "/tmp/shots"
func _initialize() -> void:
	SaveGame.disabled = true
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
## Auto vor die Säule eines Ortes stellen (back: Meter davor), Blick zur Säule
func _before(kind: String, back: float) -> void:
	for bc in main._beacons:
		if (kind == "race" and bc.b.is_empty()) or bc.b.get("kind", "") == kind:
			var pos := Vector3(bc.pos.x, 0.5, bc.pos.y)
			var road: Dictionary = main.city.nearest_road_pose(pos)
			if kind == "race":
				road = main.track.sample(main.track.length - 60.0)
			var dir: Vector3 = road.dir
			main.car.place_at(road.pos - dir * back, dir)
			main.cam.snap()
			return
	print("FEHLER: keine Säule für ", kind)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main.hud._layout_touch()
			_before("casino", 14.0)
		60:
			_save("beacon_casino_far")
			if main.hud._banner_shown:
				print("FEHLER: Banner schon weit vor der Säule")
			_before("casino", 0.0)
		100:
			_save("beacon_casino_in")
			if not main.hud._banner_shown:
				print("FEHLER: kein Banner neben der Säule")
			_before("exchange", 14.0)
		150:
			_save("beacon_exchange")
			_before("dealer", 12.0)
		200:
			_save("beacon_dealer")
			_before("race", 14.0)
		250:
			_save("beacon_race")
			print("Säulen: ", main._beacons.size())
			quit()
	return false
