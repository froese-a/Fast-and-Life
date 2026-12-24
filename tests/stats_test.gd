extends SceneTree
## Test: Spielerstatistik zählt, liegt im Spielstand und steht im Startmenü
## Mit "-- --bild=<datei.png>" (und Bildschirm) wird das Fenster fotografiert.
var main: Node3D
var frame := 0
var fails := []
var time_before := 0.0


func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _process(_d: float) -> bool:
	frame += 1
	var s: SaveGame = main.save
	match frame:
		20:
			check(float(s.stats.get("time", 0.0)) == 0.0, "Zeit im Startmenü zählt mit")
			main.start_menu.play.emit()
		140:
			check(float(s.stats.time) > 0.5 and s.stats.days == 1, "Spielzeit: %s" % [s.stats])
			main.crime.set_wanted(2)
			main.crime._busted()
			main.missions._add("walk_m", 500.0)
			main.missions._add("drive_km", 12.34)
			main.race.finished.emit(1, 100)
			Stats.play(s, 900.0)
			check(is_equal_approx(s.stats.time_today, s.stats.time), "heutige Spielzeit: %s" % [s.stats])
			# Neuer Tag: heute fängt bei 0 an, gesamt läuft weiter
			var old := SaveGame.new()
			old.stats = {"since": "2020-01-01", "last_day": "2020-01-01", "days": 1, "time": 500.0, "time_today": 300.0}
			Stats.play(old, 0.5)
			check(old.stats.time_today == 0.5 and old.stats.time == 500.5 and old.stats.days == 2, "neuer Tag: %s" % [old.stats])
			old.stats.last_day = "2020-01-01"
			check(Stats.sync(old).time_today == 0.0, "Zeit von einem früheren Tag steht als heute da")
			check(float(s.stats.time) < 60.0, "langer Tabwechsel zählt als Spielzeit")
		150:
			check(s.stats.busts == 1 and s.stats.get("escape", 0.0) == 0.0, "Geschnappt: %s" % [s.stats])
			var v := Stats.sync(s)
			check(v.fines == 1000 and v.races == 1 and v.wins == 1 and is_equal_approx(v.walk_km, 0.5) and v.drive_km >= 12.34, "Werte: %s" % [v])
			for row in Stats.LIST:
				check(Stats.text(float(v.get(row[1], 0.0)), row[3]) != "", "kein Text: %s" % row[1])
			check(Stats.text(3660.0 * 24, "zeit") == "24 Std. 24 Min." and Stats.text(83.456, "runde") == "1:23,46" and Stats.text(1234.0, "zahl") == "1.234", "Texte falsch")
			_check_saved(s)
			main.hud.pause_pressed.emit()
		200:
			s.stats.merge({"time": 45296.0, "time_today": 4500.0, "days": 9, "busts": 17.0, "escape": 23.0, "steal": 31.0, "drive_km": 412.6, "top_speed": 318.0, "wrecks": 6.0, "jump": 88.0, "drift_s": 754.0, "casino_win": 48200.0}, true)
			main.start_menu.stats_button.pressed.emit()
		230:
			check(main.start_menu.stats_ui != null, "Statistik geht nicht auf")
			var seen: Array = main.start_menu.stats_ui.find_children("*", "Label", true, false).map(func(l): return l.text)
			check(seen.has("Von der Polizei geschnappt") and seen.has("17") and seen.has("12 Std. 34 Min.") and seen.has("Heute gespielt") and seen.has("1 Std. 15 Min."), "Werte fehlen im Fenster")
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--bild="):
					root.get_texture().get_image().save_png(a.substr(7))
			time_before = s.stats.time
			main.start_menu.stats_ui.closed.emit()
		240:
			check(main.start_menu.stats_ui == null and s.stats.time == time_before, "Fenster geht nicht zu")
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--bild="):
					root.get_texture().get_image().save_png(a.substr(7).replace(".png", "-menue.png"))
			s.apply_admin({"art": "neustart"})
			check(Stats.sync(s).get("busts", 0) == 0, "Zurücksetzen lässt die Statistik stehen")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false


## Speichern und laden, dazu ein alter Spielstand ohne Statistik
func _check_saved(s: SaveGame) -> void:
	var old_path := SaveGame.path
	SaveGame.path = "user://stats_test.cfg"
	SaveGame.disabled = false
	s.save_game()
	var again := SaveGame.new()
	again.load_game()
	check(again.stats.get("busts", 0) == 1, "nicht gespeichert: %s" % [again.stats])
	var cfg := ConfigFile.new()
	cfg.set_value("player", "races_won", 4)
	cfg.set_value("player", "cars_stolen", 3)
	cfg.save(SaveGame.path)
	var old := SaveGame.new()
	old.load_game()
	var v := Stats.sync(old)
	check(v.wins == 4 and v.races == 4 and v.steal == 3 and v.fence == 3, "alter Spielstand: %s" % [v])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	SaveGame.path = old_path
	SaveGame.disabled = true
