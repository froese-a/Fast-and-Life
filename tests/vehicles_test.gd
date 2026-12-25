extends SceneTree
## Test für Autohaus, Geländewagen und Federung (ohne Bildschirm):
##   godot --headless --fixed-fps 60 -s tests/vehicles_test.gd
## Prüft: 48 Autos, höhere Seltenheit = teurer und stärker, jedes mit eigener Farbe, Geländewagen kommen im Sand besser voran
## als Straßenautos, Federung hebt oder senkt das Auto.

class Sand:
	extends RefCounted
	func is_on_road(_p: Vector3) -> bool:
		return false
	func nearest_road_pose(p: Vector3) -> Dictionary:
		return {"pos": p, "dir": Vector3(0, 0, 1)}

var fails: Array[String] = []
var cars := []
var f := 0
const SPECS := [["vortex_gt", "standard"], ["mesa_canyon", "standard"], ["mesa_scout", "standard"],
	["pico", "standard"], ["pico", "offroad"], ["pico", "sport"]]


func _initialize() -> void:
	SaveGame.disabled = true
	_check_data()
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 2000)
	cs.shape = bs
	cs.position.y = -0.5
	sb.add_child(cs)
	root.add_child(sb)
	var x := 0.0
	for s in SPECS:
		var c := Car.new()
		c.model_id = s[0]
		c.is_player = false
		c.tune = {"susp": s[1]}
		c.roads = Sand.new()
		c.position = Vector3(x, 0.8, 0)
		x += 8.0
		root.add_child(c)
		cars.append(c)


func _check_data() -> void:
	var order: Array = CarData.ORDER
	if order.size() != 48:
		fails.append("Autohaus hat %d statt 48 Autos" % order.size())
	var seen := {}
	for id in order:
		if seen.has(id):
			fails.append("%s doppelt im Autohaus" % id)
		seen[id] = true
		if not CarData.MODELS.has(id):
			fails.append("%s fehlt in MODELS" % id)
	for i in order.size():
		for j in range(i + 1, order.size()):
			var a: Color = CarData.get_model(order[i]).color
			var b: Color = CarData.get_model(order[j]).color
			var d := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
			if d < 0.1:
				fails.append("Farbe zu ähnlich: %s / %s" % [order[i], order[j]])
	# Höhere Seltenheit ist immer teurer und stärker als jede niedrigere
	for a in order:
		for b in order:
			var ma := CarData.get_model(a)
			var mb := CarData.get_model(b)
			if ma.rarity < mb.rarity and (ma.price >= mb.price or ma.ps >= mb.ps):
				fails.append("%s (%s) ist nicht billiger/schwächer als %s (%s)" % [a, CarData.rarity_name(a), b, CarData.rarity_name(b)])
	var pickups := 0
	var legend_pickup := false
	var legend_jeep := false
	for id in order:
		var m := CarData.get_model(id)
		if m.has("pickup"):
			pickups += 1
			legend_pickup = legend_pickup or m.rarity == 4
		elif float(m.get("offroad", 0.0)) >= 0.8 and m.rarity == 4 and m.mesh == "real/suv_1965":
			legend_jeep = true
	print("Pickups: %d, legendärer Pickup %s, legendärer Jeep %s" % [pickups, legend_pickup, legend_jeep])
	if pickups < 4 or not legend_pickup or not legend_jeep:
		fails.append("Pickups oder legendäre Gelände-Autos fehlen")
	var jeeps := 0
	for id in order:
		if float(CarData.get_model(id).get("offroad", 0.0)) >= 0.8:
			jeeps += 1
	print("Autos im Autohaus: %d, davon geländetauglich: %d" % [order.size(), jeeps])
	if jeeps < 5:
		fails.append("zu wenige Geländewagen (%d)" % jeeps)


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 60:
		for c: Car in cars:
			c.ai_handbrake = false
			c.ai_gas = 1.0
	if f == 60 + 8 * 60:
		var res := {}
		for i in cars.size():
			var c: Car = cars[i]
			var key := "%s/%s" % SPECS[i]
			res[key] = {"kmh": c.speed_kmh, "y": c.global_position.y}
			print("%-24s Sand nach 8 s: %5.1f km/h, Höhe %.3f" % [key, c.speed_kmh, c.global_position.y])
		if res["mesa_canyon/standard"].kmh <= res["vortex_gt/standard"].kmh:
			fails.append("Geländewagen im Sand nicht schneller als Sportwagen")
		if res["pico/offroad"].kmh <= res["pico/standard"].kmh:
			fails.append("Geländefahrwerk hilft im Sand nicht")
		if res["pico/offroad"].y <= res["pico/standard"].y + 0.03:
			fails.append("Geländefahrwerk hebt das Auto nicht an")
		if res["pico/sport"].y >= res["pico/standard"].y:
			fails.append("Sportfahrwerk senkt das Auto nicht")
		print("FEHLER: keine" if fails.is_empty() else "FEHLER: " + ", ".join(fails))
		return true
	return false
