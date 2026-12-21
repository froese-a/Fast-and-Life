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
		12:
			# Der Klick, der die Karte geöffnet hat (Browser schickt ihn nach), wählt nichts
			_touch(Vector2(300, 300), true)
			_touch(Vector2(300, 300), false)
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.position = Vector2(300, 300)
			m.pressed = true
			wm._on_input(m)
			m = m.duplicate()
			m.pressed = false
			wm._on_input(m)
		14:
			if main.nav.has_target:
				fails.append("Route vom Tipp, der die Karte geöffnet hat")
			wm._opened_ms -= 1000
			wm._last_touch_ms -= 1000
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
			if not wm._sel_panel.visible:
				fails.append("kein Banner zum Ziel")
			wm._stop.pressed.emit()
			if wm._sel_panel.visible:
				fails.append("Banner bleibt nach Route löschen")
			print("Ziel: ", main.nav.target_name)
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
