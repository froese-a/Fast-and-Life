class_name SaveGame
extends RefCounted
## Spielstand: Geld, gekaufte Autos, aktuelles Auto, Bestzeit.
## Wird lokal gespeichert (im Browser im Speicher der Webseite). Wer sich anmeldet (web/konto.js),
## hat den Spielstand im Konto: dann übernimmt web/konto.js das Laden und Speichern.

static var path := "user://fast_and_life.cfg"   ## Tests nehmen eine eigene Datei
const START_MONEY := 3000

## Für automatische Tests: nichts laden und nichts speichern
static var disabled := false

## Im Browser: Ist das Spiel in mehreren Tabs offen, speichert jeder Tab alle paar Sekunden
## seinen eigenen Stand und überschreibt den der anderen (so gingen z. B. gekaufte Autos
## verloren). Deshalb speichert nur der zuletzt geöffnete Tab. Der Tab merkt sich das über
## localStorage, das alle Tabs gemeinsam sehen.
const TAB_KEY := "fast_and_life_tab"
static var _tab_id := ""
## true, sobald ein anderer Tab das Spiel übernommen hat (dieser Tab speichert dann nicht mehr)
static var other_tab := false
## true, wenn mit demselben Konto auf einem anderen Gerät gespielt wird (other_tab gilt dann auch)
static var other_device := false

## Kontostand: nie unter 0. Strafen, Abschleppen usw. ziehen höchstens ab, was da ist;
## ein alter Spielstand im Minus wird beim Laden auf 0 gesetzt.
var money: int = START_MONEY:
	set(v):
		money = maxi(v, 0)
var owned: Array = ["pico"]
var current := "pico"
var best_lap := -1.0
var races_won := 0
var race_stars := Race.DEFAULT_STARS   ## zuletzt gewählte Sterne im Rennen
# Phase 3
var stvo_on := false            ## Regelfahren nach StVO an/aus
var points := 0                 ## Punkte in "Flensburg"
var fines_total := 0            ## Summe aller Bußgelder
var tuning := {}                ## Auto-ID -> {engine, brakes, tires, suspension, weight, color}
var damage := {}                ## Auto-ID -> Schaden 0..100
var garage_slots := 4           ## Stellplätze in der eigenen Garage
var savings := 0.0              ## Sparkonto
var stock_payout := 0           ## beim Laden für alte Aktien gutgeschrieben (nur für den Hinweis)
var tank_payout := 0            ## beim Laden für ausgebaute größere Tanks erstattet (nur für den Hinweis)
var cars_stolen := 0
var repair_packs := 0           ## gefundene Reparaturpakete
var nitros := 0                 ## Nitro-Flaschen im Vorrat
var shirts: Array = [0]         ## gekaufte Hemden (Nummern in GameSettings.SHIRTS)
var skills := {}                ## Fähigkeiten der Figur -> Stufe (siehe Skills)
var hangar := Hangar.default_data()   ## eigener Hangar: Bootsplätze, Boote, Fluggeräte
var profile := {"name": "", "bild": ""}   ## Benutzername und Profilbild (JPEG als Base64)
var admin_notes: Array[String] = []   ## Hinweise zu Änderungen vom Admin, noch nicht angezeigt
var admin_restart := false      ## Admin-Änderung, für die das laufende Spiel neu laden muss
var admin_repair := false       ## Admin hat alle Autos repariert: auch das Auto auf der Straße
var stats := {}                 ## Spielerstatistik (siehe Stats)
var quests := {}                ## Tagesaufgaben, Missionen, Sonderlacke, Unterboden, Gutscheine


## Diesen Tab als den speichernden Tab eintragen (beim Laden)
static func claim_tab() -> void:
	if not OS.has_feature("web"):
		return
	_tab_id = "%d-%d" % [Time.get_ticks_usec(), randi()]
	JavaScriptBridge.eval("localStorage.setItem('%s', '%s')" % [TAB_KEY, _tab_id], true)


## Darf dieser Tab noch speichern? Nein, wenn danach ein anderer Tab das Spiel geöffnet hat
static func owns_tab() -> bool:
	if _tab_id == "" or not OS.has_feature("web"):
		return true
	var v: Variant = JavaScriptBridge.eval("localStorage.getItem('%s')" % TAB_KEY, true)
	return v == null or str(v) == _tab_id


## Die Webseiten-Seite der Speicherung (web/konto.js), außerhalb des Browsers null
static func konto() -> JavaScriptObject:
	return JavaScriptBridge.get_interface("Konto") if OS.has_feature("web") else null


func _read(cfg: ConfigFile) -> int:
	var k := konto()
	if k != null:
		var answer := str(k.laden())
		if answer.begins_with("text:"):
			return cfg.parse(answer.substr(5))
	return cfg.load(path)


func _write(cfg: ConfigFile) -> void:
	var k := konto()
	match int(k.speichern(cfg.encode_to_text())) if k != null else 0:
		0:
			cfg.save(path)
		2:
			other_tab = true
			other_device = true


func load_game() -> void:
	if disabled:
		return
	claim_tab()
	var cfg := ConfigFile.new()
	if _read(cfg) != OK:
		return
	money = cfg.get_value("player", "money", START_MONEY)
	owned = cfg.get_value("player", "owned", ["pico"])
	current = cfg.get_value("player", "current", "pico")
	races_won = cfg.get_value("player", "races_won", 0)
	race_stars = clampi(cfg.get_value("player", "race_stars", Race.DEFAULT_STARS), 1, Race.LEVELS.size())
	best_lap = cfg.get_value("laps", "best", -1.0)
	stvo_on = cfg.get_value("stvo", "on", false)
	points = cfg.get_value("stvo", "points", 0)
	fines_total = cfg.get_value("stvo", "fines_total", 0)
	tuning = cfg.get_value("cars", "tuning", {})
	damage = cfg.get_value("cars", "damage", {})
	garage_slots = cfg.get_value("cars", "garage_slots", 4)
	savings = cfg.get_value("bank", "savings", 0.0)
	cars_stolen = cfg.get_value("player", "cars_stolen", 0)
	repair_packs = cfg.get_value("cars", "repair_packs", 0)
	nitros = clampi(cfg.get_value("cars", "nitros", 0), 0, Nitros.MAX)
	shirts = cfg.get_value("player", "shirts", [0])
	skills = cfg.get_value("player", "skills", {})
	profile = cfg.get_value("player", "profile", profile)
	quests = cfg.get_value("quests", "data", {})
	stats = cfg.get_value("stats", "data", {})
	hangar = cfg.get_value("hangar", "data", Hangar.default_data())
	# Getankt wird nicht mehr: gekaufte größere Tanks ausbauen und einmalig den Preis erstatten
	tank_payout = 0
	for id in tuning:
		tank_payout += Tuning.remove_tank(id, tuning[id])
		Tuning.migrate(tuning[id])
	Rewards.migrate_glows(self)
	if not owned.has(current):
		current = owned[0] if not owned.is_empty() else "pico"
	# Die Börse gibt es nicht mehr: alte Aktien einmalig als Geld gutschreiben. Gleich speichern,
	# dann stehen sie nicht mehr im Spielstand und werden nicht doppelt ausgezahlt.
	stock_payout = _stock_value(cfg.get_value("bank", "shares", {}), cfg.get_value("bank", "prices", {}))
	if stock_payout + tank_payout > 0:
		money += stock_payout + tank_payout
		save_game()
	take_admin_changes()
	admin_restart = false     # es wird ja gerade erst geladen
	admin_repair = false


## Änderungen vom Admin (web/admin.js) abholen, ausführen und sofort speichern.
## Mit dem Speichern gelten sie als erledigt und kommen nicht noch einmal.
func take_admin_changes() -> bool:
	var k := konto()
	if k == null or other_tab or not owns_tab():
		return false
	var list: Variant = JSON.parse_string(str(k.auftraege()))
	if not list is Array or list.is_empty():
		return false
	for a in list:
		if a is Dictionary:
			var note := apply_admin(a)
			if note != "":
				admin_notes.append(note)
	save_game()
	return true


## Eine Änderung vom Admin ausführen, liefert den Hinweis für den Spieler.
## web/admin.js rechnet in fuehreAus() dasselbe für die Anzeige.
func apply_admin(a: Dictionary) -> String:
	var id := str(a.get("auto", ""))
	var v := int(a.get("wert", 0))
	match str(a.get("art", "")):
		"wert":
			return _set_admin_value(str(a.get("feld", "")), maxi(v, 0))
		"geld_plus":
			money += v
			return "Du bekommst %s geschenkt." % fmt_money(v)
		"auto_weg":
			if not owned.has(id):
				return ""
			owned.erase(id)
			tuning.erase(id)
			damage.erase(id)
			if owned.is_empty():
				owned.append("pico")
			if current == id:
				current = owned[0]
				admin_restart = true
			return "%s wurde aus deiner Sammlung gelöscht." % CarData.full_name(id)
		"auto_dazu":
			if not CarData.MODELS.has(id) or owned.has(id):
				return ""
			owned.append(id)
			garage_slots = maxi(garage_slots, owned.size())
			return "Du bekommst ein Auto geschenkt: %s." % CarData.full_name(id)
		"tuning_weg":
			tuning.erase(id)
			admin_restart = admin_restart or current == id
			return "Das Tuning von %s wurde entfernt." % CarData.full_name(id)
		"reparieren":
			damage.clear()
			admin_repair = true
			return "Alle deine Autos sind repariert."
		"profil_weg":
			profile = {"name": "", "bild": ""}
			return "Dein Benutzername und dein Bild wurden zurückgesetzt."
		"neustart":
			_reset()
			admin_restart = true
			return "Dein Spielstand wurde zurückgesetzt."
		"nachricht":
			return "Nachricht: " + str(a.get("text", "")).left(200)
	return ""


func _set_admin_value(field: String, v: int) -> String:
	match field:
		"geld":
			money = v
			return "Dein Geld wurde auf %s gesetzt." % fmt_money(money)
		"sparen":
			savings = float(v)
			return "Dein Sparkonto wurde auf %s gesetzt." % fmt_money(v)
		"stellplaetze":
			garage_slots = maxi(clampi(v, 1, HomeUI.MAX_SLOTS), owned.size())
			return "Du hast jetzt %d Stellplätze." % garage_slots
		"punkte":
			points = mini(v, StVO.MAX_POINTS - 1)
			return "Deine Punkte in Flensburg: %d." % points
		"nitro":
			nitros = mini(v, Nitros.MAX)
			return "Nitro-Flaschen im Vorrat: %d." % nitros
		"pakete":
			repair_packs = v
			return "Reparaturpakete im Vorrat: %d." % repair_packs
		"health", "stamina", "police":
			skills[field] = mini(v, Skills.prices(field).size())
			return "Deine Fähigkeiten wurden angepasst."
	return ""


## Alles auf Anfang, nur Benutzername und Bild bleiben
func _reset() -> void:
	var fresh := SaveGame.new()
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in ["profile", "admin_notes"]:
			set(p.name, fresh.get(p.name))


## Wert der Aktien aus einem alten Spielstand zum letzten Kurs, ohne Gebühr.
## shares: Aktie -> [Anzahl, Kaufpreis], prices: Aktie -> [Kursverlauf]. Fehlt der Kurs, zählt der Kaufpreis.
static func _stock_value(shares: Dictionary, prices: Dictionary) -> int:
	var sum := 0.0
	for sym in shares:
		var history: Array = prices.get(sym, [])
		sum += float(shares[sym][0]) * float(history[-1]) if not history.is_empty() else float(shares[sym][1])
	return int(round(sum))


func save_game() -> void:
	if disabled or other_tab:
		return
	if not owns_tab():
		other_tab = true
		return
	var cfg := ConfigFile.new()
	cfg.set_value("player", "money", money)
	cfg.set_value("player", "owned", owned)
	cfg.set_value("player", "current", current)
	cfg.set_value("player", "races_won", races_won)
	cfg.set_value("player", "race_stars", race_stars)
	cfg.set_value("laps", "best", best_lap)
	cfg.set_value("stvo", "on", stvo_on)
	cfg.set_value("stvo", "points", points)
	cfg.set_value("stvo", "fines_total", fines_total)
	cfg.set_value("cars", "tuning", tuning)
	cfg.set_value("cars", "damage", damage)
	cfg.set_value("cars", "garage_slots", garage_slots)
	cfg.set_value("bank", "savings", savings)
	cfg.set_value("player", "cars_stolen", cars_stolen)
	cfg.set_value("cars", "repair_packs", repair_packs)
	cfg.set_value("cars", "nitros", nitros)
	cfg.set_value("player", "shirts", shirts)
	cfg.set_value("player", "skills", skills)
	cfg.set_value("player", "profile", profile)
	cfg.set_value("quests", "data", quests)
	cfg.set_value("stats", "data", Stats.sync(self))
	cfg.set_value("hangar", "data", hangar)
	_write(cfg)


## Tuning eines Autos (mit Standardwerten)
func tune(id: String) -> Dictionary:
	if not tuning.has(id):
		tuning[id] = {"power": 0, "speed": 0, "tires": "standard", "tires_owned": ["standard"]}
	Tuning.migrate(tuning[id])
	return tuning[id]


static func fmt_money(v: int) -> String:
	# 12345 -> "12.345 $"
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " $"


## Kommazahl auf Deutsch: 12.5 -> "12,50"
static func fmt_decimal(v: float, digits := 2) -> String:
	return (("%." + str(digits) + "f") % v).replace(".", ",")
