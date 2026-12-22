class_name EngineSound
extends RefCounted
## Welcher Motor klingt wie? Ordnet jedem Automodell nach Seltenheit und Bauart einen Motorklang zu.
## Gewöhnliche Autos sind leise und brav, legendäre laut mit Fehlzündungen.
## Die Klänge selbst erzeugt tools/build_sounds.py (drei Drehzahlen je Motor: low, mid, high).

const PATH := "res://assets/audio/engine/%s_%s.wav"
const TAGS := ["low", "mid", "high"]

## anchors: Drehzahlen der drei Aufnahmen, idle/red: Leerlauf und Begrenzer im Spiel, db: Lautstärke
## pops: Fehlzündungen beim Gaswegnehmen, turbo: Abblasventil, snap: Knall beim Hochschalten
const PROFILES := {
	"small": {"anchors": [1000.0, 2900.0, 5400.0], "idle": 850.0, "red": 5200.0, "db": -11.0},
	"sport4": {"anchors": [1000.0, 3200.0, 6200.0], "idle": 900.0, "red": 6300.0, "db": -8.5},
	"v6": {"anchors": [1000.0, 3300.0, 6600.0], "idle": 850.0, "red": 6900.0, "db": -6.0},
	"v8": {"anchors": [900.0, 3200.0, 6800.0], "idle": 800.0, "red": 7200.0, "db": -3.5, "turbo": true, "snap": true},
	"v12": {"anchors": [1200.0, 4200.0, 8600.0], "idle": 1100.0, "red": 9200.0, "db": 0.0, "pops": true, "snap": true},
	"blower": {"anchors": [850.0, 3000.0, 6400.0], "idle": 780.0, "red": 6900.0, "db": 0.5, "pops": true, "snap": true},
	"electric": {"anchors": [1000.0, 3700.0, 9100.0], "idle": 500.0, "red": 9500.0, "db": -8.0},
	"bike1": {"anchors": [1400.0, 4000.0, 8200.0], "idle": 1300.0, "red": 8400.0, "db": -8.0},
	"bike2": {"anchors": [900.0, 2400.0, 5200.0], "idle": 850.0, "red": 5400.0, "db": -4.5},
	"bike4": {"anchors": [1500.0, 5500.0, 11500.0], "idle": 1400.0, "red": 12000.0, "db": -3.5, "snap": true},
}
const BY_RARITY := ["small", "sport4", "v6", "v8", "v12"]


## Name des Motorklangs für ein Modell aus CarData
static func kind_for(model_id: String) -> String:
	var m := CarData.get_model(model_id)
	if m.get("bike", false):
		if m.mesh == "bike/sport":
			return "bike4"
		return "bike2" if m.mesh == "bike/cruiser" else "bike1"
	if String(m.kind).begins_with("Elektro"):
		return "electric"
	if model_id == "police":
		return "v6"
	# Legendäre Geländewagen und Pickups: Kompressor-V8 statt V12
	if m.rarity == 4 and float(m.get("offroad", 0.0)) >= 0.6:
		return "blower"
	return BY_RARITY[clampi(m.rarity, 0, 4)]


static func profile(kind: String) -> Dictionary:
	return PROFILES[kind]


static func stream(kind: String, tag: String) -> AudioStream:
	return load(PATH % [kind, tag])


## Drehzahl 0..1 (Leerlauf bis Begrenzer) -> Umdrehungen
static func to_rpm(kind: String, frac: float) -> float:
	var p: Dictionary = PROFILES[kind]
	return lerpf(p.idle, p.red, clampf(frac, 0.0, 1.0))


## Wie laut die drei Aufnahmen bei dieser Drehzahl sind (gleichmäßig laut überblendet)
static func weights(kind: String, rpm: float) -> Array[float]:
	var a: Array = PROFILES[kind].anchors
	if rpm <= a[0]:
		return [1.0, 0.0, 0.0]
	if rpm >= a[2]:
		return [0.0, 0.0, 1.0]
	var k := 0 if rpm < a[1] else 1
	var t: float = log(rpm / a[k]) / log(a[k + 1] / a[k])
	var w: Array[float] = [0.0, 0.0, 0.0]
	w[k] = cos(t * PI * 0.5)
	w[k + 1] = sin(t * PI * 0.5)
	return w
