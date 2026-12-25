class_name Missions
extends Node3D
## Tagesaufgaben und Missionen.
##
## Tagesaufgaben: jeden Tag 3 neue kleine Ziele aus allem, was das Spiel bietet
## (aus über 30 Vorlagen, mit wechselnden Zielwerten, nie zweimal am Stück dieselbe).
## Alle 3 geschafft: Tagesbonus, mehrere Tage am Stück erhöhen ihn (Serie).
##
## Missionen: Auftraggeber stehen als goldene Lichtsäule in der Stadt (und auf der Karte).
## Die Geschichte schaltet Sonderlacke, Unterbodenbeleuchtung und Rabatte frei.
## Dazu gibt es immer Kurier- und Taxifahrten mit zufälligem Ziel (blaue Säulen).
##
## Möglichst wenig Text im Spiel: Fortschritt zeigt das Symbol links oben (MissionsBadge),
## die Liste öffnet sich erst beim Antippen (MissionsUI).

signal changed                      ## Fortschritt oder Mission hat sich geändert
signal rewarded(r: Dictionary)      ## Belohnung bekommen (Münz-Effekt im HUD)
signal failed                        ## Mission gescheitert
signal trick(text: String, pay: int)    ## Salto oder Looping geschafft
signal jumped(meters: float, pay: int)   ## Sprung mit dem Auto gelandet (Weite und Geld fürs HUD)

const STORY_COLOR := Color(1.0, 0.78, 0.2)
const JOB_COLOR := Color(0.3, 0.85, 1.0)
const TARGET_COLOR := Color(1.0, 0.85, 0.25)
const GIVER_RADIUS := 14.0    # von beiden Fahrspuren aus, die Säule steht auf dem Gehweg
const ARRIVE_RADIUS := 14.0

## Tagesaufgaben: ID, Kategorie, Text (%s = Ziel), Ziel von, bis, Schritt, Geld je Einheit, Symbol
## Pro Tag kommen 3 Aufgaben aus verschiedenen Kategorien.
const DAILY := [
	["race_win", "race", "Gewinne %s Rennen", 1, 2, 1, 1400, "race"],
	["race_podium", "race", "Fahre %s mal aufs Podest (Platz 1 bis 3)", 1, 3, 1, 700, "race"],
	["race_finish", "race", "Fahre %s Rennen zu Ende", 2, 3, 1, 450, "race"],
	["lap", "race", "Fahre %s Runden auf der Rennstrecke (ohne Rennen)", 2, 5, 1, 220, "race"],
	["drive_km", "drive", "Fahre %s km mit dem Auto", 5, 15, 1, 90, "car"],
	["clean_km", "drive", "Fahre %s km am Stück ohne Unfall", 2, 4, 1, 300, "car"],
	["places", "drive", "Besuche %s verschiedene Orte (Banner auf der Karte)", 3, 6, 1, 150, "map"],
	["stvo_km", "stvo", "Fahre %s km am Stück in der Stadt im StVO-Modus ohne Strafe", 2, 5, 1, 300, "stvo"],
	["fence", "crime", "Verkaufe %s geklaute Autos beim Hehler", 1, 3, 1, 650, "fence"],
	["steal", "crime", "Knacke oder klaue %s Autos", 2, 4, 1, 300, "steal"],
	["escape", "crime", "Hänge die Polizei %s mal ab", 1, 2, 1, 950, "wanted"],
	["wanted_time", "crime", "Halte %s Sekunden mit 2 oder mehr Sternen durch", 45, 120, 15, 12, "wanted"],
	["stolen_km", "crime", "Fahre %s km mit geklauten Autos", 2, 4, 1, 280, "steal"],
	["casino_win", "casino", "Gewinne %s $ im Kasino", 300, 1500, 100, 0.9, "casino"],
	["casino_play", "casino", "Setz dich %s mal an einen Spieltisch oder Automaten", 2, 4, 1, 160, "slot"],
	["savings", "bank", "Zahle %s $ aufs Sparkonto ein", 1000, 5000, 500, 0.15, "bank"],
	["boat_km", "water", "Fahre %s km Boot", 1, 3, 1, 380, "boat"],
	["swim_m", "water", "Schwimme %s m", 100, 300, 50, 3, "swim"],
	["walk_m", "foot", "Laufe %s m zu Fuß", 500, 1500, 250, 0.6, "run"],
	["climb", "foot", "Klettere %s mal irgendwo hoch", 3, 8, 1, 90, "climb"],
	["sand_km", "offroad", "Fahre %s km durchs Gelände", 1, 3, 1, 380, "offroad"],
	["mine", "offroad", "Fahre zum Bergwerk", 1, 1, 1, 600, "mine"],
	["drift_s", "stunt", "Drifte insgesamt %s Sekunden", 15, 45, 5, 22, "drift"],
	["jump", "stunt", "Spring %s mal mit dem Auto durch die Luft", 2, 5, 1, 160, "jump"],
	["jump_m", "stunt", "Spring mit dem Auto insgesamt %s m weit", 50, 150, 25, 9, "jump"],
	["jump_far", "stunt", "Schaffe einen Sprung über %s m", 15, 35, 5, 35, "jump"],
	["bike_km", "bike", "Fahre %s km Motorrad", 2, 6, 1, 200, "bike"],
	["bike_jump", "bike", "Spring %s mal mit dem Motorrad", 2, 4, 1, 220, "bike"],
	["jetski_km", "water", "Fahre %s km Jetski", 1, 3, 1, 400, "boat"],
	["fly_km", "air", "Fliege %s km mit einem Flugzeug oder Hubschrauber", 3, 10, 1, 150, "plane"],
	["heli_km", "air", "Fliege %s km mit dem Hubschrauber", 2, 5, 1, 260, "heli"],
	["jet_speed", "air", "Fliege mit dem Kampfjet schneller als %s km/h", 300, 450, 50, 2.5, "plane"],
	["landing", "air", "Lande %s mal ein Flugzeug oder einen Hubschrauber", 1, 3, 1, 450, "plane"],
	["sea_landing", "air", "Lande mit dem Wasserflugzeug auf dem Wasser", 1, 1, 1, 900, "plane"],
	["parachute", "air", "Spring %s mal mit dem Fallschirm ab", 1, 2, 1, 600, "parachute"],
	["ped_hit", "chaos", "Fahr %s Fußgänger an", 2, 6, 1, 150, "ped"],
	["ped_hit_fast", "chaos", "Fahr einen Fußgänger mit über %s km/h an", 40, 80, 10, 12, "ped"],
	["top_speed", "stunt", "Erreiche %s km/h", 120, 180, 20, 4, "speed"],
	["reverse_m", "stunt", "Fahre %s m rückwärts", 150, 400, 50, 2.5, "car"],
	["garage_spend", "car", "Gib %s $ in der Turbo Garage aus", 1000, 4000, 500, 0.25, "garage"],
	["cars_driven", "car", "Fahre %s verschiedene Autos (je 200 m)", 2, 3, 1, 320, "dealer"],
	["mission", "mission", "Schließe %s Aufträge ab (Kurier, Taxi oder Mission)", 1, 2, 1, 450, "mission"],
]
## Einheit der Tagesaufgaben, die in Metern zählen (Fortschritt wird in km angegeben)
const KM_TASKS := ["drive_km", "clean_km", "stvo_km", "stolen_km", "boat_km", "sand_km", "bike_km", "jetski_km", "fly_km", "heli_km"]
## Geld für Sprünge mit Fahrzeugen: so viel pro Meter (ab 5 m), Motorrad gibt mehr
const JUMP_PAY_PER_M := 10.0
const JUMP_PAY_BIKE := 1.5
const FLIP_PAY := 300            ## je Salto, jeder weitere im selben Sprung macht alle um ein Viertel wertvoller
const LOOP_PAY := 750

## Geschichte: Missionen nacheinander. at/to: ["node", i, j], ["building", kind], ["mine"], ["race"], ["lake", n]
const STORY := [
	{"id": "s_courier", "title": "Eilpaket", "giver": "Vegas Kurierdienst", "type": "courier", "icon": "courier",
		"desc": "Bring das Paket rechtzeitig zum Ziel.", "at": ["node", 4, 3], "to": ["node", 11, 6],
		"reward": {"money": 800}},
	{"id": "s_taxi", "title": "Fahrgast zum Kasino", "giver": "Lucky Cab", "type": "taxi", "icon": "taxi",
		"desc": "Hol den Fahrgast ab und bring ihn ins Golden Dune Casino. Jeder Unfall kostet Trinkgeld.",
		"at": ["node", 9, 2], "to": ["building", "casino"], "reward": {"money": 1000, "paint": "pearl"}},
	{"id": "s_school", "title": "Fahrschule", "giver": "Fahrschule Desert Drive", "type": "stvo", "icon": "stvo",
		"desc": "Fahr im StVO-Modus durch die Stadt zum Ziel. Ein einziger Fehler oder die Stadt verlassen und die Prüfung ist vorbei.",
		"at": ["node", 2, 6], "to": ["building", "bank"], "reward": {"money": 1200, "coupon": {"kind": "garage", "pct": 20}}},
	{"id": "s_order", "title": "Bestellung für Rusty Joe", "giver": "Rusty Joe", "type": "theft", "icon": "steal",
		"desc": "Rusty Joe will ein seltenes Auto (Selten oder besser). Knacken, Polizei abhängen, abliefern.",
		"at": ["building", "fence"], "rarity": 2, "reward": {"money": 3000, "glow": "blue"}},
	{"id": "s_desert", "title": "Lieferung ins Bergwerk", "giver": "Dune Oil", "type": "courier", "icon": "offroad",
		"desc": "Ersatzteile ins Bergwerk, quer durch die Wüste. Ein Geländewagen hilft.",
		"at": ["node", 0, 3], "to": ["mine"], "time_bonus": 1.5, "reward": {"money": 2000, "glow": "green"}},
	{"id": "s_escape", "title": "Die große Flucht", "giver": "Unbekannter Anrufer", "type": "escape", "icon": "wanted",
		"desc": "Du startest mit 3 Sternen. Häng die Polizei ab, ohne erwischt zu werden.",
		"at": ["node", 11, 2], "stars": 3, "reward": {"money": 2500, "paint": "gold"}},
	{"id": "s_stunt", "title": "Stunt-Show", "giver": "Desert Stunt Team", "type": "jump", "icon": "jump",
		"desc": "Fahr zum Stunt-Park und schaffe einen Sprung über 20 m.",
		"at": ["node", 8, 1], "meters": 20.0, "reward": {"money": 2200, "glow": "yellow"}},
	{"id": "s_chaos", "title": "Chaos auf dem Strip", "giver": "Unbekannter Anrufer", "type": "chaos", "icon": "ped",
		"desc": "Fahr in 90 Sekunden 4 Fußgänger an. Die Polizei kommt sofort.",
		"at": ["node", 10, 5], "count": 4, "limit": 90.0, "reward": {"money": 2800, "paint": "candy"}},
	{"id": "s_boat", "title": "Bootsrennen am See", "giver": "Bootsverleih", "type": "boat", "icon": "boat",
		"desc": "Steig in das Leihboot und fahr durch alle Bojen, bevor die Zeit abläuft.",
		"at": ["lake", 1], "lake": 1, "reward": {"money": 2500, "coupon": {"kind": "dealer", "pct": 15}}},
	{"id": "s_bike", "title": "Motorrad-Kurier", "giver": "Sunset Motors", "type": "courier", "icon": "bike",
		"desc": "Eilige Ersatzteile quer durch die Stadt. Zählt nur, wenn du mit einem Motorrad ankommst.",
		"at": ["building", "dealer"], "to": ["node", 12, 7], "bike": true, "time_bonus": 0.8,
		"reward": {"money": 2400, "paint": "ice"}},
	{"id": "s_jetski", "title": "Jetski-Slalom", "giver": "Hafen am Ostsee", "type": "boat", "icon": "boat",
		"desc": "Schnapp dir am Hafen einen Jetski und fahr durch alle Bojen auf dem Ostsee.",
		"at": ["site", "harbor"], "lake": 0, "craft": "jetski", "reward": {"money": 2600, "glow": "purple"}},
	{"id": "s_vip", "title": "VIP zur Rennstrecke", "giver": "Royal Limousines", "type": "taxi", "icon": "taxi",
		"desc": "Ein Star will zur Rennstrecke. Keine Kratzer, sonst steigt er aus.",
		"at": ["node", 6, 7], "to": ["race"], "no_damage": true, "reward": {"money": 3000, "glow": "pink"}},
	{"id": "s_heli", "title": "Rundflug über Vegas", "giver": "Flughafen Las Vegas", "type": "air", "icon": "heli",
		"desc": "Nimm am Flughafen einen Hubschrauber und flieg durch alle Ringe über der Stadt.",
		"at": ["site", "airport"], "craft": "heli", "limit": 240.0, "reward": {"money": 3500, "glow": "white"}},
	{"id": "s_skydive", "title": "Fallschirmsprung", "giver": "Flughafen Las Vegas", "type": "skydive", "icon": "parachute",
		"desc": "Flieg über 120 m hoch, spring ab und lande mit dem Fallschirm im gelben Kreis.",
		"at": ["site", "airport"], "reward": {"money": 3800, "paint": "violet"}},
	{"id": "s_seaplane", "title": "Wasserlandung", "giver": "Hafen am Ostsee", "type": "seaplane", "icon": "plane",
		"desc": "Starte mit dem Wasserflugzeug am Hafen und lande auf dem Stadtsee.",
		"at": ["site", "harbor"], "lake": 1, "reward": {"money": 4000, "coupon": {"kind": "dealer", "pct": 20}}},
	{"id": "s_casino", "title": "Glückssträhne", "giver": "Golden Dune Casino", "type": "casino", "icon": "casino",
		"desc": "Gewinne 1.500 $ im Kasino. Verluste zählen dagegen.",
		"at": ["node", 4, 5], "amount": 1500, "reward": {"money": 4000, "paint": "lime"}},
	{"id": "s_final", "title": "Großer Preis von Vegas", "giver": "Rennleitung", "type": "race", "icon": "race",
		"desc": "Gewinne ein Rennen mit mindestens 3 Sternen auf der Rennstrecke.",
		"at": ["race"], "min_stars": 3, "reward": {"money": 10000, "glow": "rainbow", "coupon": {"kind": "dealer", "pct": 25}}},
]
## Aufträge, die es immer gibt (zufälliges Ziel)
const JOBS := [
	{"id": "job_courier", "title": "Kurierfahrt", "giver": "Vegas Kurierdienst", "type": "courier", "icon": "courier",
		"desc": "Paket zu einer Adresse in der Stadt, gegen die Uhr.", "at": ["node", 7, 4], "to": ["random"]},
	{"id": "job_taxi", "title": "Taxifahrt", "giver": "Lucky Cab", "type": "taxi", "icon": "taxi",
		"desc": "Fahrgast abholen und hinbringen. Unfälle kosten Trinkgeld.", "at": ["node", 3, 2], "to": ["random"]},
]
## Belohnungen, die es zusätzlich zufällig gibt (Tagesbonus, manchmal bei Aufträgen)
const BONUS_COUPONS := [10, 15, 20]

var main: Node3D
var save: SaveGame
var active := {}              ## laufender Auftrag (Kopie der Vorlage + Zustand), leer = keiner
var givers: Array = []        ## [{def, pos, node, marker}]
var _target_node: Node3D
var _target_marker := {}
var _passenger: Node3D
var _rng := RandomNumberGenerator.new()
var _dirty := false
var _save_t := 0.0
var _day_t := 0.0

# Messwerte für die Tagesaufgaben
var _last_pos := Vector3.ZERO
var _last_avatar: Node3D
var _stvo_run := 0.0
var _clean_run := 0.0
var _last_car: Car
var _last_damage := 0.0
var _air := 0.0
var _prev_wanted := 0
var _prev_busts := 0
var _prev_stolen: Car
var _prev_thefts := 0
var _stolen_rarity := 0
var _prev_cars_stolen := 0
var _prev_laps := 0
var _climbing := false
var _casino_open := false
var _casino_money := 0
var _garage_open := false
var _garage_money := 0
var _prev_savings := 0.0
var _driven := {}             ## Auto -> Meter heute (für "verschiedene Autos")
var _off_ride := 0.0          ## Bootsrennen: Zeit außerhalb des Boots
var _takeoff := Vector3.ZERO  ## Absprungstelle des Autos
var _prev_craft: Aircraft
var _prev_airborne := false
var _prev_chute := false


func _ready() -> void:
	_rng.randomize()
	var q := Rewards.data(save)
	if not q.has("salt"):
		q["salt"] = _rng.randi() % 100000
	_ensure_day()
	_prev_busts = main.crime.busts
	_prev_cars_stolen = save.cars_stolen
	_prev_savings = save.savings
	_prev_laps = main._laps
	main.race.finished.connect(_on_race_finished)
	main.stvo.fined.connect(_on_fined)
	main.pedestrians.knocked.connect(_on_knocked)
	_refresh_givers()


# ---------------------------------------------------------------- Was geht auf dieser Karte?

## Geschichte ohne die Missionen, deren Ort es auf dieser Karte nicht gibt.
## Sie bleiben offen und warten auf der großen Karte.
static func story() -> Array:
	return STORY.filter(func(m): return _place_exists(m.at) and _place_exists(m.get("to", [])))


static func _place_exists(at: Array) -> bool:
	if at.is_empty():
		return true
	match String(at[0]):
		"race":
			return Gfx.has_track
		"mine":
			return Gfx.has_mine
		"site":
			return Gfx.has_harbor if at[1] == "harbor" else Gfx.has_airport
	return true


## Vorlagen für Tagesaufgaben, die auf dieser Karte zu schaffen sind
static func daily_pool() -> Array:
	return DAILY.filter(_task_possible)


static func _task_possible(d: Array) -> bool:
	match String(d[1]):
		"race":
			return Gfx.has_track
		"air":
			return Gfx.has_airport
	return d[0] != "mine" or Gfx.has_mine


# ---------------------------------------------------------------- Tagesaufgaben

static func today() -> String:
	return Time.get_date_string_from_system()


static func _day_before(date: String) -> String:
	var t := Time.get_unix_time_from_datetime_string(date + "T12:00:00")
	return Time.get_date_string_from_unix_time(t - 86400)


static func template(id: String) -> Array:
	for d in DAILY:
		if d[0] == id:
			return d
	return []


## Neuer Tag: 3 neue Aufgaben würfeln (verschiedene Kategorien, nicht dieselben wie gestern)
func _ensure_day() -> void:
	var q := Rewards.data(save)
	var d: Dictionary = q.get("daily", {})
	if d.get("date", "") == today():
		_replace_retired()
		return
	var recent: Array = []
	for t in d.get("tasks", []):
		recent.append(t.id)
	q["recent"] = recent
	q["daily"] = new_day(today(), recent, int(q.salt), Rewards.data(save))
	_driven.clear()
	_dirty = true
	changed.emit()


## Heutige Aufgaben, die es nicht mehr gibt (z. B. Aktien, Tanken) oder die auf dieser Karte nicht
## gehen (z. B. Rennen auf der kleinen Karte), gegen neue tauschen.
## Geschaffte bleiben geschafft, damit der Tagesbonus nicht verloren geht.
func _replace_retired() -> void:
	var ts := tasks()
	for i in ts.size():
		var d := template(ts[i].id)
		var done: bool = ts[i].done
		if not d.is_empty() and (done or _task_possible(d)):
			continue
		ts[i] = _make_task(_other_template(ts), _rng, Rewards.data(save))
		if done:
			ts[i].done = true
			ts[i].progress = float(ts[i].target)
		_dirty = true


## Zufällige Vorlage, die heute noch nicht dabei ist, möglichst aus einer anderen Kategorie
func _other_template(ts: Array) -> Array:
	var used_ids := []
	var used_cats := []
	for t in ts:
		used_ids.append(t.id)
		var d := template(t.id)
		if not d.is_empty():
			used_cats.append(d[1])
	var pool := daily_pool().filter(func(d): return not used_ids.has(d[0]) and not used_cats.has(d[1]))
	if pool.is_empty():
		pool = daily_pool().filter(func(d): return not used_ids.has(d[0]))
	return pool[_rng.randi() % pool.size()]


## Tagesaufgaben für ein Datum erzeugen (gleiches Datum = gleiche Aufgaben)
static func new_day(date: String, recent: Array, salt: int, q: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(date) + salt
	var pool := daily_pool()
	# Mischen
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var tasks := []
	var cats := []
	for pass_n in 2:
		for d in pool:
			if tasks.size() >= 3:
				break
			if cats.has(d[1]) or (pass_n == 0 and recent.has(d[0])):
				continue
			if tasks.any(func(t): return t.id == d[0]):
				continue
			cats.append(d[1])
			tasks.append(_make_task(d, rng, q))
	return {"date": date, "tasks": tasks, "bonus": false, "places": [], "cars": [], "swaps": 0}


## Eine Aufgabe aus einer Vorlage würfeln (Ziel, Geld, manchmal etwas Besonderes)
static func _make_task(d: Array, rng: RandomNumberGenerator, q: Dictionary) -> Dictionary:
	var steps := int((d[4] - d[3]) / d[5])
	var target: int = d[3] + rng.randi_range(0, steps) * d[5]
	var money := clampi(int(round(float(d[6]) * target / 50.0)) * 50, 300, 2500)
	var r := {"money": money}
	if rng.randf() < 0.2:
		r.merge(_random_item(rng, q, true))
	return {"id": d[0], "target": target, "progress": 0.0, "done": false, "reward": r}


const MAX_SWAPS := 3      ## so oft am Tag kann man eine Tagesaufgabe abbrechen (es kommt eine neue)


func swaps_left() -> int:
	return MAX_SWAPS - int(daily().get("swaps", 0))


## Tagesaufgabe abbrechen: sie fällt weg, dafür kommt eine neue aus einer anderen Kategorie
func cancel_task(i: int) -> void:
	var ts := tasks()
	if i < 0 or i >= ts.size() or ts[i].done or swaps_left() <= 0:
		return
	ts[i] = _make_task(_other_template(ts), _rng, Rewards.data(save))
	daily()["swaps"] = int(daily().get("swaps", 0)) + 1
	_dirty = true
	save.save_game()
	changed.emit()


## Zufälliger Gegenstand: Sonderlack oder Unterboden, den man noch nicht hat, sonst Gutschein
static func _random_item(rng: RandomNumberGenerator, q: Dictionary, small: bool) -> Dictionary:
	var roll := rng.randf()
	if roll < 0.35:
		var free := Rewards.PAINTS.filter(func(p): return not q.paints.has(p[0]))
		if not free.is_empty():
			return {"paint": free[rng.randi() % free.size()][0]}
	elif roll < 0.6:
		var free_g := Rewards.GLOWS.filter(func(g): return not q.glows.has(g[0]) and g[0] != "rainbow")
		if not free_g.is_empty():
			return {"glow": free_g[rng.randi() % free_g.size()][0]}
	var pct: int = BONUS_COUPONS[rng.randi() % (2 if small else BONUS_COUPONS.size())]
	return {"coupon": {"kind": "dealer" if rng.randf() < 0.5 else "garage", "pct": pct}}


func daily() -> Dictionary:
	return Rewards.data(save).get("daily", {})


func tasks() -> Array:
	return daily().get("tasks", [])


func streak() -> int:
	var q := Rewards.data(save)
	var last: String = q.get("last_full", "")
	if last == today() or last == _day_before(today()):
		return int(q.get("streak", 0))
	return 0


## Bonus, wenn alle 3 Aufgaben geschafft sind (steigt mit der Serie)
func bonus_reward(days: int) -> Dictionary:
	var r := {"money": 1000 + 250 * mini(days, 10)}
	if days % 3 == 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(today()) + int(Rewards.data(save).salt) + 7
		r.merge(_random_item(rng, Rewards.data(save), false))
	return r


static func task_text(t: Dictionary) -> String:
	var d := template(t.id)
	if d.is_empty():
		return t.id
	var s: String = d[2]
	if s.contains("%s"):
		var target: int = t.target
		s = s % (SaveGame.fmt_money(target).trim_suffix(" $") if target >= 1000 else str(target))
	return s


static func task_icon(t: Dictionary) -> String:
	var d := template(t.id)
	return d[7] if not d.is_empty() else "mission"


func _add(id: String, amount: float) -> void:
	if amount <= 0.0:
		return
	Stats.event(save, id, amount)
	for t in tasks():
		if t.id == id and not t.done:
			t.progress = float(t.progress) + amount
			_dirty = true
			if t.progress >= t.target - 0.0001:
				_finish_task(t)


func _set_max(id: String, value: float) -> void:
	for t in tasks():
		if t.id == id and not t.done and value > float(t.progress):
			t.progress = minf(value, float(t.target))
			_dirty = true
			if value >= t.target:
				_finish_task(t)


func has_task(id: String) -> bool:
	return tasks().any(func(t): return t.id == id and not t.done)


func _finish_task(t: Dictionary) -> void:
	t.done = true
	t.progress = float(t.target)
	_give(t.reward)
	var d := daily()
	if not d.bonus and tasks().all(func(x): return x.done):
		d.bonus = true
		var q := Rewards.data(save)
		var s := streak() + 1 if q.get("last_full", "") != today() else streak()
		q["streak"] = s
		q["last_full"] = today()
		var br := bonus_reward(s)
		d["bonus_reward"] = br
		_give(br)
	changed.emit()


func _give(r: Dictionary) -> void:
	r = Rewards.swap_owned(save, r)
	Rewards.grant(save, r)
	save.save_game()
	main.hud.set_money(save.money)
	rewarded.emit(r)


# ---------------------------------------------------------------- Auftraggeber

## Nächste Mission der Geschichte (leer = alle geschafft)
func next_story() -> Dictionary:
	var done: Array = Rewards.data(save).done
	for m in story():
		if not done.has(m.id):
			return m
	return {}


## Gibt es den Ort des Auftraggebers auf dieser Karte?
static func playable(d: Dictionary) -> bool:
	# Online fährt man an der Startlinie gegen andere Spieler, nicht gegen Bots
	return Gfx.has_city or (String(d.at[0]) == "race" and Gfx.online == "")


func story_done() -> int:
	var done: Array = Rewards.data(save).done
	return story().filter(func(m): return done.has(m.id)).size()


func _refresh_givers() -> void:
	for g in givers:
		g.node.queue_free()
		main.markers.erase(g.marker)
	givers.clear()
	var defs := []
	var ns := next_story()
	if not ns.is_empty() and playable(ns):
		defs.append(ns)
	if Gfx.has_city:
		defs.append_array(JOBS)
	for d in defs:
		var pos := _place(d.at, true)
		var story: bool = String(d.id).begins_with("s_")
		var col := STORY_COLOR if story else JOB_COLOR
		var node := _beacon(pos, col, 7.0 if story else 5.0, true)
		add_child(node)
		var marker := {"pos": pos, "color": col, "name": ("Mission: " if story else "Auftrag: ") + String(d.title), "kind": "mission"}
		main.markers.append(marker)
		givers.append({"def": d, "pos": pos, "node": node, "marker": marker})


## Auftraggeber in der Nähe (nur ohne laufenden Auftrag)
func giver_near(p: Vector3) -> Dictionary:
	if not active.is_empty():
		return {}
	for g in givers:
		if Vector2(p.x, p.z).distance_to(Vector2(g.pos.x, g.pos.z)) < GIVER_RADIUS:
			return g
	return {}


func giver_subtitle(g: Dictionary) -> String:
	var d: Dictionary = g.def
	var r: Dictionary = d.get("reward", {"money": _job_pay(d)})
	return "%s  ·  %s" % [d.giver, Rewards.describe(r)]


func _job_pay(_d: Dictionary) -> int:
	return 600


## Ort aus einer Angabe wie ["node", 2, 3] berechnen. road: auf den Gehweg der nächsten Straße setzen
func _place(at: Array, road: bool) -> Vector3:
	var p := Vector3.ZERO
	match String(at[0]):
		"node":
			p = main.city.node_pos(at[1], at[2])
			# Neben die Kreuzung, damit niemand mitten auf der Kreuzung steht
			p += Vector3(0, 0, 28.0)
		"building":
			p = main._building_pos(at[1])
			for b in main.city.buildings:
				if road and b.kind == at[1]:
					# Vor den Eingang (Lichtsäule), nicht an irgendeine Straße neben der Mitte
					var e: Vector2 = b.get("pillar", main.city.entrance_spot(b))
					p = Vector3(e.x, 0, e.y)
					break
		"mine":
			p = Vector3(Terrain.MINE_C.x, 0, Terrain.MINE_C.y + 40)
			road = false
		"race":
			return main.race_pillar
		"lake":
			return _lake_shore(int(at[1]))
		"site":
			# Flughafen oder Hafen: direkt am Gelände, nicht auf der nächsten Straße
			p = main._building_pos(at[1])
			p.y = maxf(Terrain.height(p.x, p.z), 0.0) + (Harbor.TOP if at[1] == "harbor" else 0.0)
			return p
		"random":
			p = _random_city_spot(main.avatar.global_position)
	if road:
		p = _on_sidewalk(main.city.nearest_road_pose(p).pos)
	p.y = maxf(Terrain.height(p.x, p.z), 0.0) if not main.city.bounds().has_point(Vector2(p.x, p.z)) else 0.0
	return p


## Von der Fahrbahn auf den Gehweg daneben, mit Abstand zu den Säulen der Orte
func _on_sidewalk(p: Vector3) -> Vector3:
	var taken := PackedVector2Array(main._beacons.map(func(bc): return bc.pos))
	var q: Vector2 = main.city.sidewalk_spot(Vector2(p.x, p.z), taken, 5.0)
	return Vector3(q.x, p.y, q.y)


func _random_city_spot(from: Vector3) -> Vector3:
	for k in 30:
		var p: Vector3 = main.city.node_pos(_rng.randi_range(0, City.GI - 1), _rng.randi_range(0, City.GJ - 1))
		p += Vector3(_rng.randf_range(-30.0, 30.0), 0, 0)
		if p.distance_to(from) > 220.0:
			return p
	return main.city.node_pos(City.GI - 1, City.GJ - 1)


## Ufer am Leihboot eines Sees: dort steht der Auftraggeber
func _lake_shore(n: int) -> Vector3:
	var l: Array = Terrain.LAKES[n]
	var c: Vector2 = l[0]
	var boat_p := c + Vector2(l[1] * 0.45, 0)
	for b in main.boats.list:
		if b.kind == "rental" and Vector2(b.global_position.x, b.global_position.z).distance_to(c) < l[1] * 1.3:
			boat_p = Vector2(b.global_position.x, b.global_position.z)
	var dir := (boat_p - c).normalized()
	var q := boat_p
	for k in 60:
		q += dir * 4.0
		if Terrain.depth(q.x, q.y) <= 0.0:
			break
	q += dir * 6.0
	return Vector3(q.x, Terrain.height(q.x, q.y), q.y)


## Dünne Leuchtsäule, mit schwebendem Stern (Auftraggeber) oder Ring am Boden (Ziel abseits der Straße)
func _beacon(pos: Vector3, col: Color, height: float, star: bool, ring_on := false) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.r, col.g, col.b, 0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9 if star else 1.1
	cm.bottom_radius = 1.2 if star else 1.3
	cm.height = height * (1.0 if star else 3.0)
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 20
	cm.material = m
	beam.mesh = cm
	beam.position.y = cm.height * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var solid := StandardMaterial3D.new()
	solid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	solid.albedo_color = col
	if ring_on:
		# Nur abseits der Straßen (Bojen, Schanze): großer Ring zum Hineinfahren
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 4.4
		tm.outer_radius = 5.0
		tm.rings = 32
		tm.material = solid
		ring.mesh = tm
		ring.position.y = 0.08
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
	if star:
		var s := MeshInstance3D.new()
		s.mesh = _star_mesh()
		s.material_override = solid
		s.position.y = 3.2
		s.name = "Stern"
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)
	return root


static var _star: ArrayMesh


static func _star_mesh() -> ArrayMesh:
	if _star:
		return _star
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for q in 10:
		var r := 0.9 if q % 2 == 0 else 0.38
		var a := PI / 2 + q * PI / 5
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for side in [-1.0, 1.0]:
		var c := Vector3(0, 0, 0.18 * side)
		for q in 10:
			st.add_vertex(c)
			st.add_vertex(pts[q])
			st.add_vertex(pts[(q + 1) % 10])
	_star = st.commit()
	return _star


func _process(delta: float) -> void:
	if main == null or main.avatar == null:
		return
	# Sterne drehen sich
	var spin := Time.get_ticks_msec() / 1000.0
	for g in givers:
		var s: Node3D = g.node.get_node_or_null("Stern")
		if s:
			s.rotation.y = spin * 1.6
			s.position.y = 3.2 + sin(spin * 2.0) * 0.25
		g.node.visible = active.is_empty()
	_day_t += delta
	if _day_t > 5.0:
		_day_t = 0.0
		_ensure_day()
	if main.start_menu != null:
		return
	Stats.play(save, delta)
	_track(delta)
	if not active.is_empty():
		_update_active(delta)
	_save_t += delta
	if _dirty and _save_t > 4.0:
		_save_t = 0.0
		_dirty = false
		save.save_game()
		changed.emit()


# ---------------------------------------------------------------- Messen, was der Spieler tut

func _track(delta: float) -> void:
	var av: Node3D = main.avatar
	var p := av.global_position
	var d := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
	if av != _last_avatar or d > 200.0 * maxf(delta, 0.016) + 2.0:
		d = 0.0           # Umsteigen oder Versetzen zählt nicht
	_last_avatar = av
	_last_pos = p
	var car: Car = main.car
	var crime: Crime = main.crime
	var driving: bool = av == car and not main.on_foot and main.riding == null and main.interior == null

	if car != _last_car:
		_last_car = car
		if not car.flipped.is_connected(_on_flip):
			car.flipped.connect(_on_flip)
			car.looped.connect(_on_loop)
		_last_damage = car.damage
		_air = 0.0
	if car.damage > _last_damage + 0.05:
		_clean_run = 0.0
	_last_damage = car.damage

	if driving and d > 0.0:
		_add("drive_km", d / 1000.0)
		if car.is_bike:
			_add("bike_km", d / 1000.0)
		_clean_run += d
		_set_max("clean_km", floorf(_clean_run / 100.0) / 10.0)
		# StVO zählt nur in der Stadt (auf der Rennstrecke gelten keine Regeln)
		if save.stvo_on and _in_city_streets(p):
			_stvo_run += d
			_set_max("stvo_km", floorf(_stvo_run / 100.0) / 10.0)
		if car.reverse_mode and car.speed_kmh < -1.0:
			_add("reverse_m", d)
		if crime.stolen_car == car:
			_add("stolen_km", d / 1000.0)
		if car.off_road and not main.city.bounds().has_point(Vector2(p.x, p.z)) and not main.track.is_on_road(p) \
				and Terrain.depth(p.x, p.z) <= 0.0:
			_add("sand_km", d / 1000.0)
		var id := car.model_id
		_driven[id] = float(_driven.get(id, 0.0)) + d
		var cars: Array = daily().get("cars", [])
		if _driven[id] >= 200.0 and not cars.has(id):
			cars.append(id)
			_set_max("cars_driven", cars.size())
	if not save.stvo_on:
		_stvo_run = 0.0
	if driving:
		_set_max("top_speed", absf(car.speed_kmh))
		Stats.best(save, "top_speed", absf(car.speed_kmh))
		# Driften: Heck rutscht seitlich weg
		var on_ground := car.rear_wheels.size() > 0 and car.rear_wheels[0].is_in_contact()
		var side := absf(car.linear_velocity.dot(car.global_basis.x))
		if on_ground and car.linear_velocity.length() > 4.0 and side > 3.5:
			_add("drift_s", delta)
		# Sprünge: alle Räder in der Luft
		var air := true
		for w in car.front_wheels + car.rear_wheels:
			if w.is_in_contact():
				air = false
		# Hoch oben ist man kurz langsam: Das ist noch keine Landung
		if air and (car.linear_velocity.length() > 5.0 or (_air > 0.0 and car.get_contact_count() == 0)):
			if _air == 0.0:
				_takeoff = p
			_air += delta
		else:
			if _air > 0.6 and not car.has_crashed():      # Sturz: kein Geld
				_add("jump", 1)
				var meters := Vector2(p.x - _takeoff.x, p.z - _takeoff.z).length()
				_on_jump(meters)
			_air = 0.0

	# Zu Fuß und im Wasser
	var w: Walker = main.walker
	if main.on_foot and w and main.riding == null and d > 0.0:
		if w.swimming:
			_add("swim_m", d)
		else:
			_add("walk_m", d)
	var climbing: bool = w != null and main.on_foot and w._climb_t >= 0.0
	if climbing and not _climbing:
		_add("climb", 1)
	_climbing = climbing
	if main.riding is Boat and d > 0.0:
		_add("boat_km", d / 1000.0)
		if main.riding is Jetski:
			_add("jetski_km", d / 1000.0)
	# Fliegen: Strecke in der Luft, Tempo, Landungen
	var ac: Aircraft = main.riding as Aircraft
	if ac and ac.airborne and d > 0.0:
		_add("fly_km", d / 1000.0)
		if ac.is_heli():
			_add("heli_km", d / 1000.0)
	if ac and ac.kind == "jet":
		_set_max("jet_speed", absf(ac.speed_kmh))
	if ac and ac == _prev_craft and _prev_airborne and not ac.airborne and not ac.crashed:
		_add("landing", 1)
		if ac.kind == "seaplane" and ac._on_water:
			_add("sea_landing", 1)
	_prev_craft = ac
	_prev_airborne = ac != null and ac.airborne
	# Fallschirm geht auf
	var chute: bool = w != null and w.parachute
	if chute and not _prev_chute:
		_add("parachute", 1)
	_prev_chute = chute

	# Orte und Bergwerk
	var nb: Dictionary = main._near_building
	if not nb.is_empty() and nb.get("on_map", false):
		var places: Array = daily().get("places", [])
		if not places.has(nb.name):
			places.append(nb.name)
			_set_max("places", places.size())
	if Vector2(p.x, p.z).distance_to(Terrain.MINE_C) < 110.0:
		_set_max("mine", 1)

	# Polizei
	if crime.wanted >= 2:
		_add("wanted_time", delta)
	if _prev_wanted > 0 and crime.wanted == 0 and crime.busts == _prev_busts:
		_add("escape", 1)
		if active.get("type", "") == "escape":
			_complete()
	if crime.busts != _prev_busts:
		_prev_busts = crime.busts
		if active.get("type", "") == "escape":
			_fail()
	_prev_wanted = crime.wanted
	if crime.stolen_car != null and crime.stolen_car != _prev_stolen:
		if crime.thefts != _prev_thefts:
			_add("steal", 1)
		_stolen_rarity = int(CarData.get_model(crime.stolen_car.model_id).rarity)
	_prev_stolen = crime.stolen_car
	_prev_thefts = crime.thefts
	if save.cars_stolen > _prev_cars_stolen:
		_add("fence", save.cars_stolen - _prev_cars_stolen)
		_prev_cars_stolen = save.cars_stolen
		if active.get("type", "") == "theft" and _stolen_rarity >= int(active.get("rarity", 0)):
			_complete()

	# Runden auf der Rennstrecke
	if main._laps > _prev_laps:
		_add("lap", main._laps - _prev_laps)
		_prev_laps = main._laps

	# Kasino: Gewinn zwischen Hinsetzen und Aufstehen
	var at_table: bool = main.casino_ui != null or main.poker_ui != null
	if at_table and not _casino_open:
		_casino_money = save.money
		_add("casino_play", 1)
	elif not at_table and _casino_open:
		var won := save.money - _casino_money
		if won > 0:
			_add("casino_win", won)
		if active.get("type", "") == "casino":
			active.won = int(active.get("won", 0)) + won
			if active.won >= int(active.amount):
				_complete()
	_casino_open = at_table
	# Turbo Garage: was ausgegeben wurde
	var in_garage: bool = main.garage_ui != null
	if in_garage and not _garage_open:
		_garage_money = save.money
	elif not in_garage and _garage_open and _garage_money > save.money:
		_add("garage_spend", _garage_money - save.money)
	_garage_open = in_garage
	# Sparkonto: Einzahlungen (Zinsen sind kleiner und zählen nicht)
	var in_bank: bool = main.bank_ui != null
	if in_bank and save.savings > _prev_savings + 50.0:
		_add("savings", save.savings - _prev_savings)
	_prev_savings = save.savings


func _on_race_finished(place: int, _prize: int) -> void:
	_add("race_finish", 1)
	if place <= 3:
		_add("race_podium", 1)
	if place == 1:
		_add("race_win", 1)
	# Leichtere Rennen als verlangt zählen für die Mission nicht (weder gewonnen noch verloren)
	if active.get("type", "") == "race" and main.race.stars >= int(active.get("min_stars", 1)):
		if place == 1:
			_complete()
		else:
			_fail()


## Gelandet: Weite zählen, weitesten Sprung merken, Stunt-Mission prüfen
func _on_jump(meters: float) -> void:
	_add("jump_m", meters)
	_set_max("jump_far", meters)
	var q := Rewards.data(save)
	if meters > float(q.get("best_jump", 0.0)):
		q["best_jump"] = meters
		_dirty = true
	if main.car.is_bike:
		_add("bike_jump", 1)
	if meters >= 5.0:
		# Geld für den Sprung, je weiter desto mehr
		var pay := int(round(meters * JUMP_PAY_PER_M * (JUMP_PAY_BIKE if main.car.is_bike else 1.0) / 10.0)) * 10
		Rewards.grant(save, {"money": pay})
		_dirty = true
		main.hud.set_money(save.money)
		jumped.emit(meters, pay)
	if active.get("type", "") == "jump" and meters >= float(active.meters):
		_complete()


## Salto auf den Rädern gelandet
func _on_flip(count: int, back: bool) -> void:
	var text := "Backflip" if back else "Frontflip"
	if count > 1:
		text = "%d-facher %s" % [count, text]
	_add("flip", count)
	_pay_trick(text, int(round(FLIP_PAY * count * (1.0 + 0.25 * (count - 1)) / 10.0)) * 10)


func _on_loop() -> void:
	_add("loop", 1)
	_pay_trick("Looping", LOOP_PAY)


func _pay_trick(text: String, pay: int) -> void:
	Rewards.grant(save, {"money": pay})
	_dirty = true
	main.hud.set_money(save.money)
	trick.emit(text, pay)


func _on_knocked(_pos: Vector3, speed_kmh: float) -> void:
	_add("ped_hit", 1)
	_set_max("ped_hit_fast", speed_kmh)
	match String(active.get("type", "")):
		"chaos":
			active["hits"] = int(active.get("hits", 0)) + 1
			changed.emit()
			if active.hits >= int(active.count):
				_complete()
		"stvo", "taxi":
			_fail()


## In der Stadt auf normalen Straßen (nicht auf der Rennstrecke)
func _in_city_streets(p: Vector3) -> bool:
	return main.city.in_city(p) and not main.track.is_on_road(p)


func _on_fined(_text: String, amount: int, _points: int) -> void:
	if amount <= 0:
		return
	_stvo_run = 0.0
	if active.get("type", "") == "stvo":
		_fail()


# ---------------------------------------------------------------- Laufender Auftrag

var _taxi_hint_t := 0.0


func can_accept() -> bool:
	return active.is_empty() and not main.race.is_active() and not main.in_event() and main.crime.stolen_car == null and main.crime.wanted == 0


func accept(g: Dictionary) -> void:
	if not can_accept():
		return
	var d: Dictionary = g.def
	active = d.duplicate(true)
	active["t"] = 0.0
	active["phase"] = 0
	active["start"] = g.pos
	if not active.has("reward"):
		active["reward"] = {}
	var p: Vector3 = main.avatar.global_position
	match String(d.type):
		"courier":
			var dest := _place(d.to, true)
			active["dest"] = dest
			active["limit"] = _time_for(p, dest) * float(d.get("time_bonus", 1.0))
			if active.reward.is_empty():
				active.reward = {"money": _pay_for(p, dest, 4.0)}
			_set_target(dest)
		"taxi":
			var pick := _place(["random"], true)
			if pick.distance_to(p) > 260.0:
				pick = _on_sidewalk(main.city.nearest_road_pose(p + (pick - p).normalized() * 160.0).pos)
			active["pickup"] = pick
			_spawn_passenger(pick)
			_set_target(pick)
		"stvo":
			active["stvo_before"] = save.stvo_on
			save.stvo_on = true
			var dest2 := _place(d.to, true)
			active["dest"] = dest2
			_set_target(dest2)
		"theft":
			_target_parked()
		"escape":
			main.crime.set_wanted(int(d.stars))
			_prev_wanted = int(d.stars)
		"boat":
			active["limit"] = 110.0
			if d.get("craft", "") == "jetski":
				_set_target(main.harbor.jetski_spots[0].pos, false)
			else:
				var rb := _nearest_rental()
				if rb:
					_set_target(rb.global_position, false)
		"casino":
			active["won"] = 0
			_set_target(_place(["building", "casino"], true))
		"race":
			_set_target(main.race_pillar)
		"jump":
			_set_target(_place(["building", "stunt"], true))
		"air":
			# erst einsteigen (Hubschrauber am Flughafen), dann durch die Ringe
			active["limit"] = float(d.get("limit", 240.0))
		"skydive", "seaplane":
			pass
		"chaos":
			active["hits"] = 0
	changed.emit()


## Zeit für eine Strecke: Weg über die Straßen bei etwa 50 km/h, plus Puffer
func _time_for(a: Vector3, b: Vector3) -> float:
	var path: PackedVector3Array = main.nav.find_path(a, b)
	var dist := a.distance_to(b) * 1.3
	if path.size() > 1:
		dist = 0.0
		for i in range(1, path.size()):
			dist += path[i - 1].distance_to(path[i])
	return roundf(dist / 13.5 + 20.0)


func _pay_for(a: Vector3, b: Vector3, per_100m: float) -> int:
	return clampi(int(round(a.distance_to(b) * per_100m / 100.0 * 100.0 / 50.0)) * 50, 400, 2500)


func _update_active(delta: float) -> void:
	var p: Vector3 = main.avatar.global_position
	active.t = float(active.t) + delta
	var car: Car = main.car
	match String(active.type):
		"courier", "stvo":
			# Fahrschule: nur in der Stadt, wer sie verlässt, fällt durch
			if String(active.type) == "stvo":
				if _in_city_streets(p):
					_off_ride = 0.0
				else:
					_off_ride += delta
					if _off_ride > 5.0:
						_fail()
						return
			var ok_vehicle: bool = not active.get("bike", false) or (car.is_bike and not main.on_foot and main.riding == null)
			if _arrived(p, active.dest) and ok_vehicle:
				_complete()
			elif active.has("limit") and active.t > active.limit:
				_fail()
		"taxi":
			if active.phase == 0:
				# Fahrgäste steigen nur in ein Auto (nicht aufs Motorrad, nicht ins Boot oder Flugzeug)
				var in_car: bool = not main.on_foot and main.riding == null and not car.is_bike
				if _arrived(p, active.pickup) and not main.on_foot and not in_car:
					_taxi_hint_t -= get_process_delta_time()
					if _taxi_hint_t <= 0.0:
						_taxi_hint_t = 4.0
						main.hud.show_toast("Der Fahrgast steigt nur in ein Auto ein", 2.5, Color(1, 0.6, 0.3))
				if _arrived(p, active.pickup) and in_car and absf(car.speed_kmh) < 20.0:
					# Fahrgast steigt ein
					if _passenger:
						_passenger.queue_free()
						_passenger = null
					var dest := _place(active.to, true)
					active["dest"] = dest
					active["phase"] = 1
					active["t"] = 0.0
					active["limit"] = _time_for(p, dest) * 1.3
					active["dmg0"] = car.damage
					active["car"] = car.model_id
					if active.reward.is_empty() or not active.id.begins_with("s_"):
						active.reward = {"money": _pay_for(p, dest, 5.0)}
					_set_target(dest)
					changed.emit()
			else:
				var hurt: float = car.damage - float(active.dmg0)
				if main.on_foot or car.model_id != active.car:
					_fail()
				elif active.get("no_damage", false) and hurt > 6.0:
					_fail()
				elif _arrived(p, active.dest) and absf(car.speed_kmh) < 25.0:
					# Unfälle kosten Trinkgeld
					var keep := clampf(1.0 - hurt * 0.03, 0.3, 1.0)
					active.reward["money"] = int(round(int(active.reward.get("money", 0)) * keep / 50.0)) * 50
					_complete()
				elif active.t > active.limit:
					_fail()
		"chaos":
			if active.t > active.limit:
				_fail()
		"jump":
			active.t = 0.0
		"air":
			var ac2: Aircraft = main.riding as Aircraft
			var right: bool = ac2 != null and (active.get("craft", "") != "heli" or ac2.is_heli())
			if active.phase == 0:
				active.t = 0.0
				if right and ac2.airborne:
					active.phase = 1
					active["gates"] = _air_gates()
					active["gate"] = 0
					_set_air_target(active.gates[0])
					changed.emit()
			else:
				if not right:
					_off_ride += delta
					if _off_ride > 6.0:
						_fail()
						return
				else:
					_off_ride = 0.0
				var ag: Array = active.gates
				if p.distance_to(ag[active.gate]) < 16.0:
					active.gate = int(active.gate) + 1
					_add_coin_fx()
					if active.gate >= ag.size():
						_complete()
						return
					_set_air_target(ag[active.gate])
				if active.t > active.limit:
					_fail()
		"skydive":
			active.t = 0.0
			var ac3: Aircraft = main.riding as Aircraft
			var w2: Walker = main.walker
			if active.phase == 0:
				if ac3 and ac3.altitude > 120.0:
					active.phase = 1
					var spot := _place(["building", "stunt"], false)
					active["dest"] = spot
					_set_target(spot, false)
					changed.emit()
			elif active.phase == 1:
				if w2 and w2.parachute:
					active.phase = 2
			elif active.phase == 2:
				if w2 == null or not w2.parachute:
					# gelandet: im Kreis?
					if w2 and Vector2(p.x, p.z).distance_to(Vector2(active.dest.x, active.dest.z)) < 40.0:
						_complete()
					else:
						_fail()
		"seaplane":
			active.t = 0.0
			var ac4: Aircraft = main.riding as Aircraft
			if active.phase == 0:
				if ac4 and ac4.kind == "seaplane" and ac4.airborne:
					active.phase = 1
					var l: Array = Terrain.LAKES[int(active.lake)]
					var c: Vector2 = l[0]
					active["dest"] = Vector3(c.x, Terrain.WATER_Y, c.y)
					_set_target(active.dest, false)
					changed.emit()
			elif ac4 and ac4.kind == "seaplane" and not ac4.airborne and ac4._on_water:
				var l2: Array = Terrain.LAKES[int(active.lake)]
				if Vector2(p.x, p.z).distance_to(l2[0]) < float(l2[1]) + 10.0:
					_complete()
		"theft":
			active.t = 0.0
			if main.crime.stolen_car == null and fmod(Time.get_ticks_msec() / 1000.0, 3.0) < delta:
				_target_parked()
			elif main.crime.stolen_car != null and _target_node:
				_clear_target()
		"boat":
			if active.phase == 0:
				active.t = 0.0
				if main.riding is Boat and (active.get("craft", "") != "jetski" or main.riding is Jetski):
					active.phase = 1
					active["gates"] = _boat_gates(int(active.lake), main.riding.global_position)
					active["gate"] = 0
					_set_target(active.gates[0], false)
					changed.emit()
			else:
				if not (main.riding is Boat):
					_off_ride += delta
					if _off_ride > 6.0:
						_fail()
						return
				else:
					_off_ride = 0.0
				var gates: Array = active.gates
				var gp: Vector3 = gates[active.gate]
				if Vector2(p.x, p.z).distance_to(Vector2(gp.x, gp.z)) < 13.0:
					active.gate = int(active.gate) + 1
					_add_coin_fx()
					if active.gate >= gates.size():
						_complete()
						return
					_set_target(gates[active.gate], false)
				if active.t > active.limit:
					_fail()


func _arrived(p: Vector3, dest: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Vector2(dest.x, dest.z)) < ARRIVE_RADIUS


## Restzeit in Sekunden (oder -1 ohne Zeitlimit)
func time_left() -> float:
	if active.is_empty() or not active.has("limit"):
		return -1.0
	if String(active.type) == "taxi" and active.phase == 0:
		return -1.0
	if String(active.type) in ["boat", "air"] and active.phase == 0:
		return -1.0
	return maxf(0.0, float(active.limit) - float(active.t))


func _complete() -> void:
	if active.is_empty():
		return
	var r: Dictionary = active.reward.duplicate(true)
	var q := Rewards.data(save)
	var story := String(active.id).begins_with("s_")
	if story and not q.done.has(active.id):
		q.done.append(active.id)
	elif _rng.randf() < 0.12:
		r.merge(_random_item(_rng, q, true))
	_end()
	_give(r)
	_add("mission", 1)
	if story:
		_refresh_givers()
	changed.emit()


func _fail() -> void:
	if active.is_empty():
		return
	_end()
	failed.emit()
	main.hud.show_toast("Auftrag gescheitert", 2.0, Color(1, 0.4, 0.3))
	changed.emit()


## Auftrag abbrechen (aus der Liste)
func cancel() -> void:
	if active.is_empty():
		return
	_end()   # bei der Flucht bleibt die Polizei natürlich hinter dir
	changed.emit()


func _end() -> void:
	if String(active.get("type", "")) == "stvo":
		save.stvo_on = bool(active.get("stvo_before", false))
	active = {}
	_off_ride = 0.0
	_clear_target()
	if _passenger:
		_passenger.queue_free()
		_passenger = null


func _set_target(pos: Vector3, route := true) -> void:
	_clear_target()
	# Steht das Ziel auf der Fahrbahn (geparktes Auto), kommt die Säule auf den Gehweg daneben
	var at := pos
	if route and main.city.road_dist(Vector2(pos.x, pos.z)) < City.ROAD_W * 0.5 + 1.0:
		at = _on_sidewalk(pos)
	_target_node = _beacon(at, TARGET_COLOR, 8.0, false, not route)
	add_child(_target_node)
	_target_marker = {"pos": pos, "color": TARGET_COLOR, "name": "Auftragsziel", "kind": "mission"}
	main.markers.append(_target_marker)
	if route:
		# Kleinerer Radius als unserer: das Navi meldet sich nicht mit "Ziel erreicht"
		main.nav.set_target(pos, String(active.get("title", "Ziel")), ARRIVE_RADIUS * 0.5)


func _clear_target() -> void:
	if _target_node:
		_target_node.queue_free()
		_target_node = null
	if not _target_marker.is_empty():
		main.markers.erase(_target_marker)
		_target_marker = {}
		if main.nav.has_target and main.nav.target_name == String(active.get("title", "Ziel")):
			main.nav.clear_target()
	elif main.nav.has_target and not active.is_empty() and main.nav.target_name == String(active.get("title", "")):
		main.nav.clear_target()


func _spawn_passenger(pos: Vector3) -> void:
	var cols := [Color(0.9, 0.3, 0.5), Color(0.3, 0.7, 0.9), Color(0.95, 0.8, 0.3), Color(0.5, 0.85, 0.4)]
	_passenger = PersonModel.build(cols[_rng.randi() % cols.size()], Color(0.18, 0.18, 0.22), Color(), -1)
	add_child(_passenger)
	# Neben der Säule auf dem Gehweg, Blick zur Straße
	var pose: Dictionary = main.city.nearest_road_pose(pos)
	_passenger.global_position = pos + pose.dir * 2.0
	var road: Vector3 = pose.pos + pose.dir * 2.0
	_passenger.look_at(Vector3(road.x, pos.y, road.z), Vector3.UP)
	_passenger.rotate_y(PI)


## Rusty Joe: Navi zum nächsten passenden geparkten Auto
func _target_parked() -> void:
	var p: Vector3 = main.avatar.global_position
	var best: Car = null
	for c in main.crime.parked:
		if is_instance_valid(c) and int(CarData.get_model(c.model_id).rarity) >= int(active.get("rarity", 0)):
			if best == null or c.global_position.distance_to(p) < best.global_position.distance_to(p):
				best = c
	if best:
		if _target_node == null or _target_marker.is_empty() or _target_marker.pos.distance_to(best.global_position) > 3.0:
			_set_target(best.global_position)


func _nearest_rental() -> Node3D:
	var l: Array = Terrain.LAKES[int(active.get("lake", 0))]
	var c: Vector2 = l[0]
	var best: Node3D = null
	for b in main.boats.list:
		if b.kind == "rental":
			var bp := Vector2(b.global_position.x, b.global_position.z)
			if best == null or bp.distance_to(c) < Vector2(best.global_position.x, best.global_position.z).distance_to(c):
				best = b
	return best


## Bojen im See: im Kreis um die Mitte, nur wo das Wasser tief genug ist
func _boat_gates(n: int, from: Vector3) -> Array:
	var l: Array = Terrain.LAKES[n]
	var c: Vector2 = l[0]
	var start := atan2(from.z - c.y, from.x - c.x)
	var out := []
	for k in 6:
		var a := start + (k + 1) * TAU / 7.0
		for shrink in [0.62, 0.5, 0.4, 0.3]:
			var q := c + Vector2(cos(a) * l[1] * shrink, sin(a) * l[2] * shrink)
			if Terrain.depth(q.x, q.y) > 1.5:
				out.append(Vector3(q.x, Terrain.WATER_Y, q.y))
				break
	if out.is_empty():
		out.append(Vector3(c.x, Terrain.WATER_Y, c.y))
	return out


## Ringe in der Luft über der Stadt (Rundflug)
func _air_gates() -> Array:
	var out := []
	var pts := [[3, 2], [7, 1], [11, 3], [10, 6], [5, 6], [2, 4]]
	for k in pts.size():
		var q: Vector3 = main.city.node_pos(pts[k][0], pts[k][1])
		out.append(Vector3(q.x, 55.0 + (k % 3) * 15.0, q.z))
	return out


## Ring in der Luft als Ziel (senkrecht, zum Durchfliegen)
func _set_air_target(pos: Vector3) -> void:
	_clear_target()
	var root := Node3D.new()
	var solid := StandardMaterial3D.new()
	solid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	solid.albedo_color = TARGET_COLOR
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 11.0
	tm.outer_radius = 12.5
	tm.rings = 48
	tm.material = solid
	ring.mesh = tm
	ring.rotation.x = PI / 2.0
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	add_child(root)
	root.global_position = pos
	# Ring schaut zum Spieler, damit man gut hindurchfliegen kann
	var from: Vector3 = main.avatar.global_position
	from.y = pos.y
	if from.distance_to(pos) > 1.0:
		root.look_at(from, Vector3.UP)
	_target_node = root
	_target_marker = {"pos": pos, "color": TARGET_COLOR, "name": "Auftragsziel"}
	main.markers.append(_target_marker)


func _add_coin_fx() -> void:
	rewarded.emit({})
