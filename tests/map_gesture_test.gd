extends SceneTree
## Test: Karte zoomt weich, schiebt mit Schwung, zwei Finger zoomen und schieben
var main: Node3D
var frame := 0
var fails := []
var c0 := Vector2.ZERO
var c1 := Vector2.ZERO
var z0 := 0.0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _ev_touch(i: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = i
	ev.position = pos
	ev.pressed = pressed
	main.world_map._on_input(ev)


func _ev_drag(i: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = i
	ev.position = pos
	ev.relative = rel
	main.world_map._on_input(ev)


func _process(_d: float) -> bool:
	frame += 1
	var wm: WorldMap = main.world_map
	match frame:
		5:
			main._open_map()
		8:
			wm._opened_ms -= 1000
			wm._canvas.size = Vector2(1240, 630)
			z0 = wm._zoom
			wm.zoom_smooth(wm._canvas.size * 0.5, 2.0)
		9:
			if wm._zoom >= z0 * 1.99:
				fails.append("Zoom springt sofort statt weich")
		40:
			if absf(wm._zoom - z0 * 2.0) > 0.01:
				fails.append("Zoom erreicht Ziel nicht: %.2f" % wm._zoom)
			# Schnell wischen: Finger 0 von (600,300) nach links
			c0 = wm._center
			_ev_touch(0, Vector2(600, 300), true)
		41:
			for k in 6:
				wm._last_move_ms = Time.get_ticks_msec() - 16
				_ev_drag(0, Vector2(600 - (k + 1) * 30, 300), Vector2(-30, 0))
			_ev_touch(0, Vector2(420, 300), false)
			c1 = wm._center
		60:
			if c1.x <= c0.x:
				fails.append("Wischen schiebt nicht")
			if wm._center.x <= c1.x + 1.0:
				fails.append("kein Schwung nach dem Loslassen")
			# Zwei Finger: auseinanderziehen = hineinzoomen
			wm._vel = Vector2.ZERO
			z0 = wm._zoom
			_ev_touch(0, Vector2(500, 300), true)
			_ev_touch(1, Vector2(700, 300), true)
			_ev_drag(0, Vector2(450, 300), Vector2(-50, 0))
			_ev_drag(1, Vector2(750, 300), Vector2(50, 0))
			_ev_touch(0, Vector2(450, 300), false)
			_ev_touch(1, Vector2(750, 300), false)
			if wm._zoom <= z0 * 1.2:
				fails.append("Zwei Finger zoomen nicht: %.2f -> %.2f" % [z0, wm._zoom])
			if main.nav.has_target:
				fails.append("Gesten haben eine Route gestartet")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
