class_name ChaseCamera
extends Camera3D
## Kamera hinter dem Auto, optional Motorhauben-Sicht (Taste C).

var target: Node3D
var cockpit := false
var distance := 6.8
var height := 2.3
var _dir := Vector3.FORWARD
var _loop_view := Transform3D()   ## Blick beim Mitfahren im Looping
var _loop_blend := 0.0

## Kamera per Wischen drehen (Touch) oder mit gedrückter Maus ziehen
var hud: Hud
var room := AABB()           ## In Innenräumen: Kamera bleibt im Raum
var look_yaw := 0.0          # zusätzliche Drehung um das Auto (rad)
var look_pitch := 0.0        # zusätzliche Höhe (rad)
var _drag_index := -1        # Finger, der gerade die Kamera dreht
var _mouse_drag := false
var _since_drag := 99.0      # Sekunden seit dem letzten Wischen
const RETURN_DELAY_MOVING := 0.8
const RETURN_DELAY_STANDING := 3.0


func _ready() -> void:
	fov = 70.0
	near = 0.1
	far = Gfx.view_distance(1500.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _drag_index < 0 and (hud == null or not hud.is_on_touch_control(event.position)):
			_drag_index = event.index
		elif not event.pressed and event.index == _drag_index:
			_drag_index = -1
	elif event is InputEventScreenDrag and event.index == _drag_index:
		_rotate_by(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Auf Touch-Geräten erzeugt der erste Finger auch Mausereignisse: die hier ignorieren
		_mouse_drag = event.pressed and not (hud and hud.touch_active())
	elif event is InputEventMouseMotion and _mouse_drag:
		_rotate_by(event.relative)


func _rotate_by(rel: Vector2) -> void:
	look_yaw = wrapf(look_yaw - rel.x * 0.008, -PI, PI)
	look_pitch = clampf(look_pitch + rel.y * 0.004, -0.15, 0.6)
	_since_drag = 0.0


## Das Ziel hat sich um turn (rad) gedreht und look_yaw wurde um turn verringert: die
## Grundrichtung mitdrehen, damit die Ansicht stehen bleibt
func hold_view(turn: float) -> void:
	_dir = _dir.rotated(Vector3.UP, turn)


## Sofort gerade hinter das Ziel, auch wenn vorher gewischt wurde
func snap_behind() -> void:
	look_yaw = 0.0
	look_pitch = 0.0
	_since_drag = 99.0
	snap()


func snap() -> void:
	if target == null:
		return
	_dir = _flat(target.global_basis.z)
	global_position = target.global_position - _dir * (distance + _extra()) + Vector3.UP * height
	look_at(target.global_position + Vector3.UP, Vector3.UP)


## Der Monstertruck ist viel größer: Kamera etwas weiter weg
func _extra() -> float:
	return 2.0 if target is Car and not target.monster.is_empty() else 0.0


func _physics_process(delta: float) -> void:
	if target == null:
		return
	if Input.is_action_just_pressed("camera"):
		cockpit = not cockpit
		snap()
	var kmh: float = absf(target.speed_kmh)   # Auto oder Spielfigur
	# Nach dem Wischen gleitet die Kamera wieder hinter das Auto
	# Als "am Wischen" gilt nur, wer sich gerade bewegt hat (robust, falls ein
	# Loslassen-Ereignis verloren geht)
	_since_drag += delta
	var dragging := _since_drag < 0.25
	# Zu Fuß dreht sich die laufende Figur selbst zur Kamera (Walker._face_camera)
	var walker_turns := target is Walker and kmh > 0.5
	if not dragging and not walker_turns:
		var wait := RETURN_DELAY_MOVING if kmh > 5.0 else RETURN_DELAY_STANDING
		if _since_drag > wait:
			var k := 1.0 - exp(-delta * 2.5)
			look_yaw = lerp_angle(look_yaw, 0.0, k)
			look_pitch = lerpf(look_pitch, 0.0, k)
	# Mit Nitro weitet sich der Blick: das Tempo ist zu spüren
	var nitro := 12.0 if target is Car and target.nitro_left > 0.0 else 0.0
	fov = lerpf(fov, 70.0 + clampf(kmh / 220.0, 0.0, 1.0) * 14.0 + nitro, 1.0 - exp(-delta * 3.0))

	if cockpit:
		if target is Ride:
			near = 0.25
			global_transform = target.cockpit_xf()
			return
		var seat := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 1.25, 0.8))
		global_transform = target.global_transform * seat
		return

	var flying := target is Aircraft
	# Aus der Luft sieht man sehr weit: eine größere Nahgrenze verhindert Flimmern der Straßen
	near = 0.8 if flying else 0.1
	var in_loop: bool = target is Car and target.in_loop()
	_loop_blend = move_toward(_loop_blend, 1.0 if in_loop else 0.0, delta * 4.0)
	var car_fwd := _flat(Car.heading_of(target))
	var vel: Vector3 = target.linear_velocity
	vel.y = 0.0
	var want := car_fwd
	# Beim Driften schaut die Kamera etwas in Fahrtrichtung
	if vel.length() > 4.0 and vel.dot(car_fwd) > 0.0:
		want = car_fwd.lerp(vel.normalized(), 0.35).normalized()
	_dir = _flat(_dir.lerp(want, 1.0 - exp(-delta * 4.0)))
	var view_dir := _dir.rotated(Vector3.UP, look_yaw)
	var dist := (distance + _extra()) * GameSettings.cam_dist
	var lift := height + GameSettings.cam_angle * 6.0 * GameSettings.cam_dist
	var desired := target.global_position - view_dir * dist * cos(look_pitch) + Vector3.UP * (lift + sin(look_pitch) * dist)
	if flying:
		# Beim Steigen etwas tiefer, beim Sinken höher, und bei hohem Tempo nicht zurückfallen
		var v3: Vector3 = target.linear_velocity
		desired.y -= clampf(v3.y / maxf(v3.length(), 20.0), -0.7, 0.7) * dist * 0.6
		global_position += v3 * delta * 0.94
	elif target is Car and target.in_flip():
		global_position += target.linear_velocity * delta * 0.8      # nah dran bleiben: der Salto ist zu sehen
	global_position = global_position.lerp(desired, 1.0 - exp(-delta * (14.0 if dragging else 8.0)))
	var low := 0.5
	if target is Ride:
		low = maxf(Terrain.height(global_position.x, global_position.z), Terrain.WATER_Y) + 1.1
	if global_position.y < low:
		global_position.y = low
	if room.size != Vector3.ZERO:
		var inner := room.grow(-0.35)
		global_position = global_position.clamp(inner.position, inner.end)
	look_at(target.global_position + Vector3.UP * 1.1 + view_dir * 2.0, Vector3.UP)
	if _loop_blend > 0.0:
		_follow_loop(in_loop)


## Im Looping fährt die Kamera wie in der Achterbahn hinter dem Auto mit, danach gleitet sie zurück
func _follow_loop(in_loop: bool) -> void:
	if in_loop:
		var b := target.global_basis.orthonormalized()
		var at := target.global_position - b.z * (distance + _extra()) + b.y * (height + 0.6)
		_loop_view = Transform3D(Basis.looking_at(target.global_position + b.y * 1.1 + b.z * 2.0 - at, b.y), at)
	else:
		_loop_view.origin += target.linear_velocity * get_physics_process_delta_time()
	global_transform = global_transform.orthonormalized().interpolate_with(_loop_view, smoothstep(0.0, 1.0, _loop_blend))


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	if v.length() < 0.001:
		return Vector3.FORWARD
	return v.normalized()
