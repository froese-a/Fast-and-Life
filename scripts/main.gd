extends Node3D
## Phase 1: Probefahrt auf der Teststrecke in der Wüste vor Las Vegas.
## Baut die Welt im Code auf und zählt Runden und Bestzeiten.

const SAVE_PATH := "user://fast_and_life.cfg"

var track: Track
var car: Car
var cam: ChaseCamera
var hud: Hud

var _lap_running := false
var _lap_time := 0.0
var _last_lap := -1.0
var _best_lap := -1.0
var _laps := 0
var _last_offset := 0.0
var _checkpoints := [false, false, false]  # bei 25 %, 50 %, 75 % der Runde


func _ready() -> void:
	InputSetup.setup()
	_build_environment()
	_build_ground()

	track = Track.new()
	track.name = "Track"
	add_child(track)

	var deco := Decoration.new()
	deco.track = track
	add_child(deco)

	car = Car.new()
	car.name = "Car"
	car.track = track
	add_child(car)
	var start := track.sample(track.length - 25.0)
	car.place_at(start.pos, start.dir)
	_last_offset = track.length - 25.0

	cam = ChaseCamera.new()
	cam.target = car
	add_child(cam)
	cam.current = true
	cam.snap()

	hud = Hud.new()
	hud.car = car
	add_child(hud)

	_load_best()
	_update_lap_text()


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.86, 0.72, 0.6)
	sky_mat.ground_horizon_color = Color(0.78, 0.62, 0.46)
	sky_mat.ground_bottom_color = Color(0.45, 0.35, 0.26)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.74, 0.62)
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42), deg_to_rad(-35), 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _build_ground() -> void:
	var size := 1800.0
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.55, 0.38)
	mat.roughness = 1.0
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.82, 0.8, 0.78))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	tex.color_ramp = ramp
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(size / 12.0, size / 12.0, 1)
	mi.material_override = mat
	add_child(mi)

	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 2.0, size)
	cs.shape = shape
	cs.position = Vector3(0, -1.0, 0)
	body.add_child(cs)
	add_child(body)


func _physics_process(delta: float) -> void:
	_update_laps(delta)


func _update_laps(delta: float) -> void:
	if _lap_running:
		_lap_time += delta
	var off := track.offset_of(car.global_position)
	var frac := off / track.length
	for i in 3:
		var mark := (i + 1) * 0.25
		if absf(frac - mark) < 0.03 and _lap_running:
			_checkpoints[i] = true
	# Ziellinie überquert: Abstand springt von "fast Ende" auf "fast Anfang"
	var crossed := _last_offset > track.length * 0.9 and off < track.length * 0.1
	if crossed and track.is_on_road(car.global_position):
		if _lap_running and not _checkpoints.has(false):
			_finish_lap()
		elif not _lap_running:
			hud.show_toast("Los geht's!", 1.5)
		_lap_running = true
		_lap_time = 0.0
		_checkpoints = [false, false, false]
	_last_offset = off
	_update_lap_text()


func _finish_lap() -> void:
	_laps += 1
	_last_lap = _lap_time
	if _best_lap < 0.0 or _lap_time < _best_lap:
		_best_lap = _lap_time
		hud.show_toast("Neue Bestzeit!  " + _fmt(_lap_time), 3.0)
		_save_best()
	else:
		hud.show_toast("Runde " + _fmt(_lap_time), 2.5)


func _update_lap_text() -> void:
	var t := "Runde  %s\n" % (_fmt(_lap_time) if _lap_running else "--:--.--")
	t += "Letzte  %s\n" % (_fmt(_last_lap) if _last_lap >= 0.0 else "--:--.--")
	t += "Beste   %s\n" % (_fmt(_best_lap) if _best_lap >= 0.0 else "--:--.--")
	t += "Runden  %d" % _laps
	hud.set_lap_text(t)


func _fmt(t: float) -> String:
	var m := int(t) / 60
	var s := fmod(t, 60.0)
	return "%d:%05.2f" % [m, s]


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		_best_lap = cfg.get_value("laps", "best", -1.0)


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("laps", "best", _best_lap)
	cfg.save(SAVE_PATH)
