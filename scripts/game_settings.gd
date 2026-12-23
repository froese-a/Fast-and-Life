class_name GameSettings
extends RefCounted
## Einstellungen des Spielers (Steuerung, Figur). Eigene Datei, unabhängig vom Spielstand.

const PATH := "user://settings.cfg"
## Hemden: Farbe, Name und Preis im Kleiderladen "Neon Threads" (das erste hat jeder)
const SHIRTS: Array[Color] = [
	Color(0.2, 0.45, 0.85), Color(0.85, 0.25, 0.25), Color(0.25, 0.7, 0.4),
	Color(0.95, 0.75, 0.2), Color(0.7, 0.35, 0.85), Color(0.15, 0.15, 0.18),
	Color(0.92, 0.92, 0.9), Color(1.0, 0.5, 0.12), Color(1.0, 0.4, 0.7),
	Color(0.15, 0.8, 0.85), Color(0.45, 0.32, 0.2), Color(0.85, 0.68, 0.25),
]
const SHIRT_NAMES := ["Vegas Blau", "Kasino Rot", "Kaktus Grün", "Wüstensonne", "Neon Lila", "Nachtschwarz",
	"Schneeweiß", "Sonnenuntergang", "Flamingo Pink", "Türkis Oase", "Canyon Braun", "Jackpot Gold"]
const SHIRT_PRICES := [0, 240, 240, 300, 500, 600, 360, 700, 800, 900, 440, 5000]

static var steer_mode := "buttons"     ## "buttons" (Pfeile / Tasten) oder "wheel" (Lenkrad)
static var steer_sens := 1.0           ## Empfindlichkeit der Lenkung 0.5 .. 2.0
static var wheel_range := 360.0        ## Lenkrad: Grad für Vollausschlag (links bis rechts)
static var show_blinker := true        ## Blinker-Tasten auf dem Bildschirm (im StVO-Modus immer da)
static var cam_angle := 0.0            ## Kamerawinkel: 0 = flach hinter dem Auto, 1 = steil von oben
static var cam_dist := 1.0             ## Kameraabstand (Faktor 0.7 .. 1.6)
static var shirt := 0                  ## Farbe der Figur
static var time_of_day := 1            ## Tageszeit: 0 = morgens, 1 = mittags, 2 = nachts
static var headlight := 1.0            ## Helligkeit der Autoscheinwerfer (Faktor 0.25 .. 2.0)
static var music_volume := 0.7         ## Musik 0 (aus) .. 1
static var fx_volume := 0.8            ## Motoren und Geräusche 0 (aus) .. 1
static var show_nav_line := true       ## Navi-Linie auf der Straße (Minikarte und Karte zeigen die Route immer)


static func load_settings() -> void:
	if SaveGame.disabled:
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	steer_mode = cfg.get_value("steer", "mode", "buttons")
	steer_sens = clampf(cfg.get_value("steer", "sens", 1.0), 0.5, 2.0)
	wheel_range = clampf(cfg.get_value("steer", "wheel_range", 360.0), 180.0, 720.0)
	shirt = clampi(cfg.get_value("figure", "shirt", 0), 0, SHIRTS.size() - 1)
	show_blinker = cfg.get_value("ui", "show_blinker", true)
	show_nav_line = cfg.get_value("ui", "show_nav_line", true)
	headlight = clampf(cfg.get_value("car", "headlight", 1.0), 0.25, 2.0)
	cam_angle = clampf(cfg.get_value("camera", "angle", 0.0), 0.0, 1.0)
	cam_dist = clampf(cfg.get_value("camera", "dist", 1.0), 0.7, 1.6)
	music_volume = clampf(cfg.get_value("sound", "music", 0.7), 0.0, 1.0)
	fx_volume = clampf(cfg.get_value("sound", "fx", 0.8), 0.0, 1.0)
	time_of_day = clampi(cfg.get_value("world", "time_of_day", 1), 0, 2)


static func save_settings() -> void:
	if SaveGame.disabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("steer", "mode", steer_mode)
	cfg.set_value("steer", "sens", steer_sens)
	cfg.set_value("steer", "wheel_range", wheel_range)
	cfg.set_value("figure", "shirt", shirt)
	cfg.set_value("ui", "show_blinker", show_blinker)
	cfg.set_value("ui", "show_nav_line", show_nav_line)
	cfg.set_value("car", "headlight", headlight)
	cfg.set_value("camera", "angle", cam_angle)
	cfg.set_value("camera", "dist", cam_dist)
	cfg.set_value("world", "time_of_day", time_of_day)
	cfg.set_value("sound", "music", music_volume)
	cfg.set_value("sound", "fx", fx_volume)
	cfg.save(PATH)


static func shirt_color() -> Color:
	return SHIRTS[clampi(shirt, 0, SHIRTS.size() - 1)]
