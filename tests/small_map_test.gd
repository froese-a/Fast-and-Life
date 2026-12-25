extends SceneTree
## Test nur für die kleine Karte: Hafen, Flughafen, Rennstrecke und Bergwerk sind weg, nichts führt
## noch dorthin, der Stunt-Park ist da und direkt hinter der Stadt beginnen die Hügel.
##   godot --headless --fixed-fps 60 -s tests/small_map_test.gd -- --karte=klein
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			_check(Gfx.small_map, "Test ohne --karte=klein gestartet")
			_check_places()
			_check_missions()
			_check_hills()
			# Fahrverbot: das Auto kommt aus der Stadt heraus, dorthin wo Straße ist
			main.car.place_at(main.city.dealer_pos, Vector3(0, 0, 1))
			main.stvo.ban_time = 60.0
		60:
			var p: Vector3 = main.car.global_position
			_check(not main.city.in_city(p) and main.city.road_dist(Vector2(p.x, p.z)) < 7.0, "Fahrverbot setzt das Auto falsch ab: %s" % p)
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false


func _check_places() -> void:
	var gone := ["race", "airport", "harbor", "hangar", "mine"]
	for m in main.markers:
		_check(not m.kind in gone, "Noch auf der Karte: %s" % m.name)
		_check(WorldMap.WORLD.has_point(Vector2(m.pos.x, m.pos.z)), "Außerhalb der Karte: %s" % m.name)
	_check(main.markers.any(func(m): return m.kind == "stunt"), "Stunt-Park fehlt")
	for kind in ["dealer", "bank", "garage", "police", "casino", "fence", "home", "clothes", "paint"]:
		_check(main.markers.any(func(m): return m.kind == kind), "Ort fehlt: " + kind)
	var stunt: Vector3 = main._building_pos("stunt")
	var path: PackedVector3Array = main.nav.find_path(main.city.dealer_pos, stunt)
	_check(path.size() > 5, "Kein Weg zum Stunt-Park")
	# Boote klauen geht hier, der Hangar fehlt: es darf keine Route dorthin geben
	var boat: Boat = main.theft.berths[0].boat
	boat.owner_state = "hot"
	main.riding = boat
	main.theft.route_to_hangar()
	_check(not main.nav.has_target, "Route zum Hangar, den es hier nicht gibt")
	main.riding = null
	boat.owner_state = "private"


func _check_missions() -> void:
	for m in Missions.story():
		for at: Array in [m.at, m.get("to", [])]:
			_check(at.is_empty() or not at[0] in ["race", "mine", "site"], "Mission geht hier nicht: %s" % m.id)
	for d in Missions.daily_pool():
		_check(not d[1] in ["race", "air"] and d[0] != "mine", "Tagesaufgabe geht hier nicht: %s" % d[0])
	# Offene Aufgabe von der großen Karte wird getauscht, eine geschaffte bleibt
	var ts: Array = main.missions.tasks()
	ts[0].merge({"id": "race_win", "target": 1, "progress": 0.0, "done": false}, true)
	ts[1].merge({"id": "lap", "target": 2, "progress": 2.0, "done": true}, true)
	main.missions._replace_retired()
	_check(ts[0].id != "race_win", "Rennaufgabe wird nicht getauscht")
	_check(ts[1].id == "lap" and ts[1].done, "Geschaffte Aufgabe ging verloren")


## Häuser und Straßen stehen eben, spätestens 60 m dahinter geht es bergauf
func _check_hills() -> void:
	for b: Array in Terrain.BUILT:
		var c: Vector2 = b[0]
		_check(absf(Terrain.height(c.x, c.y)) < 1.4 or Terrain.water_dist(c.x, c.y) < 20.0, "Nicht eben: %s" % c)
	var dry := 0
	var flat := 0
	for k in 72:
		var dir := Vector2.from_angle(TAU * k / 72)
		var p := City.DOWNTOWN + dir * 1000.0
		# Von außen auf die Stadt zu, bis es noch 60 m bis zum nächsten Haus sind
		while Terrain.BUILT.all(func(b): return b[0].distance_to(p) - b[1] > 60.0):
			p -= dir * 5.0
		if Terrain.water_dist(p.x, p.y) < 80.0:
			continue
		dry += 1
		if Terrain.height(p.x, p.y) < 3.0:
			flat += 1
			print("Flach bei ", p, ", Höhe ", Terrain.height(p.x, p.y), ", Wasser ", Terrain.water_dist(p.x, p.y))
	print("Richtungen ohne Wasser: %d, davon flach: %d" % [dry, flat])
	_check(dry > 40 and flat == 0, "Hügel fangen zu spät an: %d von %d Richtungen" % [flat, dry])
