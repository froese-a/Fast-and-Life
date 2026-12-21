extends SceneTree
## Test: Verkehr steht nicht dauerhaft still
var main: Node3D
var frame := 0
var moved := {}
var last := {}
func _initialize() -> void:
	SaveGame.disabled = true
	Engine.time_scale = 1.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		for c in main.traffic.cars:
			last[c] = c.global_position
			moved[c] = 0.0
	elif frame > 10:
		for c in main.traffic.cars:
			moved[c] += c.global_position.distance_to(last[c])
			last[c] = c.global_position
	if frame == 9000:
		var still := 0
		for c in main.traffic.cars:
			if moved[c] < 30.0:
				still += 1
		print("STILL ", still, " von ", main.traffic.cars.size())
		print("FEHLER: ", "keine" if still <= 3 else "zu viele stehen")
		quit()
	return false
