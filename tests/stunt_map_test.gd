extends SceneTree
## Test: Stuntpark ohne andere Spieler (keine Verbindung, alle Bahnen mit Sprung und Geld, Garagen, Karte)
##   godot --headless --fixed-fps 60 -s tests/stunt_map_test.gd -- --karte=stunt

var main: Node3D
var frame := 0
var fails := []
var lane := -1
var lane_t := 0.0
var meters := 0.0
var money := 0


func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _at(kind: String) -> void:
	for bc in main._beacons:
		if bc.b.get("kind", "") == kind:
			var pose: Dictionary = main.nearest_road_pose(Vector3(bc.pos.x, 0, bc.pos.y))
			main.car.place_at(Vector3(bc.pos.x, 0, bc.pos.y + 3.0), pose.dir)
			return
	fails.append("keine Lichtsäule für " + kind)


func _process(d: float) -> bool:
	frame += 1
	match frame:
		5:
			_check(Gfx.site == "stunt" and Gfx.online == "", "Test ohne --karte=stunt gestartet")
			_check(main.city is OnlineMap and main.online == null and main.hud.online_hud == null, "Online-Teile sind da")
			_check(main.traffic.cars.is_empty() and main.pedestrians.people.is_empty() and main.crime.parked.is_empty(), "Verkehr, Fußgänger oder geparkte Autos da")
			_check(main.missions.givers.is_empty(), "Auftraggeber da")
			var kinds: Array = main.markers.map(func(m): return m.kind)
			kinds.sort()
			_check(kinds == ["bank", "garage", "halfpipe", "home", "loop"], "Orte auf der Karte: %s" % [kinds])
			var pillars: Array = main._beacons.filter(func(bc): return bc.node != null).map(func(bc): return bc.b.kind)
			pillars.sort()
			_check(pillars == ["bank", "garage", "home"], "Lichtsäulen: %s" % [pillars])
			_check(main.nitros.bottles.size() == OnlineMap.NITRO_SPOTS.size(), "Nitro-Flaschen: %d" % main.nitros.bottles.size())
			_check(not main.start_menu._car_label.text.contains("Online") and main.start_menu._car_label.text.contains("Anlauf"), "falscher Hinweis im Startmenü")
		90:
			_check(paused, "Startmenü hält das Spiel nicht an")
			main.start_menu.play.emit()
		100:
			_at("home")
		130:
			_check(main._zone == "home", "Garage nicht erreichbar (%s)" % main._zone)
			main._open_home()
			main.save.owned.append("vortex_gt")
			main._on_select("vortex_gt")
			main._close_home()
			_check(main.car.model_id == "vortex_gt", "Autowechsel klappt nicht")
			_at("garage")
		160:
			_check(main._zone == "garage", "Turbo Garage nicht erreichbar (%s)" % main._zone)
			main._open_garage()
			main._close_garage()
			_at("bank")
		162:
			_check(main._zone == "bank", "Bank nicht erreichbar (%s)" % main._zone)
			main.save.money = 100
			main.save.savings = 5000.0
			main._open_bank()
			main.bank_ui._bank(-1000)
			_check(main.save.money == 1100 and int(main.save.savings) == 4000, "Abheben klappt nicht")
			main._close_bank()
			main._open_map()
		165:
			main._close_map()
			main._open_missions()
		170:
			main._close_missions()
			_check(main.taxi.refusal() != "", "Taxi im Stuntpark")
			main._open_start_menu()
		230:
			_check(paused, "Pause hält das Spiel nicht an")
			main.start_menu.play.emit()
		240:
			main.missions.jumped.connect(func(m: float, _pay: int): meters = maxf(meters, m))
			_next_lane()
	if frame > 240 and lane < OnlineMap.JUMPS.size():
		lane_t += d
		Input.action_press("gas", 1.0)
		if lane_t > 14.0 or (meters > 0.0 and lane_t > 9.0):
			print("Bahn %d: %.0f m, %d $" % [lane + 1, meters, main.save.money - money])
			_check(meters >= 5.0 and main.save.money > money, "Bahn %d: kein Sprung mit Geld" % (lane + 1))
			_next_lane()
	elif lane == OnlineMap.JUMPS.size():
		Input.action_release("gas")
		lane_t += d
		if lane_t < 0.1:
			main.car.explode.emit()
		if lane_t > 12.0:
			_check(main.car.visible and main.is_on_road(main.car.global_position), "nach Totalschaden kein Auto im Park")
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
			quit(0 if fails.is_empty() else 1)
			return true
	return false


## Mit dem vollen Anlauf vom Rand des Platzes auf die erste Rampe der nächsten Bahn
func _next_lane() -> void:
	lane += 1
	lane_t = 0.0
	meters = 0.0
	money = main.save.money
	if lane >= OnlineMap.JUMPS.size():
		return
	main.car.damage = 0.0
	var j: Array = OnlineMap.JUMPS[lane][0]
	main.car.place_at(Vector3(j[0] - j[1] * 150.0, 0, OnlineMap.LANE_Z0 + lane * OnlineMap.LANE_GAP), Vector3(j[1], 0, 0))
