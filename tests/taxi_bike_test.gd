extends SceneTree
## Taxifahrt: Mit dem Motorrad steigt kein Fahrgast ein, mit dem Auto schon.
var main: Node3D
var frame := 0
var fails := []
var pick := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			var g := {}
			for gv in main.missions.givers:
				if String(gv.def.type) == "taxi":
					g = gv
					break
			if g.is_empty():
				# keine Taxi-Säule in der Welt: Auftrag direkt aus der Liste nehmen
				for d in main.missions.JOBS if "JOBS" in main.missions else []:
					pass
				fails.append("keine Taxi-Säule gefunden")
			else:
				main.missions.accept(g)
				pick = main.missions.active.pickup
				main._spawn_car("b_zip", pick + Vector3(0, 0.3, 0), Vector3(0, 0, 1))
		60:
			print("Motorrad am Fahrgast: Phase ", main.missions.active.get("phase"))
			if int(main.missions.active.get("phase", -1)) != 0:
				fails.append("Fahrgast steigt aufs Motorrad")
			main._spawn_car("pico", pick + Vector3(0, 0.3, 0), Vector3(0, 0, 1))
		110:
			print("Auto am Fahrgast: Phase ", main.missions.active.get("phase"))
			if int(main.missions.active.get("phase", -1)) != 1:
				fails.append("Fahrgast steigt nicht ins Auto")
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	return false
