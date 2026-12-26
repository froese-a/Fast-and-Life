extends SceneTree
## Unterbodenbeleuchtung (ohne Bildschirm):
##   godot --headless --fixed-fps 60 -s tests/underglow_test.gd -- --karte=klein
## Prüft: Farben kaufen und einbauen in der Turbo Garage, jedes Fahrzeug braucht seine eigene Farbe, jedes
## Auto und Motorrad leuchtet, der Schein liegt am Boden, gewonnene Farbe ist einmal gratis.
var main: Node3D
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func check(ok: bool, text: String) -> void:
	print(("ok    " if ok else "FEHLT ") + text)
	if not ok:
		fails.append(text)


func wait(frames: int) -> void:
	for k in frames:
		await process_frame


func _run() -> void:
	await wait(5)
	var save: SaveGame = main.save
	# Kaufen
	save.money = 4000
	main._open_garage()
	await wait(2)
	var ui: GarageUI = main.garage_ui
	check(ui._glows.get_child_count() == Rewards.GLOWS.size() + 1, "alle Farben und Aus stehen zur Wahl")
	ui._buy_glow("pink")
	check(save.money == 500 and Rewards.car_has_glow(save, "pico", "pink"), "Pink kostet 3.500 $")
	check(save.tune("pico").get("glow", "") == "pink", "gleich eingebaut")
	check(ui._show._car._glow != null, "Vorschau leuchtet")
	ui._buy_glow("pink")
	ui._buy_glow("red")
	check(save.money == 500 and not Rewards.car_has_glow(save, "pico", "red"), "nichts doppelt, nichts ohne Geld")
	ui._set_glow("")
	check(not save.tune("pico").has("glow"), "ausschalten")
	Rewards.grant(save, {"coupon": {"kind": "garage", "pct": 20}})
	save.money = 2000
	ui._buy_glow("red")
	check(save.money == 0 and Rewards.coupon_pct(save, "garage") == 0, "Gutschein gilt und ist verbraucht")
	main._close_garage()

	# Jedes Fahrzeug kauft für sich
	check(not Rewards.car_has_glow(save, "b_comet", "pink"), "Pink vom Pico gilt nicht fürs Motorrad")
	check(not Rewards.buy_glow(save, "b_comet", "pink"), "ohne Geld auch dort nicht")
	save.money = 3500
	check(Rewards.buy_glow(save, "b_comet", "pink") and save.money == 0, "Motorrad zahlt noch einmal")

	# Gewonnene Farbe: für ein Fahrzeug gratis
	Rewards.grant(save, {"glow": "blue"})
	check(Rewards.buy_glow(save, "pico", "blue") and save.money == 0, "gewonnene Farbe ist gratis")
	check(not Rewards.buy_glow(save, "b_comet", "blue"), "aber nur für ein Fahrzeug")

	# Alter Spielstand: Eingebautes bleibt, nicht eingebaute Farben sind einmal gratis
	var old := SaveGame.new()
	old.tuning = {"pico": {"glow": "red"}, "b_comet": {"glow": "red"}, "ranger": {}}
	old.quests = {"glows": ["red", "green"]}
	for k in 2:
		Rewards.migrate_glows(old)
	check(Rewards.car_has_glow(old, "pico", "red") and Rewards.car_has_glow(old, "b_comet", "red"), "alter Stand: Eingebautes bleibt")
	check(not Rewards.car_has_glow(old, "ranger", "red") and old.quests.glows == ["green"], "alter Stand: Rest einmal gratis")

	# Jedes Auto und Motorrad
	var pose: Dictionary = main.city.nearest_road_pose(Vector3(0, 0, -600))
	var bad := []
	for id in CarData.ORDER + CarData.BIKES:
		save.tune(id)["glow"] = "pink"
		main._spawn_car(id, pose.pos, pose.dir)
		await wait(40)
		var c: Car = main.car
		if c._glow == null or not c._glow.light.light_color.is_equal_approx(Rewards.glow_color("pink")):
			bad.append(id + " leuchtet nicht")
			continue
		# Höhe des Scheins in der Mitte gegen die Straße
		var h: float = c._glow._heights[7]
		var y: float = (c.global_transform * Vector3(0, h, 0)).y
		if absf(y - pose.pos.y) > 0.12:
			bad.append("%s: Schein %.2f m neben der Straße" % [id, y - pose.pos.y])
	print(bad)
	check(bad.is_empty(), "alle %d Fahrzeuge leuchten am Boden" % (CarData.ORDER.size() + CarData.BIKES.size()))

	# Schwebe-Bike: ab Werk blau, Schein bleibt auch gekippt und im Sprung am Boden
	save.tune("b_aether").erase("glow")
	main._spawn_car("b_aether", pose.pos, pose.dir)
	await wait(60)
	var b: Car = main.car
	check(b._glow.light.light_color.is_equal_approx(Car.HOVER_BLUE), "Schwebe-Bike leuchtet ab Werk blau")
	b.set_physics_process(false)
	b.freeze = true
	b.global_position += Vector3(0, 1.0, 0)
	b.rotate_object_local(Vector3.RIGHT, 0.2)
	await wait(4)
	var off := 0.0
	for z in Underglow.NZ:
		var pz := (float(z) / (Underglow.NZ - 1) - 0.5) * b._glow._size.y
		off = maxf(off, absf((b.global_transform * Vector3(0, b._glow._heights[z * 3 + 1], pz)).y - pose.pos.y))
	check(off < 0.12, "Schein bleibt unter dem gekippten Bike am Boden (%.2f m)" % off)
	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	quit(0 if fails.is_empty() else 1)
