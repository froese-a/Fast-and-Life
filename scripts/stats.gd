class_name Stats
extends RefCounted
## Spielerstatistik: Spielzeit, Polizei, Fahren, Rennen. Liegt in save.stats und damit im Spielstand.
## Die Werte zeigen das Startmenü (StatsUI) und der Admin-Bereich (web/admin.js).

## Gruppe, Wert, Beschriftung, Art. tools/build_admin_data.py liest diese Liste für den Admin-Bereich.
const LIST := [
	["Spielzeit", "time_today", "Heute gespielt", "zeit"],
	["Spielzeit", "time", "Gesamtspielzeit", "zeit"],
	["Spielzeit", "days", "Tage gespielt", "zahl"],
	["Polizei", "busts", "Von der Polizei geschnappt", "zahl"],
	["Polizei", "escape", "Polizei abgehängt", "zahl"],
	["Polizei", "steal", "Autos geklaut", "zahl"],
	["Polizei", "fence", "Beim Hehler verkauft", "zahl"],
	["Polizei", "ped_hit", "Fußgänger angefahren", "zahl"],
	["Polizei", "fines", "Strafen insgesamt", "geld"],
	["Fahren", "drive_km", "Gefahren", "km"],
	["Fahren", "top_speed", "Höchstes Tempo", "kmh"],
	["Fahren", "wrecks", "Totalschäden", "zahl"],
	["Fahren", "jump", "Sprünge", "zahl"],
	["Fahren", "best_jump", "Weitester Sprung", "m"],
	["Fahren", "flip", "Saltos", "zahl"],
	["Fahren", "loop", "Loopings", "zahl"],
	["Fahren", "drift_s", "Gedriftet", "zeit"],
	["Rennen", "races", "Rennen gefahren", "zahl"],
	["Rennen", "wins", "Rennen gewonnen", "zahl"],
	["Rennen", "best_lap", "Beste Runde", "runde"],
	["Rennen", "events", "Events geschafft", "zahl"],
	["Rennen", "events_5", "Events mit 5 Sternen", "zahl"],
	["Unterwegs", "walk_km", "Zu Fuß", "km"],
	["Unterwegs", "swim_km", "Geschwommen", "km"],
	["Unterwegs", "boat_km", "Mit dem Boot", "km"],
	["Unterwegs", "fly_km", "Geflogen", "km"],
	["Aufträge und Kasino", "mission", "Aufträge geschafft", "zahl"],
	["Aufträge und Kasino", "casino_win", "Im Kasino gewonnen", "geld"],
]
## Messwerte aus Missions._add, die in die Statistik gehen: Messwert -> [Wert, Faktor]
const EVENTS := {
	"escape": ["escape", 1.0], "steal": ["steal", 1.0], "ped_hit": ["ped_hit", 1.0],
	"drive_km": ["drive_km", 1.0], "jump": ["jump", 1.0], "drift_s": ["drift_s", 1.0],
	"flip": ["flip", 1.0], "loop": ["loop", 1.0],
	"race_finish": ["races", 1.0], "walk_m": ["walk_km", 0.001], "swim_m": ["swim_km", 0.001],
	"boat_km": ["boat_km", 1.0], "fly_km": ["fly_km", 1.0], "mission": ["mission", 1.0],
	"casino_win": ["casino_win", 1.0],
}


## Alle Werte. Beim ersten Mal übernimmt die Statistik, was der Spielstand schon weiß.
static func data(save: SaveGame) -> Dictionary:
	var s := save.stats
	if not s.has("since"):
		s["since"] = _today()
		s["races"] = save.races_won
		s["steal"] = save.cars_stolen
		s["mission"] = Rewards.data(save).done.size()
	return s


static func add(save: SaveGame, id: String, amount := 1.0) -> void:
	var s := data(save)
	s[id] = float(s.get(id, 0.0)) + amount


## Aus Missions._add
static func event(save: SaveGame, id: String, amount: float) -> void:
	if EVENTS.has(id):
		add(save, EVENTS[id][0], amount * EVENTS[id][1])


static func best(save: SaveGame, id: String, v: float) -> void:
	var s := data(save)
	if v > float(s.get(id, 0.0)):
		s[id] = v


## Gespielte Zeit. Das Startmenü und die Pause zählen nicht.
static func play(save: SaveGame, delta: float) -> void:
	var s := data(save)
	var day := _today()
	if s.get("last_day", "") != day:
		s["last_day"] = day
		s["days"] = int(s.get("days", 0)) + 1
		s["time_today"] = 0.0
	# Nach einem Tabwechsel im Browser kann ein einzelner Schritt sehr lang sein
	var step := minf(delta, 1.0)
	s["time"] = float(s.get("time", 0.0)) + step
	# Gehört zu last_day, frühere Tage werden nicht aufgehoben
	s["time_today"] = float(s.get("time_today", 0.0)) + step


## Vor dem Speichern und Anzeigen: Werte übernehmen, die woanders im Spielstand gezählt werden
static func sync(save: SaveGame) -> Dictionary:
	var s := data(save)
	s["wins"] = save.races_won
	if s.get("last_day", "") != _today():
		s["time_today"] = 0.0      # heute noch nicht gespielt
	s["fence"] = save.cars_stolen
	s["fines"] = save.fines_total + int(s.get("bust_fines", 0))
	s["best_lap"] = save.best_lap
	s["best_jump"] = float(save.quests.get("best_jump", 0.0))
	return s


## Ein Wert als Text. web/admin.js (statText) schreibt ihn genauso.
static func text(v: float, kind: String) -> String:
	match kind:
		"zeit":
			var m := int(v / 60.0)
			return "%s Std. %d Min." % [_number(m / 60), m % 60] if m >= 60 else "%d Min." % m
		"km":
			return SaveGame.fmt_decimal(v, 1) + " km"
		"m":
			return SaveGame.fmt_decimal(v, 1) + " m"
		"kmh":
			return "%d km/h" % roundi(v)
		"geld":
			return SaveGame.fmt_money(int(v))
		"runde":
			if v <= 0.0:
				return "noch keine"
			var cs := roundi(v * 100.0)
			return "%d:%02d,%02d" % [cs / 6000, cs / 100 % 60, cs % 100]
	return _number(int(v))


static func _number(v: int) -> String:
	return SaveGame.fmt_money(v).trim_suffix(" $")


static func since_text(save: SaveGame) -> String:
	var d := str(data(save).since).split("-")
	return "Gezählt seit dem %s.%s.%s" % [d[2], d[1], d[0]] if d.size() == 3 else ""


static func _today() -> String:
	return Time.get_date_string_from_system()
