class_name EngineSound
extends RefCounted
## Welcher Motor klingt wie? Ordnet jedem Automodell nach Seltenheit und Bauart einen Motorklang zu.
## Gewöhnliche Autos sind leise und brav, legendäre laut mit Fehlzündungen.
## Die Klänge selbst erzeugt tools/build_sounds.py: je Motor fünf Drehzahlen unter Gas (on1..on5)
## und drei im Schub, also mit dem Fuß vom Gas (off1..off3).

const PATH := "res://assets/audio/engine/%s_%s.wav"
## Bei welcher Drehzahl (0 = Leerlauf, 1 = Begrenzer) aufgenommen wurde, wie in build_sounds.py
const ON: Array[float] = [0.0, 0.22, 0.45, 0.72, 1.0]
const OFF: Array[float] = [0.15, 0.45, 0.9]
const CRUISE := "on3"          ## eine Aufnahme für Fahrzeuge, die nur nebenbei zu hören sind

## idle/red: Leerlauf und Begrenzer (wie in build_sounds.py), db: Lautstärke
## pops: wie gern es im Auspuff knallt (0..1), turbo: Abblasventil
const PROFILES := {
	"small": {"idle": 850.0, "red": 5200.0, "db": -11.0, "pops": 0.0},
	"sport4": {"idle": 900.0, "red": 6300.0, "db": -8.5, "pops": 0.0},
	"v6": {"idle": 850.0, "red": 6900.0, "db": -6.0, "pops": 0.15},
	"v8": {"idle": 800.0, "red": 7200.0, "db": -3.5, "pops": 0.5, "turbo": true},
	# aus echten Rennwagen-Aufnahmen (tools/build_race_engines.py)
	"race": {"idle": 1000.0, "red": 7900.0, "db": 0.0, "pops": 1.0},
	"muscle": {"idle": 800.0, "red": 5600.0, "db": 0.5, "pops": 1.0},
	"electric": {"idle": 500.0, "red": 9500.0, "db": -8.0, "pops": 0.0},
	"bike1": {"idle": 1300.0, "red": 8400.0, "db": -8.0, "pops": 0.15},
	"bike2": {"idle": 850.0, "red": 5400.0, "db": -4.5, "pops": 0.5},
	"bike4": {"idle": 1400.0, "red": 12000.0, "db": -3.5, "pops": 0.6},
}
const BY_RARITY := ["small", "sport4", "v6", "v8", "race"]


## Name des Motorklangs für ein Modell aus CarData
static func kind_for(model_id: String) -> String:
	var m := CarData.get_model(model_id)
	if m.get("hover", false) or String(m.kind).begins_with("Elektro"):
		return "electric"
	if m.get("bike", false):
		if m.mesh in ["bike/sport", "bike/naked"]:
			return "bike4"
		return "bike2" if m.mesh == "bike/cruiser" else "bike1"
	if model_id == "police":
		return "v6"
	# Legendäre Geländewagen und Pickups: tiefer, bulliger V8 statt Rennmotor
	if m.rarity == 4 and float(m.get("offroad", 0.0)) >= 0.6:
		return "muscle"
	return BY_RARITY[clampi(m.rarity, 0, 4)]


static func profile(kind: String) -> Dictionary:
	return PROFILES[kind]


static func stream(kind: String, tag: String) -> AudioStream:
	return load(PATH % [kind, tag])


## Drehzahl 0..1 (Leerlauf bis Begrenzer) -> Umdrehungen
static func to_rpm(kind: String, frac: float) -> float:
	var p: Dictionary = PROFILES[kind]
	return lerpf(p.idle, p.red, clampf(frac, 0.0, 1.0))


## Drehzahl, mit der eine Aufnahme gemacht wurde (frac aus ON oder OFF)
static func anchor(kind: String, frac: float) -> float:
	return to_rpm(kind, frac)


## Wie laut jede Aufnahme der Reihe at (ON oder OFF) bei dieser Drehzahl ist, gleichmäßig laut überblendet
static func weights(kind: String, at: Array[float], rpm: float) -> Array[float]:
	var w: Array[float] = []
	w.resize(at.size())
	w.fill(0.0)
	var last := at.size() - 1
	if rpm <= anchor(kind, at[0]):
		w[0] = 1.0
	elif rpm >= anchor(kind, at[last]):
		w[last] = 1.0
	else:
		var k := 0
		while rpm >= anchor(kind, at[k + 1]):
			k += 1
		var lo := anchor(kind, at[k])
		var t := log(rpm / lo) / log(anchor(kind, at[k + 1]) / lo)
		w[k] = cos(t * PI * 0.5)
		w[k + 1] = sin(t * PI * 0.5)
	return w
