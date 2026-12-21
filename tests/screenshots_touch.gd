extends SceneTree
var main: Node3D
var frame := 0
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(n: String) -> void:
	root.get_texture().get_image().save_png("/mnt/project-files/shots_foot/%s.png" % n)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main.hud._layout_touch()
			GameSettings.show_blinker = true
		40:
			_save("touch_blinker")
			_save("pause_button")
			GameSettings.show_blinker = false
		60:
			if main.hud._touch_buttons["bl"].visible:
				print("FEHLER: Blinker sollten aus sein")
			main.save.stvo_on = true
		80:
			if not main.hud._touch_buttons["bl"].visible:
				print("FEHLER: Blinker im StVO nicht da")
			else:
				print("FEHLER: keine")
			quit()
	return false
