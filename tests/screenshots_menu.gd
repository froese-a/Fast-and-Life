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
		60:
			_save("menu")
			main.start_menu._show_settings()
			GameSettings.steer_mode = "wheel"
			main.start_menu._update_labels()
		90:
			_save("menu_settings")
			main.start_menu._hide_settings()
			main.start_menu.play.emit()
		150:
			_save("wheel")
			quit()
	return false
