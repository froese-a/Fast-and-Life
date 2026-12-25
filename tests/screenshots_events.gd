extends SceneTree
## Bilder der Events der Woche. Ziel: /mnt/project-files/events/
##   xvfb-run -a godot -s tests/screenshots_events.gd -- menue|jet|heli|sprint|super|bike|coins|jetski|rally
const OUT := "/mnt/project-files/events/"
var main: Node3D
var frame := 0
var id := "menue"


func _initialize() -> void:
	SaveGame.disabled = true
	DirAccess.make_dir_recursive_absolute(OUT)
	var args := preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		id = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _save(n: String) -> void:
	root.get_texture().get_image().save_png(OUT + n + ".png")


func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main.hud._help.visible = false
		main.hud._show_touch = true
		main.hud._touch_root.visible = true
	return _menue() if id == "menue" else _event()


func _menue() -> bool:
	match frame:
		10:
			main.hud._menu_btn.pressed.emit()
		20:
			_save("menue-in-der-stadt")
			main._open_events()
		30:
			_save("liste")
			main._close_events()
			main._open_events({"id": main.events.current()[0], "stars": 4, "time": 48.37, "prize": 10000, "record": true})
		40:
			_save("ergebnis")
			main._close_events()
			main._open_start_menu()
		60:
			_save("startmenue")
			return true
	return false


func _event() -> bool:
	var ev: Events = main.events
	match frame:
		10:
			if ev.course_of(id) == null or not ev.start(id):
				print("Event startet nicht: ", ev.refusal())
				return true
		25:
			_save(id + "-start")
			ev._go()
			if ev.course.kind != "coins":
				# Kurz vor das dritte Tor, mit Fahrt in Richtung Tor
				var at := 0
				for k in ev.course.line.size():
					if ev.course.line[k].distance_to(ev.course.gates[2]) < ev.course.line[at].distance_to(ev.course.gates[2]):
						at = k
				at = maxi(at - (22 if ev.craft is Aircraft else 8), 1)
				var p := ev.course.line[at]
				var dir := (ev.course.line[at + 2] - p).normalized()
				ev.gate = 2
				ev._aim()
				var av: Node3D = main.avatar
				av.global_position = p + Vector3.UP * (-1.7 if ev.craft is Aircraft else 0.6)
				av.rotation = Vector3(0, atan2(dir.x, dir.z), 0)
				ev._last = av.global_position
				if ev.craft is Aircraft:
					ev.craft.speed = 40.0
		50:
			_save(id)
			return true
	return false
