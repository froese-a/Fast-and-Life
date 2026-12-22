extends SceneTree
## Mehrere Autos nebeneinander: es wird das Auto gewählt, vor dessen Tür man steht.
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(label: String, want: Node3D, pos: Vector3, look: Vector3) -> void:
	main.walker.global_position = pos
	main.walker.look_at(pos - look, Vector3.UP)   # Figur schaut entlang +z
	var cand: Dictionary = main._door_candidate()
	var ok: bool = cand.get("node") == want
	print("%s: %s" % [label, "richtig" if ok else "FALSCH (%s)" % str(cand.get("type", "keins"))])
	if not ok:
		fails.append(label)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			main._exit_car()
		20:
			var parked: Array = main.crime.parked
			if parked.size() < 3:
				fails.append("zu wenige geparkte Autos")
			else:
				# drei Autos dicht nebeneinander (2,6 m Abstand), weit weg vom eigenen Auto
				var base: Vector3 = main.car.global_position + Vector3(40, 0, 0)
				base.y = Terrain.height(base.x, base.z)
				var a: Car = parked[0]
				var b: Car = parked[1]
				var c: Car = parked[2]
				for i in 3:
					var n: Car = [a, b, c][i]
					n.global_transform = Transform3D(Basis.IDENTITY, base + Vector3(i * 2.6, 0.6, 0))
				main.car.global_position += Vector3(0, 0, -30)
				# An der rechten Seite von B (zwischen B und C), Blick zu B
				_check("Zwischen B und C, Blick zu B", b, base + Vector3(2.6 + 1.3, 0.5, 0.0), Vector3(-1, 0, 0))
				_check("Zwischen B und C, Blick zu C", c, base + Vector3(2.6 + 1.3, 0.5, 0.0), Vector3(1, 0, 0))
				# Vor der Motorhaube von A, aber neben B (Mitte von B ist näher als die von A)
				_check("Hinten an C, schräg", c, base + Vector3(5.2 + 0.4, 0.5, -2.9), Vector3(0, 0, 1))
				# Ein Auto weiter als 5 m, ein anderes direkt daneben: früher gab es keins
				var far: Car = parked[0]
				far.global_transform = Transform3D(Basis.IDENTITY, base + Vector3(0, 0.6, 0))
				b.global_transform = Transform3D(Basis.IDENTITY, base + Vector3(30, 0.6, 0))
				c.global_transform = Transform3D(Basis.IDENTITY, base + Vector3(30, 0.6, 7))
				_check("Nahes Auto hinter weiterem in der Liste", c, base + Vector3(31.5, 0.5, 7), Vector3(-1, 0, 0))
			print("Pfeil sichtbar: ", main._door_marker != null)
		30:
			if main._door_marker == null or not main._door_marker.visible:
				fails.append("Pfeil über dem gewählten Auto fehlt")
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	return false
