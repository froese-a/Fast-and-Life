extends SceneTree
## Test: Aktien und größere Tanks aus alten Spielständen werden einmal als Geld gutgeschrieben,
## heutige Aktien- und Tank-Aufgaben werden gegen neue getauscht
const PATH := "user://stock_payout_test.cfg"
var main: Node3D
var frame := 0
var fails := []


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _initialize() -> void:
	SaveGame.path = PATH
	var cfg := ConfigFile.new()
	cfg.set_value("player", "money", 1000)
	cfg.set_value("bank", "savings", 500.0)
	# 10 Vortex zu 150,50 $, 4 Indexanteile zu 110 $, 3 ohne Kurs (Kaufpreis 90 $)
	cfg.set_value("bank", "shares", {"VRTX": [10, 1200], "VG6": [4, 400], "SAFE": [3, 90]})
	cfg.set_value("bank", "prices", {"VRTX": [120.0, 150.5], "VG6": [100.0, 110.0]})
	# Größerer Tank Stufe 2 beim Pico, dazu alte Füllstände
	cfg.set_value("cars", "tuning", {"pico": {"power": 1, "speed": 0, "tank": 2, "tires": "standard", "tires_owned": ["standard"]}})
	cfg.set_value("cars", "fuel", {"pico": 0.0})
	cfg.set_value("quests", "data", {"daily": {"date": Missions.today(), "bonus": false, "places": [], "cars": [], "swaps": 0, "tasks": [
		{"id": "refuel", "target": 40, "progress": 10.0, "done": false, "reward": {"money": 300}},
		{"id": "stock_profit", "target": 1, "progress": 1.0, "done": true, "reward": {"money": 550}},
		{"id": "swim_m", "target": 100, "progress": 40.0, "done": false, "reward": {"money": 300}}]}})
	cfg.save(PATH)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame < 10:
		return false
	var tank: int = Tuning.price("pico", 800) + Tuning.price("pico", 1800)
	var want := 1000 + 1505 + 440 + 90 + tank
	var s: SaveGame = main.save
	_check(s.money == want, "Gutschrift falsch: %d statt %d" % [s.money, want])
	_check(int(s.savings) == 500, "Sparkonto verändert: %s" % s.savings)
	# Der Hinweis erscheint beim Losfahren, nur einmal
	main._close_start_menu(false)
	_check(main.hud._toast.text.contains(SaveGame.fmt_money(want - 1000 - tank)) and main.hud._toast.text.contains(SaveGame.fmt_money(tank)), "Hinweis fehlt: " + main.hud._toast.text)
	_check(s.stock_payout == 0 and s.tank_payout == 0, "Hinweis käme noch einmal")
	# Aufgaben: keine Aktien mehr, Geschafftes bleibt geschafft, der Rest bleibt unverändert
	var ts: Array = main.missions.tasks()
	var ids := {}
	for t in ts:
		ids[t.id] = true
		_check(not Missions.template(t.id).is_empty(), "alte Aufgabe noch da: " + t.id)
	_check(ids.size() == 3, "Aufgabe doppelt: %s" % [ids.keys()])
	_check(not ts[0].done and ts[1].done, "Geschafft-Haken falsch")
	_check(ts[2].id == "swim_m" and ts[2].progress == 40.0, "andere Aufgabe verändert")
	# Nochmal laden: keine zweite Auszahlung, keine Aktien mehr in der Datei
	s.save_game()
	var again := SaveGame.new()
	again.load_game()
	_check(again.money == want and again.stock_payout == 0 and again.tank_payout == 0, "doppelt ausgezahlt: %d" % again.money)
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	_check(not cfg.has_section_key("bank", "shares"), "Aktien noch im Spielstand")
	_check(not cfg.has_section_key("cars", "fuel") and not s.tuning.pico.has("tank") and s.tuning.pico.power == 1, "Tank noch im Spielstand")
	DirAccess.remove_absolute(PATH)
	print("FEHLER: ", fails if not fails.is_empty() else "keine")
	return true
