class_name Tuning
extends RefCounted
## Was man in der Turbo Garage kaufen kann. Preise steigen mit dem Wert des Autos.

## Schlüssel, Name, Beschreibung, Grundpreise pro Stufe
const PARTS := [
	["power", "Leistung", "Chip, Turbo, Auspuff: +12 % Kraft pro Stufe, besser beim Beschleunigen", [2000, 4000, 8000, 14000, 22000]],
	["speed", "Höchstgeschwindigkeit", "Getriebe und Aerodynamik: +5 % Spitze pro Stufe", [1500, 3500, 7000, 12000, 20000]],
	["health", "Haltbarkeit", "Verstärkte Karosserie und Überrollkäfig: 25 % mehr aushalten pro Stufe, explodiert später", [1500, 3000, 6000, 10000]],
	["ram", "Rammbügel", "Verstärkte Front: angefahrene Autos fliegen pro Stufe 40 % weiter weg", [1000, 2500, 5000]],
]
## Reifen: Schlüssel, Name, Beschreibung, Grundpreis
const TIRES := [
	["standard", "Standard-Reifen", "Ausgewogen, gehören zum Auto", 0],
	["grip", "Grip-Reifen", "Kleben auf der Straße: schnellere Kurven, schwer zu driften", 3000],
	["drift", "Drift-Reifen", "Heck bricht leicht aus: lange, schöne Drifts", 2500],
]
## Federung (Fahrwerk): Schlüssel, Name, Beschreibung, Grundpreis
const SUSPENSIONS := [
	["standard", "Serienfahrwerk", "Ausgewogen, gehört zum Auto", 0],
	["sport", "Sportfahrwerk", "Tiefer und straffer: kaum Seitenneigung, mehr Grip auf Asphalt, schlecht im Gelände", 2500],
	["comfort", "Komfortfahrwerk", "Weich und ruhig: schluckt Bodenwellen und Bordsteine, etwas träge in Kurven", 1800],
	["offroad", "Geländefahrwerk", "Höhergelegt mit viel Federweg: kommt durch Sand und über Hügel, wankt in Kurven", 3200],
]
## Werte je Fahrwerk: Höhe (m), Federhärte, Federweg (m), Dämpfung Druck/Zug, Wanken, Grip auf Asphalt, Gelände-Bonus
const SUSPENSION_VALUES := {
	"standard": {"lift": 0.0, "stiff": 48.0, "travel": 0.18, "comp": 3.2, "rel": 4.2, "roll": 0.04, "grip": 1.0, "offroad": 0.0},
	"sport": {"lift": -0.07, "stiff": 80.0, "travel": 0.11, "comp": 4.6, "rel": 5.6, "roll": 0.015, "grip": 1.08, "offroad": -0.25},
	"comfort": {"lift": 0.02, "stiff": 32.0, "travel": 0.24, "comp": 2.4, "rel": 3.0, "roll": 0.06, "grip": 0.97, "offroad": 0.1},
	"offroad": {"lift": 0.1, "stiff": 36.0, "travel": 0.32, "comp": 2.8, "rel": 3.6, "roll": 0.07, "grip": 0.95, "offroad": 0.5},
}
## Grundpreise des früheren Teils „Tank“, nur noch zum Erstatten in alten Spielständen
const OLD_TANK_PRICES := [800, 1800, 3500, 6000]
const TUV_LIMIT := 7      ## mehr Leistungs- und Tempo-Stufen: nicht straßenzugelassen


## Wie teuer Tuning insgesamt ist (Grundpreise oben mal PRICE_SCALE)
const PRICE_SCALE := 3.0
## So teuer war es, als es noch den Tank gab: der wird zum alten Preis erstattet
const OLD_TANK_SCALE := 2.0


static func factor(id: String) -> float:
	return clampf(CarData.get_model(id).price / 96000.0, 0.4, 6.0)


static func price(id: String, base: int, scale := PRICE_SCALE) -> int:
	return int(round(base * scale * factor(id) / 50.0) * 50)


## Wie viel Schaden ein Aufprall anrichtet (1.0 = Serie, kleiner = robuster)
static func damage_factor(tune: Dictionary) -> float:
	return 1.0 / (1.0 + 0.25 * int(tune.get("health", 0)))


## Wie stark angefahrene Autos wegfliegen (1.0 = Serie)
static func ram_factor(tune: Dictionary) -> float:
	return 1.0 + 0.4 * int(tune.get("ram", 0))


## Früher gekauften größeren Tank ausbauen, liefert den Kaufpreis (0 = keiner da)
static func remove_tank(id: String, tune: Dictionary) -> int:
	var sum := 0
	for i in clampi(int(tune.get("tank", 0)), 0, OLD_TANK_PRICES.size()):
		sum += price(id, OLD_TANK_PRICES[i], OLD_TANK_SCALE)
	tune.erase("tank")
	return sum


## Welche Reifen gerade drauf sind
static func tires_on(tune: Dictionary) -> String:
	var t = tune.get("tires", "standard")
	return t if t is String else "standard"


static func tires_owned(tune: Dictionary) -> Array:
	return tune.get("tires_owned", ["standard"])


## Welches Fahrwerk gerade eingebaut ist
static func susp_on(tune: Dictionary) -> String:
	var s = tune.get("susp", "standard")
	return s if s is String and SUSPENSION_VALUES.has(s) else "standard"


static func susp_owned(tune: Dictionary) -> Array:
	return tune.get("susp_owned", ["standard"])


static func susp_values(tune: Dictionary) -> Dictionary:
	return SUSPENSION_VALUES[susp_on(tune)]


## Geländetauglichkeit 0..1 aus Auto und Fahrwerk (1 = Sand bremst kaum)
static func offroad(id: String, tune: Dictionary) -> float:
	return clampf(float(CarData.get_model(id).get("offroad", 0.0)) + susp_values(tune).offroad, 0.0, 1.0)


## Stufen, die für den TÜV zählen
static func total_levels(tune: Dictionary) -> int:
	return int(tune.get("power", 0)) + int(tune.get("speed", 0))


## Was insgesamt investiert wurde (für den Wiederverkauf)
static func spent(id: String, tune: Dictionary) -> int:
	var sum := 0
	for p in PARTS:
		var lv := int(tune.get(p[0], 0))
		for i in mini(lv, p[3].size()):
			sum += price(id, p[3][i])
	for t in TIRES:
		if t[0] != "standard" and tires_owned(tune).has(t[0]):
			sum += price(id, t[3])
	for t in SUSPENSIONS:
		if t[0] != "standard" and susp_owned(tune).has(t[0]):
			sum += price(id, t[3])
	return sum


## Alte Spielstände (Motor/Bremsen/...) auf das neue System umstellen
static func migrate(tune: Dictionary) -> void:
	if tune.has("engine"):
		tune["power"] = mini(int(tune.get("engine", 0)) + int(tune.get("weight", 0)), 5)
		tune["speed"] = mini(int(tune.get("engine", 0)), 5)
		for k in ["engine", "brakes", "suspension", "weight"]:
			tune.erase(k)
	if not (tune.get("tires", "standard") is String):
		tune["tires"] = "standard"
	if not tune.has("tires_owned"):
		tune["tires_owned"] = ["standard"]
	if not tune.has("susp_owned"):
		tune["susp_owned"] = ["standard"]
	if not (tune.get("susp", "standard") is String):
		tune["susp"] = "standard"
