extends SceneTree
## Test: Ampeln stehen neben der Fahrbahn, Rampen überlappen keine fremde Straße
var main: Node3D
var frame := 0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	var city = main.city
	var fails := []
	var half: float = city.ROAD_W * 0.5
	var bad_l := 0
	for l in city._lights:
		var p: Vector3 = l.home.origin
		var d: float = city._nearest_all(Vector2(p.x, p.z))[0]
		if d < half + 0.4:
			bad_l += 1
	if bad_l > 0:
		fails.append("%d von %d Ampeln auf der Fahrbahn" % [bad_l, city._lights.size()])
	var bad_r := 0
	for r in city.ramps:
		for q: Vector2 in r.corners:
			var hit: Array = city._nearest_all(q)
			if hit[0] < half - 0.2:
				bad_r += 1
				print("Rampe bei ", r.pos, " überlappt Straße ", hit[1], " (", snappedf(hit[0], 0.1), " m)")
				break
	if bad_r > 0:
		fails.append("%d von %d Rampen überlappen eine Straße" % [bad_r, city.ramps.size()])
	# Palmen, Felsen und Kakteen stehen nie auf einer Fahrbahn
	var bad_p := 0
	for p: Vector3 in city.palm_spots:
		if _blocks_road(p):
			bad_p += 1
			print("Palme auf der Straße: ", p)
	if bad_p > 0:
		fails.append("%d von %d Palmen auf der Straße" % [bad_p, city.palm_spots.size()])
	var bad_d := 0
	for mi in main.find_children("*", "MultiMeshInstance3D", true, false):
		if not mi.get_parent() is Decoration:
			continue
		var mm: MultiMesh = mi.multimesh
		for k in mm.instance_count:
			var box: AABB = mm.get_instance_transform(k) * mm.mesh.get_aabb()
			var hit := false
			for q in 9:
				var c := box.position + Vector3(box.size.x * (q % 3), 0, box.size.z * (q / 3)) * 0.5
				hit = hit or (c.y > -10.0 and _blocks_road(c))
			if hit:
				bad_d += 1
				print("Stein, Kaktus oder Reifen auf der Straße: ", box.get_center())
	if bad_d > 0:
		fails.append("%d Steine, Kakteen oder Reifen auf der Straße" % bad_d)
	print("Ampeln: ", city._lights.size(), "  Rampen: ", city.ramps.size())
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	quit()
	return false


func _blocks_road(p: Vector3) -> bool:
	return main.city._nearest_all(Vector2(p.x, p.z))[0] < City.ROAD_W * 0.5 + 0.6 \
		or main.track.distance_to_center(p) < Track.ROAD_WIDTH * 0.5 + 0.6
