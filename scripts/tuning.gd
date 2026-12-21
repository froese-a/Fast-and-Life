class_name Tuning
extends RefCounted
## Was man in der Turbo Garage kaufen kann. Preise steigen mit dem Wert des Autos.

## Schlüssel, Name, Beschreibung, Grundpreise pro Stufe
const PARTS := [
	["power", "Leistung", "Chip, Turbo, Auspuff: +12 % Kraft pro Stufe, besser beim Beschleunigen", [2000, 4000, 8000, 14000, 22000]],
	["speed", "Höchstgeschwindigkeit", "Getriebe und Aerodynamik: +5 % Spitze pro Stufe", [1500, 3500, 7000, 12000, 20000]],
	["health", "Haltbarkeit", "Verstärkte Karosserie und Überrollkäfig: 25 % mehr aushalten pro Stufe, explodiert später", [1500, 3000, 6000, 10000]],
	["tank", "Tank", "Größerer Tank: +15 Liter pro Stufe, länger fahren ohne Tanken", [800, 1800, 3500, 6000]],
]
## Reifen: Schlüssel, Name, Beschreibung, Grundpreis
const TIRES := [
	["standard", "Standard-Reifen", "Ausgewogen, gehören zum Auto", 0],
	["grip", "Grip-Reifen", "Kleben auf der Straße: schnellere Kurven, schwer zu driften", 3000],
	["drift", "Drift-Reifen", "Heck bricht leicht aus: lange, schöne Drifts", 2500],
]
const BASE_TANK := 45.0
const TANK_STEP := 15.0
const TUV_LIMIT := 7      ## mehr Leistungs- und Tempo-Stufen: nicht straßenzugelassen


static func factor(id: String) -> float:
	return clampf(CarData.get_model(id).price / 48000.0, 0.4, 6.0)


static func price(id: String, base: int) -> int:
	return int(round(base * factor(id) / 50.0) * 50)


## Wie viel Schaden ein Aufprall anrichtet (1.0 = Serie, kleiner = robuster)
static func damage_factor(tune: Dictionary) -> float:
	return 1.0 / (1.0 + 0.25 * int(tune.get("health", 0)))


static func tank_capacity(tune: Dictionary) -> float:
	return BASE_TANK + TANK_STEP * int(tune.get("tank", 0))


## Welche Reifen gerade drauf sind
static func tires_on(tune: Dictionary) -> String:
	var t = tune.get("tires", "standard")
	return t if t is String else "standard"


static func tires_owned(tune: Dictionary) -> Array:
	return tune.get("tires_owned", ["standard"])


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
