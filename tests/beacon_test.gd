extends SceneTree
## Test: Lichtsäulen gibt es nur an Orten mit Aktion, sie stehen auf dem Gehweg, sind dünn, und das Banner kommt von der Straße aus
var main: Node3D
var frame := 0
var fails := []
var todo := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(what: String, q: Vector2) -> void:
	var city: City = main.city
	var d: float = city._nearest_all(q)[0]
	var walk := City.ROAD_W * 0.5
	print("%-34s %5.1f m von der Straßenmitte" % [what, d])
	if d < walk + main.BEACON_R:
		fails.append("%s ragt auf die Fahrbahn (%.1f m)" % [what, d])
	elif d < 24.0 and d > walk + City.SIDEWALK - main.BEACON_R + 0.1:
		fails.append("%s steht nicht auf dem Gehweg (%.1f m)" % [what, d])


func _process(_d: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		for bc in main._beacons:
			var n: String = bc.b.get("name", "Rennstrecke/Anleger")
			_check(n, bc.pos)
			if bc.b.get("kind", "") in ["stunt", "halfpipe", "loop", "airport", "harbor", "police"]:
				if bc.node != null:
					fails.append("Säule ohne Aktion: " + n)
			elif bc.node == null:
				fails.append("Säule fehlt: " + n)
			if not bc.b.is_empty() and main.city._nearest_all(bc.pos)[0] < 12.0:
				todo.append(bc)
				if main.city.building_near(Vector3(bc.pos.x, 0, bc.pos.y), 0.5) != {}:
					fails.append("Säule steht im Gebäude: " + n)
				var l: Vector2 = (bc.pos - bc.b.rect.get_center()).rotated(-float(bc.b.get("rot", 0.0))).abs() - bc.b.rect.size * 0.5
				var gap := Vector2(maxf(l.x, 0.0), maxf(l.y, 0.0)).length()
				if gap > (45.0 if bc.b.kind in ["airport", "harbor"] else 28.0):   # große Gelände
					fails.append("%s: Säule %.0f m vom Gebäude weg" % [n, gap])
		if main.track.distance_to_center(main.race_pillar) < Track.ROAD_WIDTH * 0.5 + main.BEACON_R:
			fails.append("Säule der Rennstrecke steht auf der Strecke")
		for g in main.missions.givers:
			_check("Auftrag " + String(g.def.id), Vector2(g.pos.x, g.pos.z))
		for m in Missions.STORY:
			if String(m.at[0]) in ["node", "building"]:
				var p: Vector3 = main.missions._place(m.at, true)
				_check("Mission " + String(m.id), Vector2(p.x, p.z))
		for k in 200:
			var r: Vector3 = main.missions._place(["random"], true)
			if main.city._nearest_all(Vector2(r.x, r.z))[0] < 8.4:
				fails.append("Zufallsziel auf der Fahrbahn: %s" % r)
		# Banner von beiden Fahrspuren aus
		for bc in todo:
			var pose: Dictionary = main.city.nearest_road_pose(Vector3(bc.pos.x, 0, bc.pos.y))
			var right: Vector3 = pose.dir.cross(Vector3.UP)
			for lane: Vector3 in [pose.pos, pose.pos - right * City.LANE * 2.0]:
				# Auf der anderen Spur darf auch die Säule gegenüber näher sein
				var got: Dictionary = main._beacon_building(lane)
				if got.is_empty() or (lane == pose.pos and got != bc.b):
					fails.append("kein Banner von der Straße: " + bc.b.name)
		print("FEHLER: ", fails if not fails.is_empty() else "keine")
		quit()
	return false
