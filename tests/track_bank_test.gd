extends SceneTree
## Test: An jeder Rennstrecke steht eine Bank, in der man Geld abheben kann
##   godot --headless --fixed-fps 60 -s tests/track_bank_test.gd
## Ebenso mit -- --karte=strecke und -- --karte=online-rennbahn. Mit einem Ordner dahinter
## (und xvfb-run statt --headless) entstehen Bilder.

var main: Node3D
var frame := 0
var fails := []
var out := ""
var bank := {}


func _initialize() -> void:
	SaveGame.disabled = true
	var own: Array = preload("res://tests/test_args.gd").own()
	out = own[0] if not own.is_empty() else ""
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _save(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			for b in main.city.buildings:
				if b.kind == "bank" and main.track.distance_to_center(Vector3(b.pillar.x, 0, b.pillar.y)) < 50.0:
					bank = b
			if bank.is_empty():
				fails.append("keine Bank an der Rennstrecke")
				return _done()
			var r: Rect2 = bank.rect
			_check(main.markers.any(func(m): return m.kind == "bank" and Vector2(m.pos.x, m.pos.z) == r.get_center()), "Bank fehlt auf der Karte")
			for q: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), bank.pillar]:
				var p := Vector3(q.x, 0, q.y)
				_check(is_zero_approx(Terrain.height(q.x, q.y)), "Boden nicht eben bei %s" % q)
				_check(main.track.distance_to_center(p) > Track.ROAD_WIDTH * 0.5 + 3.0, "Bank ragt auf die Strecke")
				_check(main.city._nearest_all(q)[0] > City.ROAD_W if not main.city.edges.is_empty() else true, "Bank steht auf einer Straße")
			for o in main.city.buildings:
				if o != bank and is_zero_approx(o.get("rot", 0.0)):
					_check(not o.rect.intersects(r), "Bank steht in: " + o.name)
			# Vom Streckenrand quer zur Bank fahren
			main.car.place_at(Vector3(bank.pillar.x, 0, bank.pillar.y + 14.0), Vector3.FORWARD)
			main.cam.snap_behind()
			Input.action_press("gas", 1.0)
		80:
			_check(main.car.global_position.z < bank.pillar.y + 13.0, "Auto kommt nicht zur Bank (%s, %.1f km/h)" % [main.car.global_position, main.car.speed_kmh])
			_check(main.is_on_road(main.car.global_position), "Auto steht im Sand")
			Input.action_release("gas")
			main.car.place_at(Vector3(bank.pillar.x, 0, bank.pillar.y + 8.0), Vector3.FORWARD)
			main.cam.snap_behind()
		120:
			_save("bank")
			_check(main._zone == "bank", "Bank nicht erreichbar (%s)" % main._zone)
			main.save.money = 100
			main.save.savings = 5000.0
			Input.action_press("interact")
		123:
			Input.action_release("interact")
			_check(main.bank_ui != null, "Bank geht nicht auf")
			if main.bank_ui:
				main.bank_ui._bank(-1000)
				_check(main.save.money == 1100 and int(main.save.savings) == 4000, "Abheben klappt nicht")
				main._close_bank()
			_check(main.car.controls_enabled, "Auto nach der Bank gesperrt")
			main._open_map()
		135:
			_save("karte")
			main._close_map()
			return _done()
	return false


func _done() -> bool:
	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	quit(0 if fails.is_empty() else 1)
	return true
