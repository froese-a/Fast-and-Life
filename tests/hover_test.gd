extends SceneTree
## Schwebe-Bike (ohne Bildschirm):
##   godot --headless --fixed-fps 120 -s tests/hover_test.gd      (auch mit -- --karte=klein)
## Prüft: schwebt 50 cm hoch, fährt vom Ufer über den See und wieder an Land, geht nicht unter,
## Aus- und Einsteigen auf dem Wasser, normale Motorräder gehen weiter unter, nie geparkt zu finden.
const ID := "b_aether"
var main: Node3D
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func check(ok: bool, text: String) -> void:
	print(("ok    " if ok else "FEHLT ") + text)
	if not ok:
		fails.append(text)


func wait(sec: float) -> void:
	for k in int(sec * Engine.physics_ticks_per_second):
		await physics_frame


## Unterkante des sichtbaren Bikes
func bottom(c: Car) -> float:
	return (c._model.global_transform * CarModel.aabb(c._model)).position.y


func _run() -> void:
	await wait(0.5)
	main.hud._help.visible = false
	var m := CarData.get_model(ID)
	check(m.price > 2000000 and m.rarity == 4, "legendär und über 2 Millionen $")
	for r in 5:
		check(CarData.BIKES.filter(func(id): return CarData.get_model(id).rarity == r).size() >= 2, "mindestens zwei Motorräder: %s" % CarData.RARITY_NAMES[r])
	var rng := RandomNumberGenerator.new()
	var seen := false
	for k in 20000:
		seen = seen or CarData.random_parked(rng) == ID
	check(not seen, "steht nie geparkt herum")

	# Im Stand auf der Straße
	var street: Dictionary = main.nearest_road_pose(Vector3(0, 0, -300))
	main._spawn_car(ID, street.pos, street.dir)
	await wait(2.5)
	var c: Car = main.car
	var gap: float = bottom(c) - street.pos.y
	check(gap > 0.4 and gap < 0.6, "schwebt %.2f m über der Straße" % gap)

	# Mit Vollgas quer über einen See, vom Ufer bis wieder an Land
	var lake: Array = Terrain.LAKES[1]
	var mid := Vector3(lake[0].x, 0, lake[0].y)
	c.place_at(mid + Vector3(0, Terrain.WATER_Y, 0), Vector3(1, 0, 0))
	await wait(2.0)
	gap = bottom(c) - Terrain.WATER_Y
	check(gap > 0.4 and gap < 0.6, "schwebt %.2f m über dem Wasser" % gap)
	Input.action_press("gas", 0.6)
	var wet := 0.0
	var low := INF
	var from := c.global_position
	for k in 20 * 120:
		await physics_frame
		if c.speed_kmh > 80.0:
			Input.action_release("gas")
		else:
			Input.action_press("gas", 0.6)
		if Terrain.depth_at(c.global_position) <= 0.0 or main.on_foot:
			break
		wet += 1.0 / 120.0
		low = minf(low, bottom(c) - Terrain.WATER_Y)
	Input.action_release("gas")
	check(not main.on_foot and wet > 1.5, "%.1f s und %.0f m über Wasser gefahren, %d km/h" % [wet, from.distance_to(c.global_position), c.speed_kmh])
	var shore := c.global_position
	check(low > 0.2, "nie eingetaucht (tiefster Punkt %.2f m)" % low)
	Input.action_press("brake")
	for k in 6 * 120:
		await physics_frame
		if c.speed_kmh < 1.0:
			break
	Input.action_release("brake")
	check(c.global_basis.y.y > 0.8 and c.damage < 1.0, "aufrecht und ohne Schaden am Ufer (Schaden %.1f, %.0f m vom Wasser)" % [c.damage, shore.distance_to(c.global_position)])
	check(Terrain.depth_at(c.global_position) <= 0.0, "steht an Land")

	# Auf dem Wasser aussteigen, schwimmen, wieder aufsteigen
	c.place_at(mid + Vector3(0, Terrain.WATER_Y, 0), Vector3(1, 0, 0))
	await wait(1.5)
	main._unstuck_car()
	await wait(1.0)
	check(Terrain.depth_at(c.global_position) > 0.4, "Aufstellen lässt es auf dem Wasser")
	main._exit_car()
	await wait(2.0)
	check(main.walker.swimming, "Figur schwimmt nach dem Aussteigen")
	check(bottom(c) - Terrain.WATER_Y > 0.4, "Bike bleibt über dem Wasser")
	var cand: Dictionary = main._door_candidate()
	check(cand.get("type", "") == "own", "Wiedereinsteigen angeboten")
	main._enter_own_car()
	await wait(0.5)
	check(not main.on_foot, "wieder aufgestiegen")

	# Ein normales Motorrad geht weiter unter
	main._spawn_car("b_dirt", mid, Vector3(1, 0, 0))
	await wait(4.0)
	check(main.on_foot, "normales Motorrad fährt nicht über Wasser")
	print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
	quit(0 if fails.is_empty() else 1)
