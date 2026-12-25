class_name Walker
extends CharacterBody3D
## Der Spieler zu Fuß. Touch: Joystick links, Lauf-Knopf (Ausdauer) und Klettern-Knopf rechts.
## Tastatur: W/S vorwärts/rückwärts, A/D drehen, Leertaste oder Shift = rennen, B = klettern.

const WALK := 3.6        ## m/s
const RUN := 7.0
const TURN := 2.4

var main: Node3D
var speed_kmh := 0.0
var linear_velocity := Vector3.ZERO
var touch_gas := 0.0
var touch_brake := 0.0
var _visual: Node3D
var _swim: SwimPose
var _flashlight: SpotLight3D
var flashlight_on := false
var _swim_amt := 0.0     ## 0..1 Überblendung zur Schwimmhaltung
var _crawl := 0.0        ## 0 = Wassertreten, 1 = Kraulen
var _phase := 0.0
var stamina := 1.0           ## Ausdauer 0..1, sinkt beim Rennen
var _tired := false          ## leer: erst bei 30 % wieder rennen
var can_climb := false
var _climb_t := -1.0         ## >= 0: Kletter-Animation läuft
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _push_time := 0.0
var swimming := false
## sitzt in einem Boot oder Flugzeug (dann ohne Kollision)
var riding: Node3D = null:
	set(v):
		riding = v
		collision_layer = 0 if v != null else 1
		collision_mask = 0 if v != null else 1
var parachute := false       ## Fallschirm offen (nach dem Absprung)
var _canopy: Node3D
const CHUTE_FALL := 5.5
const CHUTE_GLIDE := 6.5
var _swim_fast := false
const FACE_CAM_SPEED := 7.0   ## rad/s: so schnell dreht sich die Figur zur Kamera
const SWIM := 2.4
const SWIM_FAST := 3.8
const STAMINA_DRAIN := 0.2
const STAMINA_REGEN := 0.14
const CLIMB_TIME := 0.65


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	_visual = PersonModel.build(GameSettings.shirt_color(), Color(0.15, 0.15, 0.2))
	add_child(_visual)
	_swim = SwimPose.attach(_visual)
	floor_snap_length = 0.4
	# Taschenlampe: Lichtkegel aus Brusthöhe nach vorn (Figur schaut in +Z)
	_flashlight = SpotLight3D.new()
	_flashlight.position = Vector3(0.15, 1.3, 0.35)
	_flashlight.rotation = Vector3(-0.12, PI, 0)
	_flashlight.spot_range = 32.0
	_flashlight.spot_angle = 26.0
	_flashlight.spot_attenuation = 0.8
	_flashlight.light_energy = 6.0
	_flashlight.light_color = Color(1.0, 0.96, 0.88)
	_flashlight.shadow_enabled = false
	_flashlight.visible = false
	add_child(_flashlight)


## Fallschirm öffnen: langsam sinken, mit der Laufsteuerung lenken
func open_parachute() -> void:
	parachute = true
	_canopy = Node3D.new()
	add_child(_canopy)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [Color(0.95, 0.25, 0.2), Color(0.97, 0.97, 0.97)]
	var seg := 12
	for k in seg:
		for r in 4:
			var p := []
			for e in [[k, r], [k + 1, r], [k + 1, r + 1], [k, r + 1]]:
				var a: float = e[0] * TAU / seg
				var b: float = e[1] * 0.36
				p.append(Vector3(cos(a) * sin(b) * 2.9, cos(b) * 2.3, sin(a) * sin(b) * 2.9))
			for i in [0, 2, 1, 0, 3, 2]:
				st.set_color(cols[k % 2])
				st.set_normal((p[i] as Vector3).normalized())
				st.add_vertex(p[i])
	# Leinen
	for k in seg:
		var a := k * TAU / seg
		var top := Vector3(cos(a) * 2.87, 0.3, sin(a) * 2.87)
		var foot := Vector3(0, -3.6, 0)
		var w := Vector3(-sin(a), 0, cos(a)) * 0.02
		for v in [top - w, top + w, foot, top - w, foot, top + w]:
			st.set_color(Color(0.2, 0.2, 0.2))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	_canopy.add_child(mi)
	_canopy.position.y = 5.0
	_canopy.scale = Vector3.ONE * 0.2
	create_tween().tween_property(_canopy, "scale", Vector3.ONE, 0.6)


func _close_parachute() -> void:
	parachute = false
	if _canopy:
		_canopy.queue_free()
		_canopy = null


func set_flashlight(on: bool) -> void:
	flashlight_on = on
	if _flashlight:
		_flashlight.visible = on


## Kameraposition in der Ich-Perspektive: auf Augenhöhe, beim Schwimmen knapp über dem Wasser
func cockpit_xf() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, lerpf(1.66, 0.95, _swim_amt), 0.12))


## Figur in der Ich-Perspektive ausblenden
func show_person(on: bool) -> void:
	_visual.visible = on


## Beim Laufen dreht sich die Figur dorthin, wohin die Kamera schaut (wenn man die Kamera
## vorher oder dabei gedreht hat). Die Kamera bleibt dabei stehen, nur die Figur dreht sich.
func _face_camera(moving: bool, delta: float) -> void:
	var cam := get_viewport().get_camera_3d() as ChaseCamera
	if cam == null or cam.target != self or not moving:
		return
	if absf(cam.look_yaw) < 0.03:
		return
	var turn := signf(cam.look_yaw) * minf(absf(cam.look_yaw), FACE_CAM_SPEED * delta)
	rotation.y += turn
	cam.look_yaw -= turn
	cam.hold_view(turn)


## Neues Hemd anziehen (nach dem Kleiderladen)
func refresh_look() -> void:
	var old := _visual
	_visual = PersonModel.build(GameSettings.shirt_color(), Color(0.15, 0.15, 0.2))
	_visual.transform = old.transform
	add_child(_visual)
	_swim = SwimPose.attach(_visual)
	old.queue_free()


func _physics_process(delta: float) -> void:
	if riding != null and is_instance_valid(riding):
		global_position = riding.global_position
		velocity = Vector3.ZERO
		speed_kmh = 0.0
		return
	if _climb_t >= 0.0:
		_climb_step(delta)
		return
	var blocked: bool = main != null and main.ui_blocked()
	var gas := 0.0
	var brk := 0.0
	var steer := 0.0
	var run := false
	var climb_pressed := false
	if not blocked:
		gas = maxf(Input.get_action_strength("gas"), touch_gas)
		brk = maxf(Input.get_action_strength("brake"), touch_brake)
		steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		run = Input.is_action_pressed("run")
		climb_pressed = Input.is_action_just_pressed("climb")
		if main != null and main.hud != null and main.hud.joystick != null:
			var js: Vector2 = main.hud.joystick.value
			if js.length() > 0.08:
				# Joystick: seitlich = drehen, nach oben = laufen
				steer = -js.x
				gas = clampf(js.y, 0.0, 1.0)
				brk = clampf(-js.y, 0.0, 1.0)
				gas = minf(gas + absf(js.x) * 0.35, 1.0)
	var drain := STAMINA_DRAIN * (Skills.drain_factor(main.save) if main != null else 1.0)
	var moving := gas > 0.05 or brk > 0.05
	swimming = Terrain.depth_at(global_position) > 1.0
	var running := run and moving and not _tired and stamina > 0.0 and not swimming
	if swimming:
		var sw_run := run and moving and not _tired and stamina > 0.0
		if sw_run:
			stamina = maxf(stamina - drain * 0.7 * delta, 0.0)
			if stamina <= 0.0:
				_tired = true
		running = false
		_swim_fast = sw_run
	else:
		_swim_fast = false
	if swimming:
		pass
	elif running:
		stamina = maxf(stamina - drain * delta, 0.0)
		if stamina <= 0.0:
			_tired = true
	else:
		stamina = minf(stamina + STAMINA_REGEN * (1.0 if moving else 1.8) * delta, 1.0)
		if _tired and stamina > 0.3:
			_tired = false
	if main != null and main.hud != null:
		main.hud.set_stamina(stamina)
	rotation.y += steer * TURN * delta
	_face_camera(moving, delta)
	var fwd := global_basis.z
	var spd := WALK
	if running:
		spd = RUN
	elif swimming:
		spd = SWIM_FAST if _swim_fast else SWIM
	var v := (gas - brk * 0.6) * spd
	if parachute:
		v = CHUTE_GLIDE * clampf(0.55 + gas * 0.6 - brk * 0.5, 0.0, 1.0)
	var target := fwd * v
	velocity.x = lerpf(velocity.x, target.x, 1.0 - exp(-delta * 12.0))
	velocity.z = lerpf(velocity.z, target.z, 1.0 - exp(-delta * 12.0))
	if swimming:
		# Auf dem Wasser treiben: Körper waagerecht an der Oberfläche
		velocity.y = (Terrain.WATER_Y - 0.3 - global_position.y) * 6.0
	elif parachute and not is_on_floor():
		velocity.y = move_toward(velocity.y, -CHUTE_FALL, 30.0 * delta)
	elif not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -1.0
	move_and_slide()
	if parachute and (is_on_floor() or swimming):
		_close_parachute()
	linear_velocity = velocity
	var flat := Vector3(velocity.x, 0, velocity.z).length()
	speed_kmh = flat * 3.6
	# Schwimmen: im Stand Wassertreten (aufrecht, Schultern im Wasser), in Fahrt Kraulen
	# (waagerecht, Rücken an der Oberfläche). Dazwischen weich überblenden.
	var k := 1.0 - exp(-delta * 6.0)
	_swim_amt = lerpf(_swim_amt, 1.0 if swimming else 0.0, k)
	_crawl = lerpf(_crawl, clampf((flat - 0.4) / 1.2, 0.0, 1.0) if swimming else 0.0, k)
	var tilt := lerpf(0.15, 1.42, _crawl) * _swim_amt
	_visual.rotation.x = tilt
	_visual.position.z = -0.8 * _crawl * _swim_amt
	_visual.position.y = lerpf(-1.1, 0.22, _crawl) * _swim_amt
	if swimming:
		# Armzug: langsam beim Treten, schneller beim Kraulen
		_phase += delta * lerpf(0.45, 0.25 + flat * 0.22, _crawl)
		PersonModel.animate(_visual, _phase, 0.0)
	else:
		_phase += flat * delta * 2.6
		PersonModel.animate_speed(_visual, flat)
	if _swim:
		_swim.amount = _swim_amt
		_swim.crawl = _crawl
		_swim.phase = _phase
	# Klettern: Hindernis vor uns, das niedrig genug ist
	var spot: Variant = _find_climb_spot()
	can_climb = spot != null
	if gas > 0.3 and can_climb and is_on_wall():
		_push_time += delta
	else:
		_push_time = 0.0
	if can_climb and (climb_pressed or _push_time > 0.5):
		start_climb(spot)


func start_climb(spot: Vector3) -> void:
	_climb_t = 0.0
	_climb_from = global_position
	_climb_to = spot
	velocity = Vector3.ZERO
	can_climb = false
	_push_time = 0.0


func _climb_step(delta: float) -> void:
	_climb_t += delta / CLIMB_TIME
	var t := clampf(_climb_t, 0.0, 1.0)
	# erst hoch, dann nach vorn auf die Kante
	var up := smoothstep(0.0, 0.6, t)
	var fw := smoothstep(0.4, 1.0, t)
	var p := _climb_from
	p.y = lerpf(_climb_from.y, _climb_to.y, up)
	p.x = lerpf(_climb_from.x, _climb_to.x, fw)
	p.z = lerpf(_climb_from.z, _climb_to.z, fw)
	global_position = p
	linear_velocity = Vector3.ZERO
	speed_kmh = 0.0
	_phase += delta * 9.0
	PersonModel.animate(_visual, _phase, 0.6)
	if _climb_t >= 1.0:
		_climb_t = -1.0
		velocity = Vector3.ZERO


## Sucht eine Kante direkt vor der Figur, auf die man klettern kann (0,4 bis 1,5 m hoch).
## Gibt die Zielposition oben zurück oder null.
func _find_climb_spot() -> Variant:
	if not is_inside_tree():
		return null
	var space := get_world_3d().direct_space_state
	var f := global_basis.z
	var o := global_position
	var q := PhysicsRayQueryParameters3D.create(o + Vector3(0, 0.35, 0), o + Vector3(0, 0.35, 0) + f * 0.85)
	q.collision_mask = Terrain.SOLID
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	# Kopffreiheit: auf 1,9 m Höhe darf nichts im Weg sein
	var qh := PhysicsRayQueryParameters3D.create(o + Vector3(0, 1.9, 0), o + Vector3(0, 1.9, 0) + f * 1.2)
	qh.collision_mask = Terrain.SOLID
	qh.exclude = [get_rid()]
	if not space.intersect_ray(qh).is_empty():
		return null
	var hp: Vector3 = hit.position
	var from := hp + f * 0.45 + Vector3(0, 1.8, 0)
	var qt := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 2.4, 0))
	qt.collision_mask = Terrain.SOLID
	qt.exclude = [get_rid()]
	var top := space.intersect_ray(qt)
	if top.is_empty():
		return null
	var tp: Vector3 = top.position
	var h := tp.y - o.y
	if h < 0.45 or h > 1.5 or top.normal.y < 0.7:
		return null
	return Vector3(tp.x, tp.y + 0.05, tp.z)
