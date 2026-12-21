class_name CarData
extends RefCounted
## Alle Automodelle im Spiel. Marken und Modelle sind frei erfunden.
## Preise und Werte sind Startwerte zum Ausbalancieren.

const MODELS := {
	"pico": {
		"mesh": "real/compact_2007", "key": "e86147",
		"brand": "Pico", "name": "Città", "kind": "Kleinwagen", "class": "D",
		"price": 9000, "ps": 90, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Klein, wendig, sparsam. Perfekt für die ersten Runden.",
		"engine": 5400.0, "top_kmh": 165.0, "mass": 980.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 22.0,
		"size": Vector3(1.7, 0.55, 3.7), "cabin": Vector3(1.5, 0.6, 2.1), "cabin_z": -0.15,
		"color": Color(0.95, 0.75, 0.15), "spoiler": false,
	},
	"ranger": {
		"mesh": "real/wagon_1980", "key": "82879d",
		"brand": "Ranger", "name": "Tourer", "kind": "Kombi", "class": "C",
		"price": 22000, "ps": 160, "rarity": 0, "drive": "Heck", "seats": 5,
		"info": "Viel Platz, ruhiger Lauf, gutmütig im Grenzbereich.",
		"engine": 7000.0, "top_kmh": 190.0, "mass": 1400.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.85, 0.55, 4.7), "cabin": Vector3(1.65, 0.55, 3.0), "cabin_z": -0.55,
		"color": Color(0.15, 0.35, 0.75), "spoiler": false,
	},
	"vortex_gt": {
		"mesh": "real/sedan_1991", "key": "5ac487",
		"brand": "Vortex", "name": "GT", "kind": "Sportcoupé", "class": "B",
		"price": 48000, "ps": 380, "rarity": 2, "drive": "Heck", "seats": 2,
		"info": "Der Klassiker unter den Sportwagen. Driftet wunderbar.",
		"engine": 9500.0, "top_kmh": 220.0, "mass": 1250.0,
		"grip_front": 2.7, "grip_rear": 2.9, "brake": 26.0,
		"size": Vector3(1.86, 0.5, 4.4), "cabin": Vector3(1.55, 0.5, 2.0), "cabin_z": -0.3,
		"color": Color(0.85, 0.06, 0.08), "spoiler": true,
	},
	"vortex_apex": {
		"mesh": "concept", "key": "e35e49",
		"brand": "Vortex", "name": "Apex", "kind": "Supersportler", "class": "A",
		"price": 140000, "ps": 620, "rarity": 3, "drive": "Heck", "seats": 2,
		"info": "Flach, laut, brutal schnell. Nur für geübte Fahrer.",
		"engine": 13500.0, "top_kmh": 275.0, "mass": 1350.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(2.0, 0.45, 4.6), "cabin": Vector3(1.5, 0.42, 1.8), "cabin_z": -0.2,
		"color": Color(0.1, 0.1, 0.12), "spoiler": true,
	},
	"voltline_spark": {
		"mesh": "real/sedan_2003", "key": "e6e6ef",
		"brand": "Voltline", "name": "Spark", "kind": "Elektro-Limousine", "class": "B",
		"price": 36000, "ps": 300, "rarity": 1, "drive": "Heck", "seats": 5,
		"info": "Elektroauto: zieht sofort kräftig an, oben heraus etwas zahmer.",
		"engine": 10500.0, "top_kmh": 200.0, "mass": 1700.0,
		"grip_front": 2.7, "grip_rear": 2.9, "brake": 27.0,
		"size": Vector3(1.9, 0.55, 4.7), "cabin": Vector3(1.65, 0.5, 2.6), "cabin_z": -0.3,
		"color": Color(0.85, 0.88, 0.9), "spoiler": false,
	},
	"halcyon_phantom": {
		"mesh": "concept", "key": "607acd",
		"brand": "Halcyon", "name": "Phantom", "kind": "Hypercar", "class": "S",
		"price": 900000, "ps": 1100, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "Das schnellste Auto der Stadt. Wer es fährt, hat es geschafft.",
		"engine": 17000.0, "top_kmh": 330.0, "mass": 1400.0,
		"grip_front": 3.3, "grip_rear": 3.5, "brake": 34.0,
		"size": Vector3(2.05, 0.42, 4.8), "cabin": Vector3(1.45, 0.4, 1.7), "cabin_z": -0.1,
		"color": Color(0.95, 0.7, 0.15), "spoiler": true,
	},
	"nova_flink": {
		"mesh": "real/hatchback_2011", "key": "",
		"brand": "Nova", "name": "Flink", "kind": "Kleinwagen", "class": "D",
		"price": 12000, "ps": 105, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Flink in der Stadt, passt in jede Parklücke.",
		"engine": 5600.0, "top_kmh": 170.0, "mass": 1050.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.45, 0.80, 0.66), "spoiler": false,
	},
	"crest_classic": {
		"mesh": "real/sedan_1998", "key": "",
		"brand": "Crest", "name": "Classic", "kind": "Limousine", "class": "D",
		"price": 16000, "ps": 150, "rarity": 0, "drive": "Heck", "seats": 5,
		"info": "Bequeme Limousine für jeden Tag.",
		"engine": 6400.0, "top_kmh": 185.0, "mass": 1350.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.7), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.70, 0.72, 0.75), "spoiler": false,
	},
	"atlas_cargo": {
		"mesh": "real/van_1992", "key": "",
		"brand": "Atlas", "name": "Cargo", "kind": "Transporter", "class": "D",
		"price": 19000, "ps": 140, "rarity": 0, "drive": "Heck", "seats": 3,
		"info": "Viel Platz, wenig Kurventempo.",
		"engine": 6600.0, "top_kmh": 165.0, "mass": 1800.0,
		"grip_front": 2.4, "grip_rear": 2.6, "brake": 25.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.13, 0.48, 0.52), "spoiler": false,
	},
	"kestrel_sprint": {
		"mesh": "real/hatchback_2007", "key": "",
		"brand": "Kestrel", "name": "Sprint", "kind": "Kompakt-Sportler", "class": "C",
		"price": 26000, "ps": 230, "rarity": 1, "drive": "Heck", "seats": 4,
		"info": "Kleiner Sportler mit viel Biss.",
		"engine": 8200.0, "top_kmh": 215.0, "mass": 1150.0,
		"grip_front": 2.7, "grip_rear": 2.9, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.2), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.95, 0.42, 0.08), "spoiler": false,
	},
	"aurora_lumen": {
		"mesh": "real/sedan_1995", "key": "",
		"brand": "Aurora", "name": "Lumen", "kind": "Limousine", "class": "C",
		"price": 30000, "ps": 200, "rarity": 1, "drive": "Heck", "seats": 5,
		"info": "Ruhig, edel und schneller als sie aussieht.",
		"engine": 7600.0, "top_kmh": 205.0, "mass": 1400.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.08, 0.30, 0.20), "spoiler": false,
	},
	"mesa_trail": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Mesa", "name": "Trail", "kind": "Geländewagen", "class": "C",
		"price": 34000, "ps": 210, "rarity": 1, "drive": "Allrad", "seats": 5,
		"info": "Allrad: klebt auch auf Sand und Schotter.",
		"engine": 8000.0, "top_kmh": 190.0, "mass": 1650.0,
		"grip_front": 2.8, "grip_rear": 2.9, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.78, 0.66, 0.46), "spoiler": false,
	},
	"marlin_s": {
		"mesh": "real/sedan_1999", "key": "",
		"brand": "Marlin", "name": "S", "kind": "Sportlimousine", "class": "B",
		"price": 44000, "ps": 320, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Vier Türen, aber das Herz eines Sportwagens.",
		"engine": 9800.0, "top_kmh": 235.0, "mass": 1450.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.5), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.02, 0.55, 0.85), "spoiler": false,
	},
	"regent_royale": {
		"mesh": "real/sedan_1994", "key": "",
		"brand": "Regent", "name": "Royale", "kind": "Luxuslimousine", "class": "B",
		"price": 62000, "ps": 360, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Luxus pur: weich gefedert und kräftig.",
		"engine": 10200.0, "top_kmh": 240.0, "mass": 1700.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 29.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.42, 0.04, 0.12), "spoiler": false,
	},
	"police": {
		"mesh": "real/sedan_1990", "key": "",
		"brand": "LVPD", "name": "Interceptor", "kind": "Streifenwagen", "class": "A",
		"price": 60000, "ps": 450, "rarity": 2, "drive": "Heck", "seats": 4,
		"info": "Streifenwagen der Polizei von Las Vegas.",
		"engine": 11000.0, "top_kmh": 235.0, "mass": 1500.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.9, 0.55, 4.8), "cabin": Vector3(1.65, 0.5, 2.4), "cabin_z": -0.3,
		"color": Color(0.95, 0.95, 0.97), "spoiler": false,
	},
	"t_taxi": {
		"brand": "Vegas", "name": "Taxi", "kind": "Alltagsauto", "class": "D",
		"price": 14000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/sedan_1998", "key": "",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.98, 0.78, 0.10), "spoiler": false,
	},
	"t_sedan": {
		"brand": "Vegas", "name": "Sedan", "kind": "Alltagsauto", "class": "D",
		"price": 12000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/sedan_1994", "key": "e86147",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.3), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_sports": {
		"brand": "Vegas", "name": "Sport-Limousine", "kind": "Alltagsauto", "class": "D",
		"price": 28000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/sedan_1999", "key": "e6e6ef",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_hatch": {
		"brand": "Vegas", "name": "Flitzer", "kind": "Alltagsauto", "class": "D",
		"price": 19000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/hatchback_2011", "key": "5ac487",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.2), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_suv": {
		"brand": "Vegas", "name": "Stadt-SUV", "kind": "Alltagsauto", "class": "D",
		"price": 30000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/suv_1965", "key": "82879d",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_suvl": {
		"brand": "Vegas", "name": "Luxus-SUV", "kind": "Alltagsauto", "class": "D",
		"price": 65000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/hatchback_2007", "key": "ffcf60",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 5.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.10, 0.10, 0.10), "spoiler": false,
	},
	"t_van": {
		"brand": "Vegas", "name": "Kastenwagen", "kind": "Alltagsauto", "class": "D",
		"price": 21000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/van_1992", "key": "658ed6",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_delivery": {
		"brand": "Vegas", "name": "Lieferwagen", "kind": "Alltagsauto", "class": "D",
		"price": 24000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/van_1992", "key": "",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 5.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.90, 0.90, 0.90), "spoiler": false,
	},
	"t_truck": {
		"brand": "Vegas", "name": "Pritschenwagen", "kind": "Alltagsauto", "class": "D",
		"price": 26000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/suv_1965", "key": "",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 5.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.90, 0.90, 0.90), "spoiler": false,
	},
}

## Seltenheit: Name und Farbe
const RARITY_NAMES := ["Gewöhnlich", "Ungewöhnlich", "Selten", "Episch", "Legendär"]
const RARITY_COLORS := [Color(0.75, 0.75, 0.78), Color(0.35, 0.85, 0.35), Color(0.3, 0.6, 1.0), Color(0.7, 0.35, 1.0), Color(1.0, 0.72, 0.15)]

## Reihenfolge im Autohändler
const ORDER := ["pico", "nova_flink", "crest_classic", "atlas_cargo", "ranger", "kestrel_sprint", "aurora_lumen",
	"mesa_trail", "voltline_spark", "marlin_s", "vortex_gt", "regent_royale", "vortex_apex", "halcyon_phantom"]


static func get_model(id: String) -> Dictionary:
	return MODELS.get(id, MODELS["pico"])


## Zufälliges Modell für geparkte Autos (seltene Autos sind seltener)
static func random_parked(rng: RandomNumberGenerator) -> String:
	var weights := [50.0, 25.0, 14.0, 6.0, 1.5]
	var total := 0.0
	for id in ORDER:
		total += weights[get_model(id).rarity]
	var r := rng.randf() * total
	for id in ORDER:
		r -= weights[get_model(id).rarity]
		if r <= 0.0:
			return id
	return ORDER[0]


static func rarity_name(id: String) -> String:
	return RARITY_NAMES[get_model(id).rarity]


static func rarity_color(id: String) -> Color:
	return RARITY_COLORS[get_model(id).rarity]


## Geschätzte Zeit von 0 auf 100 km/h (aus Kraft und Gewicht)
static func zero_to_100(id: String) -> float:
	var m := get_model(id)
	var a: float = m.engine / m.mass * 0.62
	return 27.8 / a


static func full_name(id: String) -> String:
	var m := get_model(id)
	return "%s %s" % [m.brand, m.name]
