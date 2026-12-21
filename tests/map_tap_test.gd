extends SceneTree
## Test: Tippen auf die Karte startet die Route von selbst, erst nach dem Loslassen
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = pressed
	main.world_map._on_input(ev)


func _process(_d: float) -> bool:
	frame += 1
	var wm: WorldMap = main.world_map
	match frame:
		10:
			main.nav.clear_target()
			main._open_map()
		20:
			var b: Dictionary = {}
			for bd in main.city.buildings:
				if bd.kind == "casino":
					b = bd
					break
			_touch(wm._to_screen(b.rect.get_center()), true)
		22:
			if main.nav.has_target:
				fails.append("Route startet schon beim Drücken")
			var b: Dictionary = {}
			for bd in main.city.buildings:
				if bd.kind == "casino":
					b = bd
					break
			_touch(wm._to_screen(b.rect.get_center()), false)
		25:
			if not main.nav.has_target:
				fails.append("keine Route nach dem Antippen")
			print("Ziel: ", main.nav.target_name)
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
