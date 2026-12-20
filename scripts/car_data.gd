class_name CarData
extends RefCounted
## Alle Automodelle im Spiel. Marken und Modelle sind frei erfunden.
## Preise und Werte sind Startwerte zum Ausbalancieren.

const MODELS := {
	"pico": {
		"brand": "Pico", "name": "Città", "kind": "Kleinwagen", "class": "D",
		"price": 9000,
		"engine": 5400.0, "top_kmh": 165.0, "mass": 980.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 22.0,
		"size": Vector3(1.7, 0.55, 3.7), "cabin": Vector3(1.5, 0.6, 2.1), "cabin_z": -0.15,
		"color": Color(0.95, 0.75, 0.15), "spoiler": false,
	},
	"ranger": {
		"brand": "Ranger", "name": "Tourer", "kind": "Kombi", "class": "C",
		"price": 22000,
		"engine": 7000.0, "top_kmh": 190.0, "mass": 1400.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.85, 0.55, 4.7), "cabin": Vector3(1.65, 0.55, 3.0), "cabin_z": -0.55,
		"color": Color(0.15, 0.35, 0.75), "spoiler": false,
	},
	"vortex_gt": {
		"brand": "Vortex", "name": "GT", "kind": "Sportcoupé", "class": "B",
		"price": 48000,
		"engine": 9500.0, "top_kmh": 220.0, "mass": 1250.0,
		"grip_front": 2.7, "grip_rear": 2.9, "brake": 26.0,
		"size": Vector3(1.86, 0.5, 4.4), "cabin": Vector3(1.55, 0.5, 2.0), "cabin_z": -0.3,
		"color": Color(0.85, 0.06, 0.08), "spoiler": true,
	},
	"vortex_apex": {
		"brand": "Vortex", "name": "Apex", "kind": "Supersportler", "class": "A",
		"price": 140000,
		"engine": 13500.0, "top_kmh": 275.0, "mass": 1350.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(2.0, 0.45, 4.6), "cabin": Vector3(1.5, 0.42, 1.8), "cabin_z": -0.2,
		"color": Color(0.1, 0.1, 0.12), "spoiler": true,
	},
}

## Reihenfolge im Autohändler
const ORDER := ["pico", "ranger", "vortex_gt", "vortex_apex"]


static func get_model(id: String) -> Dictionary:
	return MODELS.get(id, MODELS["pico"])


static func full_name(id: String) -> String:
	var m := get_model(id)
	return "%s %s" % [m.brand, m.name]
