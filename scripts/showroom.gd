class_name Showroom
extends SubViewportContainer
## 3D-Vorschau eines Autos auf einer Drehscheibe (für Autohaus und Garage).

var _viewport: SubViewport
var _turntable: Node3D
var _car: Car
var ring_color := Color(0.3, 0.9, 1.0)


func _ready() -> void:
	stretch = true
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
	key.light_energy = 1.3
	_viewport.add_child(key)
	for l in [[Vector3(-4, 3, -4), Color(1, 0.3, 0.8)], [Vector3(4, 2.5, -3), Color(0.3, 0.8, 1)]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = 3.0
		o.omni_range = 12.0
		_viewport.add_child(o)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.6
	cm.bottom_radius = 3.6
	cm.height = 0.2
	cm.radial_segments = 48
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.15, 0.15, 0.18)
	dm.metallic = 0.6
	dm.roughness = 0.3
	disc.material_override = dm
	disc.position = Vector3(0, -0.1, 0)
	_viewport.add_child(disc)
	var glow := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.55
	tm.outer_radius = 3.7
	tm.rings = 48
	glow.mesh = tm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = ring_color
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.material_override = gm
	_viewport.add_child(glow)
	_turntable = Node3D.new()
	_turntable.rotation.y = 2.4
	_viewport.add_child(_turntable)
	var cam := Camera3D.new()
	_cam = cam
	cam.position = Vector3(0, 2.4, 7.4)
	cam.fov = 45
	_viewport.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0))
	cam.current = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_hint = Label.new()
	_hint.text = "Zum Drehen wischen"
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 12
	_hint.offset_top = -34
	_hint.offset_bottom = -8
	_hint.offset_right = 300
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)


var _drag_idle := 99.0      ## Sekunden seit dem letzten Drehen mit Finger/Maus
var _spin := 0.0            ## Schwung nach dem Loslassen
var _hint: Label


func _process(delta: float) -> void:
	if _turntable == null:
		return
	_drag_idle += delta
	if absf(_spin) > 0.01:
		_turntable.rotation.y += _spin * delta
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-delta * 3.0))
	elif _drag_idle > 4.0:
		# Nach ein paar Sekunden ohne Berührung dreht sie sich wieder von selbst
		_turntable.rotation.y += delta * 0.5
	if _hint:
		_hint.modulate.a = lerpf(_hint.modulate.a, 0.0 if _drag_idle < 99.0 else 0.8, delta * 3.0)


## Auto mit dem Finger oder der Maus drehen
func _gui_input(event: InputEvent) -> void:
	# Vom Finger nachgemachte Mausereignisse ignorieren (sonst doppelt)
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var dx := 0.0
	if event is InputEventScreenDrag:
		dx = event.relative.x
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		dx = event.relative.x
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			_spin = 0.0
			_drag_idle = 0.0
		accept_event()
		return
	if dx != 0.0:
		var a := dx * 0.012
		_turntable.rotation.y += a
		_spin = clampf(a / maxf(get_process_delta_time(), 0.001), -6.0, 6.0)
		_drag_idle = 0.0
		accept_event()


var _model: Node3D
var _cam: Camera3D


## Zeigt ein beliebiges Modell (Boot, Flugzeug), auf die Größe der Drehscheibe verkleinert
func show_model(m: Node3D) -> void:
	if _car:
		_car.queue_free()
		_car = null
	if _model:
		_model.queue_free()
	_model = m
	var box := CarModel.aabb(m)
	var s := 5.6 / maxf(box.size.x, maxf(box.size.y, box.size.z))
	m.scale = Vector3.ONE * s
	m.position = Vector3(-box.get_center().x * s, 0.05 - box.position.y * s, -box.get_center().z * s)
	_turntable.add_child(m)


## Zeigt ein Auto. tune: Tuning (z. B. Lackfarbe), damage: Schaden 0..100
func show_car(id: String, tune := {}, damage := 0.0) -> void:
	if _car:
		_car.queue_free()
	_car = Car.new()
	_car.model_id = id
	_car.is_player = false
	_car.high_detail = true
	_car.tune = tune
	_car.damage = damage
	_car.freeze = true
	_turntable.add_child(_car)
	_car.position = Vector3(0, 0.02 + _car.show_lift(), 0)
	# Der Monstertruck ist viel höher: Ausschnitt größer
	_cam.fov = 58.0 if CarData.is_monster(id) else 45.0
