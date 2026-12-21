extends SceneTree
## Test: Der Kontostand geht nie ins Minus
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		var s: SaveGame = main.save
		s.money = -2500           # alter Spielstand im Minus
		if s.money != 0:
			fails.append("Minus nicht auf 0 gesetzt: %d" % s.money)
		s.money = 300
		main.pay_fine("Test-Strafe", 1000)
		if s.money != 0:
			fails.append("Strafe drückt ins Minus: %d" % s.money)
		s.money = 300
		s.money -= 50
		if s.money != 250:
			fails.append("normales Bezahlen kaputt: %d" % s.money)
		print("FEHLER: ", fails if not fails.is_empty() else "keine")
		quit()
	return false
