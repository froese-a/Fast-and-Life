extends SceneTree
## Test: Änderungen vom Admin (web/admin.js) wirken richtig auf den Spielstand und das laufende Spiel
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func value(field: String, v: float) -> String:
	return main.save.apply_admin({"art": "wert", "feld": field, "wert": v})


func _process(_d: float) -> bool:
	frame += 1
	if frame != 10:
		return false
	var s: SaveGame = main.save
	check(not main.start_menu.admin_button.visible, "Admin-Knopf ohne Admin sichtbar")
	check(value("geld", 999999999999.0).contains("999.999.999.999 $") and s.money == 999999999999, "großer Betrag: %d" % s.money)
	value("geld", 500.0)
	s.apply_admin({"art": "geld_plus", "wert": 250.0})
	check(s.money == 750, "Geld setzen und schenken: %d" % s.money)
	value("sparen", 1000.0)
	value("police", 99.0)
	value("nitro", 9.0)
	value("punkte", 50.0)
	check(s.savings == 1000.0 and s.skills.police == 5 and s.nitros == 3 and s.points == StVO.MAX_POINTS - 1, "Werte falsch begrenzt")
	value("stellplaetze", 1.0)
	s.apply_admin({"art": "auto_dazu", "auto": "ranger"})
	s.apply_admin({"art": "auto_dazu", "auto": "gibtsnicht"})
	check(s.owned == ["pico", "ranger"] and s.garage_slots == 2, "Auto schenken: %s, %d Plätze" % [s.owned, s.garage_slots])
	s.tune("ranger").power = 3
	s.apply_admin({"art": "auto_weg", "auto": "ranger"})
	check(s.owned == ["pico"] and not s.tuning.has("ranger") and not s.admin_restart, "Auto löschen")
	s.apply_admin({"art": "auto_dazu", "auto": "ranger"})
	s.apply_admin({"art": "auto_weg", "auto": "pico"})
	check(s.current == "ranger" and s.admin_restart, "aktuelles Auto löschen: %s" % s.current)
	s.apply_admin({"art": "auto_weg", "auto": "ranger"})
	check(s.owned == ["pico"] and s.current == "pico", "letztes Auto gelöscht: %s" % [s.owned])
	s.admin_restart = false
	# Laufendes Spiel: Anzeige und Auto ziehen mit
	main.car.damage = 60.0
	main.car.fuel = 3.0
	s.apply_admin({"art": "reparieren"})
	s.admin_notes.append("Hallo")
	main._on_admin_changes()
	check(main.car.damage == 0.0 and main.car.fuel == main.car.fuel_capacity, "Auto auf der Straße nicht repariert")
	check(main.hud._money.text == "750 $" and main.hud._toast.text == "Hallo", "Anzeige nicht aufgefrischt")
	s.profile = {"name": "Andi", "bild": ""}
	s.apply_admin({"art": "neustart"})
	check(s.money == SaveGame.START_MONEY and s.skills.is_empty() and s.savings == 0.0 and s.profile.name == "Andi" and s.admin_restart, "Zurücksetzen")
	s.apply_admin({"art": "profil_weg"})
	check(s.profile.name == "", "Profil zurücksetzen")
	check(s.apply_admin({"art": "unbekannt"}) == "" and s.apply_admin({}) == "", "unbekannter Auftrag")
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	quit()
	return true
