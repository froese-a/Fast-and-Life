extends SceneTree
## Test: Verkehr steht nicht dauerhaft still
var main: Node3D
var frame := 0
var moved := {}
var last := {}
var active_frames := {}
func _initialize() -> void:
	SaveGame.disabled = true
	Engine.time_scale = 1.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		# Mitten in die Stadt, damit Autos in der Nähe und im Bild fahren
		var n: Vector3 = main.city.node_pos(3, 3)
		main.car.place_at(n + Vector3(City.LANE, 0, 30), Vector3(0, 0, -1))
		main.car.freeze = true
	if frame == 10:
		for c in main.traffic.cars:
			last[c] = c.global_position
			moved[c] = 0.0
			active_frames[c] = 0
	elif frame > 10:
		for c in main.traffic.cars:
			moved[c] += c.global_position.distance_to(last[c])
			last[c] = c.global_position
			if c.active:
				active_frames[c] += 1
	if frame == 9000:
		# Nur Autos zählen, die mindestens 25 s fahren durften (die anderen ruhen außer Sicht).
		# Es sollen auch etliche Autos ruhen, sonst spart der Sparmodus nichts.
		var still := 0
		var counted := 0
		var resting := 0
		for c in main.traffic.cars:
			if active_frames[c] < 1500:
				if active_frames[c] == 0:
					resting += 1
				continue
			counted += 1
			if moved[c] < 10.0:
				still += 1
		print("STILL ", still, " von ", counted, " fahrenden (", resting, " ruhen außer Sicht)")
		# Auf der kleinen Karte fährt nur halb so viel Verkehr
		var ok := still <= 2 and counted >= (1 if Gfx.small_map else 3) and resting >= 10
		print("FEHLER: ", "keine" if ok else ("zu viele stehen" if still > 2 else "zu wenige fahren"))
		quit()
	return false
