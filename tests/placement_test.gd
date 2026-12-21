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
	print("Ampeln: ", city._lights.size(), "  Rampen: ", city.ramps.size())
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	quit()
	return false
