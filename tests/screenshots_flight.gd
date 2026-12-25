extends SceneTree
## Bilder der Flugsteuerung: Joystick links, Schubhebel rechts. Ziel: /mnt/project-files/flugsteuerung/
const OUT := "/mnt/project-files/flugsteuerung/"
var main: Node3D
var frame := 0
var jet: Aircraft
var heli: Aircraft


func _initialize() -> void:
	SaveGame.disabled = true
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _save(n: String) -> void:
	root.get_texture().get_image().save_png(OUT + n + ".png")


func _craft(kind: String) -> Aircraft:
	for a in main.fleet.list:
		if a.kind == kind:
			return a
	return null


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.hud._show_touch = true
			main.hud._touch_root.visible = true
			main._exit_car()
			jet = _craft("jet")
			main._enter_boat(jet)
			jet.global_position = Vector3(-700, 0, -245)
			jet.rotation.y = PI / 2
			main.hud._layout_touch()
		30:
			_save("jet-am-boden")
			jet.airborne = true
			jet.global_position = Vector3(-350, 95, -300)
			jet.rotation.y = 2.2
			jet.lever = 0.7
			jet.throttle = 0.7
			jet.speed = 90.0
		75:
			main.hud.joystick._knob = Vector2(-45, -50)
			main.hud.joystick.value = Vector2(-0.56, 0.62)
		100:
			_save("jet-in-der-luft")
			main.hud.joystick._release()
			main._release_boat()
			jet.reset_home()
			heli = _craft("heli")
			main._enter_boat(heli)
			heli.airborne = true
			heli._spin = 1.0
			heli.global_position = Vector3(0, 60, -500)
			heli.lever = 0.35
		160:
			_save("hubschrauber")
			quit()
	return false
