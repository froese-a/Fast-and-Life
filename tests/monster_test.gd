extends SceneTree
## Test für den Monstertruck (ohne Bildschirm):
##   godot --headless --fixed-fps 60 -s tests/monster_test.gd
## Prüft: 1,3 Mio. und legendär, schneller auf 100 als jedes andere Auto, springt über alle Rampen im
## Stunt-Park, landet im Park auf den Rädern und ohne Schaden, kippt in engen Kurven nicht um,
## schiebt ein geparktes Auto weg, ohne abzuheben,
## steht nirgends geparkt und fährt nicht als Rennbot.
const ID := "grizzly_titan"
var main: Node3D
var car: Car
var fails: Array[String] = []
var f := 0
var phase := 0
var k := 0
var t := 0.0
var top := 0.0
var air := 0.0
var takeoff := Vector3.ZERO
var best := 0.0
var land := Vector3.ZERO
var tilt := 1.0
var times := {}
var yaw0 := Vector3.ZERO
var turned := false
var other: Car
var ids := ["halcyon_phantom", ID]


func _initialize() -> void:
	SaveGame.disabled = true
	var m := CarData.get_model(ID)
	if m.price != 1300000 or m.rarity != 4 or not CarData.ORDER.has(ID):
		fails.append("Preis, Seltenheit oder Autohaus falsch")
	for id in CarData.ORDER:
		if id != ID and CarData.zero_to_100(id) <= CarData.zero_to_100(ID):
			fails.append("%s beschleunigt besser" % id)
	var rng := RandomNumberGenerator.new()
	for i in 5000:
		if CarData.random_parked(rng) == ID:
			fails.append("steht geparkt herum")
			break
	for i in 50:
		if Race.bot_models(5, "pico").has(ID):
			fails.append("fährt als Rennbot")
			break
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _use(id: String) -> void:
	main._spawn_car(id, Vector3(0, 0, 0), Vector3(0, 0, 1))
	car = main.car
	car.controls_enabled = true


func _process(d: float) -> bool:
	f += 1
	if f < 5:
		return false
	var c: City = main.city
	t += d
	if phase == 0:      # 0 auf 100 im Stunt-Park, freie Bahn zwischen den Rampen
		if car == null or t < 0.0:
			if car == null:
				_use(ids[k])
				var a := City.STUNT_C + Vector2(-155, -38).rotated(City.STUNT_ROT)
				var dir := Vector2(1, 0).rotated(City.STUNT_ROT)
				car.place_at(Vector3(a.x, 0, a.y), Vector3(dir.x, 0, dir.y))
				t = -2.0
			return false
		Input.action_press("gas", 1.0)
		if car.speed_kmh >= 100.0 or t > 8.0:
			times[ids[k]] = t
			print("%s: 0 auf 100 in %.2f s" % [ids[k], t])
			k += 1
			if k < ids.size():
				Input.action_release("gas")
				car = null
				return false
			if times[ID] >= times["halcyon_phantom"] or times[ID] > 3.0:
				fails.append("beschleunigt nicht stark genug")
			phase = 1
			k = -1
			t = 99.0
		return false
	if phase == 1:      # alle Rampen
		if t > 9.0:
			if k >= 0:
				var ok := c.in_stunt_park(Vector2(land.x, land.z))
				print("Rampe %d: Höhe %.1f m, Weite %.1f m, Neigung %.2f, Schaden %.1f, im Park %s" % [k, top, best, tilt, car.damage, ok])
				if best < 8.0:
					fails.append("Rampe %d: kein richtiger Sprung" % k)
				if not ok:
					fails.append("Rampe %d: Landung außerhalb" % k)
				if tilt < 0.6:
					fails.append("Rampe %d: umgekippt" % k)
				if car.damage > 0.5:
					fails.append("Rampe %d: Schaden %.0f" % [k, car.damage])
			k += 1
			if k >= 7:
				phase = 2
				t = 0.0
				tilt = 1.0
				var a := City.STUNT_C + Vector2(-130, 17).rotated(City.STUNT_ROT)
				car.place_at(Vector3(a.x, 0, a.y), Vector3(1, 0, 0))
				yaw0 = car.global_basis.z
				return false
			t = 0.0
			top = 0.0
			best = 0.0
			air = 0.0
			tilt = 1.0
			car.damage = 0.0
			var r: Dictionary = c.ramps[k]
			car.place_at(r.pos - r.dir * 40.0, r.dir)
		if best < 8.0:
			# In der Luft vom Gas: sonst macht er einen Backflip (siehe tests/flip_test.gd)
			Input.action_press("gas", 1.0 if air == 0.0 else 0.0)
			Input.action_release("brake")
		else:
			Input.action_release("gas")
			Input.action_press("brake", 1.0 if car.speed_kmh > 5.0 else 0.0)
		tilt = minf(tilt, car.global_basis.y.y)
		var up := true
		for w in car.front_wheels + car.rear_wheels:
			up = up and not w.is_in_contact()
		if up:
			if air == 0.0:
				takeoff = car.global_position
			air += d
			top = maxf(top, car.global_position.y - car.show_lift())
		else:
			if air > 0.6 and best == 0.0:
				land = car.global_position
				best = Vector2(land.x - takeoff.x, land.z - takeoff.z).length()
			air = 0.0
		return false
	if phase == 3:      # geparktes Auto rammen
		Input.action_release("steer_left")
		Input.action_press("gas", 1.0)
		top = maxf(top, car.global_position.y - car.show_lift())
		tilt = minf(tilt, car.global_basis.y.y)
		if t > 4.0:
			var moved := other.global_position.distance_to(takeoff)
			print("Gerammt: Auto %.1f m weggeflogen, Truck höchstens %.1f m hoch, Neigung %.2f, Schaden %.1f" % [moved, top, tilt, car.damage])
			if moved < 5.0 or top > 2.0 or tilt < 0.7:
				fails.append("Rammen klappt nicht")
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			return true
		return false
	# Enge Kurve mit Vollgas
	Input.action_release("brake")
	Input.action_press("gas", 1.0 if car.speed_kmh < 90.0 else 0.0)
	Input.action_press("steer_left", 1.0 if t > 1.0 else 0.0)
	tilt = minf(tilt, car.global_basis.y.y)
	turned = turned or car.global_basis.z.dot(yaw0) < 0.0
	if t > 6.0:
		print("Enge Kurve: Neigung %.2f" % tilt)
		if tilt < 0.85 or not turned:
			fails.append("kippt in der Kurve oder lenkt nicht")
		phase = 3
		t = 0.0
		top = 0.0
		tilt = 1.0
		car.damage = 0.0
		var a := City.STUNT_C + Vector2(-100, 17).rotated(City.STUNT_ROT)
		var dir := Vector2(1, 0).rotated(City.STUNT_ROT)
		car.place_at(Vector3(a.x, 0, a.y), Vector3(dir.x, 0, dir.y))
		other = Car.new()
		other.model_id = "t_sedan"
		other.is_player = false
		main.add_child(other)
		takeoff = Vector3(a.x + dir.x * 30.0, 0, a.y + dir.y * 30.0)
		other.place_at(takeoff, Vector3(-dir.y, 0, dir.x))
		other.freeze = true
	return false
