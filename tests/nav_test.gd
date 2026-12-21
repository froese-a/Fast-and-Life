extends SceneTree
## Test: keine Polizei-Meldungen, nach dem Abhängen Route zum Hehler, Navi-Linie abschaltbar
var main: Node3D
var frame := 0
var fails := []
var toasts := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			main.crime.message.connect(func(t, _c): toasts.append(t))
			# Ein Auto mit Alarm klauen
			var target: Car = main.crime.parked[0]
			main.crime.steal(target, true)
		20:
			if main.crime.wanted != 1:
				fails.append("keine Fahndung nach Alarm")
			main.crime._wanted_time = 45.0     # Stufe 2 erreicht
		30:
			# Polizei weit weg: abgehängt
			for c in main.crime.cops:
				if is_instance_valid(c):
					c.global_position += Vector3(0, 0, 2000)
			main.crime._seen = true
			main.crime._out_of_sight = 100.0
		40:
			for t in toasts:
				if "Polizei" in t or "Fahndung" in t or "Abgehängt" in t or "Alarm" in t:
					fails.append("Polizei-Meldung: " + t)
			if main.crime.wanted != 0:
				fails.append("nicht abgehängt")
			if not main.nav.has_target or not "Hehler" in main.nav.target_name:
				fails.append("keine Route zum Hehler: %s" % main.nav.target_name)
			print("Meldungen: ", toasts, "  Ziel: ", main.nav.target_name)
			if main.nav._ribbon.mesh == null:
				fails.append("keine Navi-Linie")
			# Die Linie liegt auf der Straße, nicht auf einem Verkehrsauto
			var tc: Node3D = main.traffic.cars[0]
			var gy: float = main.nav._ground_y(main.get_world_3d().direct_space_state, tc.global_position)
			if gy > tc.global_position.y + 0.5:
				fails.append("Navi-Linie springt über Auto: %.1f m" % gy)
		60:
			GameSettings.show_nav_line = false
			main.nav._recalc()
		70:
			if main.nav._ribbon.mesh != null or main.nav._ribbon.visible:
				fails.append("Navi-Linie lässt sich nicht ausschalten")
			if not main.nav.has_target:
				fails.append("Route weg beim Ausschalten der Linie")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
