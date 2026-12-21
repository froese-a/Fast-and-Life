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
@export var stability_assist := 2.5     ## "ESP": bremst Dreher sanft ab (0 = aus)
@export var offroad_drag := 900.0          ## Bremsender Sand neben der Straße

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
var _prev_vel := Vector3.ZERO
var _paint: ShaderMaterial
var _real_brake: StandardMaterial3D     ## Rücklichter beim realistischen Modell
var high_detail := false                ## volles Modell auch ohne Spieler (Autohaus, Garage)
var _model: Node3D
var fuel_capacity := 45.0
var fuel := 45.0                 ## Liter im Tank
var fuel_enabled := false        ## nur beim Spielerauto
signal fuel_empty
signal explode
var exploded := false
var _smoke: Array[CPUParticles3D] = []
var _last_gas_input := 0.0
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
var _mat_brake_on: StandardMaterial3D
var _mat_brake_off: StandardMaterial3D
var _upside_down_time := 0.0
var _hl := 2.2
var _hw := 0.93

## Wird vom Spiel gesetzt, z. B. von den Touch-Buttons (0..1).
var touch_gas := 0.0
var touch_brake := 0.0
## Während Countdown oder Menü: Spieler kann nicht fahren
var controls_enabled := true
var _handbrake_now := false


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
	# Tuning anwenden
	engine_force_max *= 1.0 + 0.12 * int(tune.get("power", 0))
	top_speed_kmh *= 1.0 + 0.05 * int(tune.get("speed", 0))
	fuel_capacity = Tuning.tank_capacity(tune)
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
	if tune.has("color"):
		paint_override = tune.color
	if is_player:
		contact_monitor = true
		max_contacts_reported = 4
		body_entered.connect(_on_hit)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.18, 0.05)
	angular_damp = 0.6
	continuous_cd = true
	_build_body()
	_build_wheels()
	_build_smoke()


# ---------------------------------------------------------------- Aufbau

func _build_body() -> void:
	var m := CarData.get_model(model_id)
	# 3D-Modell laden (Kenney Car Kit, CC0) und auf die Länge aus CarData bringen
	var scene: Node3D = load(CarModel.car_path(m.mesh, is_player or high_detail)).instantiate()
	var real := CarModel.is_real(scene)
	var box := CarModel.aabb(scene)
	var sc: float = m.size.z / box.size.z
	_scale = sc
	scene.scale = Vector3.ONE * sc
	scene.position = Vector3(-box.get_center().x * sc, 0, -box.get_center().z * sc)
	add_child(scene)
	_model = scene
	_hl = box.size.z * sc * 0.5
	_hw = box.size.x * sc * 0.5
	_height = box.size.y * sc

	# Lack: Grundfarbe des Modells wird durch die eigene Farbe ersetzt
	if real:
		_paint = CarModel.real_paint(scene, m.color)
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
	if real:
		# Blinker aus: unsichtbar (das Modell hat eigene Leuchten)
		_mat_blink_off = StandardMaterial3D.new()
		_mat_blink_off.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_blink_off.albedo_color = Color(0, 0, 0, 0)
	_mat_blink_on = StandardMaterial3D.new()
	_mat_blink_on.albedo_color = Color(1, 0.6, 0.1)
	_mat_blink_on.emission_enabled = true
	_mat_blink_on.emission = Color(1, 0.55, 0.05)
	_mat_blink_on.emission_energy_multiplier = 4.0

	# Links ist im Auto +X (das Auto fährt in Richtung +Z).
	var ly := 0.3 * sc + (_height - 0.3 * sc) * 0.3
	for side in [1, -1]:
		if not real:
			_add_box(Vector3(_hw * 0.32, 0.1, 0.03), Vector3(side * _hw * 0.55, ly, _hl + 0.005), head)
			_brake_lights.append(_add_box(Vector3(_hw * 0.32, 0.09, 0.03), Vector3(side * _hw * 0.55, ly + 0.04, -_hl - 0.005), _mat_brake_off))
		var bf := _add_box(Vector3(0.12, 0.07, 0.04), Vector3(side * _hw * 0.82, ly, _hl - 0.01), _mat_blink_off)
		var br := _add_box(Vector3(0.12, 0.07, 0.04), Vector3(side * _hw * 0.82, ly + 0.04, -_hl + 0.01), _mat_blink_off)
		if side == 1:
			_blinker_l.append_array([bf, br])
		else:
			_blinker_r.append_array([bf, br])
		var spot := SpotLight3D.new()
		spot.position = Vector3(side * _hw * 0.55, ly, _hl + 0.1)
		spot.rotation = Vector3(deg_to_rad(-8), PI, 0)
		spot.spot_range = 45.0
		spot.spot_angle = 28.0
		spot.light_energy = 6.0
		spot.light_color = Color(1, 0.97, 0.88)
		spot.visible = false
		add_child(spot)
		_head_lights.append(spot)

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
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var body_h := clampf(_height - 0.35 * sc, 0.6, 1.6)
	shape.size = Vector3(_hw * 2.0, body_h, _hl * 2.0)
	cs.shape = shape
	cs.position = Vector3(0, 0.3 * sc + body_h * 0.4, 0)
	add_child(cs)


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


func _build_wheels() -> void:
	var sc := _scale
	var radius := 0.3 * sc
	var real := CarModel.is_real(_model)
	var rest := 0.16
	for node in _model.get_children():
		if not String(node.name).begins_with("wheel"):
			continue
		var wn := node as Node3D
		if real:
			radius = CarModel.aabb(wn).size.y * 0.5 * sc
		var mp: Vector3 = _model.transform * wn.position
		var front: bool = mp.z > 0.0
		var w := VehicleWheel3D.new()
		# Physik-Rad etwas weiter außen als das sichtbare Rad: stabiler
		var px := signf(mp.x) * maxf(absf(mp.x), _hw - 0.3)
		# Realistische Modelle: Aufhängung so, dass das Rad im Stand mittig im Radkasten sitzt
		var mount_y := (mp.y + rest * 0.55) if real else (radius + rest)
		w.position = Vector3(px, mount_y, mp.z)
		w.wheel_radius = radius
		w.wheel_rest_length = rest
		w.suspension_travel = 0.18
		w.suspension_stiffness = 48.0
		w.suspension_max_force = 30000.0
		w.damping_compression = 3.2
		w.damping_relaxation = 4.2
		w.wheel_roll_influence = 0.04
		w.use_as_steering = front
		w.use_as_traction = (not front) or CarData.get_model(model_id).drive == "Allrad"
		w.wheel_friction_slip = grip_front if front else grip_rear
		add_child(w)
		# Sichtbares Rad aus dem Modell an das Physik-Rad hängen
		var b := wn.basis
		_model.remove_child(wn)
		w.add_child(wn)
		wn.transform = Transform3D(b.scaled(Vector3.ONE * sc), Vector3(mp.x - px, 0, 0))
		for cal in wn.get_children():
			if String(cal.name).begins_with("caliper"):
				(cal as Node3D).top_level = true
				_calipers.append([cal, w, wn])
		if front:
			front_wheels.append(w)
		else:
			rear_wheels.append(w)


## Reifenqualm an den Hinterrädern beim Driften und Durchdrehen
func _build_smoke() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = CarModel.puff_texture()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	quad.material = mat
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.9, 0.88, 0.85, 0.45))
	ramp.set_color(1, Color(0.9, 0.88, 0.85, 0.0))
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.6))
	grow.add_point(Vector2(1, 2.6))
	for w in rear_wheels:
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.amount = 24
		p.lifetime = 1.1
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 1, 0)
		p.spread = 35.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.6
		p.gravity = Vector3(0, 0.6, 0)
		p.damping_min = 0.5
		p.damping_max = 1.0
		p.scale_amount_curve = grow
		p.color_ramp = ramp
		p.position = Vector3(w.position.x, 0.25, w.position.z)
		add_child(p)
		_smoke.append(p)


func _update_smoke() -> void:
	if _smoke.is_empty():
		return
	var side := absf(linear_velocity.dot(global_basis.x))
	var spd := linear_velocity.length()
	var on_ground := rear_wheels.size() > 0 and rear_wheels[0].is_in_contact()
	var drifting := on_ground and spd > 4.0 and side > 3.5
	var burnout := on_ground and _last_gas_input > 0.9 and absf(speed_kmh) < 12.0 and engine_force_max > 9000.0
	for p in _smoke:
		p.emitting = drifting or burnout


# ---------------------------------------------------------------- Fahren

func _physics_process(delta: float) -> void:
	var fwd := global_basis.z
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

	# --- Antrieb und Bremse ---
	var drive := 0.0
	var braking := 0.0
	if not reverse_mode:
		var top := top_speed_kmh / 3.6
		var falloff := clampf(1.0 - pow(maxf(v_fwd, 0.0) / top, 3.0), 0.0, 1.0)
		drive = gas * engine_force_max * falloff * (1.0 - 0.3 * damage / 100.0)
		if fuel_enabled and fuel <= 0.0:
			drive = 0.0
		braking = brake_in * brake_force
	else:
		var rtop := reverse_top_kmh / 3.6
		var rfall := clampf(1.0 - maxf(-v_fwd, 0.0) / rtop, 0.0, 1.0)
		drive = -brake_in * reverse_force_max * rfall
		braking = gas * brake_force

	# Benzinverbrauch: je schneller und je mehr Gas, desto mehr
	if fuel_enabled and fuel > 0.0:
		var use := absf(v_fwd) * delta * 0.004 * (0.5 + 0.5 * gas) * sqrt(engine_force_max / 8000.0)
		fuel = maxf(fuel - use, 0.0)
		if fuel <= 0.0:
			fuel_empty.emit()

	# Rollwiderstand, damit das Auto ohne Gas ausrollt
	if gas < 0.05 and brake_in < 0.05 and speed < 2.0:
		braking = maxf(braking, 4.0)

	var awd := front_wheels.size() > 0 and front_wheels[0].use_as_traction
	for w in front_wheels:
		w.engine_force = drive * 0.2 if awd else 0.0
	for w in rear_wheels:
		w.engine_force = drive * (0.3 if awd else 0.5)
		w.brake = handbrake_force if handbrake else braking
		w.wheel_friction_slip = lerpf(w.wheel_friction_slip, grip_rear_handbrake if handbrake else grip_rear, 1.0 - exp(-delta * 10.0))
	for w in front_wheels:
		w.brake = handbrake_force if ((is_player and not controls_enabled) or (not is_player and handbrake)) else braking

	# --- Lenkung: bei hohem Tempo weniger Einschlag ---
	var t := clampf(absf(v_fwd) / (top_speed_kmh / 3.6), 0.0, 1.0)
	var steer_max := lerpf(steer_max_slow, steer_max_fast, sqrt(t))
	var target := steer_in * steer_max
	var rate := steer_speed * (1.8 if absf(target) < absf(_steer) else 1.0)
	if is_player:
		rate *= GameSettings.steer_sens
	_steer = move_toward(_steer, target, rate * delta)
	steering = _steer

	# --- Luftwiderstand und Sand ---
	var drag := -linear_velocity * speed * air_drag
	off_road = roads != null and not roads.is_on_road(global_position)
	if off_road and speed > 0.5:
		drag += -linear_velocity.normalized() * offroad_drag * clampf(speed / 10.0, 0.3, 1.0)
	drag.y = 0.0
	apply_central_force(drag)

	# --- Abtrieb: mehr Halt bei hohem Tempo ---
	apply_central_force(-global_basis.y * speed * speed * 1.2)

	# --- Stabilitätshilfe: sanft gegen Dreher, außer mit Handbremse ---
	if stability_assist > 0.0 and not handbrake and speed > 8.0:
		var flat_vel := Vector3(linear_velocity.x, 0, linear_velocity.z).normalized()
		var slip := absf(fwd.signed_angle_to(flat_vel, Vector3.UP))
		if slip > deg_to_rad(12.0) and slip < deg_to_rad(120.0):
			angular_velocity.y *= 1.0 - clampf(stability_assist * delta, 0.0, 0.5)

	_update_gearbox(v_fwd, gas, brake_in)
	_check_upside_down(delta)
	_prev_vel = linear_velocity


## Zusammenstoß: Schaden je nach Aufprallstärke
func _on_hit(_body: Node) -> void:
	var impact := (_prev_vel - linear_velocity).length()
	# Verkehrsautos fliegen bei einem kräftigen Stoß weg
	if is_player and _body is Traffic.TrafficCar and _prev_vel.length() > 5.0:
		(_body as Traffic.TrafficCar).traffic.knock(_body, _prev_vel)
	if impact > 4.0:
		# Autos halten doppelt so viel aus wie früher (halber Schaden pro Aufprall)
		var add := minf((impact - 4.0) * 1.1, 17.5) * Tuning.damage_factor(tune)
		damage = minf(damage + add, 100.0)
		_update_damage_look()
		damaged.emit(add)
		if damage >= 100.0 and not exploded:
			exploded = true
			explode.emit()


func _update_damage_look() -> void:
	var base: Color = CarData.get_model(model_id).color if paint_override.a == 0.0 else paint_override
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
	for m in _brake_lights:
		m.material_override = _mat_brake_on if braking_now else _mat_brake_off
	if _real_brake:
		_real_brake.emission = Color(1, 0.04, 0.03) if braking_now else Color(0.6, 0.02, 0.02)
		_real_brake.emission_energy_multiplier = 4.0 if braking_now else 0.5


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
	_update_smoke()
	_update_calipers()
	_blink_time += delta
	var on := fmod(_blink_time, 0.8) < 0.4
	for m in _blinker_l:
		m.material_override = _mat_blink_on if on and (blinker == -1 or blinker == 2) else _mat_blink_off
	for m in _blinker_r:
		m.material_override = _mat_blink_on if on and (blinker == 1 or blinker == 2) else _mat_blink_off
	if _police_red:
		var fast := fmod(_blink_time, 0.3) < 0.15
		_police_red.material_override = _mat_police_red if siren_on and fast else _mat_police_off
		_police_blue.material_override = _mat_police_blue if siren_on and not fast else _mat_police_off


func _player_toggles() -> void:
	if Input.is_action_just_pressed("blinker_left"):
		blinker = 0 if blinker == -1 else -1
	if Input.is_action_just_pressed("blinker_right"):
		blinker = 0 if blinker == 1 else 1
	if Input.is_action_just_pressed("hazard"):
		blinker = 0 if blinker == 2 else 2
	if Input.is_action_just_pressed("lights"):
		lights_on = not lights_on
		for s in _head_lights:
			s.visible = lights_on
	horn = Input.is_action_pressed("horn")
	if Input.is_action_just_pressed("reset_car"):
		reset_to_track()


var driver: Node3D = null


## Fahrer ins Auto setzen (oder mit null-Farbe entfernen)
func set_driver(on: bool, shirt := Color(0.2, 0.3, 0.6), variant := -1) -> void:
	if driver and is_instance_valid(driver):
		driver.queue_free()
	driver = null
	if on:
		driver = PersonModel.build_driver(Vector3(_hw * 2.0, _height, _hl * 2.0), shirt, variant, CarModel.driver_seat(CarData.get_model(model_id).mesh))
		add_child(driver)


func set_lights(on: bool) -> void:
	lights_on = on
	for s in _head_lights:
		s.visible = on


## Stellt das Auto zurück auf die nächste Straße.
func reset_to_track() -> void:
	if roads == null:
		return
	var s: Dictionary = roads.nearest_road_pose(global_position)
	place_at(s.pos, s.dir)


func place_at(pos: Vector3, dir: Vector3) -> void:
	var basis := Basis.looking_at(-dir, Vector3.UP)  # Auto schaut in +Z
	global_transform = Transform3D(basis, pos + Vector3.UP * 0.6)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reverse_mode = false
	_steer = 0.0
