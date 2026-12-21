extends SceneTree
## Totalschaden: Auto explodiert bei 100 %, kostet Geld und kommt repariert zurück.
var main: Node3D
var frame := 0
var money_before := 0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main.save.money = 5000
		money_before = main.save.money
		main.car.damage = 99.0
		main.car.exploded = false
		# harter Aufprall simulieren
		main.car._prev_vel = Vector3(0, 0, 30)
		main.car.linear_velocity = Vector3.ZERO
		main.car._on_hit(null)
	if frame == 40:
		print("visible nach Explosion: ", main.car.visible, "  damage ", main.car.damage)
	if frame == 400:
		print("Geld: ", money_before, " -> ", main.save.money, "  Schaden ", main.car.damage, "  sichtbar ", main.car.visible, "  controls ", main.car.controls_enabled)
		var ok: bool = main.save.money < money_before and main.car.visible and main.car.damage < 100.0
		print("FEHLER: keine" if ok else "FEHLER: Totalschaden-Ablauf falsch")
		return true
	return false
