extends Node3D
## Fast and Life, Phase 2: Stadtviertel mit Verkehr und Ampeln,
## Rennstrecke mit Bots, Geld verdienen und Autos kaufen.
## Baut die Welt im Code auf und verbindet alle Teile.

const NEW_BEST_BONUS := 250
const ZONE_RADIUS := 9.0

var save := SaveGame.new()
var track: Track
var city: City
var traffic: Traffic
var car: Car
var cam: ChaseCamera
var hud: Hud
var race: Race
var dealer_ui: DealerUI
var nav: Navigation
var stvo: StVO
var world_map: WorldMap
var markers: Array = []

var race_zone := Vector3.ZERO
var dealer_zone := Vector3.ZERO
var _zone := ""          # "race", "dealer" oder ""
var _near_building := {}

# Freies Fahren: Rundenzeit auf der Strecke
var _lap_running := false
var _lap_time := 0.0
var _last_lap := -1.0
var _laps := 0
var _last_offset := 0.0
var _checkpoints := [false, false, false]


func _ready() -> void:
	InputSetup.setup()
	save.load_game()
	_build_environment()
	_build_ground()

	track = Track.new()
	track.name = "Track"
	add_child(track)

	city = City.new()
	city.name = "City"
	add_child(city)

	var deco := Decoration.new()
	deco.track = track
	deco.city = city
	add_child(deco)

	hud = Hud.new()
	add_child(hud)

	cam = ChaseCamera.new()
	cam.hud = hud
	add_child(cam)
	cam.current = true

	var start := track.sample(track.length - 25.0)
	_spawn_car(save.current, start.pos, start.dir)
	_last_offset = track.length - 25.0

	traffic = Traffic.new()
	traffic.city = city
	traffic.player = car
	add_child(traffic)

	race = Race.new()
	race.track = track
	race.player = car
	race.hud = hud
	race.world = self
	race.finished.connect(_on_race_finished)
	add_child(race)

	# Orte zum Hinfahren
	var rz := track.sample(track.length - 60.0)
	race_zone = rz.pos
	dealer_zone = city.dealer_pos
	_build_zone_marker(race_zone, Color(0.3, 1, 0.4), "RENNEN\n3 Runden gegen 5 Bots")
	_build_zone_marker(dealer_zone, Color(0.3, 0.8, 1), "AUTOHAUS")
	stvo = StVO.new()
	stvo.city = city
	stvo.track = track
	stvo.car = car
	stvo.save = save
	stvo.fined.connect(_on_fined)
	stvo.license_revoked.connect(_on_license_revoked)
	add_child(stvo)

	nav = Navigation.new()
	nav.city = city
	nav.track = track
	nav.player = car
	nav.arrived.connect(func(): hud.show_toast("Ziel erreicht!", 2.0))
	add_child(nav)

	# Orte für Karten und Navi
	markers = [
		{"pos": race_zone, "color": Color(0.3, 1, 0.4), "name": "Rennstrecke"},
		{"pos": dealer_zone, "color": Color(0.3, 0.8, 1), "name": "Autohaus Sunset Motors"},
	]
	for b in city.buildings:
		if b.kind in ["exchange", "garage", "police", "casino"] and City.LANDMARKS.any(func(l): return l[2] == b.name):
			var rc: Vector2 = b.rect.get_center()
			markers.append({"pos": Vector3(rc.x, 0, rc.y), "color": b.color, "name": b.name})
	hud.add_minimap(track, city, car, markers, nav, race)
	hud.minimap.open_map.connect(_open_map)
	hud.set_money(save.money)
	_update_lap_text()


## Erzeugt das Auto des Spielers (oder tauscht es aus).
func _spawn_car(model_id: String, pos: Vector3, dir: Vector3) -> void:
	if car:
		car.queue_free()
	car = Car.new()
	car.name = "PlayerCar"
	car.model_id = model_id
	car.roads = self
	add_child(car)
	car.place_at(pos, dir)
	cam.target = car
	cam.snap()
	hud.car = car
	if traffic:
		traffic.player = car
	if race:
		race.player = car
	if hud.minimap:
		hud.minimap.player = car
	if nav:
		nav.player = car
	if stvo:
		stvo.car = car


# ---------------------------------------------------------------- Straßen (für Auto und Reset)

func is_on_road(p: Vector3) -> bool:
	return track.is_on_road(p) or city.is_on_road(p)


func nearest_road_pose(p: Vector3) -> Dictionary:
	var c := city.nearest_road_pose(p)
	var off := track.offset_of(p)
	var t := track.sample(off)
	if p.distance_to(t.pos) < c.d:
		return t
	return c


# ---------------------------------------------------------------- Welt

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
	env.fog_density = 0.0014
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


func _build_zone_marker(pos: Vector3, col: Color, text: String) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = ZONE_RADIUS - 0.6
	tm.outer_radius = ZONE_RADIUS
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.position = pos + Vector3.UP * 0.15
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 72
	lbl.outline_size = 14
	lbl.pixel_size = 0.02
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.position = pos + Vector3.UP * 5.0
	add_child(lbl)


# ---------------------------------------------------------------- Spielablauf

func _process(_delta: float) -> void:
	hud.set_stvo(save.stvo_on, stvo.limit_at(car.global_position), save.points, stvo.ban_time)
	if dealer_ui or world_map:
		return
	if Input.is_action_just_pressed("stvo_toggle"):
		save.stvo_on = not save.stvo_on
		save.save_game()
		hud.show_toast("StVO-Modus an: Regeln beachten!" if save.stvo_on else "StVO-Modus aus: freie Fahrt", 2.5)
	# Fahrverbot: nicht in die Stadt
	if stvo.ban_time > 0.0 and city.bounds().has_point(Vector2(car.global_position.x, car.global_position.z)):
		hud.show_toast("Fahrverbot! Du darfst gerade nicht in die Stadt.", 3.0)
		var s0 := track.sample(track.length - 25.0)
		car.place_at(s0.pos, s0.dir)
	if Input.is_action_just_pressed("map"):
		_open_map()
		return
	_zone = ""
	_near_building = {}
	if not race.is_active():
		var p := car.global_position
		if p.distance_to(race_zone) < ZONE_RADIUS * 1.6:
			_zone = "race"
		else:
			_near_building = city.building_near(p, 10.0)
			if _near_building.get("kind", "") == "dealer":
				_zone = "dealer"
	if _zone == "race":
		hud.set_banner("Rennstrecke", "3 Runden gegen 5 Bots  ·  Startgeld %s" % SaveGame.fmt_money(Race.ENTRY_FEE), Color(0.3, 1, 0.4), true)
	elif not _near_building.is_empty():
		var b := _near_building
		hud.set_banner(b.name, _building_subtitle(b), b.color, _zone != "")
	else:
		hud.set_banner("")
	if Input.is_action_just_pressed("interact") and _zone != "":
		if _zone == "race":
			_start_race()
		else:
			_open_dealer()


func _on_fined(text: String, amount: int, points: int) -> void:
	save.money -= amount
	save.save_game()
	hud.set_money(save.money)
	if amount > 0:
		var extra := ("  +%d Punkt%s" % [points, "e" if points > 1 else ""]) if points > 0 else ""
		hud.show_toast("%s  -%s%s" % [text, SaveGame.fmt_money(amount), extra], 3.5, Color(1, 0.35, 0.3))
	else:
		hud.show_toast(text, 2.5, Color(0.5, 1, 0.55))


func _on_license_revoked() -> void:
	hud.show_toast("8 Punkte: Führerschein weg! 3 Minuten Fahrverbot in der Stadt.", 4.0, Color(1, 0.3, 0.3))
	var s0 := track.sample(track.length - 25.0)
	car.place_at(s0.pos, s0.dir)


func _building_subtitle(b: Dictionary) -> String:
	match b.kind:
		"dealer":
			return "Neuwagen kaufen und ansehen"
		"exchange":
			return "Aktien und Sparkonto  ·  öffnet bald"
		"garage":
			return "Tuning und Reparatur  ·  öffnet bald"
		"police":
			return "Polizei von Las Vegas"
		"casino":
			return "Kasino  ·  öffnet bald"
		"hotel":
			return "Hotel"
	return "Bürogebäude"


func _open_map() -> void:
	if world_map:
		return
	car.controls_enabled = false
	world_map = WorldMap.new()
	world_map.track = track
	world_map.city = city
	world_map.player = car
	world_map.nav = nav
	world_map.markers = markers
	world_map.closed.connect(_close_map)
	add_child(world_map)
	hud.visible = false


func _close_map() -> void:
	if world_map:
		world_map.queue_free()
		world_map = null
	hud.visible = true
	car.controls_enabled = true


func _start_race() -> void:
	if save.money < Race.ENTRY_FEE:
		hud.show_toast("Zu wenig Geld für das Startgeld", 2.5)
		return
	save.money -= Race.ENTRY_FEE
	save.save_game()
	hud.set_money(save.money)
	_lap_running = false
	race.start()
	hud.set_banner("")


func _on_race_finished(place: int, prize: int) -> void:
	save.money += prize
	if place == 1:
		save.races_won += 1
	save.save_game()
	hud.set_money(save.money)


func _open_dealer() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	dealer_ui = DealerUI.new()
	dealer_ui.save = save
	dealer_ui.buy_requested.connect(_on_buy)
	dealer_ui.select_requested.connect(_on_select)
	dealer_ui.closed.connect(_close_dealer)
	add_child(dealer_ui)
	hud.visible = false


func _close_dealer() -> void:
	if dealer_ui:
		dealer_ui.queue_free()
		dealer_ui = null
	hud.visible = true
	car.controls_enabled = true


func _on_buy(id: String) -> void:
	var price: int = CarData.get_model(id).price
	if save.money < price or save.owned.has(id):
		return
	save.money -= price
	save.owned.append(id)
	hud.set_money(save.money)
	hud.show_toast("Gekauft: " + CarData.full_name(id), 3.0)
	_on_select(id)


func _on_select(id: String) -> void:
	save.current = id
	save.save_game()
	# Neues Auto vor dem Autohaus auf die Straße stellen
	var pose := city.nearest_road_pose(dealer_zone)
	_spawn_car(id, pose.pos, pose.dir)
	car.controls_enabled = false
	if dealer_ui:
		dealer_ui.refresh()


func _physics_process(delta: float) -> void:
	if not race.is_active():
		_update_laps(delta)


func _update_laps(delta: float) -> void:
	if _lap_running:
		_lap_time += delta
	var off := track.offset_of(car.global_position)
	var frac := off / track.length
	var on_track := track.is_on_road(car.global_position)
	for i in 3:
		var mark := (i + 1) * 0.25
		if absf(frac - mark) < 0.03 and _lap_running and on_track:
			_checkpoints[i] = true
	# Ziellinie überquert: Abstand springt von "fast Ende" auf "fast Anfang"
	var crossed := _last_offset > track.length * 0.9 and off < track.length * 0.1
	if crossed and on_track:
		if _lap_running and not _checkpoints.has(false):
			_finish_lap()
		_lap_running = true
		_lap_time = 0.0
		_checkpoints = [false, false, false]
	if not on_track and track.distance_to_center(car.global_position) > 40.0:
		_lap_running = false
	_last_offset = off
	_update_lap_text()


func _finish_lap() -> void:
	_laps += 1
	_last_lap = _lap_time
	if save.best_lap < 0.0 or _lap_time < save.best_lap:
		save.best_lap = _lap_time
		save.money += NEW_BEST_BONUS
		hud.set_money(save.money)
		hud.show_toast("Neue Bestzeit!  %s  (+%s)" % [_fmt(_lap_time), SaveGame.fmt_money(NEW_BEST_BONUS)], 3.0)
		save.save_game()
	else:
		hud.show_toast("Runde " + _fmt(_lap_time), 2.5)


func _update_lap_text() -> void:
	var t := "Runde  %s\n" % (_fmt(_lap_time) if _lap_running else "--:--.--")
	t += "Letzte  %s\n" % (_fmt(_last_lap) if _last_lap >= 0.0 else "--:--.--")
	t += "Beste   %s\n" % (_fmt(save.best_lap) if save.best_lap >= 0.0 else "--:--.--")
	t += CarData.full_name(car.model_id)
	hud.set_lap_text(t)


func _fmt(t: float) -> String:
	var m := int(t) / 60
	var s := fmod(t, 60.0)
	return "%d:%05.2f" % [m, s]
