extends SceneTree
## Polizeiaufmerksamkeit: Menschen zählen wenig, Autos mehr, Upgrades senken sie.
## Dazu die Fähigkeiten im Laden: kaufen, Wirkung auf Verletzung und Ausdauer.
## Mit Ordner als Argument (-- <ordner>) werden Bilder gespeichert (braucht ein Fenster).
var main: Node3D
var frame := 0
var fails := []
var out_dir := ""
var tc: Node3D


func _initialize() -> void:
	var args := preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		out_dir = args[0]
		DirAccess.make_dir_recursive_absolute(out_dir)
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


## Wie viele Treffer bis zum ersten Stern
func _hits_to_star(ped: bool) -> int:
	var crime: Crime = main.crime
	crime.set_wanted(0)
	for k in 20:
		if ped:
			main.pedestrians.knocked.emit(Vector3.ZERO, 40.0)
		else:
			var other := Node3D.new()
			main.add_child(other)
			main.car.rammed.emit(other, 40.0)
			main.car.rammed.emit(other, 40.0)     # derselbe Unfall zählt nur einmal
		if crime.wanted > 0:
			crime.set_wanted(0)
			return k + 1
	return 99


func _process(_d: float) -> bool:
	frame += 1
	var crime: Crime = main.crime
	var save: SaveGame = main.save
	match frame:
		10:
			main.hud._help.visible = false
			var p := _hits_to_star(true)
			var a := _hits_to_star(false)
			print("Treffer bis zum Stern: Menschen %d, Autos %d" % [p, a])
			_check(p == 3, "Menschen: %d statt 3 Treffer" % p)
			_check(a == 2, "Autos: %d statt 2 Treffer" % a)
			crime.on_car_rammed(main, 90.0)
			_check(crime.wanted == 1, "harter Aufprall ohne Stern")
			crime.set_wanted(0)
			# Echter Zusammenstoß mit einem geparkten Auto
			tc = crime.parked[0]
			var side: Vector3 = tc.global_basis.z
			main.car.place_at(tc.global_position - side * 9.0, side)
			main.car.linear_velocity = side * 12.0
		100:
			print("Aufmerksamkeit nach echtem Unfall: %.2f, Fahndung %d" % [crime.attention, crime.wanted])
			_check(crime.attention > 0.5 or crime.wanted > 0, "echter Unfall zählt nicht")
			_save("attention_hud")
			crime._calm_time = 100.0
			crime.attention = 0.5
		200:
			_check(crime.attention < 0.5, "Aufmerksamkeit sinkt nicht")
			# Laden: Fähigkeiten kaufen
			save.money = 0
			_check(not Skills.buy(save, "police"), "Kauf ohne Geld möglich")
			save.money = 1000000
			main._open_clothes()
			main.clothes_ui.show_tab("skills")
			_check(Skills.buy(save, "health") and Skills.buy(save, "stamina") and Skills.buy(save, "police") and Skills.buy(save, "police"), "Kauf klappt nicht")
			_check(save.money == 1000000 - 2000 - 1500 - 4000 - 9000, "falscher Preis")
			main.clothes_ui._refresh_skills()
		215:
			_save("skills_shop")
			main._close_clothes()
			for k in 10:
				Skills.buy(save, "police")
			_check(Skills.level(save, "police") == 5 and Skills.next_price(save, "police") == -1, "Höchststufe stimmt nicht")
			var p2 := _hits_to_star(true)
			var a2 := _hits_to_star(false)
			print("Voll ausgebaut: Menschen %d, Autos %d" % [p2, a2])
			_check(p2 > 3 and a2 > 2, "Upgrade senkt die Aufmerksamkeit nicht")
			main.person_health = 100.0
			main.hurt_person(50.0)
			_check(absf(main.person_health - 60.0) < 0.5, "Gesundheit wirkt nicht (%.1f)" % main.person_health)
			_check(Skills.drain_factor(save) < 0.8, "Ausdauer wirkt nicht")
			# Schwaches Auto: Polizei langsamer als du, starkes Auto: volle Leistung
			crime.set_wanted(1)
			main.car.speed_kmh = 80.0
			crime._match_cops_to_player()
			var cop: Car = crime.cops[0]
			var pc: Car = main.car
			print("Schwaches Auto: du %d km/h, Polizei %d km/h" % [pc.top_speed_kmh, cop.top_speed_kmh])
			_check(cop.top_speed_kmh < pc.top_speed_kmh and cop.engine_force_max / cop.mass < pc.engine_force_max / pc.mass, "Polizei bei schwachem Auto zu stark")
			pc.top_speed_kmh = 330.0
			pc.engine_force_max = 17000.0
			crime._match_cops_to_player()
			_check(absf(cop.top_speed_kmh - 235.0) < 0.1, "Polizei bei starkem Auto zu schwach")
			crime.set_wanted(0)
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			return true
	return false


func _save(name: String) -> void:
	if out_dir != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
