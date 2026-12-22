class_name Skills
extends RefCounted
## Fähigkeiten der Figur (nicht des Autos): im Laden "Neon Threads" in Stufen kaufen.
## Gelten zu Fuß und in jedem Auto, auch im geklauten.

## Schlüssel, Name, Beschreibung, Preise pro Stufe
const DEFS := [
	["health", "Gesundheit", "25 % mehr aushalten pro Stufe", [2000, 5000, 11000, 22000]],
	["stamina", "Ausdauer", "30 % länger sprinten und schnell schwimmen pro Stufe", [1500, 4000, 9000, 18000]],
	["police", "Polizeiaufmerksamkeit", "Pro Stufe 12 % weniger: Sterne kommen langsamer, die Polizei gibt früher auf", [4000, 9000, 18000, 32000, 50000]],
]


static func level(save: SaveGame, key: String) -> int:
	return int(save.skills.get(key, 0))


static func prices(key: String) -> Array:
	for d in DEFS:
		if d[0] == key:
			return d[3]
	return []


## Preis der nächsten Stufe, -1 = voll ausgebaut
static func next_price(save: SaveGame, key: String) -> int:
	var p := prices(key)
	var lv := level(save, key)
	return p[lv] if lv < p.size() else -1


static func buy(save: SaveGame, key: String) -> bool:
	var p := next_price(save, key)
	if p < 0 or save.money < p:
		return false
	save.money -= p
	save.skills[key] = level(save, key) + 1
	save.save_game()
	return true


## Wie stark Verletzungen wirken (1.0 = ohne Upgrade)
static func injury_factor(save: SaveGame) -> float:
	return 1.0 / (1.0 + 0.25 * level(save, "health"))


## Wie schnell die Ausdauer sinkt (1.0 = ohne Upgrade)
static func drain_factor(save: SaveGame) -> float:
	return 1.0 / (1.0 + 0.3 * level(save, "stamina"))


## Wie aufmerksam die Polizei ist (1.0 = ohne Upgrade)
static func police_factor(save: SaveGame) -> float:
	return 1.0 - 0.12 * level(save, "police")
