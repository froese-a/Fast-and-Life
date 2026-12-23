extends SceneTree
## Test: Karte nur mit der Rennstrecke (nichts aus der Stadt, Garage, Tuning, Tanken, Rennen, Karte)
##   godot --headless --fixed-fps 60 -s tests/track_map_test.gd -- --karte=strecke

var main: Node3D
var frame := 0
var fails := []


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
		if bc.b.get("kind", "race") == kind:
			var pose: Dictionary = main.nearest_road_pose(Vector3(bc.pos.x, 0, bc.pos.y))
			main.car.place_at(pose.pos, pose.dir)
			return
	fails.append("keine Lichtsäule für " + kind)


func _press(action: String) -> void:
	Input.action_press(action)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			_check(Gfx.track_only, "Test ohne --karte=strecke gestartet")
			_check(main.city is RacePark and main.city.edges.is_empty(), "es gibt Straßen der Stadt")
			_check(main.traffic.cars.is_empty() and main.pedestrians.people.is_empty() and main.crime.parked.is_empty(), "Verkehr, Fußgänger oder geparkte Autos da")
			_check(main.airport == null and main.harbor == null and main.hangar == null and main.fleet == null and main.boats == null, "Flughafen oder Hafen da")
			var kinds: Array = main.markers.map(func(m): return m.kind)
			kinds.sort()
			_check(kinds == ["fuel", "garage", "home", "race"], "Orte auf der Karte: %s" % [kinds])
			_check(main.nitros.bottles.size() == Nitros.TRACK_COUNT, "Nitro-Flaschen: %d" % main.nitros.bottles.size())
			_check(RacePark.PIT.has_point(Vector2(main.car.global_position.x, main.car.global_position.z)), "Start nicht in der Boxengasse")
			for st in main.fuel.stations:
				_check(absf(st.x) < 300.0 and absf(st.z) < 300.0, "Tankstelle weit weg: %s" % st)
			# Strecke und Boxengasse sind eben, außen herum Hügel, nirgends Wasser
			for k in 100:
				var p: Vector3 = main.track.sample(main.track.length * k / 100.0).pos
				_check(is_zero_approx(Terrain.height(p.x, p.z)), "Strecke nicht eben bei %s" % p)
			_check(Terrain.height(0, 560) > 40.0 and Terrain.height(560, 0) > 40.0, "keine Berge am Rand")
			_check(Terrain.water_cells(Vector2.ZERO, 2000.0).is_empty(), "Wasser auf der Karte")
		90:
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
			_check(RacePark.PIT.has_point(Vector2(main.car.global_position.x, main.car.global_position.z)), "neues Auto nicht in der Boxengasse")
			_press("interact")
		135:
			_check(main.interior != null, "Garage lässt sich nicht betreten")
			main._exit_interior()
			main._enter_own_car()
			_at("garage")
		165:
			_check(main._zone == "garage", "Turbo Garage nicht erreichbar (%s)" % main._zone)
			main._open_garage()
			main._close_garage()
			_check(main.car.controls_enabled, "Auto nach der Turbo Garage gesperrt")
			main._open_map()
		170:
			main._close_map()
			main._open_missions()
		175:
			main._close_missions()
			main.nav.set_target(main.fuel.stations[0], "Tankstelle")
			_check(main.nav.route.size() > 1, "keine Route zur Tankstelle")
			main.nav.clear_target()
			main.car.place_at(main.fuel.stations[0], Vector3.RIGHT)
		200:
			_check(main._zone == "fuel", "Tanken klappt nicht (%s)" % main._zone)
			_check(main.taxi.refusal() != "", "Taxi auf der Rennstrecke")
			_at("race")
			var pose: Dictionary = main.track.sample(main.track.length - 60.0)
			main.car.place_at(pose.pos, pose.dir)
		230:
			_check(main._zone == "race", "Rennen nicht erreichbar (%s)" % main._zone)
			main.save.money = 5000
			main._open_race()
			main.race_ui.start_requested.emit(2)
			_check(main.race.is_active() and main.race.racers.size() == Race.BOTS + 1, "Rennen startet nicht")
		1000:
			var far := 0
			for r in main.race.racers:
				if r.bot and r.progress > 150.0:
					far += 1
			_check(far >= Race.BOTS - 1, "nur %d Bots fahren" % far)
			main.race.abort()
			main.car.explode.emit()
		1200:
			_check(main.car.visible and main.car.global_position.length() < 400.0, "nach Totalschaden kein Auto")
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
			return true
	Input.action_release("interact") if frame != 130 else null
	return false
