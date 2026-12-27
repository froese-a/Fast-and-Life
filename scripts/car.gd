class_name Car
extends VehicleBody3D
## Ein Auto mit "Sim-Arcade"-Fahrphysik. Gesteuert vom Spieler oder von einem Bot.
## Ein Pedal für Gas, ein Pedal für Bremse und Rückwärts, Handbremse zum Driften.

# --- Werte zum Feintunen des Fahrgefühls ---
@export var engine_force_max := 9500.0     ## Antriebskraft gesamt (Newton) beim Anfahren
@export var reverse_force_max := 3800.0    ## Antriebskraft im Rückwärtsgang
@export var top_speed_kmh := 220.0         ## Höchstgeschwindigkeit vorwärts
@export var reverse_top_kmh := 35.0        ## Höchstgeschwindigkeit rückwärts
@export var brake_force := 26.0            ## Bremskraft (Pedal voll)
@export var handbrake_force := 90.0        ## Bremskraft der Handbremse (Hinterräder)
@export var steer_max_slow := 0.6          ## Lenkeinschlag bei Schrittgeschwindigkeit (rad)
@export var steer_max_fast := 0.14         ## Lenkeinschlag bei Höchstgeschwindigkeit (rad)
@export var steer_speed := 2.6             ## Wie schnell gelenkt wird
@export var grip_front := 2.7              ## Reifenhaftung vorne
@export var grip_rear := 2.9               ## Reifenhaftung hinten
@export var grip_rear_handbrake := 1.5    ## Haftung hinten mit Handbremse (Drift)
@export var air_drag := 0.42               ## Luftwiderstand
@export var downforce := 1.2               ## Abtrieb: drückt das Auto bei hohem Tempo auf die Straße
@export var stability_assist := 2.5     ## "ESP": bremst Dreher sanft ab (0 = aus)
@export var offroad_drag := 1500.0         ## Bremsender Sand neben der Straße (Geländewagen spüren davon wenig)

const STOP_SPEED := 0.6  # m/s, darunter gilt das Auto als stehend
const REVERSE_DELAY := 0.35  # s im Stand mit gehaltener Bremse, dann Rückwärtsgang

## Etwas, das Straßen kennt: is_on_road(pos) und nearest_road_pose(pos) -> {pos, dir}
var roads: Object
var model_id := "vortex_gt"
var is_player := true
var paint_override := Color(0, 0, 0, 0)   ## Andere Lackfarbe (z. B. für Bots)
## Tuning aus der Garage: {engine, brakes, tires, suspension, weight (Stufen), color}
var tune: Dictionary = {}
## Schaden 0..100: weniger Leistung, Lenkung zieht leicht
var damage := 0.0
signal damaged(amount: float)
signal rammed(body: Node, kmh: float)   ## Spieler fährt ein anderes Auto an
var _prev_vel := Vector3.ZERO
var _paint: ShaderMaterial
## Tarnlack aus der Lackiererei (Alpha 0 = keiner). Gilt nur auf Zeit und wird nicht gespeichert.
var disguise := Color(0, 0, 0, 0)
var _real_brake: StandardMaterial3D     ## Rücklichter beim realistischen Modell
var high_detail := false                ## volles Modell auch ohne Spieler (Autohaus, Garage)
var _model: Node3D
signal explode
var exploded := false
var _smoke: Array[CPUParticles3D] = []
var _last_gas_input := 0.0
var engine_load := 0.0         ## 0..1: wie stark der Motor gerade zieht, auch rückwärts (für den Motorklang)
var _scale := 1.0
var _height := 1.4
var _police_red: MeshInstance3D
var _police_blue: MeshInstance3D
var _mat_police_red: StandardMaterial3D
var _mat_police_blue: StandardMaterial3D
var _mat_police_off: StandardMaterial3D
var siren_on := false
var top_speed_scale := 1.0    ## Bots: etwas langsamer oder schneller

# Eingaben eines Bots (0..1, Lenkung -1..1, positiv = links)
var ai_gas := 0.0
var ai_brake := 0.0
var ai_steer := 0.0
var touch_steer := 0.0     ## Lenkrad auf dem Bildschirm: +1 links, -1 rechts
var ai_handbrake := false
var front_wheels: Array[VehicleWheel3D] = []
var rear_wheels: Array[VehicleWheel3D] = []
## Bremssättel: hängen am Rad, drehen sich aber nicht mit. [Sattel, Rad, Radknoten]
var _calipers: Array = []

var reverse_mode := false
var off_road := false
var speed_kmh := 0.0          # vorwärts positiv, rückwärts negativ
var rpm := 900.0
var gear := 1
var lights_on := false
var blinker := 0              # -1 links, 1 rechts, 2 Warnblinker, 0 aus
var horn := false
var brake_lit := false

# Zustand für "Bremse halten: bremsen, im Stand Rückwärts"
var _stop_hold_time := 0.0

var _steer := 0.0
var _blink_time := 0.0
var _blinker_l: Array[MeshInstance3D] = []
var _blinker_r: Array[MeshInstance3D] = []
var _brake_lights: Array[MeshInstance3D] = []
var _head_lights: Array[SpotLight3D] = []
var _mat_blink_on: StandardMaterial3D
var _mat_blink_off: StandardMaterial3D
var _susp: Dictionary = {}       ## Werte des eingebauten Fahrwerks (Tuning.SUSPENSION_VALUES)
var offroad_skill := 0.0         ## 0..1: wie gut das Auto im Gelände fährt (Auto + Fahrwerk)
var _lift := 0.0                 ## Höherlegung in Metern (Auto + Fahrwerk)
var _kit_lamp: StandardMaterial3D   ## Lichtleiste auf dem Dach
var _style: Dictionary = {}     ## Anbauteile der Jeeps und Pickups nach Seltenheit (CarData.offroad_style)
var _wheel_spots: Array = []    ## [Radmitte im Auto, Radius, vorne] aus dem Modell, für Anbauteile
var _tire_drop := 0.0           ## größere Reifen: so viel tiefer liegt der Aufstandspunkt
var monster: Dictionary = {}     ## Monstertruck: Werte aus CarData ("monster"), sonst leer
var _axles: Array = []           ## Monstertruck: [Achse, linkes Rad, rechtes Rad]
var _links: Array = []           ## Monstertruck: [Teil, Punkt am Rahmen, Achse, Punkt an der Achse]
var _bed: Dictionary = {}       ## Pickup: Lage der Ladefläche (CarModel.make_pickup)
var _real_lamps := false        ## Blinker sind leuchtende Kopien der Modell-Leuchten (an/aus = sichtbar)
var _mat_brake_on: StandardMaterial3D
var _mat_brake_off: StandardMaterial3D
var _upside_down_time := 0.0
## Motorrad: vier unsichtbare Physik-Räder, sichtbar sind zwei. Das Modell hängt an _lean und legt
## sich in die Kurve, der Lenker dreht sich mit.
var is_bike := false
var is_hover := false            ## Schwebe-Bike: ohne sichtbare Räder, fährt auch auf dem Wasser
const HOVER_WHEEL := Vector2(0.35, 0.78)   ## unsichtbare Physik-Räder: Radius, Abstand vor/hinter der Mitte
const HOVER_BLUE := Color(0.25, 0.75, 1.0)
var _lean: Node3D
var _steer_node: Node3D
var _steer_rest := Basis()
var _bike_wheels: Array = []     ## [Radknoten, Radius]
var _wheelie := 0.0              ## so hoch soll die Nase gerade sein (rad)
const WHEELIE_GAS := 0.7         ## ab so viel Gas hebt das Vorderrad ab
const WHEELIE_PUSH_MIN := 3.0    ## Beschleunigung (m/s²), ab der es abhebt
const WHEELIE_PUSH_MAX := 16.0   ## Beschleunigung für den höchsten Wheelie
const WHEELIE_LOW := 0.2         ## Winkel beim schwächsten und stärksten Motor (rad)
const WHEELIE_HIGH := 0.6
const ROLL_FREE := 0.36          ## so weit legt sich ein Auto in Kurven frei zur Seite (rad)
const ROLL_PUSH := 60.0          ## wie schnell die Kraft gegen das Umfallen danach wächst
const ROLL_DAMP := 8.0           ## bremst schnelles Weiterkippen
const ROLL_MAX := 40.0           ## höchste Drehbeschleunigung dagegen (rad/s²)
const RAMP_NORMAL := 0.998        ## Boden steiler als etwa 3,5° gilt als Rampe
const LINE_HOLD := 0.4           ## Sekunden, die das Motorrad nach Rampe oder Sprung noch die Spur hält
const LINE_PULL := 50.0          ## wie kräftig
const LINE_LOST := 0.5           ## mehr verdreht (rad): war ein Unfall, neue Richtung gilt
const FLY_TURN := 3.0            ## Motorrad im Sprung: höchstens so schnell dreht es in die Flugrichtung (rad/s)
const SLIDE_ANGLE := 0.6         ## Motorrad rollt schräger als das zur Fahrtrichtung (rad), etwa nach einem Sturz:
const SLIDE_TURN := 5.0          ## dann dreht es so schnell wieder nach vorn (rad/s)
const RAMP_STEER := 0.6          ## Motorrad auf der Rampe: nur so viel Lenkeinschlag, sonst springt es seitwärts ab
const RAMP_SLOPE := 0.99         ## Rampen steiler als etwa 8° ziehen das Motorrad gerade
const RAMP_ALIGN := 0.7          ## bis zu diesem Winkel schräg angefahren (rad), darüber ist es Absicht
const RAMP_PULL := 1.6           ## höchstens so schnell dreht es sich zur Rampe hin (rad/s)
var _line_time := 0.0
var _line_dir := Vector3.ZERO
var _sliding := false            ## dreht sich gerade wieder in die Fahrtrichtung
const NOSE_ANGLE := 0.17         ## Nase so weit unten (rad): Fahrzeug kippt mit Hilfe zurück auf alle Räder
var _ms := 1.0                   ## Motorräder: Kräfte passend zum kleinen Gewicht
const BIKE_TRACK := 0.3          ## halbe Spurweite der Physik-Räder
const KICKSTAND := 0.17          ## so schief steht es ohne Fahrer (rad, nach links)
var _hl := 2.2
var _hw := 0.93

## Wird vom Spiel gesetzt, z. B. von den Touch-Buttons (0..1).
var touch_gas := 0.0
var touch_brake := 0.0
## Während Countdown oder Menü: Spieler kann nicht fahren
var controls_enabled := true
var _handbrake_now := false

# --- Saltos (Motorräder und Monstertruck) und Looping ---
signal flipped(count: int, back: bool)   ## auf den Rädern gelandet, count volle Drehungen
signal looped                            ## einmal ganz durch den Looping
const FLIP_SPIN := 3.4           ## höchste Drehgeschwindigkeit (rad/s), so schnell dreht es sich nach einer halben Sekunde
const FLIP_SPIN_MONSTER := 3.0
const FLIP_PUSH := 7.0           ## so kräftig dreht das Pedal an oder bremst eine Drehung andersherum (rad/s²)
const FLIP_FADE := 3.0           ## ohne Pedal wird die Drehung langsamer, das Fahrzeug bleibt schräg
const FLIP_LEVEL := 0.6          ## fast gerade (rad) richtet es sich ohne Pedal ganz auf
const FLIP_DELAY := 0.12         ## so lange nach dem Absprung (s) geht es los
const FLIP_MIN_TIME := 0.8       ## kleine Hüpfer mit weniger Flugzeit drehen das Fahrzeug nicht
const CRASH_TILT := 0.6          ## schräger gelandet (Dach zu Boden, 1 = gerade): Sturz
const CRASH_REST := 1.3          ## so lange bleibt es nach dem Rutschen liegen (s)
const BIKE_FRICTION := 0.15     ## Rahmen auf dem Boden, beim Sturz mehr
var _crashed := false            ## nach verpatztem Salto gestürzt
const CRASH_MAX := 6.0           ## spätestens dann steht es wieder (s)
var _crash_rest := 0.0
var _crash_time := 0.0
var _crash_rolling := 0.0        ## so lange rollt es schon wieder auf den Rädern
var _air_time := 0.0
var _flip := 0                   ## 1 Backflip, -1 Frontflip, 0 kein Salto in diesem Sprung
var _flip_dir := Vector3.FORWARD ## Flugrichtung beim Beginn: daran wird die Drehung gemessen
var _flip_angle := 0.0           ## Nase über der Waagerechten, zählt über volle Drehungen weiter (rad)
var _land_time := 0.0            ## geschätzte Zeit bis zum Aufsetzen (s)
var _land_check := 0.0
var _loop: Dictionary = {}       ## im Looping: Werte von LoopTrack.enter
var _loop_left: LoopTrack        ## Looping, aus dem das Auto gerade kommt

# --- Nitro ---
const NITRO_TIME := 3.0          ## Sekunden Schub pro Flasche
const NITRO_ACCEL := 9.0         ## zusätzliche Beschleunigung (m/s²)
const NITRO_TOP := 1.3           ## so viel schneller als sonst wird das Auto damit höchstens
var nitro_left := 0.0            ## Sekunden Schub, die noch übrig sind
var _nitro_fx: Array[CPUParticles3D] = []


func _ready() -> void:
	var m := CarData.get_model(model_id)
	engine_force_max = m.engine
	reverse_force_max = m.engine * 0.4
	top_speed_kmh = m.top_kmh * top_speed_scale
	brake_force = m.brake
	grip_front = m.grip_front
	grip_rear = m.grip_rear
	grip_rear_handbrake = m.grip_rear * 0.52
	mass = m.mass
	is_bike = m.get("bike", false)
	monster = m.get("monster", {})
	is_hover = m.get("hover", false)
	if is_hover:
		collision_mask |= Terrain.WATER_LAYER
	if is_bike:
		_ms = mass / 1250.0
		air_drag = 0.15 * engine_force_max / pow(top_speed_kmh / 3.6, 2.0)
		offroad_drag *= _ms
		linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE      # sonst bremst die Welt leichte Motorräder stark
		handbrake_force *= _ms
		reverse_top_kmh = 10.0
		steer_max_slow = 0.55
		steer_max_fast = 0.07
	# Rennwagen: eigene, sehr direkte Lenkung, viel Abtrieb und tiefer Schwerpunkt
	var racer: Dictionary = m.get("racer", {})
	if not racer.is_empty():
		steer_max_slow = racer.steer_slow
		steer_max_fast = racer.steer_fast
		steer_speed = racer.steer_speed
		downforce = racer.downforce
	# Tuning anwenden
	engine_force_max *= 1.0 + 0.12 * int(tune.get("power", 0))
	top_speed_kmh *= 1.0 + 0.05 * int(tune.get("speed", 0))
	# Reifen: Grip klebt auf der Straße, Drift lässt das Heck leicht ausbrechen
	match Tuning.tires_on(tune):
		"grip":
			grip_front *= 1.18
			grip_rear *= 1.2
			grip_rear_handbrake *= 1.15
		"drift":
			grip_front *= 1.05
			grip_rear *= 0.78
			grip_rear_handbrake *= 0.7
			stability_assist *= 0.4
	# Federung und Geländetauglichkeit
	_susp = Tuning.susp_values(tune)
	grip_front *= _susp.grip
	grip_rear *= _susp.grip
	grip_rear_handbrake *= _susp.grip
	offroad_skill = Tuning.offroad(model_id, tune)
	_lift = float(m.get("lift", 0.0)) + float(_susp.lift)
	if tune.has("color"):
		paint_override = tune.color
	if is_player:
		contact_monitor = true
		max_contacts_reported = 4
		body_entered.connect(_on_hit)
		if is_bike:
			# Federt es bei harten Landungen ganz ein, rutscht der Rahmen über den Boden statt zu bremsen
			physics_material_override = PhysicsMaterial.new()
			physics_material_override.friction = BIKE_FRICTION
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, racer.get("center", 0.18), 0.05)
	if not monster.is_empty():
		center_of_mass = Vector3(0, -0.3, 0.12)   # schwere Achsen: kippt trotz der Höhe nicht um
	angular_damp = 0.6
	continuous_cd = true
	_style = CarData.offroad_style(model_id)
	_build_body()
	_build_wheels()
	if not _style.is_empty() and CarModel.is_real(_model):
		_build_offroad_style()
	if not monster.is_empty():
		_build_monster()
	_build_smoke()
	_build_glow()
	# Steht das Auto still (Autohaus, Garage), zeigt sich die Höherlegung nicht von selbst:
	# Räder um die Höherlegung nach unten setzen (der Ausstellungsplatz hebt das Auto an)
	if freeze:
		for w in front_wheels + rear_wheels:
			w.position.y -= _lift
			if not monster.is_empty():
				w.position.y = w.wheel_radius - show_lift()   # Reifen stehen genau auf dem Boden
		_update_monster()


## Ruhemodus für geparkte Autos: keine Fahr-Berechnung, kein Blinker usw. pro Bild.
## Spart auf dem Handy viel Rechenzeit (über 30 geparkte Autos in der Stadt).
func set_idle(on: bool) -> void:
	set_physics_process(not on)
	set_process(not on)


var _simple: CarLod

## In der Ferne nur das einfache Ersatzmodell zeigen (geparkte Autos)
func set_simple(on: bool) -> void:
	if _simple == null:
		if not on:
			return
		var m := CarData.get_model(model_id)
		_simple = CarLod.create(self, _model, m.mesh, m.color if paint_override.a == 0.0 else paint_override)
	_simple.use_simple(on)


## Wie weit das Auto im Stand höher steht (für Ausstellung im Autohaus)
func show_lift() -> float:
	return _lift + _tire_drop


# ---------------------------------------------------------------- Aufbau

var _glow_id := ""
var _glow: Underglow
var _plasma: StandardMaterial3D  ## Schwebe-Bike: leuchtendes Triebwerk am Heck


## Unterbodenbeleuchtung (Turbo Garage): farbiges Licht unter dem Fahrzeug. Das Schwebe-Bike
## leuchtet auch ohne gekaufte Farbe.
func _build_glow() -> void:
	_glow_id = String(tune.get("glow", ""))
	if Rewards.glow(_glow_id).is_empty():
		_glow_id = ""
		if not is_hover:
			return
	# Frei stehend (Drehscheibe) ist der Boden so weit unten, wie das Auto angehoben wurde
	var rest := -show_lift() if freeze else _ground_y()
	_glow = Underglow.create(self, Vector2(_hw, _hl), rest)
	add_child(_glow)
	if is_hover:
		_plasma = CarModel.real_material(_model, "Plasma")
	_set_glow_color(HOVER_BLUE if _glow_id == "" else Rewards.glow_color(_glow_id))


func _set_glow_color(c: Color) -> void:
	_glow.set_color(c)
	if _plasma and _glow_id != "":
		_plasma.albedo_color = c
		_plasma.emission = c


static var _glow_tex: ImageTexture


## Weicher, länglicher Lichtfleck (innen hell, zum Rand hin durchsichtig)
static func _glow_texture() -> ImageTexture:
	if _glow_tex:
		return _glow_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			# abgerundetes Rechteck: Rand weich auslaufen lassen
			var e := maxf(absf(d.x), absf(d.y))
			var r := lerpf(d.length() / 1.41, e, 0.6)
			var a := clampf(1.0 - smoothstep(0.45, 1.0, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex


func _build_body() -> void:
	var m := CarData.get_model(model_id)
	# 3D-Modell laden (Kenney Car Kit, CC0) und auf die Länge aus CarData bringen
	var scene: Node3D = load(CarModel.car_path(m.mesh, is_player or high_detail)).instantiate()
	var real := CarModel.is_real(scene)
	var box := CarModel.aabb(scene)
	var sc: float = 1.0 if is_bike else m.size.z / box.size.z
	_scale = sc
	scene.scale = Vector3.ONE * sc
	scene.position = Vector3(-box.get_center().x * sc, 0, -box.get_center().z * sc)
	if is_bike:
		_lean = Node3D.new()
		_lean.rotation.z = 0.0 if is_hover else -KICKSTAND
		add_child(_lean)
		_lean.add_child(scene)
	else:
		add_child(scene)
	_model = scene
	# Pickup: Fahrerhaus behalten, dahinter offene Ladefläche
	var model_key: String = CarModel.car_path(m.mesh, is_player or high_detail)
	var pickup_info := {}
	if real and m.has("pickup"):
		pickup_info = CarModel.make_pickup(scene, model_key, m.pickup.belt, m.pickup.cut, float(m.pickup.get("depth", 0.35)))
		model_key += "#pickup"
	_hl = box.size.z * sc * 0.5
	_hw = box.size.x * sc * 0.5
	_height = box.size.y * sc

	# Lack: Grundfarbe des Modells wird durch die eigene Farbe ersetzt
	if real:
		_paint = CarModel.real_paint(scene, m.color, m.has("racer"))
		_real_brake = CarModel.real_material(scene, "Brakelight")
		_update_damage_look()
	else:
		_paint = CarModel.paint_material(scene, m.key)
		_update_damage_look()
		for part in ["body", "spoiler"]:
			var mi := scene.find_child(part, true, false) as MeshInstance3D
			if mi:
				mi.material_override = _paint
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Scheinwerfer, Rücklichter, Blinker (leuchtende Flächen vor dem Modell)
	var head := StandardMaterial3D.new()
	head.albedo_color = Color(1, 1, 0.92)
	head.emission_enabled = true
	head.emission = Color(1, 1, 0.9)
	head.emission_energy_multiplier = 1.5
	_mat_brake_off = StandardMaterial3D.new()
	_mat_brake_off.albedo_color = Color(0.45, 0.02, 0.02)
	_mat_brake_off.emission_enabled = true
	_mat_brake_off.emission = Color(0.6, 0.0, 0.0)
	_mat_brake_off.emission_energy_multiplier = 0.4
	_mat_brake_on = _mat_brake_off.duplicate()
	_mat_brake_on.emission = Color(1, 0.05, 0.05)
	_mat_brake_on.emission_energy_multiplier = 4.0
	_mat_blink_off = StandardMaterial3D.new()
	_mat_blink_off.albedo_color = Color(0.4, 0.25, 0.05)
	_mat_blink_on = StandardMaterial3D.new()
	_mat_blink_on.albedo_color = Color(1, 0.6, 0.1)
	_mat_blink_on.emission_enabled = true
	_mat_blink_on.emission = Color(1, 0.55, 0.05)
	_mat_blink_on.emission_energy_multiplier = 4.0

	if not pickup_info.is_empty():
		_bed = pickup_info
		_build_bed(pickup_info, box, float(m.pickup.get("depth", 0.35)))

	# Links ist im Auto +X (das Auto fährt in Richtung +Z).
	if real:
		_build_real_lamps(model_key)
	else:
		var ly := 0.3 * sc + (_height - 0.3 * sc) * 0.3
		for side in [1, -1]:
			_add_box(Vector3(_hw * 0.32, 0.1, 0.03), Vector3(side * _hw * 0.55, ly, _hl + 0.005), head)
			_brake_lights.append(_add_box(Vector3(_hw * 0.32, 0.09, 0.03), Vector3(side * _hw * 0.55, ly + 0.04, -_hl - 0.005), _mat_brake_off))
			var bf := _add_box(Vector3(0.12, 0.07, 0.04), Vector3(side * _hw * 0.82, ly, _hl - 0.01), _mat_blink_off)
			var br := _add_box(Vector3(0.12, 0.07, 0.04), Vector3(side * _hw * 0.82, ly + 0.04, -_hl + 0.01), _mat_blink_off)
			if side == 1:
				_blinker_l.append_array([bf, br])
			else:
				_blinker_r.append_array([bf, br])
			_add_spot(Vector3(side * _hw * 0.55, ly, _hl + 0.1))

	var kit: Array = m.get("kit", []).duplicate()
	if _style.get("winch", false):
		kit.erase("bullbar")    # die Seilwinden-Stoßstange ersetzt den Rammschutz
	if real and not kit.is_empty():
		_build_kit(kit, model_key)

	# Blaulicht auf dem Dach für Streifenwagen
	if model_id == "police":
		_mat_police_off = StandardMaterial3D.new()
		_mat_police_off.albedo_color = Color(0.15, 0.15, 0.18)
		_mat_police_off.roughness = 0.3
		_police_red = _add_box(Vector3(0.32, 0.12, 0.22), Vector3(0.22, _height - 0.03, 0.0), _mat_police_off)
		_police_blue = _add_box(Vector3(0.32, 0.12, 0.22), Vector3(-0.22, _height - 0.03, 0.0), _mat_police_off)
		_mat_police_red = StandardMaterial3D.new()
		_mat_police_red.albedo_color = Color(1, 0.1, 0.1)
		_mat_police_red.emission_enabled = true
		_mat_police_red.emission = Color(1, 0.05, 0.05)
		_mat_police_red.emission_energy_multiplier = 5.0
		_mat_police_blue = StandardMaterial3D.new()
		_mat_police_blue.albedo_color = Color(0.1, 0.3, 1)
		_mat_police_blue.emission_enabled = true
		_mat_police_blue.emission = Color(0.1, 0.3, 1)
		_mat_police_blue.emission_energy_multiplier = 5.0

	# Kollisionsform der Karosserie
	# Ein Kasten, dessen untere Kanten vorne und hinten abgeschrägt sind (wie eine Kufe).
	# Mit scharfen Kanten blieb die Front bei hohem Tempo an Kanten im Boden hängen (z. B. auf
	# halber Höhe einer Brückenauffahrt) und das Auto prallte zurück; so gleitet es darüber.
	var cs := CollisionShape3D.new()
	var body_h := clampf(_height - 0.35 * sc, 0.6, 1.6)
	var y0 := -body_h * 0.5
	var y1 := body_h * 0.5
	var bl := minf(0.6, _hl * 0.3)     # so lang ist die Schräge
	var bh := minf(0.3, body_h * 0.4)  # so hoch ist die Schräge
	var pts := PackedVector3Array()
	for x in [-_hw, _hw]:
		for z in [-1.0, 1.0]:
			pts.append(Vector3(x, y1, z * _hl))
			pts.append(Vector3(x, y0 + bh, z * _hl))
			pts.append(Vector3(x, y0, z * (_hl - bl)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	cs.position = Vector3(0, 0.3 * sc + body_h * 0.4, 0)
	if is_hover:
		cs.position.y = box.position.y + body_h * 0.5    # Unterkante schwebt über dem Boden
	add_child(cs)


const HEADLIGHT_ENERGY := 18.0
const HEADLIGHT_RANGE := 80.0


func _add_spot(pos: Vector3) -> void:
	var spot := SpotLight3D.new()
	spot.position = pos
	# Kräftiges Abblendlicht: reicht weit und leuchtet die ganze Straßenbreite aus
	spot.rotation = Vector3(deg_to_rad(-5), PI, 0)
	spot.spot_range = HEADLIGHT_RANGE * sqrt(GameSettings.headlight)
	spot.spot_angle = 36.0
	spot.spot_attenuation = 0.35
	spot.spot_angle_attenuation = 0.6
	spot.light_energy = HEADLIGHT_ENERGY * GameSettings.headlight
	spot.light_color = Color(1, 0.97, 0.88)
	spot.visible = false
	add_child(spot)
	_head_lights.append(spot)


## Realistische Modelle: Blinker und Scheinwerferlicht genau dort, wo das Modell seine Leuchten hat.
## Der Blinker ist eine leuchtende Kopie der Blinker-Fläche des Modells (nur beim Blinken sichtbar).
## Ladefläche des Pickups: Boden, Rückwand des Fahrerhauses mit Heckscheibe
func _build_bed(info: Dictionary, box: AABB, depth: float) -> void:
	var xf := _model.transform
	var sc := _scale
	var belt: float = info.belt
	var cut: float = info.cut
	var top: float = info.top
	var floor_y := belt - depth
	var half_w := box.size.x * 0.5 - 0.15
	var z0 := box.position.z + 0.15
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.09, 0.09, 0.1)
	dark.roughness = 0.85
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.07, 0.09)
	glass.metallic = 0.4
	glass.roughness = 0.1
	var cx := box.get_center().x
	# Boden (Riffelblech dunkel)
	_add_box(Vector3(half_w * 2.0, 0.04, cut - z0) * sc, xf * Vector3(cx, floor_y, (cut + z0) * 0.5), dark)
	# Innenwände der Ladefläche (verdecken die Schnittkanten der Karosserie)
	var inner := box.size.x * 0.5 - 0.17
	var z_end := box.position.z + 0.17
	var lh := belt + 0.02 - floor_y
	for sx in [1.0, -1.0]:
		_add_box(Vector3(0.04, lh, cut - z_end) * sc, xf * Vector3(cx + sx * inner, floor_y + lh * 0.5, (cut + z_end) * 0.5), dark)
		_add_box(Vector3(0.1, 0.04, cut - z_end) * sc, xf * Vector3(cx + sx * (inner + 0.03), belt + 0.02, (cut + z_end) * 0.5), _paint)
	_add_box(Vector3(inner * 2.0, lh, 0.04) * sc, xf * Vector3(cx, floor_y + lh * 0.5, z_end), dark)
	_add_box(Vector3(inner * 2.0 + 0.16, 0.04, 0.1) * sc, xf * Vector3(cx, belt + 0.02, z_end - 0.03), _paint)
	# Rückwand des Fahrerhauses in Wagenfarbe
	var wall_h := top - 0.03 - floor_y
	var wall := _add_box(Vector3(half_w * 2.0 + 0.1, wall_h, 0.06) * sc, xf * Vector3(cx, floor_y + wall_h * 0.5, cut - 0.02), _paint)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Dach-Abschluss
	_add_box(Vector3(half_w * 2.0 + 0.1, 0.05, 0.12) * sc, xf * Vector3(cx, top - 0.05, cut + 0.02), _paint)
	# Heckscheibe
	var gh := (top - belt) * 0.45
	_add_box(Vector3(half_w * 1.3, gh, 0.02) * sc, xf * Vector3(cx, belt + (top - belt) * 0.5, cut - 0.06), glass)


func _build_real_lamps(path: String) -> void:
	_real_lamps = true
	var lp := CarModel.lamps(path, _model)
	var sig: Dictionary = lp.Signallight
	var boxes: Dictionary = lp.boxes
	var xf := _model.transform
	for q: String in ["LF", "LB", "RF", "RB"]:
		var mi: MeshInstance3D
		if sig.has(q):
			mi = MeshInstance3D.new()
			mi.mesh = sig[q]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_model.add_child(mi)
		else:
			# Modell ohne Blinker an dieser Ecke: kleines Licht außen an Scheinwerfer bzw. Rücklicht
			var lamp: String = ("Headlight " if q.ends_with("F") else "Brakelight ") + q
			if not boxes.has(lamp):
				continue
			var a: AABB = boxes[lamp]
			var sx := 1.0 if q.begins_with("L") else -1.0
			var edge := Vector3(a.position.x + (a.size.x if sx > 0.0 else 0.0), a.get_center().y, a.get_center().z)
			edge.x -= sx * 0.05
			edge.z += 0.03 if q.ends_with("F") else -0.03
			mi = _add_box(Vector3(0.1, 0.05, 0.05), xf * edge, _mat_blink_on)
		mi.material_override = _mat_blink_on
		mi.visible = false
		if q.begins_with("L"):
			_blinker_l.append(mi)
		else:
			_blinker_r.append(mi)
	for q: String in ["LF", "RF"]:
		var key: String = "Headlight " + q
		var p: Vector3
		if boxes.has(key):
			var a: AABB = boxes[key]
			p = xf * Vector3(a.get_center().x, a.get_center().y, a.end.z + 0.05)
		else:
			p = Vector3((1.0 if q == "LF" else -1.0) * _hw * 0.55, 0.6, _hl + 0.1)
		_add_spot(p)


## Anbauteile: Dachträger, Frontbügel, Lichtleiste, Schnorchel, Ersatzrad, Heckflügel
func _build_kit(kit: Array, path: String) -> void:
	var prof := CarModel.body_profile(path, _model)
	var xf := _model.transform
	var roof: AABB = xf * (prof.roof as AABB)
	var rear_y: float = (xf * Vector3(0, prof.rear_top, 0)).y
	var front_y := _height * 0.45
	var lp := CarModel.lamps(path, _model)
	if lp.boxes.has("Headlight LF"):
		front_y = (xf * (lp.boxes["Headlight LF"] as AABB).get_center()).y
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.07, 0.07, 0.08)
	metal.metallic = 0.6
	metal.roughness = 0.45
	var rack_top := roof.end.y
	if kit.has("rack"):
		var rw := roof.size.x * 0.42
		var rl := roof.size.z * 0.92
		var rz := roof.get_center().z
		for sx in [1.0, -1.0]:
			_add_box(Vector3(0.05, 0.05, rl), Vector3(sx * rw, roof.end.y + 0.08, rz), metal)
			for fz in [-0.4, 0.4]:
				_add_box(Vector3(0.05, 0.08, 0.05), Vector3(sx * rw, roof.end.y + 0.03, rz + fz * rl), metal)
		for i in 4:
			var z := rz - rl * 0.45 + rl * 0.3 * i
			_add_box(Vector3(rw * 2.0, 0.035, 0.04), Vector3(0, roof.end.y + 0.1, z), metal)
		rack_top = roof.end.y + 0.12
	if kit.has("lightbar"):
		var lw := roof.size.x * 0.75
		var lz := roof.end.z - 0.1
		var ly2 := rack_top + 0.07
		_add_box(Vector3(lw, 0.1, 0.1), Vector3(0, ly2, lz), metal)
		_add_box(Vector3(0.05, 0.08, 0.05), Vector3(lw * 0.4, ly2 - 0.08, lz), metal)
		_add_box(Vector3(0.05, 0.08, 0.05), Vector3(-lw * 0.4, ly2 - 0.08, lz), metal)
		_ensure_kit_lamp()
		for i in 5:
			_add_box(Vector3(lw * 0.15, 0.07, 0.02), Vector3(-lw * 0.4 + lw * 0.2 * i, ly2, lz + 0.05), _kit_lamp)
	if kit.has("bullbar"):
		var bz := _hl + 0.07
		var bw := _hw * 1.3
		for sx in [1.0, -1.0]:
			_add_box(Vector3(0.06, 0.5, 0.06), Vector3(sx * _hw * 0.42, front_y - 0.1, bz), metal)
		_add_box(Vector3(bw, 0.06, 0.06), Vector3(0, front_y + 0.13, bz), metal)
		_add_box(Vector3(bw, 0.06, 0.06), Vector3(0, front_y - 0.25, bz + 0.02), metal)
	if kit.has("snorkel"):
		var sz := roof.end.z - 0.05
		var top := roof.end.y - 0.05
		var bot := front_y
		_add_box(Vector3(0.09, top - bot, 0.09), Vector3(-_hw - 0.03, (top + bot) * 0.5, sz), metal)
		_add_box(Vector3(0.11, 0.11, 0.2), Vector3(-_hw - 0.03, top, sz + 0.06), metal)
	if kit.has("spare"):
		var tire := StandardMaterial3D.new()
		tire.albedo_color = Color(0.04, 0.04, 0.04)
		tire.roughness = 0.9
		var cy := CylinderMesh.new()
		cy.top_radius = 0.34
		cy.bottom_radius = 0.34
		cy.height = 0.22
		var sp := MeshInstance3D.new()
		sp.mesh = cy
		sp.material_override = tire
		sp.rotation.x = PI * 0.5
		sp.position = Vector3(0, _height * 0.5, -_hl - 0.12)
		add_child(sp)
		var hub := _add_box(Vector3(0.3, 0.3, 0.05), sp.position + Vector3(0, 0, -0.11), metal)
		hub.rotation.z = PI * 0.25
	if kit.has("spoiler"):
		var ww := _hw * 1.7
		var wz := -_hl + 0.25
		var wy := rear_y + 0.12
		_add_box(Vector3(ww, 0.04, 0.3), Vector3(0, wy, wz), metal)
		for sx in [1.0, -1.0]:
			_add_box(Vector3(0.04, 0.18, 0.12), Vector3(sx * ww * 0.32, wy - 0.1, wz + 0.02), metal)
			_add_box(Vector3(0.03, 0.1, 0.3), Vector3(sx * ww * 0.5, wy + 0.03, wz), metal)
	if kit.has("race"):
		_build_race_kit(xf * (prof.box as AABB), roof)


## Rennwagen: Frontlippe, Seitenschweller, Diffusor, Hutze mit Heckfinne und großer Heckflügel.
## body ist der Umriss der Karosserie ohne Räder. Streifen und Startnummer zeichnet der Lack.
func _build_race_kit(body: AABB, roof: AABB) -> void:
	var carbon := StandardMaterial3D.new()
	carbon.albedo_color = Color(0.035, 0.035, 0.04)
	carbon.metallic = 0.4
	carbon.roughness = 0.35
	var half := minf(body.size.x * 0.5, _hw) - 0.1
	var low := body.position.y + 0.02
	# Frontlippe mit Streben und kleinen Flügeln an den Ecken
	_add_box(Vector3(half * 1.8, 0.03, 0.42), Vector3(0, low, _hl - 0.2), carbon)
	for sx in [1.0, -1.0]:
		_add_box(Vector3(0.03, 0.1, 0.3), Vector3(sx * half * 0.9, low + 0.05, _hl - 0.24), carbon)
		for k in 2:
			var c := _add_box(Vector3(0.2, 0.02, 0.3), Vector3(sx * (half * 0.9 - 0.02 * k), 0.34 + 0.13 * k, _hl - 0.4 - 0.08 * k), carbon)
			c.rotation = Vector3(0.22, 0.0, sx * 0.12)
	# Seitenschweller zwischen den Rädern
	var fronts := _wheel_z(true)
	var rears := _wheel_z(false)
	var z0 := rears.x + rears.y * 1.2
	var z1 := fronts.x - fronts.y * 1.2
	for sx in [1.0, -1.0]:
		_add_box(Vector3(0.22, 0.03, z1 - z0), Vector3(sx * (half + 0.02), low + 0.02, (z0 + z1) * 0.5), carbon)
		_add_box(Vector3(0.025, 0.16, 0.34), Vector3(sx * (half + 0.12), low + 0.09, z0 + 0.17), _paint)
	# Diffusor
	_add_box(Vector3(half * 1.5, 0.03, 0.4), Vector3(0, low + 0.06, -_hl + 0.08), carbon).rotation.x = 0.2
	for k in 5:
		_add_box(Vector3(0.025, 0.18, 0.42), Vector3(half * 0.32 * (k - 2), low + 0.08, -_hl + 0.06), carbon)
	# Lufthutze auf dem Dach, dahinter die Heckfinne
	var top := roof.end.y
	_add_box(Vector3(0.42, 0.13, 0.5), Vector3(0, top + 0.03, roof.end.z - 0.75), carbon)
	var fin_z := roof.end.z - 1.0
	var fin := _add_box(Vector3(0.03, 0.3, fin_z + _hl - 0.3), Vector3(0, top + 0.02, (fin_z - _hl + 0.3) * 0.5), _paint)
	fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Heckflügel: Hauptblatt, Klappe, zwei Träger und Seitenplatten in Wagenfarbe
	var ww := half * 2.0
	var wy := top + 0.26
	var wz := -_hl + 0.12
	var blade := _add_box(Vector3(ww, 0.04, 0.4), Vector3(0, wy, wz), carbon)
	blade.rotation.x = 0.12
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add_box(Vector3(ww, 0.03, 0.17), Vector3(0, wy + 0.08, wz - 0.25), _paint).rotation.x = 0.5
	for sx in [1.0, -1.0]:
		var y0 := top - 0.35
		_add_box(Vector3(0.04, wy - y0, 0.22), Vector3(sx * ww * 0.24, (wy + y0) * 0.5, wz + 0.08), carbon)
		_add_box(Vector3(0.03, 0.27, 0.54), Vector3(sx * ww * 0.5, wy, wz - 0.06), _paint)


## Lage (z) und Radius der Vorder- oder Hinterräder
func _wheel_z(front: bool) -> Vector2:
	for p in ["wheel-front-left", "wheel-back-left"]:
		if p.contains("front") == front:
			var w := _model.find_child(p, true, false) as Node3D
			return Vector2((_model.transform * w.position).z, (_model.transform * w.position).y)
	return Vector2.ZERO


## Jeeps und Pickups: Anbauteile je nach Seltenheit. Gewöhnlich bleibt schlicht, legendär bekommt
## alles: große Geländereifen, Kotflügelverbreiterungen, Trittbretter, Seilwinden-Stoßstange mit
## Nebelscheinwerfern, Unterfahrschutz, dunkle Felgen, schwarzes Dach, LED-Tagfahrlicht.
func _build_offroad_style() -> void:
	var st := _style
	var path := String(CarData.get_model(model_id).mesh)
	var xf := _model.transform
	var prof := CarModel.body_profile(CarModel.car_path(path, is_player or high_detail) + ("#pickup" if not _bed.is_empty() else ""), _model)
	var roof: AABB = xf * (prof.roof as AABB)
	var hood_y: float = (xf * Vector3(0, prof.hood, 0)).y
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.05, 0.05, 0.055)
	plastic.roughness = 0.8
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.06, 0.06, 0.07)
	steel.metallic = 0.5
	steel.roughness = 0.5
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.62, 0.64, 0.66)
	silver.metallic = 0.8
	silver.roughness = 0.35
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.8, 0.05, 0.05)
	red.roughness = 0.4
	var fronts := _wheel_spots.filter(func(w): return w[2])
	var rears := _wheel_spots.filter(func(w): return not w[2])
	if fronts.is_empty() or rears.is_empty():
		return
	var wf: Vector3 = fronts[0][0]
	var wr: Vector3 = rears[0][0]
	var r: float = fronts[0][1]

	# Kotflügelverbreiterungen: breite schwarze Bögen über den Rädern
	if st.flares:
		for spot in _wheel_spots:
			var c: Vector3 = spot[0]
			var sx := signf(c.x)
			var rad: float = spot[1] * 1.22
			for k in 6:
				var a := PI * (0.06 + 0.88 * (k + 0.5) / 6.0)
				var seg := 2.0 * rad * sin(PI * 0.88 / 12.0) + 0.02
				var b := _add_box(Vector3(0.15, 0.05, seg), Vector3(sx * (_hw - 0.03), c.y + sin(a) * rad, c.z + cos(a) * rad), plastic)
				b.rotation.x = -(a - PI * 0.5)

	# Trittbretter zwischen den Rädern
	if st.steps:
		var z0 := wr.z + r * 1.25
		var z1 := wf.z - r * 1.25
		var sy := wf.y * 0.82
		for sx in [1.0, -1.0]:
			_add_box(Vector3(0.16, 0.05, z1 - z0), Vector3(sx * (_hw - 0.06), sy, (z0 + z1) * 0.5), steel if st.tier >= 3 else plastic)
			if st.tier >= 3:
				_add_box(Vector3(0.05, 0.05, z1 - z0), Vector3(sx * (_hw + 0.01), sy + 0.03, (z0 + z1) * 0.5), steel)

	# Chromteile (Stoßstangen, Grill) dunkel, sobald die schwere Stoßstange dran ist
	if st.winch:
		var chrome := CarModel.real_material(_model, "Chrome_Satin")
		if chrome:
			chrome.albedo_color = Color(0.08, 0.08, 0.09)
			chrome.metallic = 0.4

	var wy := wf.y * 1.45
	# Seilwinden-Stoßstange mit Nebelscheinwerfern und roten Abschlepphaken
	if st.winch:
		var bw := _hw * 2.0 - 0.04
		_add_box(Vector3(bw, 0.2, 0.2), Vector3(0, wy, _hl - 0.03), steel)
		_add_box(Vector3(bw - 0.5, 0.07, 0.08), Vector3(0, wy - 0.13, _hl - 0.03), steel)
		_ensure_kit_lamp()
		for sx in [1.0, -1.0]:
			var fog := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.055
			cyl.bottom_radius = 0.055
			cyl.height = 0.03
			fog.mesh = cyl
			fog.material_override = _kit_lamp
			fog.rotation.x = PI * 0.5
			fog.position = Vector3(sx * _hw * 0.66, wy, _hl + 0.075)
			fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fog)
			_add_box(Vector3(0.04, 0.07, 0.06), Vector3(sx * _hw * 0.36, wy - 0.06, _hl + 0.09), red)
		# Winde in der Mitte
		var drum := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.06
		dm.bottom_radius = 0.06
		dm.height = 0.3
		drum.mesh = dm
		drum.material_override = steel
		drum.rotation.z = PI * 0.5
		drum.position = Vector3(0, wy + 0.01, _hl + 0.09)
		add_child(drum)
		_add_box(Vector3(0.05, 0.05, 0.04), Vector3(0, wy - 0.03, _hl + 0.15), red)
	if st.skid:
		var sk := _add_box(Vector3(_hw * 1.2, 0.03, 0.45), Vector3(0, wy - 0.2, _hl - 0.2), silver)
		sk.rotation.x = -0.35

	# Hintere Stoßstange (schwarz), ab episch mit Anhängerkupplung
	if st.rear_bumper:
		var ry := wr.y + 0.02
		_add_box(Vector3(_hw * 2.0 - 0.06, 0.18, 0.18), Vector3(0, ry, -_hl + 0.06), steel)
		if st.tier >= 3:
			_add_box(Vector3(0.08, 0.08, 0.2), Vector3(0, ry - 0.06, -_hl - 0.06), steel)
			var ball := _add_box(Vector3(0.07, 0.07, 0.07), Vector3(0, ry - 0.01, -_hl - 0.14), silver)
			ball.rotation.y = PI * 0.25

	# Pickup: Überrollbügel hinter dem Fahrerhaus, ab episch mit Zusatzscheinwerfern
	if st.sport_bar and not _bed.is_empty():
		var bz: float = (xf * Vector3(0, 0, float(_bed.cut))).z - 0.2
		var by: float = (xf * Vector3(0, float(_bed.belt), 0)).y
		var top := roof.end.y - 0.04
		var bx := _hw - 0.14
		for sx in [1.0, -1.0]:
			_add_box(Vector3(0.07, top - by, 0.07), Vector3(sx * bx, (top + by) * 0.5, bz), steel)
			var h := top - by
			var diag := _add_box(Vector3(0.06, 0.06, sqrt(h * h + 0.25)), Vector3(sx * bx, (top + by) * 0.5, bz - 0.25), steel)
			diag.rotation.x = -atan2(h, 0.5)
		_add_box(Vector3(bx * 2.0 + 0.07, 0.07, 0.07), Vector3(0, top, bz), steel)
		if st.tier >= 3:
			_ensure_kit_lamp()
			for sx in [1.0, -1.0]:
				_add_box(Vector3(0.16, 0.12, 0.1), Vector3(sx * bx * 0.55, top + 0.1, bz), steel)
				_add_box(Vector3(0.13, 0.09, 0.02), Vector3(sx * bx * 0.55, top + 0.1, bz + 0.055), _kit_lamp)

	# Dunkle Felgen (ab episch), legendär mit bronzefarbenem Ring
	if st.dark_rims:
		var rim := StandardMaterial3D.new()
		rim.albedo_color = Color(0.1, 0.1, 0.11) if st.tier >= 4 else Color(0.22, 0.23, 0.25)
		rim.metallic = 0.6
		rim.roughness = 0.4
		var ring := StandardMaterial3D.new()
		ring.albedo_color = Color(1.0, 0.42, 0.05) if not monster.is_empty() else Color(0.55, 0.38, 0.16) if st.tier >= 4 else Color(0.12, 0.12, 0.13)
		ring.metallic = 0.8
		ring.roughness = 0.3
		for w in front_wheels + rear_wheels:
			for mi in w.find_children("*", "MeshInstance3D", true, false):
				for si in mi.mesh.get_surface_count():
					var sm: Material = mi.mesh.surface_get_material(si)
					if sm == null:
						continue
					if sm.resource_name == "Steel_Wheel":
						mi.set_surface_override_material(si, rim)
					elif sm.resource_name == "Chrome":
						mi.set_surface_override_material(si, ring)

	# Schwarzes Dach
	if st.black_roof:
		var top_mat := CarModel.real_material(_model, "Paint_White")
		if top_mat:
			top_mat.albedo_color = Color(0.05, 0.05, 0.06)
			top_mat.roughness = 0.6

	# Lufteinlass auf der Motorhaube
	if st.hood_vent:
		var hz := (_hl - 0.3 + roof.end.z) * 0.5
		_add_box(Vector3(0.62, 0.07, 0.4), Vector3(0, hood_y + 0.02, hz), plastic)
		for k in 4:
			_add_box(Vector3(0.52, 0.015, 0.035), Vector3(0, hood_y + 0.06, hz - 0.13 + 0.087 * k), steel)

	# Legendär: LED-Tagfahrlicht über der Stoßstange und orange Positionsleuchten am Dach
	if st.drl:
		var led := StandardMaterial3D.new()
		led.albedo_color = Color(0.9, 0.95, 1)
		led.emission_enabled = true
		led.emission = Color(0.85, 0.92, 1)
		led.emission_energy_multiplier = 3.0
		_add_box(Vector3(_hw * 2.0 - 0.5, 0.025, 0.02), Vector3(0, wy + 0.07, _hl + 0.075), led)
	if st.roof_markers:
		var amber := StandardMaterial3D.new()
		amber.albedo_color = Color(1, 0.55, 0.1)
		amber.emission_enabled = true
		amber.emission = Color(1, 0.5, 0.05)
		amber.emission_energy_multiplier = 2.5
		for k in 5:
			_add_box(Vector3(0.07, 0.035, 0.05), Vector3((k - 2) * roof.size.x * 0.18, roof.end.y + 0.015, roof.end.z - 0.03), amber)


func _ensure_kit_lamp() -> void:
	if _kit_lamp:
		return
	_kit_lamp = StandardMaterial3D.new()
	_kit_lamp.albedo_color = Color(1, 1, 0.95)
	_kit_lamp.emission_enabled = true
	_kit_lamp.emission = Color(1, 0.98, 0.9)
	_update_kit_lamp()


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Motorrad: Physik-Räder links und rechts neben den sichtbaren Rädern
func _build_bike_wheels() -> void:
	_steer_node = _model.find_child("steer", true, false)
	_steer_rest = _steer_node.basis
	for n in ["wheel-front", "wheel-rear"]:
		var wn := _model.find_child(n, true, false) as Node3D
		var front: bool = n == "wheel-front"
		var at := Vector3(0, HOVER_WHEEL.x, HOVER_WHEEL.y * (1.0 if front else -1.0))
		if wn != null:
			at = _model.position + ((_steer_node.transform * wn.position) if front else wn.position)
			_bike_wheels.append([wn, at.y, wn.basis])
		var r := at.y
		for side in [1.0, -1.0]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(side * BIKE_TRACK, at.y + 0.1, at.z)
			w.wheel_radius = r
			w.wheel_rest_length = 0.16 + _lift
			w.suspension_travel = _susp.travel + 0.06
			w.suspension_stiffness = _susp.stiff
			w.suspension_max_force = 30000.0
			w.damping_compression = _susp.comp
			w.damping_relaxation = _susp.rel
			w.wheel_roll_influence = 0.0
			w.use_as_steering = front
			w.use_as_traction = not front
			w.wheel_friction_slip = grip_front if front else grip_rear
			add_child(w)
			(front_wheels if front else rear_wheels).append(w)


## Motorrad aufrecht halten (der Fahrer balanciert), in der Luft auch die Nase
func _balance() -> void:
	var f := global_basis.z
	var r := global_basis.x
	var err := global_basis.y.cross(Vector3.UP)
	var acc := f * (err.dot(f) * 160.0 - angular_velocity.dot(f) * 22.0)
	if not rear_wheels[0].is_in_contact() and not front_wheels[0].is_in_contact():
		acc += r * (err.dot(r) * 6.0 - angular_velocity.dot(r) * 3.0)
	apply_torque(get_inverse_inertia_tensor().inverse() * acc)


## Motorrad und Monstertruck auf Rampen und im Sprung: Der Stoß am Rampenknick (oder eine Rampe, die nur
## die Räder einer Seite trifft) verdreht sie bei hohem Tempo sonst, obwohl niemand lenkt. Das Fahrzeug dreht sich hier nur so schnell, wie der Lenker es vorgibt, und in der
## Luft zeigt es dahin, wohin es fliegt. Auf ebener Straße wirkt das nicht.
func _hold_line(delta: float, handbrake: bool) -> void:
	var n := Vector3.ZERO
	for w in front_wheels + rear_wheels:
		if w.is_in_contact():
			n += w.get_contact_normal()
	var in_air := n == Vector3.ZERO
	if in_air or n.normalized().y < RAMP_NORMAL or not _both_axles_down():
		_line_time = LINE_HOLD
	else:
		_line_time -= delta
	# Fahrtrichtung aus der Querachse: stimmt auch mit steiler Nase
	var heading := global_basis.x.cross(Vector3.UP)
	var flat := Vector3(linear_velocity.x, 0, linear_velocity.z)
	var v := flat.length()
	var off := heading.signed_angle_to(flat, Vector3.UP) if v > 0.1 and heading.length() > 0.1 else 0.0
	# Quer oder rückwärts aufgekommen (oder nach einem Sturz so weitergerollt), bis die Nase wieder vorn ist
	_sliding = is_bike and not in_air and not handbrake and not reverse_mode and v > (3.0 if _sliding else 8.0) \
			and absf(off) > (0.1 if _sliding else SLIDE_ANGLE)
	if _sliding:
		_line_time = LINE_HOLD
	if _line_time <= 0.0 or handbrake or reverse_mode or heading.length() < 0.5 or v < 5.0:
		_line_dir = heading
		return
	var want := 0.0
	if in_air:
		if is_bike:
			want = clampf(off * 4.0, -FLY_TURN, FLY_TURN)
		elif absf(off) < PI / 3.0:
			want = clampf(off * 4.0, -1.5, 1.5)
		_line_dir = heading
	elif _sliding:
		want = clampf(off * 6.0, -SLIDE_TURN, SLIDE_TURN)
		_line_dir = heading
	else:
		# Richtung von vor dem Stoß merken und nur mit dem Lenker weiterdrehen
		var base := front_wheels[0].position.z - rear_wheels[0].position.z
		var most := grip_front * 9.81 / v
		var turn := clampf(v * tan(_steer) / base, -most, most)
		if is_bike:
			var pull := _ramp_pull(n.normalized(), flat)
			turn += pull
			apply_central_force(Vector3.UP.cross(flat) * pull * mass)    # die Bahn dreht sich mit, nicht nur die Nase
		_line_dir = _line_dir.rotated(Vector3.UP, turn * delta)
		var back := heading.signed_angle_to(_line_dir, Vector3.UP)
		if absf(back) > LINE_LOST:
			_line_dir = heading               # Zusammenstoß: nicht gegen die neue Richtung ankämpfen
			back = 0.0
		# Der schwere Monstertruck verkantet sonst an der Rampenkante: bei ihm nur das Drehen bremsen
		want = turn + (back * 12.0 if is_bike else 0.0)
	var acc := Vector3.UP * (want - angular_velocity.y) * LINE_PULL
	apply_torque(get_inverse_inertia_tensor().inverse() * acc)


## Schräg auf eine Rampe gefahren: So schnell (rad/s) dreht sich das Motorrad zur Rampe hin, damit es
## geradeaus statt seitwärts abspringt. Wer lenkt, bestimmt selbst. Hügel im Gelände ziehen nicht.
func _ramp_pull(n: Vector3, flat: Vector3) -> float:
	if n.y > RAMP_SLOPE or _on_hill():
		return 0.0
	var off := flat.signed_angle_to(Vector3(-n.x, 0, -n.z), Vector3.UP)
	var free := 1.0 - clampf(absf(_steer) / 0.05, 0.0, 1.0)
	return clampf(off * 6.0, -RAMP_PULL, RAMP_PULL) * free * (1.0 - smoothstep(RAMP_ALIGN * 0.75, RAMP_ALIGN, absf(off)))


func _on_hill() -> bool:
	for w in front_wheels + rear_wheels:
		if w.is_in_contact():
			var body := w.get_contact_body()
			return body != null and body.is_in_group(Terrain.HILLS)
	return false


## Fährt das Motorrad gerade eine Rampe hinauf?
func _on_ramp() -> bool:
	return is_bike and linear_velocity.y > 1.0 and _any_wheel_down() and _contact_normal().y < RAMP_SLOPE and not _on_hill()


## Nur die Hinterräder sind am Boden (Wheelie, Bodenwelle, Rampenkante)
func _front_up() -> bool:
	if front_wheels.is_empty() or rear_wheels.is_empty() or global_basis.y.y < 0.3:
		return false
	return not front_wheels.any(func(w): return w.is_in_contact()) and rear_wheels.any(func(w): return w.is_in_contact())


func _both_axles_down() -> bool:
	return front_wheels.any(func(w): return w.is_in_contact()) and rear_wheels.any(func(w): return w.is_in_contact())


## Steht das Fahrzeug nur noch auf den Vorderrädern, hilft ein sanfter Zug nach hinten, damit es zügig
## wieder auf alle Räder fällt statt auf der Nase zu balancieren oder sich zu überschlagen.
func _fall_from_nose() -> void:
	if rear_wheels.any(func(w): return w.is_in_contact()):
		return
	var n := Vector3.ZERO
	for w in front_wheels:
		if w.is_in_contact():
			n = w.get_contact_normal()
			break
	if n == Vector3.ZERO or global_basis.y.dot(n) < 0.0:
		return
	var up_axis := -global_basis.x            # Drehung um diese Achse hebt die Nase
	var down := -asin(clampf(global_basis.z.dot(n), -1.0, 1.0))
	if down < NOSE_ANGLE:
		return
	var missing := minf(down * 3.0, 2.0) - angular_velocity.dot(up_axis)
	if missing <= 0.0:
		return                                # fällt schon schnell genug zurück
	var axle := (front_wheels[0].position + front_wheels[1].position) * 0.5
	var inertia := 1.0 / up_axis.dot(get_inverse_inertia_tensor() * up_axis) + mass * (axle - center_of_mass).length_squared()
	apply_torque(up_axis * inertia * missing * 10.0)


## Autos dürfen sich in Kurven auf zwei Räder legen, fallen aber nicht um: Ab ROLL_FREE drückt eine
## Kraft immer stärker zurück. Ganz ohne Bodenkontakt (Sprung, Überschlag nach Unfall) wirkt sie nicht.
func _limit_roll() -> void:
	var n := Vector3.ZERO
	for w in front_wheels + rear_wheels:
		if w.is_in_contact():
			n = w.get_contact_normal()
			break
	if n == Vector3.ZERO or global_basis.y.dot(n) < 0.0:
		return
	var axis := global_basis.z
	var roll := asin(clampf(global_basis.x.dot(n), -1.0, 1.0))
	var over := absf(roll) - ROLL_FREE
	if over <= 0.0:
		return
	var side := signf(roll)
	var outward := maxf(angular_velocity.dot(axis) * side, 0.0)
	var acc := minf(over * ROLL_PUSH + outward * ROLL_DAMP, ROLL_MAX)
	var inertia := 1.0 / axis.dot(get_inverse_inertia_tensor() * axis) + mass * front_wheels[0].position.x * front_wheels[0].position.x
	apply_torque(-axis * side * inertia * acc)


## Bodenrichtung unter den Hinterrädern
func _ground_normal() -> Vector3:
	for w in rear_wheels:
		if w.is_in_contact():
			return w.get_contact_normal()
	return Vector3.UP


func _along_ground(v: Vector3) -> Vector3:
	return v.slide(_ground_normal()).normalized()


## Lenken mit den Vorderrädern in der Luft: Dort, wo die Vorderachse wäre, wirkt dieselbe Seitenkraft,
## die eingeschlagene Reifen am Boden hätten. So fährt jedes Fahrzeug im Wheelie die gleiche Kurve.
func _steer_front_up(delta: float) -> void:
	var n := _ground_normal()
	var side := _along_ground(global_basis.x).rotated(n, _steer)
	var axle := (front_wheels[0].position + front_wheels[1].position) * 0.5 - center_of_mass
	# Auf Höhe des Schwerpunkts, damit die Kraft das Fahrzeug nicht zur Seite kippt
	var arm := (global_basis * axle).slide(n)
	var slide := (linear_velocity + angular_velocity.cross(arm)).dot(side)
	var turn := arm.cross(side)
	var eff_mass := 1.0 / (1.0 / mass + turn.dot(get_inverse_inertia_tensor() * turn))
	var grip := front_wheels[0].wheel_friction_slip * mass * 9.81 * 0.5
	var force := side * clampf(-slide * eff_mass * 0.3 / delta, -grip, grip)
	apply_central_force(force)
	apply_torque(arm.cross(force))


## Motorrad: Wer kräftig beschleunigt, hebt das Vorderrad. Je stärker der Motor, desto höher und länger.
## Bei höherem Tempo, ohne Gas oder beim Bremsen kommt es sanft wieder herunter.
func _update_wheelie(delta: float, drive: float, gas: float, braking: bool) -> void:
	var want := 0.0
	if gas > WHEELIE_GAS and not braking and not reverse_mode and not exploded:
		var push := drive / mass
		var hold := 1.0 - smoothstep(0.3, 0.5, speed_kmh / top_speed_kmh)
		if nitro_left > 0.0:
			push += NITRO_ACCEL
			hold = 1.0
		if push > WHEELIE_PUSH_MIN:
			want = remap(clampf(push, WHEELIE_PUSH_MIN, WHEELIE_PUSH_MAX), WHEELIE_PUSH_MIN, WHEELIE_PUSH_MAX,
				WHEELIE_LOW, WHEELIE_HIGH) * hold
	_wheelie = move_toward(_wheelie, want, delta * (0.9 if want > _wheelie else 0.6))
	if _wheelie < 0.01 or not rear_wheels.any(func(w): return w.is_in_contact()):
		return
	var n := _ground_normal()
	var f := _along_ground(global_basis.z)
	var up_axis := -global_basis.x            # Drehung um diese Achse hebt die Nase
	var angle := asin(clampf(global_basis.z.dot(n), -1.0, 1.0))
	# Gedreht wird um den Aufstandspunkt des Hinterrads
	var rear := (rear_wheels[0].position + rear_wheels[1].position) * 0.5
	var arm := global_basis * (center_of_mass - rear)
	var lever := maxf(arm.dot(f), 0.0)
	var height := arm.dot(n) + rear_wheels[0].wheel_radius
	var inertia := 1.0 / up_axis.dot(get_inverse_inertia_tensor() * up_axis) + mass * arm.length_squared()
	var down := mass * 9.81 + linear_velocity.length_squared() * 1.2 * _ms
	var acc := (_wheelie - angle) * 45.0 - angular_velocity.dot(up_axis) * 12.0
	apply_torque(up_axis * (inertia * acc + down * lever - drive * height))


## Schräglage, Lenker, drehende Räder und Federweg des sichtbaren Motorrads
func _update_bike_look(delta: float) -> void:
	var v := linear_velocity.dot(global_basis.z)
	var tilt := 0.0 if is_hover else KICKSTAND
	if driver != null or absf(v) > 1.0:
		tilt = clampf(atan(v * angular_velocity.y / 9.81), -0.85, 0.85)
	_lean.rotation.z = lerp_angle(_lean.rotation.z, -tilt, 1.0 - exp(-delta * 7.0))
	_steer_node.basis = _steer_rest * Basis(Vector3.UP, _steer * 0.9)
	for e in _bike_wheels:
		e[2] = e[2] * Basis(Vector3.RIGHT, v * delta / float(e[1]))
		(e[0] as Node3D).basis = (e[2] as Basis).orthonormalized()
	if freeze:
		return
	var yf: float = (front_wheels[0].position.y + front_wheels[1].position.y) * 0.5 - front_wheels[0].wheel_radius
	var yr: float = (rear_wheels[0].position.y + rear_wheels[1].position.y) * 0.5 - rear_wheels[0].wheel_radius
	var bob := 0.035 * sin(Time.get_ticks_msec() * 0.0022) if is_hover else 0.0
	_lean.position.y = lerpf(_lean.position.y, (yf + yr) * 0.5 + bob, 1.0 - exp(-delta * (8.0 if is_hover else 25.0)))
	_lean.rotation.x = -atan((yf - yr) / 1.45)


func _build_wheels() -> void:
	if is_bike:
		_build_bike_wheels()
		return
	var sc := _scale
	var radius := 0.3 * sc
	var real := CarModel.is_real(_model)
	var rest := 0.16
	# Jeeps und Pickups höherer Stufe: größere, breitere Geländereifen
	var tire: float = _style.get("tire", 1.0) if real else 1.0
	for node in _model.get_children():
		if not String(node.name).begins_with("wheel"):
			continue
		var wn := node as Node3D
		var wbox := CarModel.aabb(wn)
		if real:
			radius = wbox.size.y * 0.5 * sc
		var mp: Vector3 = _model.transform * wn.position
		_wheel_spots.append([mp, radius, mp.z > 0.0])
		var extra_rest := (tire - 1.0) * radius * 0.5
		_tire_drop = extra_rest + (tire - 1.0) * radius
		var front: bool = mp.z > 0.0
		var w := VehicleWheel3D.new()
		# Physik-Rad etwas weiter außen als das sichtbare Rad: stabiler
		var px := signf(mp.x) * (maxf(absf(mp.x), _hw - 0.3) + float(monster.get("track", 0.0)))
		# Realistische Modelle: Aufhängung so, dass das Rad im Stand mittig im Radkasten sitzt
		# Höherlegung: längere Feder, das Rad hängt tiefer unter der Karosserie
		var mount_y := (mp.y + rest * 0.55) if real else (radius + rest)
		w.position = Vector3(px, mount_y, mp.z)
		w.wheel_radius = radius * tire
		w.wheel_rest_length = maxf(rest + _lift + extra_rest, 0.06)
		# Geländewagen haben von Haus aus mehr Federweg und weichere Federn
		var off_base := float(CarData.get_model(model_id).get("offroad", 0.0))
		w.suspension_travel = maxf(_susp.travel + 0.1 * off_base, float(monster.get("travel", 0.0)))
		w.suspension_stiffness = _susp.stiff * (1.0 - 0.15 * off_base)
		w.suspension_max_force = 30000.0 * maxf(mass / 1500.0, 1.0)
		w.damping_compression = _susp.comp
		w.damping_relaxation = _susp.rel
		w.wheel_roll_influence = _susp.roll
		w.use_as_steering = front
		w.use_as_traction = (not front) or CarData.get_model(model_id).drive == "Allrad"
		w.wheel_friction_slip = grip_front if front else grip_rear
		add_child(w)
		# Sichtbares Rad aus dem Modell an das Physik-Rad hängen
		var b := wn.basis
		_model.remove_child(wn)
		w.add_child(wn)
		var wide := tire + (tire - 1.0) * 0.8
		var out_x := signf(mp.x) * wbox.size.x * sc * (wide - 1.0) * 0.5
		wn.transform = Transform3D(b.scaled(Vector3(wide, tire, tire) * sc), Vector3(0.0 if not monster.is_empty() else mp.x - px + out_x, 0, 0))
		for cal in wn.get_children():
			if String(cal.name).begins_with("caliper"):
				(cal as Node3D).top_level = true
				_calipers.append([cal, w, wn])
		if front:
			front_wheels.append(w)
		else:
			rear_wheels.append(w)


## Höhe des Bodens im Auto: beim Monstertruck liegt er weit unter der Karosserie
func _ground_y() -> float:
	return 0.0 if monster.is_empty() else -show_lift()


## Monstertruck: Rahmen, Achsen und Dämpfer unter der hochgesetzten Karosserie, Überrollkäfig und
## Auspuffrohre auf der Ladefläche. Dazu eine zweite Kollisionsform auf Höhe der Räder, sonst würde
## er mit der hohen Karosserie über Autos und Mauern hinweggleiten.
func _build_monster() -> void:
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(1.0, 0.42, 0.05)
	accent.metallic = 0.3
	accent.roughness = 0.4
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.1, 0.1, 0.11)
	steel.metallic = 0.6
	steel.roughness = 0.45
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.75, 0.77, 0.8)
	chrome.metallic = 0.9
	chrome.roughness = 0.25
	var zf := front_wheels[0].position.z
	var zr := rear_wheels[0].position.z
	var frame_y := 0.22
	# Rahmen aus zwei Längsrohren mit Querstreben
	for sx in [1.0, -1.0]:
		_tube(Vector3(sx * 0.42, frame_y, zr - 0.5), Vector3(sx * 0.42, frame_y, zf + 0.5), 0.06, accent)
	for z in [zr - 0.4, (zf + zr) * 0.5, zf + 0.4]:
		_tube(Vector3(-0.42, frame_y, z), Vector3(0.42, frame_y, z), 0.05, accent)
	for pair in [front_wheels, rear_wheels]:
		var z: float = pair[0].position.z
		var mid := signf(z)
		var axle := Node3D.new()
		add_child(axle)
		var half: float = absf(pair[0].position.x)
		_tube(Vector3(-half, 0, 0), Vector3(half, 0, 0), 0.085, steel, axle)
		var diff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		diff.mesh = sm
		diff.material_override = steel
		axle.add_child(diff)
		_axles.append([axle, pair[0], pair[1]])
		for sx in [1.0, -1.0]:
			# Zwei Dämpfer je Rad (Feder und Kolbenstange) und ein Längslenker
			for dz in [-0.16, 0.16]:
				var top := Vector3(sx * 0.5, 0.62, z + dz)
				var foot := Vector3(sx * (half - 0.32), 0.06, dz)
				_links.append([_tube(Vector3.ZERO, Vector3.UP, 0.028, chrome), top, axle, foot, 1.0])
				_links.append([_tube(Vector3.ZERO, Vector3.UP, 0.06, accent), top, axle, foot, 0.6])
			_links.append([_tube(Vector3.ZERO, Vector3.UP, 0.04, steel), Vector3(sx * 0.42, frame_y, z - mid * 1.0), axle, Vector3(sx * (half - 0.4), -0.05, 0), 1.0])
	# Grobe Stollen rundum auf den Reifen (zwei versetzte Reihen, ein Zeichenaufruf je Rad)
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.035, 0.035, 0.04)
	rubber.roughness = 0.95
	for w: VehicleWheel3D in front_wheels + rear_wheels:
		var tw := CarModel.aabb(w).size.x
		var lug := BoxMesh.new()
		lug.size = Vector3(tw * 0.44, 0.07, 0.1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = lug
		mm.instance_count = 40
		for k in 40:
			var sx := 1.0 if k % 2 == 0 else -1.0
			var turn := Basis(Vector3.RIGHT, TAU * k / 40.0)
			mm.set_instance_transform(k, Transform3D(turn * Basis(Vector3.UP, sx * 0.35), turn * Vector3(sx * tw * 0.22, w.wheel_radius - 0.025, 0)))
		var lugs := MultiMeshInstance3D.new()
		lugs.multimesh = mm
		lugs.material_override = rubber
		w.add_child(lugs)
	# Auspuffrohre links und rechts hinter dem Fahrerhaus
	var bed_z: float = (_model.transform * Vector3(0, 0, float(_bed.cut))).z - 0.42
	for sx in [1.0, -1.0]:
		var at := Vector3(sx * (_hw - 0.3), 0.75, bed_z)
		_tube(at, at + Vector3(0, _height - 0.45, 0), 0.055, chrome)
		_tube(at + Vector3(0, _height - 0.46, 0), at + Vector3(0, _height - 0.28, -0.14), 0.055, chrome)
	_update_monster()

	# Kollision: Kasten von knapp über dem Boden bis zur Karosserie, so breit wie die Räder
	var y0 := _ground_y() + 0.42
	var y1 := 0.4
	var hw: float = absf(front_wheels[0].position.x) + 0.2
	var pts := PackedVector3Array()
	for x in [-hw, hw]:
		for sz in [-1.0, 1.0]:
			pts.append(Vector3(x, y1, sz * _hl))
			pts.append(Vector3(x, y0 + 0.4, sz * _hl))
			pts.append(Vector3(x, y0, sz * (_hl - 0.8)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)


## Rundes Rohr von a nach b
func _tube(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 1.0
	cy.radial_segments = 12
	cy.rings = 1
	mi.mesh = cy
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	_stretch(mi, a, b)
	return mi


## Rohr (Höhe 1) so legen und strecken, dass es von a nach b reicht
static func _stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var up := d.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, d, side.cross(up)), (a + b) * 0.5)


## Achsen und Dämpfer folgen den Rädern beim Ein- und Ausfedern
func _update_monster() -> void:
	for e in _axles:
		var l: Vector3 = e[1].position
		var r: Vector3 = e[2].position
		if l.x < r.x:
			var t := l
			l = r
			r = t
		(e[0] as Node3D).transform = Transform3D(Basis(Vector3.BACK, atan2(l.y - r.y, l.x - r.x)), (l + r) * 0.5)
	for e in _links:
		var top: Vector3 = e[1]
		var foot: Vector3 = (e[2] as Node3D).transform * (e[3] as Vector3)
		_stretch(e[0], top, top.lerp(foot, e[4]))


## In der Luft richtet sich der Monstertruck sanft auf und landet auf allen vier Rädern
func _level_in_air() -> void:
	for w in front_wheels + rear_wheels:
		if w.is_in_contact():
			return
	var f := global_basis.z
	var r := global_basis.x
	var err := global_basis.y.cross(Vector3.UP)
	var acc := f * (err.dot(f) * 10.0 - angular_velocity.dot(f) * 4.0) + r * (err.dot(r) * 6.0 - angular_velocity.dot(r) * 3.0)
	apply_torque(get_inverse_inertia_tensor().inverse() * acc)


## Reifenqualm an den Hinterrädern beim Driften und Durchdrehen
func _build_smoke() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = _soft_puff()
	mat.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	quad.material = mat
	# Viele kleine, sehr durchsichtige Wölkchen, die beim Aufsteigen wachsen und sich verlieren:
	# zusammen ergeben sie eine weiche Wolke statt einzelner Kugeln
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.08, Color(1, 1, 1, 0.22))
	ramp.add_point(0.45, Color(1, 1, 1, 0.12))
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.4, 1.6))
	grow.add_point(Vector2(1, 3.2))
	for w in rear_wheels:
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.amount = 70
		p.lifetime = 1.6
		p.randomness = 0.4
		p.emitting = false
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.12, 0.04, 0.18)
		# nach hinten und leicht zur Seite aus dem Radkasten
		p.direction = Vector3(signf(w.position.x) * 0.35, 0.5, -1.0)
		p.spread = 25.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.6
		p.gravity = Vector3(0, 0.35, 0)
		p.damping_min = 1.2
		p.damping_max = 2.2
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -30.0
		p.angular_velocity_max = 30.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.3
		p.scale_amount_curve = grow
		p.color_ramp = ramp
		p.color = Color(0.92, 0.91, 0.9)
		p.position = Vector3(w.position.x, 0.12 + _ground_y(), w.position.z - 0.15)
		add_child(p)
		_smoke.append(p)


static var _soft_tex: GradientTexture2D

## Sehr weicher Rauchpunkt (ohne sichtbaren Rand)
static func _soft_puff() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		g.add_point(0.7, Color(1, 1, 1, 0.12))
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(1.0, 0.5)
		_soft_tex.width = 64
		_soft_tex.height = 64
	return _soft_tex


## Wie stark die Reifen gerade quietschen (0..1): Rutschen, Handbremse oder Durchdrehen
func skid_level() -> float:
	if is_hover or rear_wheels.is_empty() or not rear_wheels[0].is_in_contact():
		return 0.0
	var spd := linear_velocity.length()
	if spd < 4.0:
		return 0.7 if _last_gas_input > 0.9 and absf(speed_kmh) < 12.0 and engine_force_max > 9000.0 else 0.0
	var side := absf(linear_velocity.dot(global_basis.x))
	return clampf(maxf((side - 2.5) / 5.0, 0.6 if _handbrake_now and controls_enabled else 0.0), 0.0, 1.0)


func _update_smoke() -> void:
	if _smoke.is_empty():
		return
	if is_hover:
		# Kein Reifenqualm, aber über dem Wasser eine Gischt
		for p in _smoke:
			p.emitting = over_water() and linear_velocity.length() > 5.0
			p.color = Color(0.9, 0.97, 1.0)
		return
	var side := absf(linear_velocity.dot(global_basis.x))
	var spd := linear_velocity.length()
	var on_ground := rear_wheels.size() > 0 and rear_wheels[0].is_in_contact()
	var drifting := on_ground and spd > 4.0 and side > 3.5
	var burnout := on_ground and _last_gas_input > 0.9 and absf(speed_kmh) < 12.0 and engine_force_max > 9000.0
	# Im Sand Staub (sandfarben), auf Asphalt heller Reifenqualm
	var tint := Color(0.82, 0.72, 0.56) if off_road else Color(0.92, 0.91, 0.9)
	for p in _smoke:
		p.emitting = drifting or burnout
		p.color = tint


## Schwebt gerade dicht über einem See oder Fluss (nicht auf einer Brücke)
func over_water() -> bool:
	return Terrain.depth_at(global_position) > 0.0


# ---------------------------------------------------------------- Fahren

func _physics_process(delta: float) -> void:
	var fwd := global_basis.z
	# Im Wheelie zeigt die Nase nach oben: Tempo und Richtung trotzdem entlang des Bodens messen
	var front_up := _front_up()
	if front_up:
		fwd = _along_ground(fwd)
	var v_fwd := linear_velocity.dot(fwd)     # m/s, vorwärts positiv
	var speed := linear_velocity.length()
	speed_kmh = v_fwd * 3.6

	var gas := ai_gas
	var brake_in := ai_brake
	var handbrake := ai_handbrake
	var steer_in := ai_steer
	if is_player and controls_enabled:
		gas = maxf(Input.get_action_strength("gas"), touch_gas)
		brake_in = maxf(Input.get_action_strength("brake"), touch_brake)
		handbrake = Input.is_action_pressed("handbrake")
		steer_in = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		steer_in = clampf(steer_in + touch_steer, -1.0, 1.0)
	elif is_player:
		gas = 0.0
		brake_in = 0.0
		handbrake = true      # Im Menü oder beim Countdown: Auto steht fest
		steer_in = 0.0
	_last_gas_input = gas
	_handbrake_now = handbrake

	if is_player and not controls_enabled:
		reverse_mode = false
		_stop_hold_time = 0.0
	else:
		_update_reverse_logic(gas, brake_in, absf(v_fwd))
	engine_load = brake_in if reverse_mode else gas

	# --- Antrieb und Bremse ---
	var drive := 0.0
	var braking := 0.0
	if not reverse_mode:
		var top := top_speed_kmh / 3.6
		var falloff := clampf(1.0 - pow(maxf(v_fwd, 0.0) / top, 3.0), 0.0, 1.0)
		drive = gas * engine_force_max * falloff * (1.0 - 0.3 * damage / 100.0)
		# Im Sand graben sich die Räder von Straßenautos ein
		if off_road:
			drive *= lerpf(0.6, 1.0, offroad_skill)
		braking = brake_in * brake_force
	else:
		var rtop := reverse_top_kmh / 3.6
		var rfall := clampf(1.0 - maxf(-v_fwd, 0.0) / rtop, 0.0, 1.0)
		drive = -brake_in * reverse_force_max * rfall
		braking = gas * brake_force

	if is_player and _update_loop(delta, gas):
		engine_load = gas
		for w in front_wheels + rear_wheels:
			w.engine_force = 0.0
			w.brake = 0.0
		_steer = move_toward(_steer, 0.0, steer_speed * delta)
		steering = _steer
		_update_gearbox(speed_kmh / 3.6, gas, 0.0)
		_prev_vel = linear_velocity
		return

	_update_nitro(delta, v_fwd, brake_in > 0.1 or handbrake)

	# Rollwiderstand, damit das Auto ohne Gas ausrollt
	if gas < 0.05 and brake_in < 0.05 and speed < 2.0:
		braking = maxf(braking, 4.0 * _ms)

	var awd := front_wheels.size() > 0 and front_wheels[0].use_as_traction
	for w in front_wheels:
		w.engine_force = drive * 0.2 if awd else 0.0
	# Auf Sand haften normale Autos schlechter, Geländewagen kaum
	var surf := lerpf(0.72, 1.0, offroad_skill) if off_road else 1.0
	for w in rear_wheels:
		w.engine_force = drive * (0.3 if awd else 0.5)
		w.brake = handbrake_force if handbrake else braking
		w.wheel_friction_slip = lerpf(w.wheel_friction_slip, (grip_rear_handbrake if handbrake else grip_rear) * surf, 1.0 - exp(-delta * 10.0))
	for w in front_wheels:
		w.wheel_friction_slip = grip_front * surf
	for w in front_wheels:
		w.brake = handbrake_force if ((is_player and not controls_enabled) or (not is_player and handbrake)) else braking

	# --- Lenkung: bei hohem Tempo weniger Einschlag ---
	var t := clampf(absf(v_fwd) / (top_speed_kmh / 3.6), 0.0, 1.0)
	var steer_max := lerpf(steer_max_slow, steer_max_fast, sqrt(t))
	if _on_ramp():
		steer_max *= RAMP_STEER
	var target := steer_in * steer_max
	var rate := steer_speed * (1.8 if absf(target) < absf(_steer) else 1.0)
	if is_player:
		rate *= GameSettings.steer_sens
	_steer = move_toward(_steer, target, rate * delta)
	steering = _steer
	if front_up:
		_steer_front_up(delta)

	# --- Luftwiderstand und Sand ---
	var drag := -linear_velocity * speed * air_drag
	off_road = not is_hover and roads != null and not roads.is_on_road(global_position)
	if off_road and speed > 0.5:
		# Geländewagen pflügen durch den Sand, Sportwagen bleiben fast stecken
		drag += -linear_velocity.normalized() * offroad_drag * (1.0 - 0.9 * offroad_skill) * clampf(speed / 8.0, 0.3, 3.0)
	drag.y = 0.0
	apply_central_force(drag)

	# --- Abtrieb: mehr Halt bei hohem Tempo ---
	apply_central_force(-global_basis.y * speed * speed * downforce * _ms)

	# --- Stabilitätshilfe: sanft gegen Dreher, außer mit Handbremse ---
	# Nur mit beiden Achsen am Boden: Das Setzen der Drehung verwirft auch das Kippen aus diesem Schritt,
	# sonst bliebe das Fahrzeug auf den Vorder- oder Hinterrädern stehen und führe so weiter.
	if stability_assist > 0.0 and not handbrake and speed > 8.0 and _both_axles_down():
		var flat_vel := Vector3(linear_velocity.x, 0, linear_velocity.z).normalized()
		var slip := absf(Vector3(fwd.x, 0, fwd.z).signed_angle_to(flat_vel, Vector3.UP))
		if slip > deg_to_rad(12.0) and slip < deg_to_rad(120.0):
			angular_velocity.y *= 1.0 - clampf(stability_assist * delta, 0.0, 0.5)

	_fall_from_nose()
	if not is_bike:
		_limit_roll()
	if _update_flip(delta, gas, brake_in):
		pass
	elif is_bike:
		if not is_hover:
			_update_wheelie(delta, drive, gas, brake_in > 0.1 or handbrake)
		_balance()
		_hold_line(delta, handbrake)
	elif not monster.is_empty():
		_level_in_air()
		_hold_line(delta, handbrake)
	_update_gearbox(v_fwd, gas, brake_in)
	_check_upside_down(delta)
	_prev_vel = linear_velocity


# ---------------------------------------------------------------- Saltos und Looping

func can_flip() -> bool:
	return is_player and (is_bike or not monster.is_empty())


## Richtung für Kamera und Karten: beim Salto und im Looping die Fahrtrichtung, nicht die drehende Nase
func heading() -> Vector3:
	if not _loop.is_empty():
		return _loop.track.global_basis.x * _loop.face
	if _flip != 0 or _crashed:
		return _flip_dir
	if can_flip():
		# Aus der Querachse: stimmt auch, wenn die Nase steil nach oben oder über Kopf zeigt
		var dir := global_basis.x.cross(Vector3.UP)
		if dir.length() > 0.5:
			return dir
	return global_basis.z


## Dasselbe für alles, was der Spieler steuern kann (Auto, Boot, Figur)
static func heading_of(n: Node3D) -> Vector3:
	return n.heading() if n is Car else n.global_basis.z


func in_loop() -> bool:
	return not _loop.is_empty()


func in_flip() -> bool:
	return _flip != 0


func _any_wheel_down() -> bool:
	return (front_wheels + rear_wheels).any(func(w): return w.is_in_contact())


func _nose_angle(dir: Vector3) -> float:
	return atan2(global_basis.z.y, global_basis.z.dot(dir))


## In der Luft: Gas halten dreht rückwärts, Bremse halten vorwärts, das andere Pedal bremst die Drehung.
## Der Fahrer muss selbst rechtzeitig loslassen: Wer schräg oder auf dem Dach aufkommt, stürzt.
## Rückgabe: true, solange Salto oder Sturz die Lage bestimmen.
func _update_flip(delta: float, gas: float, brake_in: float) -> bool:
	if not can_flip():
		return false
	if _crashed:
		_lie_on_ground(delta)
		return _crashed
	if exploded or _any_wheel_down():
		_land_flip()
		return _crashed
	if _flip != 0 and global_basis.y.y < CRASH_TILT and get_contact_count() > 0:
		_crash()
		return true
	_air_time += delta
	var want := 0
	if gas > 0.5 and brake_in < 0.3:
		want = 1
	elif brake_in > 0.5:
		want = -1
	if want == 0 and _flip == 0:
		return false
	if _flip == 0:
		_land_time -= delta
		_land_check -= delta
		if _land_check <= 0.0:
			_land_check = 0.1
			_predict_landing()
		var flat := Vector3(global_basis.z.x, 0, global_basis.z.z)
		if _air_time < FLIP_DELAY or flat.length() < 0.2 or global_basis.y.y < 0.1 or linear_velocity.length() < 4.0 \
				or _land_time < FLIP_MIN_TIME:
			return false
		_flip = want
		_flip_dir = flat.normalized()
		_flip_angle = _nose_angle(_flip_dir)
		_wheelie = 0.0
	_flip_angle += wrapf(_nose_angle(_flip_dir) - _flip_angle, -PI, PI)
	# Drehung um die Querachse (positiv = rückwärts), ohne dabei zu rollen oder zu gieren
	var side := Vector3.UP.cross(_flip_dir)
	var spin := -angular_velocity.dot(side)
	var push := 0.0
	if want != 0:
		var top := FLIP_SPIN if is_bike else FLIP_SPIN_MONSTER
		push = clampf((top * want - spin) * 14.0, -FLIP_PUSH, FLIP_PUSH)
	else:
		push = -spin * FLIP_FADE
		var tilt := wrapf(_flip_angle, -PI, PI)
		if absf(tilt) < FLIP_LEVEL:
			push -= tilt * 6.0 + spin * 1.5
	var err := global_basis.x.cross(side)
	var off := angular_velocity - side * angular_velocity.dot(side)
	apply_torque(get_inverse_inertia_tensor().inverse() * (err * 60.0 - off * 14.0 - side * push))
	speed_kmh = linear_velocity.dot(_flip_dir) * 3.6
	return true


## Wieder am Boden: volle Drehungen zählen nur, wenn die Räder unten sind
func _land_flip() -> void:
	if _flip != 0 and not exploded:
		if global_basis.y.dot(_contact_normal()) < CRASH_TILT:
			_crash()
			return
		var turns := roundi(_flip_angle / TAU)
		if turns != 0:
			flipped.emit(absi(turns), turns > 0)
	_flip = 0
	_air_time = 0.0
	_land_check = 0.0


## Verpatzter Salto: Das Fahrzeug fällt um und rutscht, niemand balanciert es aus
func _crash() -> void:
	_crashed = true
	_crash_rest = 0.0
	_crash_time = 0.0
	_crash_rolling = 0.0
	_flip = 0
	_air_time = 0.0
	_land_check = 0.0
	if physics_material_override:
		physics_material_override.friction = 0.6


## Liegt es nach dem Rutschen eine Weile still, stellt der Fahrer es wieder auf
func _lie_on_ground(delta: float) -> void:
	speed_kmh = 0.0
	_crash_time += delta
	# Zurück auf die Räder gerollt: weiterfahren
	_crash_rolling = _crash_rolling + delta if global_basis.y.y > 0.8 and _any_wheel_down() else 0.0
	if linear_velocity.length() < 3.0:
		_crash_rest += delta
	if _crash_rest < CRASH_REST and _crash_rolling < 0.4 and _crash_time < CRASH_MAX and not exploded:
		return
	if not exploded and global_basis.y.y < 0.8:
		_stand_up()
	_end_crash()


## An derselben Stelle auf die Räder stellen, passend zur Neigung des Bodens
func _stand_up() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 5.0, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.8:
		reset_to_track()
		return
	place_at(hit.position, _flip_dir)


func _end_crash() -> void:
	_crashed = false
	if physics_material_override:
		physics_material_override.friction = BIKE_FRICTION


func has_crashed() -> bool:
	return _crashed


func _contact_normal() -> Vector3:
	for w in front_wheels + rear_wheels:
		if w.is_in_contact():
			return w.get_contact_normal()
	return Vector3.UP


## Flugbahn bis zum Boden verfolgen: Zeit bis zur Landung
func _predict_landing() -> void:
	const STEP := 0.12
	var g := Vector3.DOWN * (9.81 + 0.5 * linear_velocity.length_squared() * 1.2 * _ms / mass)
	var space := get_world_3d().direct_space_state
	var a := global_position
	var v := linear_velocity
	var q := PhysicsRayQueryParameters3D.create(a, a, collision_mask, [get_rid()])
	for k in 60:
		var b := a + v * STEP + g * STEP * STEP * 0.5
		v += g * STEP
		q.from = a
		q.to = b + Vector3.DOWN * 0.5
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			_land_time = STEP * (k + clampf(a.distance_to(hit.position) / maxf(a.distance_to(b), 0.1), 0.0, 1.0))
			return
		a = b
	_land_time = STEP * 60


## Im Looping führt die Bahn das Auto. Rückgabe: true, solange es drin ist.
func _update_loop(delta: float, gas: float) -> bool:
	if _loop_left and _loop_left.is_clear_of(self):
		_loop_left.release(self)
		_loop_left = null
	if _loop.is_empty():
		if exploded or freeze or _flip != 0 or _crashed:
			return false
		for l in LoopTrack.all:
			_loop = l.enter(self, delta)
			if not _loop.is_empty():
				_loop_left = null
				_wheelie = 0.0
				gravity_scale = 0.0
				break
		if _loop.is_empty():
			return false
	var track: LoopTrack = _loop.track
	var result := track.guide(self, _loop, gas, delta) if not exploded else "fall"
	speed_kmh = _loop.v * 3.6
	if result != "":
		_leave_loop()
		if result == "done":
			looped.emit()
	return true


func _leave_loop() -> void:
	if _loop.is_empty():
		return
	_loop_left = _loop.track
	_loop = {}
	gravity_scale = 1.0


## Nitro zünden. false, wenn es gerade nicht geht (läuft schon, steht fest).
func use_nitro() -> bool:
	if nitro_left > 0.0 or not is_player or not controls_enabled or exploded or freeze:
		return false
	nitro_left = NITRO_TIME
	reverse_mode = false
	return true


## Schub nach vorn, auch beim Springen in der Luft. Bremsen unterbricht den Schub, die Zeit läuft weiter.
func _update_nitro(delta: float, v_fwd: float, braking: bool) -> void:
	if nitro_left <= 0.0:
		return
	nitro_left = maxf(nitro_left - delta, 0.0)
	if not is_player or not controls_enabled or exploded:
		nitro_left = 0.0
	var push := nitro_left > 0.0 and not braking and not reverse_mode
	if push:
		var top := top_speed_kmh / 3.6 * NITRO_TOP
		var falloff := clampf(1.0 - pow(maxf(v_fwd, 0.0) / top, 3.0), 0.0, 1.0)
		apply_central_force(global_basis.z * mass * NITRO_ACCEL * falloff)
	if push and _nitro_fx.is_empty():
		_build_nitro_fx()
	for p in _nitro_fx:
		p.emitting = push


## Blaue Flammen am Heck (erst beim ersten Zünden gebaut)
func _build_nitro_fx() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = _soft_puff()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	quad.material = mat
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.35, 0.65, 1.0, 0.75))
	ramp.set_color(1, Color(0.3, 0.1, 1.0, 0.0))
	ramp.add_point(0.3, Color(0.1, 0.4, 1.0, 0.7))
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(1, 0.25))
	for side in ([0.0] if is_bike else [-1.0, 1.0]):
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.amount = 28
		p.lifetime = 0.22
		p.local_coords = true      # Flamme bleibt auch bei hohem Tempo am Auspuff
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.direction = Vector3(0, 0.05, -1)
		p.spread = 5.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 5.0
		p.initial_velocity_max = 8.0
		p.scale_amount_curve = shrink
		p.color_ramp = ramp
		p.position = Vector3(side * _hw * 0.55, 0.38, -_hl - 0.05)
		p.emitting = false
		add_child(p)
		_nitro_fx.append(p)


const RAM_SPEED := 4.0       ## m/s auf das andere Auto zu, darunter ist es nur ein Rempler


## Zusammenstoß: Schaden je nach Aufprallstärke
func _on_hit(_body: Node) -> void:
	var impact := (_prev_vel - linear_velocity).length()
	# Angefahren hast du nur, wenn du selbst auf das andere Auto zugefahren bist
	if is_player and (_body is Car or _body is Traffic.TrafficCar):
		var to: Vector3 = (_body as Node3D).global_position - global_position
		to.y = 0.0
		var closing := _prev_vel.dot(to.normalized())
		if closing > RAM_SPEED:
			rammed.emit(_body, closing * 3.6)
	# Verkehrsautos fliegen bei einem kräftigen Stoß weg
	if is_player and _body is Traffic.TrafficCar and _prev_vel.length() > 5.0:
		(_body as Traffic.TrafficCar).traffic.knock(_body, _prev_vel, Tuning.ram_factor(tune))
	# Geparkte Autos auch (sie stehen sonst fest wie eine Mauer)
	elif is_player and _body is Car and (_body as Car).freeze and not (_body as Car).is_player \
			and _prev_vel.length() > 5.0:
		(_body as Car).bounce(_prev_vel, Tuning.ram_factor(tune))
	# Monstertruck und Motorrad: Landung auf den Rädern stecken sie weg, nur Aufprall von vorn oder der Seite zählt
	if can_flip() and _body is StaticBody3D and global_basis.y.y > 0.5:
		# Stöße von unten (auch auf einer Schräge) und die Reibung beim Aufsetzen abziehen
		var dv := _prev_vel - linear_velocity
		var up := global_basis.y
		impact = maxf(dv.slide(up).length() - absf(dv.dot(up)), 0.0)
	if impact > 4.0:
		# Autos halten doppelt so viel aus wie früher (halber Schaden pro Aufprall)
		take_damage(minf((impact - 4.0) * 1.1, 17.5) * Tuning.damage_factor(tune) * float(monster.get("damage", 1.0)))


## Geparktes Auto wird angefahren: es wird beweglich und fliegt weg (wie ein Verkehrsauto).
## Es bleibt ein geparktes Auto, das man danach noch knacken kann.
func bounce(push: Vector3, strength := 1.0) -> void:
	freeze = false
	set_idle(true)
	brake = 6.0
	var fl := Vector3(push.x, 0, push.z)
	var pw := clampf(fl.length(), 4.0, 40.0) * strength
	linear_velocity = fl.normalized() * pw * 0.7 + Vector3.UP * clampf(pw * 0.18, 1.5, 6.0 * strength)
	angular_velocity = Vector3(randf_range(-1, 1), randf_range(-2.5, 2.5), randf_range(-1, 1)) * clampf(pw / 12.0, 0.3, 1.6 * strength)
	set_meta("bumped", Time.get_ticks_msec())
	take_damage(clampf(pw * 0.6, 3.0, 20.0))


func take_damage(add: float) -> void:
	damage = minf(damage + add, 100.0)
	_update_damage_look()
	damaged.emit(add)
	if damage >= 100.0 and not exploded:
		exploded = true
		explode.emit()


## Lack, den das Auto ohne Tarnung hat
func own_paint() -> Color:
	return CarData.get_model(model_id).color if paint_override.a == 0.0 else paint_override


## Tarnlack auftragen, Color(0, 0, 0, 0) bringt den eigenen Lack zurück
func set_disguise(col: Color) -> void:
	disguise = col
	_update_damage_look()


func _update_damage_look() -> void:
	var base := disguise if disguise.a > 0.0 else own_paint()
	if _paint == null:
		return
	_paint.set_shader_parameter("paint", base)
	var dmg := clampf(damage / 100.0, 0.0, 1.0)
	_paint.set_shader_parameter("dirt", dmg * 0.12)
	_paint.set_shader_parameter("damage", dmg)


func _update_reverse_logic(gas: float, brake_in: float, abs_speed: float) -> void:
	# Bremse einfach gedrückt halten: erst bremsen bis zum Stillstand,
	# nach kurzer Pause fährt das Auto von selbst rückwärts.
	var stopped := abs_speed < STOP_SPEED
	var dt := get_physics_process_delta_time()
	if not is_player and ai_handbrake:
		reverse_mode = false
		_stop_hold_time = 0.0
		return
	if not reverse_mode:
		if stopped and brake_in > 0.1 and gas < 0.1:
			_stop_hold_time += dt
			if _stop_hold_time >= REVERSE_DELAY:
				reverse_mode = true
				_stop_hold_time = 0.0
		else:
			_stop_hold_time = 0.0
	else:
		# Im Rückwärtsgang: Gas im Stillstand schaltet wieder auf Vorwärts
		if stopped and gas > 0.1:
			reverse_mode = false
			_stop_hold_time = 0.0


func _update_gearbox(v_fwd: float, gas: float, brake_in: float) -> void:
	# Einfache Automatik nur für die Anzeige (Gang und Drehzahl)
	if reverse_mode:
		gear = -1
		rpm = 900.0 + absf(v_fwd) / (reverse_top_kmh / 3.6) * 4500.0
	else:
		var kmh := maxf(v_fwd * 3.6, 0.0)
		var limits := [0.0, 45.0, 80.0, 115.0, 150.0, 185.0, 999.0]
		gear = 1
		for g in range(1, limits.size()):
			if kmh >= limits[g - 1] and kmh < limits[g]:
				gear = g
		var lo: float = limits[gear - 1]
		var hi: float = minf(limits[gear], top_speed_kmh)
		var frac := clampf((kmh - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)
		var base := 900.0 if gear == 1 else 3500.0
		rpm = lerpf(base, 7000.0, frac)
		if gas > 0.1 and kmh < 3.0:
			rpm = 2500.0
	var braking_now := (not reverse_mode and brake_in > 0.1) or (reverse_mode and gas > 0.1) or _handbrake_now
	show_brake_light(braking_now)


func show_brake_light(on: bool) -> void:
	brake_lit = on
	for m in _brake_lights:
		m.material_override = _mat_brake_on if on else _mat_brake_off
	if _real_brake:
		_real_brake.emission = Color(1, 0.04, 0.03) if on else Color(0.6, 0.02, 0.02)
		_real_brake.emission_energy_multiplier = 4.0 if on else 0.5


func _check_upside_down(delta: float) -> void:
	if global_basis.y.dot(Vector3.UP) < 0.3 and linear_velocity.length() < 3.0:
		_upside_down_time += delta
		if _upside_down_time > 2.5:
			_upside_down_time = 0.0
			reset_to_track()
	else:
		_upside_down_time = 0.0


## Bremssättel folgen Lenkung und Federung, aber nicht der Raddrehung
func _update_calipers() -> void:
	for e in _calipers:
		var w: VehicleWheel3D = e[1]
		var wn: Node3D = e[2]
		var d := global_basis * Basis(Vector3.UP, w.steering)
		(e[0] as Node3D).global_transform = Transform3D(d * wn.basis, w.global_position + d * wn.position)


func _process(delta: float) -> void:
	if is_player:
		_player_toggles()
	if _glow_id == "rainbow" and _glow:
		_set_glow_color(Rewards.glow_color("rainbow", Time.get_ticks_msec() / 1000.0))
	_update_smoke()
	_update_calipers()
	if is_bike:
		_update_bike_look(delta)
	elif not monster.is_empty():
		_update_monster()
	_blink_time += delta
	var on := fmod(_blink_time, 0.8) < 0.4
	var lit_l := on and (blinker == -1 or blinker == 2)
	var lit_r := on and (blinker == 1 or blinker == 2)
	for m in _blinker_l:
		_set_blink(m, lit_l)
	for m in _blinker_r:
		_set_blink(m, lit_r)
	if _police_red:
		var fast := fmod(_blink_time, 0.3) < 0.15
		_police_red.material_override = _mat_police_red if siren_on and fast else _mat_police_off
		_police_blue.material_override = _mat_police_blue if siren_on and not fast else _mat_police_off


func _set_blink(m: MeshInstance3D, lit: bool) -> void:
	if _real_lamps:
		m.visible = lit
	else:
		m.material_override = _mat_blink_on if lit else _mat_blink_off


func _player_toggles() -> void:
	if Input.is_action_just_pressed("blinker_left"):
		blinker = 0 if blinker == -1 else -1
	if Input.is_action_just_pressed("blinker_right"):
		blinker = 0 if blinker == 1 else 1
	if Input.is_action_just_pressed("hazard"):
		blinker = 0 if blinker == 2 else 2
	if Input.is_action_just_pressed("lights"):
		set_lights(not lights_on)
	horn = Input.is_action_pressed("horn")
	if Input.is_action_just_pressed("reset_car"):
		reset_to_track()


var driver: Node3D = null


## Fahrer ins Auto setzen (oder mit null-Farbe entfernen)
func set_driver(on: bool, shirt := Color(0.2, 0.3, 0.6), variant := -1) -> void:
	if driver and is_instance_valid(driver):
		driver.queue_free()
	driver = null
	if on and is_bike:
		driver = PersonModel.build_rider(CarModel.rider_pose(CarData.get_model(model_id).mesh), shirt, variant)
		_lean.add_child(driver)
	elif on:
		driver = PersonModel.build_driver(Vector3(_hw * 2.0, _height, _hl * 2.0), shirt, variant, CarModel.driver_seat(CarData.get_model(model_id).mesh))
		add_child(driver)


## Dachhöhe über dem Ursprung des Autos
func roof_height() -> float:
	return _height


## Kameraposition in der Ich-Perspektive: beim Auto über der Motorhaube vor der Windschutzscheibe,
## beim Motorrad auf Augenhöhe des Fahrers (legt sich mit in die Kurve)
func cockpit_xf() -> Transform3D:
	var turn := Basis(Vector3.UP, PI)
	if is_bike:
		return _lean.global_transform * Transform3D(turn, Vector3(0, 1.5, 0.05))
	return global_transform * Transform3D(turn, CarModel.hood_eye(CarData.get_model(model_id).mesh, _hl, _height))


func set_lights(on: bool) -> void:
	lights_on = on
	for s in _head_lights:
		s.visible = on
	apply_headlight_brightness()
	_update_kit_lamp()


## Helligkeit aus den Einstellungen: heller leuchtet auch weiter
func apply_headlight_brightness() -> void:
	var b := GameSettings.headlight
	for s in _head_lights:
		s.light_energy = HEADLIGHT_ENERGY * b
		s.spot_range = HEADLIGHT_RANGE * sqrt(b)


func _update_kit_lamp() -> void:
	if _kit_lamp:
		_kit_lamp.emission_energy_multiplier = 5.0 if lights_on else 0.3


## Stellt das Auto zurück auf die nächste Straße (im Rennen siehe reset_pose in main.gd).
func reset_to_track() -> void:
	if roads == null:
		return
	var s: Dictionary = roads.reset_pose(global_position)
	place_at(s.pos, s.dir)


func place_at(pos: Vector3, dir: Vector3) -> void:
	var basis := Basis.looking_at(-dir, Vector3.UP)  # Auto schaut in +Z
	global_transform = Transform3D(basis, pos + Vector3.UP * (0.6 if monster.is_empty() else show_lift() + 0.1))
	# Sofort an die Physik weitergeben. Sonst überschreibt sie die neue Lage wieder mit der
	# alten, wenn ein Fingertipp das Auto zwischen zwei Bildern umstellt (Rennen starten).
	force_update_transform()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reverse_mode = false
	_steer = 0.0
	_wheelie = 0.0
	_flip = 0
	_air_time = 0.0
	_end_crash()
	_leave_loop()
