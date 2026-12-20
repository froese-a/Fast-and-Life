class_name SaveGame
extends RefCounted
## Spielstand: Geld, gekaufte Autos, aktuelles Auto, Bestzeit.
## Wird lokal gespeichert (im Browser im Speicher der Webseite).

const PATH := "user://fast_and_life.cfg"
const START_MONEY := 3000

var money := START_MONEY
var owned: Array = ["pico"]
var current := "pico"
var best_lap := -1.0
var races_won := 0


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	money = cfg.get_value("player", "money", START_MONEY)
	owned = cfg.get_value("player", "owned", ["pico"])
	current = cfg.get_value("player", "current", "pico")
	races_won = cfg.get_value("player", "races_won", 0)
	best_lap = cfg.get_value("laps", "best", -1.0)
	if not owned.has(current):
		current = owned[0] if not owned.is_empty() else "pico"


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "money", money)
	cfg.set_value("player", "owned", owned)
	cfg.set_value("player", "current", current)
	cfg.set_value("player", "races_won", races_won)
	cfg.set_value("laps", "best", best_lap)
	cfg.save(PATH)


static func fmt_money(v: int) -> String:
	# 12345 -> "12.345 $"
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " $"
