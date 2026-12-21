extends SceneTree
## Test: Reparaturpaket, Rauch, Schadensring
var main: Node3D
var frame := 0
var fails := []
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	match frame:
		5:
			main.hud._help.visible = false
			main.save.repair_packs = 0
			main.car.damage = 80.0
		20:
			if not main.car._hurt_smoke_heavy.emitting:
				fails.append("kein dichter Rauch bei 80 %")
			if main.car._hurt_smoke_heavy.amount < 1:
				fails.append("Rauch kaputt")
			# Paket einsammeln
			var pk: Node3D = main.packs._packs[0]
			main.car.global_position = pk.global_position
		40:
			if main.save.repair_packs != 1:
				fails.append("Paket nicht eingesammelt: %d" % main.save.repair_packs)
			main.car.damage = 99.0
			main.car._on_hit(null)  # kein Aufprall: nichts
			main.car.damage = 100.0
			main.car.exploded = true
			main.car.explode.emit()
		60:
			if main.save.repair_packs != 0 or main.car.damage != 0.0 or main.car.exploded:
				fails.append("Auto nicht repariert: %s %s" % [main.car.damage, main.save.repair_packs])
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
