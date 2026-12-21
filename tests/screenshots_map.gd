extends SceneTree
var main: Node3D
var frame := 0
func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("/mnt/project-files/shots_foot/%s.png" % n)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.start_menu.play.emit()
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main.hud._layout_touch()
		40:
			_save("touch2")
			main._open_map()
		60:
			var wm: WorldMap = main.world_map
			var b: Dictionary = {}
			for bd in main.city.buildings:
				if bd.kind == "casino":
					b = bd
					break
			var rc: Vector2 = b.rect.get_center()
			wm._tap(wm._to_screen(rc))
		80:
			_save("map_banner")
			main.world_map._sel_panel.get_child(0).get_child(-1).pressed.emit()
			print("NAV ", main.nav.has_target, " r ", main.nav.arrive_radius)
			main._close_map()
			main.car.global_position = Vector3(main.nav.target.x, 1, main.nav.target.z + 14.0)
		120:
			print("ARRIVED ", not main.nav.has_target)
			main.car.global_position = main.city.dealer_pos + Vector3(0, 1, 20)
			main.cam.snap()
		160:
			_save("pillar")
			quit()
	return false
