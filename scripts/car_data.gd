class_name CarData
extends RefCounted
## Alle Automodelle im Spiel. Marken und Modelle sind frei erfunden.
## Preise und Werte sind Startwerte zum Ausbalancieren (Preise am 21.12. verdoppelt).

const MODELS := {
	"pico": {
		"mesh": "real/compact_2007", "key": "e86147",
		"brand": "Pico", "name": "Città", "kind": "Kleinwagen", "class": "D",
		"price": 18000, "ps": 90, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Klein, wendig, sparsam. Perfekt für die ersten Runden.",
		"engine": 5400.0, "top_kmh": 165.0, "mass": 980.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.7, 0.55, 3.7), "cabin": Vector3(1.5, 0.6, 2.1), "cabin_z": -0.15,
		"color": Color(0.95, 0.75, 0.15), "spoiler": false,
	},
	"ranger": {
		"mesh": "real/wagon_1980", "key": "82879d",
		"brand": "Ranger", "name": "Tourer", "kind": "Kombi", "class": "C",
		"price": 48000, "ps": 165, "rarity": 1, "drive": "Heck", "seats": 5,
		"info": "Viel Platz, ruhiger Lauf, gutmütig im Grenzbereich.",
		"engine": 6700.0, "top_kmh": 190.0, "mass": 1400.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.85, 0.55, 4.7), "cabin": Vector3(1.65, 0.55, 3.0), "cabin_z": -0.55,
		"color": Color(0.15, 0.35, 0.75), "spoiler": false,
	},
	"vortex_gt": {
		"mesh": "real/sedan_1991", "key": "5ac487",
		"brand": "Vortex", "name": "GT", "kind": "Sportcoupé", "class": "B",
		"price": 110000, "ps": 360, "rarity": 2, "drive": "Heck", "seats": 2,
		"info": "Der Klassiker unter den Sportwagen. Driftet wunderbar.",
		"engine": 10200.0, "top_kmh": 240.0, "mass": 1250.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.86, 0.5, 4.4), "cabin": Vector3(1.55, 0.5, 2.0), "cabin_z": -0.3,
		"color": Color(0.85, 0.06, 0.08), "spoiler": true,
	},
	"vortex_apex": {
		"mesh": "concept", "key": "e35e49",
		"brand": "Vortex", "name": "Apex", "kind": "Supersportler", "class": "A",
		"price": 290000, "ps": 620, "rarity": 3, "drive": "Heck", "seats": 2,
		"info": "Flach, laut, brutal schnell. Nur für geübte Fahrer.",
		"engine": 13500.0, "top_kmh": 275.0, "mass": 1350.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(2.0, 0.45, 4.6), "cabin": Vector3(1.5, 0.42, 1.8), "cabin_z": -0.2,
		"color": Color(0.1, 0.1, 0.12), "spoiler": true,
	},
	"voltline_spark": {
		"mesh": "real/sedan_2003", "key": "e6e6ef",
		"brand": "Voltline", "name": "Spark", "kind": "Elektro-Limousine", "class": "B",
		"price": 86000, "ps": 300, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Elektroauto: zieht sofort kräftig an, oben heraus etwas zahmer.",
		"engine": 9400.0, "top_kmh": 230.0, "mass": 1700.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.9, 0.55, 4.7), "cabin": Vector3(1.65, 0.5, 2.6), "cabin_z": -0.3,
		"color": Color(0.85, 0.88, 0.9), "spoiler": false,
	},
	"halcyon_phantom": {
		"mesh": "concept", "key": "607acd",
		"brand": "Halcyon", "name": "Phantom", "kind": "Hypercar", "class": "S",
		"price": 500000, "ps": 1100, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "Das schnellste Auto der Stadt. Wer es fährt, hat es geschafft.",
		"engine": 17000.0, "top_kmh": 330.0, "mass": 1400.0,
		"grip_front": 3.3, "grip_rear": 3.5, "brake": 34.0,
		"size": Vector3(2.05, 0.42, 4.8), "cabin": Vector3(1.45, 0.4, 1.7), "cabin_z": -0.1,
		"color": Color(0.88, 0.58, 0.10), "spoiler": true,
	},
	"nova_flink": {
		"mesh": "real/hatchback_2011", "key": "",
		"brand": "Nova", "name": "Flink", "kind": "Kleinwagen", "class": "D",
		"price": 22000, "ps": 105, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Flink in der Stadt, passt in jede Parklücke.",
		"engine": 5600.0, "top_kmh": 170.0, "mass": 1050.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.45, 0.80, 0.66), "spoiler": false,
	},
	"crest_classic": {
		"mesh": "real/sedan_1998", "key": "",
		"brand": "Crest", "name": "Classic", "kind": "Limousine", "class": "D",
		"price": 30000, "ps": 135, "rarity": 0, "drive": "Heck", "seats": 5,
		"info": "Bequeme Limousine für jeden Tag.",
		"engine": 6200.0, "top_kmh": 180.0, "mass": 1350.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.7), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.70, 0.72, 0.75), "spoiler": false,
	},
	"atlas_cargo": {
		"mesh": "real/van_1992", "key": "",
		"brand": "Atlas", "name": "Cargo", "kind": "Transporter", "class": "D",
		"price": 36000, "ps": 140, "rarity": 0, "drive": "Heck", "seats": 3,
		"info": "Viel Platz, wenig Kurventempo.",
		"engine": 6200.0, "top_kmh": 180.0, "mass": 1800.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.13, 0.48, 0.52), "spoiler": false,
	},
	"kestrel_sprint": {
		"mesh": "real/hatchback_2007", "key": "",
		"brand": "Kestrel", "name": "Sprint", "kind": "Kompakt-Sportler", "class": "C",
		"price": 58000, "ps": 230, "rarity": 1, "drive": "Heck", "seats": 4,
		"info": "Kleiner Sportler mit viel Biss.",
		"engine": 8200.0, "top_kmh": 215.0, "mass": 1150.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.2), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.95, 0.42, 0.08), "spoiler": false,
	},
	"aurora_lumen": {
		"mesh": "real/sedan_1995", "key": "",
		"brand": "Aurora", "name": "Lumen", "kind": "Limousine", "class": "C",
		"price": 62000, "ps": 200, "rarity": 1, "drive": "Heck", "seats": 5,
		"info": "Ruhig, edel und schneller als sie aussieht.",
		"engine": 7500.0, "top_kmh": 205.0, "mass": 1400.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.08, 0.30, 0.20), "spoiler": false,
	},
	"mesa_trail": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Mesa", "name": "Trail", "kind": "Geländewagen", "class": "C",
		"price": 70000, "ps": 215, "rarity": 1, "drive": "Allrad", "seats": 5,
		"info": "Allrad: klebt auch auf Sand und Schotter.",
		"engine": 7900.0, "top_kmh": 185.0, "mass": 1650.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.78, 0.66, 0.46), "spoiler": false,
		"offroad": 0.9, "lift": 0.04, "kit": ["spare"],
	},
	"marlin_s": {
		"mesh": "real/sedan_1999", "key": "",
		"brand": "Marlin", "name": "S", "kind": "Sportlimousine", "class": "B",
		"price": 98000, "ps": 320, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Vier Türen, aber das Herz eines Sportwagens.",
		"engine": 9800.0, "top_kmh": 235.0, "mass": 1450.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.5), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.02, 0.55, 0.85), "spoiler": false,
	},
	"regent_royale": {
		"mesh": "real/sedan_1994", "key": "",
		"brand": "Regent", "name": "Royale", "kind": "Luxuslimousine", "class": "B",
		"price": 136000, "ps": 360, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Luxus pur: weich gefedert und kräftig.",
		"engine": 10200.0, "top_kmh": 240.0, "mass": 1700.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.42, 0.04, 0.12), "spoiler": false,
	},
	"mesa_scout": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Mesa", "name": "Scout", "kind": "Kleiner Jeep", "class": "D",
		"price": 34000, "ps": 140, "rarity": 0, "drive": "Allrad", "seats": 4,
		"info": "Der günstigste Weg ins Gelände. Langsam, aber kommt überall hin.",
		"engine": 6200.0, "top_kmh": 165.0, "mass": 1450.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.33, 0.40, 0.22), "spoiler": false,
		"offroad": 0.85, "lift": 0.05, "kit": ["spare"],
	},
	"fennek_sand": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Fennek", "name": "Sand", "kind": "Wüsten-Jeep", "class": "C",
		"price": 60000, "ps": 190, "rarity": 1, "drive": "Allrad", "seats": 4,
		"info": "Für Dünen gebaut: Dachträger, Ersatzrad und weiches Fahrwerk.",
		"engine": 7300.0, "top_kmh": 175.0, "mass": 1550.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.95, 0.85, 0.60), "spoiler": false,
		"offroad": 0.95, "lift": 0.08, "kit": ["rack", "spare"],
	},
	"mesa_canyon": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Mesa", "name": "Canyon", "kind": "Offroad-Jeep", "class": "B",
		"price": 116000, "ps": 290, "rarity": 2, "drive": "Allrad", "seats": 4,
		"info": "Höhergelegt, mit Schnorchel und Lichtleiste. König der Schotterpisten.",
		"engine": 9300.0, "top_kmh": 200.0, "mass": 1700.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.70, 0.25, 0.12), "spoiler": false,
		"offroad": 1.0, "lift": 0.12, "kit": ["bullbar", "lightbar", "snorkel", "spare"],
	},
	"grizzly_basalt": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Grizzly", "name": "Basalt", "kind": "Monster-Jeep", "class": "A",
		"price": 185000, "ps": 420, "rarity": 3, "drive": "Allrad", "seats": 4,
		"info": "Riesiger Federweg und V8. Rollt über alles, was im Weg steht.",
		"engine": 10700.0, "top_kmh": 215.0, "mass": 1900.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.30, 0.33, 0.35), "spoiler": false,
		"offroad": 1.0, "lift": 0.2, "kit": ["bullbar", "lightbar", "rack", "snorkel", "spare"],
	},
	"atlas_expedition": {
		"mesh": "real/van_1992", "key": "",
		"brand": "Atlas", "name": "Expedition", "kind": "Expeditions-Bus", "class": "C",
		"price": 76000, "ps": 220, "rarity": 1, "drive": "Allrad", "seats": 5,
		"info": "Allrad-Bus für lange Touren abseits der Straße.",
		"engine": 8000.0, "top_kmh": 190.0, "mass": 2100.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.50, 0.58, 0.50), "spoiler": false,
		"offroad": 0.85, "lift": 0.12, "kit": ["rack", "bullbar", "spare"],
	},
	"ranger_safari": {
		"mesh": "real/wagon_1980", "key": "",
		"brand": "Ranger", "name": "Safari", "kind": "Gelände-Kombi", "class": "C",
		"price": 64000, "ps": 195, "rarity": 1, "drive": "Allrad", "seats": 5,
		"info": "Der Familienkombi, höhergelegt für die Wüste.",
		"engine": 7400.0, "top_kmh": 180.0, "mass": 1550.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.85, 0.55, 4.7), "cabin": Vector3(1.65, 0.55, 3.0), "cabin_z": -0.55,
		"color": Color(0.80, 0.52, 0.28), "spoiler": false,
		"offroad": 0.8, "lift": 0.1, "kit": ["rack", "bullbar"],
	},
	"nova_cross": {
		"mesh": "real/hatchback_2011", "key": "",
		"brand": "Nova", "name": "Cross", "kind": "Mini-SUV", "class": "D",
		"price": 28000, "ps": 125, "rarity": 0, "drive": "Allrad", "seats": 4,
		"info": "Kleinwagen mit Allrad: Feldwege sind kein Problem.",
		"engine": 6000.0, "top_kmh": 165.0, "mass": 1180.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.55, 0.62, 0.68), "spoiler": false,
		"offroad": 0.55, "lift": 0.06, "kit": ["rack"],
	},
	"pico_trekker": {
		"mesh": "real/compact_2007", "key": "",
		"brand": "Pico", "name": "Trekker", "kind": "Mini-Geländewagen", "class": "D",
		"price": 24000, "ps": 100, "rarity": 0, "drive": "Allrad", "seats": 2,
		"info": "Winzig, leicht und erstaunlich geländegängig.",
		"engine": 5600.0, "top_kmh": 160.0, "mass": 1020.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.7, 0.55, 3.7), "cabin": Vector3(1.5, 0.6, 2.1), "cabin_z": -0.15,
		"color": Color(0.20, 0.75, 0.70), "spoiler": false,
		"offroad": 0.5, "lift": 0.06, "kit": ["rack"],
	},
	"vortex_baja": {
		"mesh": "concept", "key": "",
		"brand": "Vortex", "name": "Baja", "kind": "Wüsten-Rennwagen", "class": "S",
		"price": 330000, "ps": 700, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "Supersportler mit Rallye-Fahrwerk: schnell auf Asphalt und Sand.",
		"engine": 14100.0, "top_kmh": 255.0, "mass": 1550.0,
		"grip_front": 3.3, "grip_rear": 3.5, "brake": 34.0,
		"size": Vector3(2.0, 0.45, 4.6), "cabin": Vector3(1.5, 0.42, 1.8), "cabin_z": -0.2,
		"color": Color(0.95, 0.95, 0.30), "spoiler": false,
		"offroad": 0.9, "lift": 0.12, "kit": ["lightbar"],
	},
	"bulldog_patriot": {
		"mesh": "real/sedan_1990", "key": "",
		"brand": "Bulldog", "name": "Patriot", "kind": "Straßenkreuzer", "class": "D",
		"price": 42000, "ps": 150, "rarity": 0, "drive": "Heck", "seats": 5,
		"info": "Großer, weicher Ami-Schlitten. Gemütlich geradeaus.",
		"engine": 6400.0, "top_kmh": 185.0, "mass": 1650.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.9, 0.55, 4.8), "cabin": Vector3(1.65, 0.5, 2.4), "cabin_z": -0.3,
		"color": Color(0.10, 0.16, 0.38), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"bulldog_v8": {
		"mesh": "real/sedan_1990", "key": "",
		"brand": "Bulldog", "name": "Patriot V8", "kind": "Muscle-Limousine", "class": "B",
		"price": 90000, "ps": 340, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Viel Hubraum, wenig Manieren. Qualmende Reifen garantiert.",
		"engine": 10000.0, "top_kmh": 235.0, "mass": 1700.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.9, 0.55, 4.8), "cabin": Vector3(1.65, 0.5, 2.4), "cabin_z": -0.3,
		"color": Color(0.10, 0.70, 0.30), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"vortex_classic": {
		"mesh": "real/sedan_1991", "key": "",
		"brand": "Vortex", "name": "Classic", "kind": "Coupé", "class": "D",
		"price": 32000, "ps": 140, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Das alte Coupé: leicht, ehrlich, macht Spaß.",
		"engine": 6200.0, "top_kmh": 180.0, "mass": 1150.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.86, 0.5, 4.4), "cabin": Vector3(1.55, 0.5, 2.0), "cabin_z": -0.3,
		"color": Color(0.55, 0.75, 0.92), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"vortex_turbo": {
		"mesh": "real/sedan_1991", "key": "",
		"brand": "Vortex", "name": "Turbo", "kind": "Sportcoupé", "class": "A",
		"price": 160000, "ps": 480, "rarity": 3, "drive": "Heck", "seats": 2,
		"info": "Großer Flügel, großer Turbo. Nur für Könner.",
		"engine": 11400.0, "top_kmh": 255.0, "mass": 1220.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.86, 0.5, 4.4), "cabin": Vector3(1.55, 0.5, 2.0), "cabin_z": -0.3,
		"color": Color(0.20, 0.65, 1.00), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"voltline_watt": {
		"mesh": "real/sedan_2003", "key": "",
		"brand": "Voltline", "name": "Watt", "kind": "Elektroauto", "class": "C",
		"price": 56000, "ps": 210, "rarity": 1, "drive": "Heck", "seats": 5,
		"info": "Leise, sparsam und kräftig beim Anfahren.",
		"engine": 7800.0, "top_kmh": 210.0, "mass": 1650.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.9, 0.55, 4.7), "cabin": Vector3(1.65, 0.5, 2.6), "cabin_z": -0.3,
		"color": Color(0.00, 0.80, 0.90), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"voltline_surge": {
		"mesh": "real/sedan_2003", "key": "",
		"brand": "Voltline", "name": "Surge", "kind": "Elektro-Sportler", "class": "A",
		"price": 170000, "ps": 520, "rarity": 3, "drive": "Allrad", "seats": 5,
		"info": "Zwei Elektromotoren: drückt dich brutal in den Sitz.",
		"engine": 12000.0, "top_kmh": 260.0, "mass": 1850.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.9, 0.55, 4.7), "cabin": Vector3(1.65, 0.5, 2.6), "cabin_z": -0.3,
		"color": Color(0.45, 0.15, 0.65), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"kestrel_eco": {
		"mesh": "real/hatchback_2007", "key": "",
		"brand": "Kestrel", "name": "Eco", "kind": "Kompaktwagen", "class": "D",
		"price": 20000, "ps": 95, "rarity": 0, "drive": "Heck", "seats": 5,
		"info": "Sparsamer Kompaktwagen für den Alltag.",
		"engine": 5500.0, "top_kmh": 165.0, "mass": 1100.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.2), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.70, 0.88, 0.70), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"kestrel_rally": {
		"mesh": "real/hatchback_2007", "key": "",
		"brand": "Kestrel", "name": "Rally", "kind": "Rallye-Kompakter", "class": "B",
		"price": 94000, "ps": 310, "rarity": 2, "drive": "Allrad", "seats": 4,
		"info": "Rallye-Auto mit Allrad: auf Schotter fast so schnell wie auf Asphalt.",
		"engine": 9600.0, "top_kmh": 215.0, "mass": 1250.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.2), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.55, 0.85, 0.10), "spoiler": false,
		"offroad": 0.6, "lift": 0.04, "kit": ["spoiler", "lightbar"],
	},
	"aurora_nox": {
		"mesh": "real/sedan_1995", "key": "",
		"brand": "Aurora", "name": "Nox", "kind": "Sportlimousine", "class": "B",
		"price": 104000, "ps": 330, "rarity": 2, "drive": "Heck", "seats": 5,
		"info": "Die dunkle Seite der Lumen: tiefer, stärker, lauter.",
		"engine": 9900.0, "top_kmh": 235.0, "mass": 1450.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.22, 0.22, 0.26), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"marlin_rs": {
		"mesh": "real/sedan_1999", "key": "",
		"brand": "Marlin", "name": "RS", "kind": "Sportlimousine", "class": "A",
		"price": 150000, "ps": 450, "rarity": 3, "drive": "Allrad", "seats": 5,
		"info": "Allrad, Flügel, 450 PS: die schnellste Familienkutsche der Stadt.",
		"engine": 11000.0, "top_kmh": 250.0, "mass": 1500.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.8, 0.55, 4.5), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.30, 0.30, 0.85), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"regent_imperial": {
		"mesh": "real/sedan_1994", "key": "",
		"brand": "Regent", "name": "Imperial", "kind": "Luxuslimousine", "class": "A",
		"price": 240000, "ps": 480, "rarity": 3, "drive": "Allrad", "seats": 5,
		"info": "Champagnerfarben, Allrad, absolute Ruhe. Für Chefs.",
		"engine": 11400.0, "top_kmh": 255.0, "mass": 1850.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.62, 0.42, 0.20), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"crest_diplomat": {
		"mesh": "real/sedan_1998", "key": "",
		"brand": "Crest", "name": "Diplomat", "kind": "Limousine", "class": "C",
		"price": 50000, "ps": 180, "rarity": 1, "drive": "Heck", "seats": 5,
		"info": "Etwas mehr Leistung und Platz als die Classic.",
		"engine": 7100.0, "top_kmh": 195.0, "mass": 1450.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.7), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.45, 0.30, 0.55), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"atlas_familia": {
		"mesh": "real/van_1992", "key": "",
		"brand": "Atlas", "name": "Familia", "kind": "Kleinbus", "class": "D",
		"price": 38000, "ps": 145, "rarity": 0, "drive": "Heck", "seats": 7,
		"info": "Platz für die ganze Familie und das Gepäck auf dem Dach.",
		"engine": 6300.0, "top_kmh": 185.0, "mass": 1900.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.10, 0.35), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["rack"],
	},
	"ranger_hauler": {
		"mesh": "real/wagon_1980", "key": "",
		"brand": "Ranger", "name": "Hauler", "kind": "Kombi", "class": "D",
		"price": 26000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 5,
		"info": "Alter Lastesel mit Dachträger. Billig und zäh.",
		"engine": 5900.0, "top_kmh": 175.0, "mass": 1450.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.85, 0.55, 4.7), "cabin": Vector3(1.65, 0.55, 3.0), "cabin_z": -0.55,
		"color": Color(0.45, 0.28, 0.15), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["rack"],
	},
	"pico_turbo": {
		"mesh": "real/compact_2007", "key": "",
		"brand": "Pico", "name": "Turbo", "kind": "Mini-Sportler", "class": "C",
		"price": 46000, "ps": 165, "rarity": 1, "drive": "Heck", "seats": 2,
		"info": "Der kleine Pico mit Turbo: wieselflink in der Stadt.",
		"engine": 6700.0, "top_kmh": 190.0, "mass": 1000.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.7, 0.55, 3.7), "cabin": Vector3(1.5, 0.6, 2.1), "cabin_z": -0.15,
		"color": Color(0.95, 0.30, 0.65), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"nova_blitz": {
		"mesh": "real/hatchback_2011", "key": "",
		"brand": "Nova", "name": "Blitz", "kind": "Kompakt-Sportler", "class": "C",
		"price": 52000, "ps": 190, "rarity": 1, "drive": "Heck", "seats": 4,
		"info": "Die sportliche Nova mit Heckflügel.",
		"engine": 7300.0, "top_kmh": 200.0, "mass": 1120.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(1.00, 0.40, 0.40), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": ["spoiler"],
	},
	"halcyon_mirage": {
		"mesh": "concept", "key": "",
		"brand": "Halcyon", "name": "Mirage", "kind": "Hypercar", "class": "S",
		"price": 440000, "ps": 900, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "Perlweiß und fast so schnell wie das Phantom.",
		"engine": 15500.0, "top_kmh": 305.0, "mass": 1380.0,
		"grip_front": 3.3, "grip_rear": 3.5, "brake": 34.0,
		"size": Vector3(2.0, 0.45, 4.6), "cabin": Vector3(1.5, 0.42, 1.8), "cabin_z": -0.2,
		"color": Color(0.65, 0.95, 0.85), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
	},
	"vortex_falcon": {
		"mesh": "concept", "key": "", "dealer_only": true,
		"brand": "Vortex", "name": "Falcon RS", "kind": "Rennwagen", "class": "S",
		"price": 3000000, "ps": 1350, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "Echter Rennwagen mit messerscharfer Lenkung. Klebt in jeder Kurve und fährt auf der Rennstrecke allen davon.",
		"engine": 16500.0, "top_kmh": 350.0, "mass": 1080.0,
		"grip_front": 4.4, "grip_rear": 4.7, "brake": 38.0,
		"size": Vector3(2.05, 0.42, 4.8), "cabin": Vector3(1.45, 0.4, 1.7), "cabin_z": -0.1,
		"color": Color(0.95, 0.02, 0.03), "spoiler": true,
		"offroad": 0.0, "lift": 0.0, "kit": ["race"],
		# Rennwagen: Lenkeinschlag langsam und schnell (rad), Lenktempo (rad/s), Abtrieb, Höhe des Schwerpunkts (m)
		"racer": {"steer_slow": 0.7, "steer_fast": 0.14, "steer_speed": 4.6, "downforce": 3.0, "center": 0.05},
	},
	"atlas_pritsche": {
		"mesh": "real/van_1992", "key": "",
		"brand": "Atlas", "name": "Pritsche", "kind": "Pritschenwagen", "class": "D",
		"price": 40000, "ps": 150, "rarity": 0, "drive": "Heck", "seats": 3,
		"info": "Arbeitstier mit großer Ladefläche. Langsam, aber trägt alles.",
		"engine": 6400.0, "top_kmh": 185.0, "mass": 1750.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 23.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.20, 0.20, 0.55), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
		"pickup": {"belt": 1.3, "cut": 0.55, "depth": 0.45},
	},
	"bulldog_rancher": {
		"mesh": "real/sedan_1990", "key": "",
		"brand": "Bulldog", "name": "Rancher", "kind": "Pickup-Limousine", "class": "C",
		"price": 54000, "ps": 200, "rarity": 1, "drive": "Heck", "seats": 2,
		"info": "Vorne Straßenkreuzer, hinten Ladefläche. Ein echter Klassiker.",
		"engine": 7500.0, "top_kmh": 205.0, "mass": 1550.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.9, 0.55, 4.8), "cabin": Vector3(1.65, 0.5, 2.4), "cabin_z": -0.3,
		"color": Color(0.90, 0.80, 0.45), "spoiler": false,
		"offroad": 0.0, "lift": 0.0, "kit": [],
		"pickup": {"belt": 0.9, "cut": -0.55, "depth": 0.3},
	},
	"mesa_hauler": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Mesa", "name": "Hauler", "kind": "Gelände-Pickup", "class": "C",
		"price": 66000, "ps": 210, "rarity": 1, "drive": "Allrad", "seats": 2,
		"info": "Pickup mit Allrad: Ladefläche hinten, Schotter unter den Rädern.",
		"engine": 7800.0, "top_kmh": 185.0, "mass": 1650.0,
		"grip_front": 2.6, "grip_rear": 2.8, "brake": 26.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.35, 0.55, 0.75), "spoiler": false,
		"offroad": 0.85, "lift": 0.06, "kit": ["bullbar"],
		"pickup": {"belt": 1.11, "cut": -0.3, "depth": 0.4},
	},
	"grizzly_brute": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Grizzly", "name": "Brute", "kind": "Offroad-Pickup", "class": "B",
		"price": 128000, "ps": 340, "rarity": 2, "drive": "Allrad", "seats": 2,
		"info": "Höhergelegter Pickup mit Schnorchel und Lichtleiste. Nichts hält ihn auf.",
		"engine": 10000.0, "top_kmh": 210.0, "mass": 1850.0,
		"grip_front": 2.8, "grip_rear": 3.0, "brake": 28.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.95, 0.60, 0.75), "spoiler": false,
		"offroad": 1.0, "lift": 0.15, "kit": ["bullbar", "lightbar", "snorkel"],
		"pickup": {"belt": 1.11, "cut": -0.3, "depth": 0.4},
	},
	"grizzly_goliath": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Grizzly", "name": "Goliath", "kind": "Monster-Pickup", "class": "S",
		"price": 390000, "ps": 760, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "Der stärkste Pickup der Stadt. Riesiger Federweg, 760 PS, fährt überall.",
		"engine": 14500.0, "top_kmh": 255.0, "mass": 2100.0,
		"grip_front": 3.3, "grip_rear": 3.5, "brake": 34.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(1.00, 0.85, 0.00), "spoiler": false,
		"offroad": 1.0, "lift": 0.22, "kit": ["bullbar", "lightbar", "snorkel"],
		"pickup": {"belt": 1.11, "cut": -0.3, "depth": 0.4},
	},
	"grizzly_titan": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Grizzly", "name": "Titan", "kind": "Monstertruck", "class": "S",
		"price": 1300000, "ps": 1500, "rarity": 4, "drive": "Allrad", "seats": 2,
		"info": "1.500 PS auf riesigen Reifen. Schießt los wie eine Rakete, fliegt weit und landet weich: gebaut für den Stunt-Park.",
		"engine": 45000.0, "top_kmh": 240.0, "mass": 2800.0,
		"grip_front": 3.6, "grip_rear": 3.8, "brake": 48.0,
		"size": Vector3(1.8, 0.55, 4.7), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.35, 0.95, 0.05), "spoiler": false,
		"offroad": 1.0, "lift": 0.42, "kit": ["lightbar"],
		"pickup": {"belt": 1.11, "cut": -0.3, "depth": 0.4},
		# Monstertruck: Reifengröße, Spur breiter je Seite (m), Federweg (m), Anteil am normalen Schaden
		"monster": {"tire": 1.95, "track": 0.22, "travel": 0.5, "damage": 0.5},
	},
	"grizzly_obsidian": {
		"mesh": "real/suv_1965", "key": "",
		"brand": "Grizzly", "name": "Obsidian", "kind": "Legendärer Jeep", "class": "S",
		"price": 360000, "ps": 720, "rarity": 4, "drive": "Allrad", "seats": 4,
		"info": "Der König aller Geländewagen. Unaufhaltsam im Sand, brutal auf der Straße.",
		"engine": 14200.0, "top_kmh": 250.0, "mass": 2000.0,
		"grip_front": 3.3, "grip_rear": 3.5, "brake": 34.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.25, 0.05, 0.45), "spoiler": false,
		"offroad": 1.0, "lift": 0.2, "kit": ["bullbar", "lightbar", "rack", "snorkel", "spare"],
	},
	"police": {
		"mesh": "real/sedan_1990", "key": "",
		"brand": "LVPD", "name": "Interceptor", "kind": "Streifenwagen", "class": "A",
		"price": 120000, "ps": 450, "rarity": 2, "drive": "Heck", "seats": 4,
		"info": "Streifenwagen der Polizei von Las Vegas.",
		"engine": 11000.0, "top_kmh": 235.0, "mass": 1500.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 30.0,
		"size": Vector3(1.9, 0.55, 4.8), "cabin": Vector3(1.65, 0.5, 2.4), "cabin_z": -0.3,
		"color": Color(0.95, 0.95, 0.97), "spoiler": false,
	},
	"t_taxi": {
		"brand": "Vegas", "name": "Taxi", "kind": "Alltagsauto", "class": "D",
		"price": 28000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/sedan_1998", "key": "",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.98, 0.78, 0.10), "spoiler": false,
	},
	"t_sedan": {
		"brand": "Vegas", "name": "Sedan", "kind": "Alltagsauto", "class": "D",
		"price": 24000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/sedan_1994", "key": "e86147",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.3), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_sports": {
		"brand": "Vegas", "name": "Sport-Limousine", "kind": "Alltagsauto", "class": "D",
		"price": 56000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/sedan_1999", "key": "e6e6ef",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_hatch": {
		"brand": "Vegas", "name": "Flitzer", "kind": "Alltagsauto", "class": "D",
		"price": 38000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/hatchback_2011", "key": "5ac487",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.2), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_suv": {
		"brand": "Vegas", "name": "Stadt-SUV", "kind": "Alltagsauto", "class": "D",
		"price": 60000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/suv_1965", "key": "82879d",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.6), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_suvl": {
		"brand": "Vegas", "name": "Luxus-SUV", "kind": "Alltagsauto", "class": "D",
		"price": 130000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/hatchback_2007", "key": "ffcf60",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 5.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.10, 0.10, 0.10), "spoiler": false,
	},
	"t_van": {
		"brand": "Vegas", "name": "Kastenwagen", "kind": "Alltagsauto", "class": "D",
		"price": 42000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/van_1992", "key": "658ed6",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 4.8), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.60, 0.60, 0.60), "spoiler": false,
	},
	"t_delivery": {
		"brand": "Vegas", "name": "Lieferwagen", "kind": "Alltagsauto", "class": "D",
		"price": 48000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/van_1992", "key": "",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 5.4), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.90, 0.90, 0.90), "spoiler": false,
	},
	"t_truck": {
		"brand": "Vegas", "name": "Pritschenwagen", "kind": "Alltagsauto", "class": "D",
		"price": 52000, "ps": 120, "rarity": 0, "drive": "Heck", "seats": 4,
		"info": "Ein Auto aus dem Stadtverkehr.",
		"mesh": "real/suv_1965", "key": "",
		"engine": 6200.0, "top_kmh": 170.0, "mass": 1300.0,
		"grip_front": 2.5, "grip_rear": 2.7, "brake": 24.0,
		"size": Vector3(1.8, 0.55, 5.0), "cabin": Vector3(1.6, 0.55, 2.4), "cabin_z": -0.3,
		"color": Color(0.90, 0.90, 0.90), "spoiler": false,
	},
	"b_zip": {
		"mesh": "bike/enduro", "key": "", "bike": true,
		"brand": "Pico", "name": "Zip 125", "kind": "Leichtes Motorrad", "class": "D",
		"price": 22000, "ps": 15, "rarity": 0, "drive": "Heck", "seats": 1,
		"info": "Klein, leicht, günstig. Passt durch jede Lücke im Stau.",
		"engine": 640.0, "top_kmh": 115.0, "mass": 150.0, "offroad": 0.75,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 4.2,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.92, 0.30, 0.12), "spoiler": false,
	},
	"b_dune": {
		"mesh": "bike/enduro", "key": "", "bike": true,
		"brand": "Fennek", "name": "Dune 450", "kind": "Enduro", "class": "C",
		"price": 54000, "ps": 55, "rarity": 1, "drive": "Heck", "seats": 1,
		"info": "Für Sand, Hügel und Sprünge gebaut.",
		"engine": 1250.0, "top_kmh": 165.0, "mass": 170.0, "offroad": 0.95,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 4.7,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.10, 0.45, 0.75), "spoiler": false,
	},
	"b_drifter": {
		"mesh": "bike/cruiser", "key": "", "bike": true,
		"brand": "Regent", "name": "Drifter 1200", "kind": "Chopper", "class": "C",
		"price": 62000, "ps": 85, "rarity": 1, "drive": "Heck", "seats": 1,
		"info": "Lang, tief, viel Chrom. Zum Gleiten über den Strip.",
		"engine": 1900.0, "top_kmh": 185.0, "mass": 320.0, "offroad": 0.2,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 8.7,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.12, 0.10, 0.30), "spoiler": false,
	},
	"b_nomad": {
		"mesh": "bike/cruiser", "key": "", "bike": true,
		"brand": "Bulldog", "name": "Nomad V2", "kind": "Chopper", "class": "B",
		"price": 110000, "ps": 120, "rarity": 2, "drive": "Heck", "seats": 1,
		"info": "Dicker V2-Motor mit Druck aus jeder Drehzahl.",
		"engine": 2700.0, "top_kmh": 210.0, "mass": 340.0, "offroad": 0.2,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 9.2,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.35, 0.03, 0.05), "spoiler": false,
	},
	"b_wasp": {
		"mesh": "bike/sport", "key": "", "bike": true,
		"brand": "Kestrel", "name": "Wasp 600", "kind": "Sportmotorrad", "class": "B",
		"price": 96000, "ps": 118, "rarity": 2, "drive": "Heck", "seats": 1,
		"info": "Wendig und spritzig. Legt sich tief in die Kurve.",
		"engine": 2050.0, "top_kmh": 250.0, "mass": 220.0, "offroad": 0.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 6.0,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.95, 0.80, 0.05), "spoiler": false,
	},
	"b_blade": {
		"mesh": "bike/sport", "key": "", "bike": true,
		"brand": "Vortex", "name": "Blade R", "kind": "Superbike", "class": "A",
		"price": 180000, "ps": 210, "rarity": 3, "drive": "Heck", "seats": 1,
		"info": "Von 0 auf 100 schneller als fast jedes Auto.",
		"engine": 2850.0, "top_kmh": 300.0, "mass": 230.0, "offroad": 0.0,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 6.2,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.80, 0.03, 0.05), "spoiler": false,
	},
	"b_comet": {
		"mesh": "bike/sport", "key": "", "bike": true,
		"brand": "Halcyon", "name": "Comet", "kind": "Hyperbike", "class": "S",
		"price": 400000, "ps": 330, "rarity": 4, "drive": "Heck", "seats": 1,
		"info": "Das legendäre Motorrad. Golden, brutal schnell und kaum zu bändigen.",
		"engine": 3600.0, "top_kmh": 330.0, "mass": 215.0, "offroad": 0.0,
		"grip_front": 3.2, "grip_rear": 3.4, "brake": 6.8,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.88, 0.58, 0.10), "spoiler": false,
	},
	"b_rondo": {
		"mesh": "bike/scooter", "key": "", "bike": true,
		"brand": "Pico", "name": "Rondo 125", "kind": "Roller", "class": "D",
		"price": 16000, "ps": 14, "rarity": 0, "drive": "Heck", "seats": 1,
		"info": "Der kleine Stadtroller. Günstig, gemütlich und immer gut gelaunt.",
		"engine": 620.0, "top_kmh": 105.0, "mass": 140.0, "offroad": 0.2,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 3.9,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.25, 0.72, 0.66), "spoiler": false,
	},
	"b_hopper": {
		"mesh": "bike/cross", "key": "", "bike": true,
		"brand": "Fennek", "name": "Hopper 125", "kind": "Motocross", "class": "D",
		"price": 26000, "ps": 18, "rarity": 0, "drive": "Heck", "seats": 1,
		"info": "Dein erstes Motocross-Bike. Springt gern und verzeiht viel.",
		"engine": 680.0, "top_kmh": 120.0, "mass": 130.0, "offroad": 0.9,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 3.7,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.96, 0.78, 0.08), "spoiler": false,
	},
	"b_street": {
		"mesh": "bike/naked", "key": "", "bike": true,
		"brand": "Kestrel", "name": "Street 500", "kind": "Naked Bike", "class": "C",
		"price": 58000, "ps": 58, "rarity": 1, "drive": "Heck", "seats": 1,
		"info": "Ohne Verkleidung, mit breitem Lenker. Flink durch die Stadt.",
		"engine": 1350.0, "top_kmh": 190.0, "mass": 185.0, "offroad": 0.1,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 5.1,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.10, 0.55, 0.42), "spoiler": false,
	},
	"b_dirt": {
		"mesh": "bike/cross", "key": "", "bike": true,
		"brand": "Mesa", "name": "Dirt 250", "kind": "Motocross", "class": "C",
		"price": 60000, "ps": 48, "rarity": 1, "drive": "Heck", "seats": 1,
		"info": "Leicht und bissig. Fühlt sich im Sand am wohlsten.",
		"engine": 1250.0, "top_kmh": 155.0, "mass": 145.0, "offroad": 0.95,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 4.1,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.10, 0.62, 0.18), "spoiler": false,
	},
	"b_rogue": {
		"mesh": "bike/naked", "key": "", "bike": true,
		"brand": "Vortex", "name": "Rogue 900", "kind": "Naked Bike", "class": "B",
		"price": 120000, "ps": 130, "rarity": 2, "drive": "Heck", "seats": 1,
		"info": "Viel Motor, wenig Drumherum. Das Vorderrad ist selten am Boden.",
		"engine": 2250.0, "top_kmh": 240.0, "mass": 215.0, "offroad": 0.1,
		"grip_front": 3.0, "grip_rear": 3.2, "brake": 5.9,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.92, 0.36, 0.05), "spoiler": false,
	},
	"b_cross450": {
		"mesh": "bike/cross", "key": "", "bike": true,
		"brand": "Fennek", "name": "MX 450", "kind": "Motocross", "class": "B",
		"price": 105000, "ps": 68, "rarity": 2, "drive": "Heck", "seats": 1,
		"info": "Echtes Renngerät für Rampen und Hügel.",
		"engine": 1650.0, "top_kmh": 175.0, "mass": 150.0, "offroad": 1.0,
		"grip_front": 3.1, "grip_rear": 3.3, "brake": 4.3,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.85, 0.08, 0.10), "spoiler": false,
	},
	"b_stiletto": {
		"mesh": "bike/sport", "key": "", "bike": true,
		"brand": "Marlin", "name": "Stiletto 1000", "kind": "Superbike", "class": "A",
		"price": 210000, "ps": 225, "rarity": 3, "drive": "Heck", "seats": 1,
		"info": "Rennmotorrad mit Straßenzulassung. Schnell in jeder Kurve.",
		"engine": 3000.0, "top_kmh": 310.0, "mass": 220.0, "offroad": 0.0,
		"grip_front": 3.1, "grip_rear": 3.3, "brake": 6.3,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.05, 0.25, 0.75), "spoiler": false,
	},
	"b_cross500": {
		"mesh": "bike/cross", "key": "", "bike": true,
		"brand": "Grizzly", "name": "Cross 500 R", "kind": "Motocross", "class": "A",
		"price": 190000, "ps": 95, "rarity": 3, "drive": "Heck", "seats": 1,
		"info": "Das stärkste Motocross-Bike ohne Legendenstatus.",
		"engine": 2150.0, "top_kmh": 200.0, "mass": 155.0, "offroad": 1.0,
		"grip_front": 3.1, "grip_rear": 3.3, "brake": 4.5,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.42, 0.12, 0.72), "spoiler": false,
	},
	"b_phoenix": {
		"mesh": "bike/cross_pro", "key": "", "bike": true,
		"brand": "Fennek", "name": "Phoenix 650", "kind": "Legendäres Motocross", "class": "S",
		"price": 440000, "ps": 140, "rarity": 4, "drive": "Heck", "seats": 1,
		"info": "Goldene Gabel, Doppelauspuff, keine Angst vor hohen Rampen.",
		"engine": 2750.0, "top_kmh": 235.0, "mass": 160.0, "offroad": 1.0,
		"grip_front": 3.2, "grip_rear": 3.4, "brake": 4.9,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.90, 0.10, 0.03), "spoiler": false,
	},
	"b_blitz": {
		"mesh": "bike/cross_volt", "key": "", "bike": true,
		"brand": "Voltline", "name": "Blitz MX", "kind": "Elektro-Motocross", "class": "S",
		"price": 480000, "ps": 160, "rarity": 4, "drive": "Heck", "seats": 1,
		"info": "Elektrisch, fast lautlos und vom ersten Meter an mit voller Kraft.",
		"engine": 2900.0, "top_kmh": 225.0, "mass": 165.0, "offroad": 1.0,
		"grip_front": 3.2, "grip_rear": 3.4, "brake": 5.0,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.92, 0.95, 0.98), "spoiler": false,
	},
	"b_aether": {
		"mesh": "bike/hover", "key": "", "bike": true, "hover": true, "dealer_only": true,
		"brand": "Halcyon", "name": "Aether", "kind": "Schwebe-Bike", "class": "S",
		"price": 2200000, "ps": 650, "rarity": 4, "drive": "Schwebefeld", "seats": 1,
		"info": "Keine Reifen: Es schwebt 50 cm über dem Boden und fährt auch über Wasser.",
		"engine": 4400.0, "top_kmh": 345.0, "mass": 250.0, "offroad": 1.0,
		"grip_front": 2.9, "grip_rear": 3.1, "brake": 7.0,
		"size": Vector3(0.8, 0.55, 2.1), "cabin": Vector3(0.4, 0.4, 0.6), "cabin_z": 0.0,
		"color": Color(0.50, 0.53, 0.60), "spoiler": false,
	},
}

## Seltenheit: Name und Farbe
const RARITY_NAMES := ["Gewöhnlich", "Ungewöhnlich", "Selten", "Episch", "Legendär"]
## Neuer Lack nach Seltenheit: gewöhnliche Autos am günstigsten, legendäre am teuersten
const PAINT_PRICES := [1600, 2500, 4500, 9000, 18000]
const RARITY_COLORS := [Color(0.75, 0.75, 0.78), Color(0.35, 0.85, 0.35), Color(0.3, 0.6, 1.0), Color(0.7, 0.35, 1.0), Color(1.0, 0.72, 0.15)]

## Reihenfolge im Autohändler
const ORDER := ["pico", "kestrel_eco", "nova_flink", "pico_trekker", "ranger_hauler", "nova_cross",
	"crest_classic", "vortex_classic", "mesa_scout", "atlas_cargo", "atlas_familia", "atlas_pritsche",
	"bulldog_patriot", "pico_turbo", "ranger", "crest_diplomat", "nova_blitz", "bulldog_rancher",
	"voltline_watt", "kestrel_sprint", "fennek_sand", "aurora_lumen", "ranger_safari", "mesa_hauler",
	"mesa_trail", "atlas_expedition", "voltline_spark", "bulldog_v8", "kestrel_rally", "marlin_s", "aurora_nox",
	"vortex_gt", "mesa_canyon", "grizzly_brute", "regent_royale", "marlin_rs", "vortex_turbo", "voltline_surge",
	"grizzly_basalt", "regent_imperial", "vortex_apex", "vortex_baja", "grizzly_obsidian", "grizzly_goliath",
	"halcyon_mirage", "halcyon_phantom", "grizzly_titan", "vortex_falcon"]
## Motorräder im Autohändler. Sie fahren wie Autos (Klasse Car), nur auf zwei Rädern.
const BIKES := ["b_rondo", "b_zip", "b_hopper", "b_dune", "b_street", "b_dirt", "b_drifter", "b_wasp", "b_cross450",
	"b_nomad", "b_rogue", "b_blade", "b_cross500", "b_stiletto", "b_comet", "b_phoenix", "b_blitz", "b_aether"]
const PARKED_BIKES := 0.14      ## Anteil der Motorräder unter den geparkten Fahrzeugen


static func is_bike(id: String) -> bool:
	return get_model(id).get("bike", false)


## Monstertruck: gibt es nur im Autohaus, nicht geparkt zum Klauen und nicht als Rennbot
static func is_monster(id: String) -> bool:
	return get_model(id).has("monster")


## Schwebe-Bike: keine Räder, schwebt über Boden und Wasser
static func is_hover(id: String) -> bool:
	return get_model(id).get("hover", false)


static func get_model(id: String) -> Dictionary:
	return MODELS.get(id, MODELS["pico"])


## Zufälliges Modell für geparkte Autos (seltene Autos sind seltener)
static func random_parked(rng: RandomNumberGenerator) -> String:
	if rng.randf() < PARKED_BIKES:
		var bikes := BIKES.filter(func(id): return not get_model(id).get("dealer_only", false))
		return bikes[rng.randi() % bikes.size()]
	var weights := [50.0, 25.0, 14.0, 6.0, 1.5]
	var total := 0.0
	var pool := ORDER.filter(func(id): return not is_monster(id) and not get_model(id).get("dealer_only", false))
	for id in pool:
		total += weights[get_model(id).rarity]
	var r := rng.randf() * total
	for id in pool:
		r -= weights[get_model(id).rarity]
		if r <= 0.0:
			return id
	return ORDER[0]


static func rarity_name(id: String) -> String:
	return RARITY_NAMES[get_model(id).rarity]


static func paint_price(id: String) -> int:
	return PAINT_PRICES[get_model(id).rarity]


static func rarity_color(id: String) -> Color:
	return RARITY_COLORS[get_model(id).rarity]


## Geschätzte Zeit von 0 auf 100 km/h (aus Kraft und Gewicht)
static func zero_to_100(id: String) -> float:
	var m := get_model(id)
	var a: float = m.engine / m.mass * 0.62
	return 27.8 / a


## Wie gut das Auto abseits der Straße fährt
static func offroad_label(id: String) -> String:
	var o: float = get_model(id).get("offroad", 0.0)
	if o >= 0.9:
		return "sehr gut"
	if o >= 0.7:
		return "gut"
	if o >= 0.4:
		return "mittel"
	return "schlecht"


static func full_name(id: String) -> String:
	var m := get_model(id)
	return "%s %s" % [m.brand, m.name]


## Jeeps und Pickups bekommen je nach Seltenheit mehr Anbauteile (größere Reifen,
## Kotflügelverbreiterungen, Seilwinden-Stoßstange usw.), siehe Car._build_offroad_style
static func is_offroad_style(id: String) -> bool:
	var m := get_model(id)
	if m.get("bike", false) or m.mesh == "concept":
		return false
	return m.has("pickup") or float(m.get("offroad", 0.0)) >= 0.8


## Ausstattung nach Stufe: 0 = gewöhnlich ... 4 = legendär
static func offroad_style(id: String) -> Dictionary:
	if not is_offroad_style(id):
		return {}
	var m := get_model(id)
	var t: int = m.rarity
	var terrain := float(m.get("offroad", 0.0)) >= 0.8
	if is_monster(id):
		# Eigene Riesenreifen, Achsen und Dämpfer (Car._build_monster), nichts am Radkasten im Weg
		return {
			"tier": t, "pickup": true, "tire": float(m.monster.tire),
			"flares": false, "steps": false, "winch": true, "skid": true, "rear_bumper": true,
			"sport_bar": true, "dark_rims": true, "black_roof": false, "hood_vent": true,
			"drl": true, "roof_markers": true,
		}
	return {
		"tier": t,
		"pickup": m.has("pickup"),
		"tire": ([1.0, 1.06, 1.12, 1.18, 1.24][t]) if terrain else 1.0,
		"flares": terrain and t >= 1,
		"steps": t >= 1,
		"winch": terrain and t >= 2,
		"skid": terrain and t >= 2,
		"rear_bumper": t >= 1,
		"sport_bar": m.has("pickup") and t >= 2,
		"dark_rims": t >= 3,
		"black_roof": t >= 3 and not m.has("pickup"),
		"hood_vent": t >= 3,
		"drl": t >= 4,
		"roof_markers": t >= 4,
	}
