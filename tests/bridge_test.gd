extends SceneTree
## Test: Auf einer Brücke ist man nicht im Wasser (kein Rauswurf, kein Schwimmen)
var main: Node3D
var frame := 0
var t := 0.0
var step := 0
var fails := []
var deck := Vector3.ZERO
var dir := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(d: float) -> bool:
	frame += 1
	t += d
	if frame < 10:
		return false
	match step:
		0:
			main.hud._help.visible = false
			var city: City = main.city
			for ei in city.edges.size():
				var br: Vector2 = city.edges[ei].bridge
				if br.x < 0.0:
					continue
				var pose: Dictionary = city.pose_at(ei, (br.x + br.y) * 0.5)
				if Terrain.depth(pose.pos.x, pose.pos.z) > 1.0:
					deck = pose.pos
					dir = pose.dir
					break
			if deck == Vector3.ZERO:
				fails.append("keine Brücke über tiefem Wasser gefunden")
				step = 3
				return false
			print("Brücke bei ", deck, " Wassertiefe ", Terrain.depth(deck.x, deck.z))
			main.car.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), deck + Vector3.UP * (City.BRIDGE_H + 1.5))
			main.car.linear_velocity = Vector3.ZERO
			t = 0.0
			step = 1
		1:
			if t < 3.0:
				return false
			print("Auto y=%.2f zu Fuß=%s" % [main.car.global_position.y, main.on_foot])
			if main.on_foot:
				fails.append("auf der Brücke aus dem Auto geworfen")
			else:
				main._exit_car()
			t = 0.0
			step = 2
		2:
			if t < 2.0:
				return false
			if main.walker == null:
				fails.append("keine Figur nach dem Aussteigen")
			else:
				print("Figur y=%.2f schwimmt=%s" % [main.walker.global_position.y, main.walker.swimming])
				if main.walker.swimming:
					fails.append("Figur schwimmt auf der Brücke")
			step = 3
		3:
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
