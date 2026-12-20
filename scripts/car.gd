class_name Car
extends VehicleBody3D
## Das Auto des Spielers: "Sim-Arcade"-Fahrphysik.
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

var track: Track
var front_wheels: Array[VehicleWheel3D] = []
var rear_wheels: Array[VehicleWheel3D] = []

var reverse_mode := false
var off_road := false
var speed_kmh := 0.0          # vorwärts positiv, rückwärts negativ
var rpm := 900.0
var gear := 1
var lights_on := false
var blinker := 0              # -1 links, 1 rechts, 2 Warnblinker, 0 aus
var horn := false

# Zustand für "Bremse halten bis Stillstand, loslassen, nochmal drücken = Rückwärts"
var _brake_held_at_stop := false
var _released_at_stop := false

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

## Wird vom Spiel gesetzt, z. B. von den Touch-Buttons (0..1).
var touch_gas := 0.0
var touch_brake := 0.0


func _ready() -> void:
	mass = 1250.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.18, 0.05)
	angular_damp = 0.6
	continuous_cd = true
	_build_body()
	_build_wheels()


# ---------------------------------------------------------------- Aufbau

func _build_body() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.85, 0.06, 0.08)
	paint.metallic = 0.55
	paint.roughness = 0.22
	paint.clearcoat_enabled = true
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.06, 0.07)
	dark.roughness = 0.6
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.12, 0.18)
	glass.metallic = 0.8
	glass.roughness = 0.08

	# Karosserie (Sportcoupé der erfundenen Marke "Vortex")
	_add_box(Vector3(1.86, 0.5, 4.4), Vector3(0, 0.62, 0), paint)        # Unterteil
	_add_box(Vector3(1.8, 0.16, 1.4), Vector3(0, 0.93, 1.35), paint)     # Motorhaube
	_add_box(Vector3(1.55, 0.5, 2.0), Vector3(0, 1.1, -0.3), glass)      # Kabine
	_add_box(Vector3(1.5, 0.08, 1.7), Vector3(0, 1.38, -0.35), paint)    # Dach
	_add_box(Vector3(1.9, 0.18, 0.3), Vector3(0, 0.42, 2.18), dark)      # Frontschürze
	_add_box(Vector3(1.9, 0.22, 0.3), Vector3(0, 0.45, -2.18), dark)     # Heckschürze
	_add_box(Vector3(1.7, 0.06, 0.4), Vector3(0, 1.2, -2.0), dark)       # Spoiler
	for x in [-0.7, 0.7]:
		_add_box(Vector3(0.08, 0.3, 0.08), Vector3(x, 1.0, -2.0), dark)  # Spoilerhalter

	# Scheinwerfer, Rücklichter, Blinker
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

	# Links ist im Auto +X (das Auto fährt in Richtung +Z).
	for side in [1, -1]:
		_add_box(Vector3(0.45, 0.14, 0.05), Vector3(side * 0.62, 0.72, 2.21), head)
		_brake_lights.append(_add_box(Vector3(0.5, 0.12, 0.05), Vector3(side * 0.6, 0.76, -2.21), _mat_brake_off))
		var bf := _add_box(Vector3(0.16, 0.1, 0.05), Vector3(side * 0.86, 0.6, 2.2), _mat_blink_off)
		var br := _add_box(Vector3(0.16, 0.1, 0.05), Vector3(side * 0.86, 0.6, -2.2), _mat_blink_off)
		if side == 1:
			_blinker_l.append_array([bf, br])
		else:
			_blinker_r.append_array([bf, br])
		var spot := SpotLight3D.new()
		spot.position = Vector3(side * 0.62, 0.72, 2.3)
		spot.rotation = Vector3(deg_to_rad(-8), PI, 0)
		spot.spot_range = 45.0
		spot.spot_angle = 28.0
		spot.light_energy = 6.0
		spot.light_color = Color(1, 0.97, 0.88)
		spot.visible = false
		add_child(spot)
		_head_lights.append(spot)

	# Kollisionsform der Karosserie
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.86, 0.8, 4.4)
	cs.shape = shape
	cs.position = Vector3(0, 0.8, 0)
	add_child(cs)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _build_wheels() -> void:
	var tire := StandardMaterial3D.new()
	tire.albedo_color = Color(0.05, 0.05, 0.05)
	tire.roughness = 0.9
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color(0.75, 0.75, 0.78)
	rim.metallic = 0.9
	rim.roughness = 0.25
	for z in [1.38, -1.32]:
		for x in [0.82, -0.82]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(x, 0.5, z)
			w.wheel_radius = 0.35
			w.wheel_rest_length = 0.16
			w.suspension_travel = 0.18
			w.suspension_stiffness = 48.0
			w.suspension_max_force = 30000.0
			w.damping_compression = 3.2
			w.damping_relaxation = 4.2
			w.wheel_roll_influence = 0.04
			var front: bool = z > 0
			w.use_as_steering = front
			w.use_as_traction = not front   # Heckantrieb, gut zum Driften
			w.wheel_friction_slip = grip_front if front else grip_rear
			add_child(w)
			# Sichtbares Rad
			var tm := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.35
			cyl.bottom_radius = 0.35
			cyl.height = 0.26
			cyl.radial_segments = 20
			tm.mesh = cyl
			tm.material_override = tire
			tm.rotation.z = PI / 2
			w.add_child(tm)
			var rm := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.22
			rc.bottom_radius = 0.22
			rc.height = 0.27
			rc.radial_segments = 10
			rm.mesh = rc
			rm.material_override = rim
			rm.rotation.z = PI / 2
			w.add_child(rm)
			if front:
				front_wheels.append(w)
			else:
				rear_wheels.append(w)


# ---------------------------------------------------------------- Fahren

func _physics_process(delta: float) -> void:
	var fwd := global_basis.z
	var v_fwd := linear_velocity.dot(fwd)     # m/s, vorwärts positiv
	var speed := linear_velocity.length()
	speed_kmh = v_fwd * 3.6

	var gas := maxf(Input.get_action_strength("gas"), touch_gas)
	var brake_in := maxf(Input.get_action_strength("brake"), touch_brake)
	var handbrake := Input.is_action_pressed("handbrake")
	var steer_in := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")

	_update_reverse_logic(gas, brake_in, absf(v_fwd))

	# --- Antrieb und Bremse ---
	var drive := 0.0
	var braking := 0.0
	if not reverse_mode:
		var top := top_speed_kmh / 3.6
		var falloff := clampf(1.0 - pow(maxf(v_fwd, 0.0) / top, 3.0), 0.0, 1.0)
		drive = gas * engine_force_max * falloff
		braking = brake_in * brake_force
	else:
		var rtop := reverse_top_kmh / 3.6
		var rfall := clampf(1.0 - maxf(-v_fwd, 0.0) / rtop, 0.0, 1.0)
		drive = -brake_in * reverse_force_max * rfall
		braking = gas * brake_force

	# Rollwiderstand, damit das Auto ohne Gas ausrollt
	if gas < 0.05 and brake_in < 0.05 and speed < 2.0:
		braking = maxf(braking, 4.0)

	for w in rear_wheels:
		w.engine_force = drive * 0.5
		w.brake = handbrake_force if handbrake else braking
		w.wheel_friction_slip = lerpf(w.wheel_friction_slip, grip_rear_handbrake if handbrake else grip_rear, 1.0 - exp(-delta * 10.0))
	for w in front_wheels:
		w.brake = braking

	# --- Lenkung: bei hohem Tempo weniger Einschlag ---
	var t := clampf(absf(v_fwd) / (top_speed_kmh / 3.6), 0.0, 1.0)
	var steer_max := lerpf(steer_max_slow, steer_max_fast, sqrt(t))
	var target := steer_in * steer_max
	var rate := steer_speed * (1.8 if absf(target) < absf(_steer) else 1.0)
	_steer = move_toward(_steer, target, rate * delta)
	steering = _steer

	# --- Luftwiderstand und Sand ---
	var drag := -linear_velocity * speed * air_drag
	off_road = track != null and not track.is_on_road(global_position)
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


func _update_reverse_logic(gas: float, brake_in: float, abs_speed: float) -> void:
	var stopped := abs_speed < STOP_SPEED
	if not reverse_mode:
		if stopped and brake_in > 0.1:
			if _released_at_stop:
				# Zweites Drücken im Stillstand: Rückwärtsgang
				reverse_mode = true
				_released_at_stop = false
				_brake_held_at_stop = false
			else:
				_brake_held_at_stop = true
		elif stopped and brake_in <= 0.1 and _brake_held_at_stop:
			_released_at_stop = true
		elif not stopped:
			_brake_held_at_stop = false
			_released_at_stop = false
		if gas > 0.1:
			_brake_held_at_stop = false
			_released_at_stop = false
	else:
		# Im Rückwärtsgang: Gas im Stillstand schaltet wieder auf Vorwärts
		if stopped and gas > 0.1:
			reverse_mode = false
			_brake_held_at_stop = false
			_released_at_stop = false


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
	var braking_now := (not reverse_mode and brake_in > 0.1) or (reverse_mode and gas > 0.1) or Input.is_action_pressed("handbrake")
	for m in _brake_lights:
		m.material_override = _mat_brake_on if braking_now else _mat_brake_off


func _check_upside_down(delta: float) -> void:
	if global_basis.y.dot(Vector3.UP) < 0.3 and linear_velocity.length() < 3.0:
		_upside_down_time += delta
		if _upside_down_time > 2.5:
			_upside_down_time = 0.0
			reset_to_track()
	else:
		_upside_down_time = 0.0


func _process(delta: float) -> void:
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
	_blink_time += delta
	var on := fmod(_blink_time, 0.8) < 0.4
	for m in _blinker_l:
		m.material_override = _mat_blink_on if on and (blinker == -1 or blinker == 2) else _mat_blink_off
	for m in _blinker_r:
		m.material_override = _mat_blink_on if on and (blinker == 1 or blinker == 2) else _mat_blink_off


## Stellt das Auto zurück auf die Straße, an die nächste Stelle der Strecke.
func reset_to_track() -> void:
	if track == null:
		return
	var s := track.sample(track.offset_of(global_position))
	place_at(s.pos, s.dir)


func place_at(pos: Vector3, dir: Vector3) -> void:
	var basis := Basis.looking_at(-dir, Vector3.UP)  # Auto schaut in +Z
	global_transform = Transform3D(basis, pos + Vector3.UP * 0.6)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reverse_mode = false
	_steer = 0.0
