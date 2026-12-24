extends SceneTree
## Test: Rennen mit 1 bis 5 Sternen (Auswahl, Startgeld, Preisgeld, Tempo der Bots).
##   godot --headless --fixed-fps 120 -s tests/race_test.gd
## Optional anderes Auto und nur eine Sternezahl: ... -s tests/race_test.gd -- vortex_gt 4

var main: Node3D
var frame := 0
var stars := 0
var last_stars := Race.LEVELS.size()
var t := 0.0
var times := []
var bot_avg := []
var results := []         ## [Platz, Preisgeld, Geld dazubekommen]
var money_before := 0
var fails := []
var stuck_t := 0.0
var resets := 0


func _initialize() -> void:
	SaveGame.disabled = true
	seed(7)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _physics_process(delta: float) -> bool:
	frame += 1
	if frame == 5:
		var args := preload("res://tests/test_args.gd").own()
		if args.size() > 0:
			main.save.owned.append(args[0])
			main._on_select(args[0])
		if args.size() > 1:
			last_stars = int(args[1])
			stars = last_stars - 1
	if frame < 10:
		return false
	if frame == 10:
		_check_menu()
		_check_mission()
		# Aufgaben zahlen bei einem Podestplatz extra, hier zählt nur das Preisgeld
		main.race.finished.disconnect(main.missions._on_race_finished)
		main.race.finished.connect(func(place: int, prize: int): results = [place, prize, main.save.money - money_before])
		_next_race()
		return false
	t += delta
	money_before = main.save.money
	var race: Race = main.race
	if race.state == Race.State.DONE:
		race._t = 0.0          # Rennen offen halten, bis alle Bots im Ziel sind
	_drive()
	for r in race.racers:
		if r.bot and r.done and not r.has("t"):
			r["t"] = t
			times.append(t)
			print("   %s %.1f s" % [r.car.model_id, t])
	if (times.size() == Race.BOTS and not results.is_empty()) or t > 600.0:
		_check_race()
		race._cleanup()
		if stars == last_stars:
			for i in range(1, bot_avg.size()):
				if bot_avg[i] >= bot_avg[i - 1]:
					fails.append("Bots mit %d Sternen nicht schneller als mit %d" % [i + 1, i])
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
			return true
		_next_race()
	return false


func _check_menu() -> void:
	main.save.money = 60
	main._open_race()
	var ui: RaceUI = main.race_ui
	if ui == null or not main.ui_blocked():
		fails.append("Auswahl öffnet sich nicht")
		return
	ui.select(1)
	if ui._start.disabled:
		fails.append("1 Stern bei 60 $ nicht wählbar")
	ui.select(5)
	if not ui._start.disabled:
		fails.append("5 Sterne ohne genug Geld wählbar")
	ui.closed.emit()
	if main.race_ui != null or not main.car.controls_enabled or main.save.money != 60:
		fails.append("Schließen ohne Rennen klappt nicht")
	main._start_race(5)
	if main.race.is_active():
		fails.append("Rennen ohne Startgeld gestartet")


## Der Große Preis zählt erst ab 3 Sternen
func _check_mission() -> void:
	var m: Missions = main.missions
	for def in Missions.STORY:
		if def.id == "s_final":
			m.active = def.duplicate(true)
	main.race.stars = 2
	m._on_race_finished(1, 0)
	if m.active.is_empty():
		fails.append("Rennen mit 2 Sternen beendet den Großen Preis")
	main.race.stars = 3
	m._on_race_finished(1, 0)
	if not m.active.is_empty():
		fails.append("Sieg mit 3 Sternen schafft den Großen Preis nicht")


## Start über das Menü, so wie im Spiel
func _next_race() -> void:
	stars += 1
	t = 0.0
	times = []
	results = []
	main.save.money = 5000
	main._open_race()
	main.race_ui.select(stars)
	main.race_ui._start.pressed.emit()
	if not main.race.is_active() or main.race.stars != stars or main.save.race_stars != stars:
		fails.append("Rennen mit %d Sternen startet nicht richtig" % stars)
	_check_models()
	if main.save.money != 5000 - Race.level(stars).fee:
		fails.append("Startgeld bei %d Sternen falsch" % stars)


## Gegner fahren verschiedene Autos, deren Seltenheit zu den Sternen passt
func _check_models() -> void:
	var seen := {}
	for r in main.race.racers:
		if r.bot == null:
			continue
		var id: String = r.car.model_id
		seen[id] = true
		if CarData.get_model(id).rarity != stars - 1 or CarData.is_bike(id) or id == main.car.model_id:
			fails.append("Falsches Gegnerauto bei %d Sternen: %s" % [stars, id])
	if seen.size() < Race.BOTS - 1:
		fails.append("Zu wenig verschiedene Gegnerautos bei %d Sternen" % stars)


func _check_race() -> void:
	if times.size() < Race.BOTS or results.is_empty():
		fails.append("%d Sterne: nicht alle im Ziel" % stars)
		bot_avg.append(INF)
		return
	var sum := 0.0
	for x in times:
		sum += x
	bot_avg.append(sum / times.size())
	# Mit einem gewöhnlichen Auto soll man 2 Sterne leicht gewinnen
	if stars <= 2 and CarData.get_model(main.car.model_id).rarity == 0 and results[0] != 1:
		fails.append("Mit %s bei %d Sternen nur Platz %d" % [main.car.model_id, stars, results[0]])
	var lv := Race.level(stars)
	print("%s: Bots %.1f bis %.1f s, Mittel %.1f s, Testfahrer Platz %d, Preisgeld %d, %d mal zurückgesetzt" % [Race.stars_text(stars), times.min(), times.max(), bot_avg[-1], results[0], results[1], resets])
	resets = 0
	if results[1] != lv.prizes[results[0] - 1] or results[2] != results[1]:
		fails.append("Preisgeld bei %d Sternen falsch" % stars)


## Einfacher Testfahrer für das Auto des Spielers
func _drive() -> void:
	var car: Car = main.car
	var track: Track = main.track
	for a in ["gas", "brake", "steer_left", "steer_right"]:
		Input.action_release(a)
	var off := track.offset_of(car.global_position)
	# Neben der Strecke festgefahren: zurücksetzen, wie ein Spieler mit der Taste R
	stuck_t = stuck_t + 1.0 / Engine.physics_ticks_per_second if absf(car.speed_kmh) < 3.0 and main.race.state != Race.State.COUNTDOWN else 0.0
	if stuck_t > 4.0:
		stuck_t = 0.0
		resets += 1
		car.place_at(track.sample(off).pos, track.sample(off).dir)
	var s := track.sample(off + 10.0 + absf(car.speed_kmh) * 0.12)
	# Langsamere Gegner überholen, statt hinten aufzufahren
	var right: Vector3 = s.dir.cross(Vector3.UP).normalized()
	var lateral := 0.0
	for r in main.race.racers:
		var rel: Vector3 = r.car.global_position - car.global_position
		var ahead := rel.dot(car.global_basis.z)
		if r.car != car and ahead > 0.0 and ahead < 25.0 and absf(rel.dot(right)) < 2.8:
			var other: Vector3 = r.car.global_position - track.sample(track.offset_of(r.car.global_position)).pos
			lateral = -3.5 if other.dot(right) > 0.0 else 3.5
	var to := car.to_local(s.pos + right * lateral)
	var steer := clampf(atan2(to.x, to.z) * 2.5, -1.0, 1.0)
	Input.action_press("steer_left" if steer > 0.0 else "steer_right", absf(steer))
	var curv := absf(track.sample(off + 10.0).dir.signed_angle_to(track.sample(off + 45.0).dir, Vector3.UP))
	var target := clampf(car.top_speed_kmh - curv * 260.0, 55.0, car.top_speed_kmh)
	if car.speed_kmh < target:
		Input.action_press("gas", 1.0)
	elif car.speed_kmh > target + 8.0:
		Input.action_press("brake", 1.0)
