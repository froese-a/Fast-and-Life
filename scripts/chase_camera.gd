class_name ChaseCamera
extends Camera3D
## Kamera hinter dem Auto oder der Figur, optional Ich-Perspektive (Taste C): im Auto über der
## Motorhaube, sonst auf Augenhöhe. Die Stelle dafür liefert cockpit_xf() des Ziels.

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
var look_yaw := 0.0          # gewünschte zusätzliche Drehung um das Auto (rad)
var look_pitch := 0.0        # gewünschte zusätzliche Höhe (rad)
var _yaw := 0.0              # gezeigte Drehung und Höhe: folgen den gewünschten weich
var _pitch := 0.0
var _dragging := false       # ein Finger dreht gerade die Kamera
var _drag_index := 0         # welcher (Nummern können je nach Browser beliebig sein)
var _drag_at := Vector2.ZERO # wo er zuletzt war
var _mouse_drag := false
var _since_drag := 99.0      # Sekunden seit dem letzten Wischen
var _pos := Vector3.ZERO     # wo die Kamera ohne Wischen und Hindernisse wäre
var _raise := 0.0            # so viel höher (m), damit kein Hügel im Weg ist
var _pull := 1.0             # Anteil des Abstands, der bis zur nächsten Wand frei ist
const GROUND_GAP := 0.7      ## Mindesthöhe über dem Gelände
const WATER_GAP := 1.1
const WALL_GAP := 0.4        ## Abstand zu Wänden
const PITCH_MIN := -0.15
const PITCH_MIN_COCKPIT := -0.6
const LOOK_SMOOTH := 16.0    ## so schnell folgt das Bild dem Finger (höher = direkter)
const TURN_MAX := 4.0        ## höchstens so schnell schwenkt die Kamera hinter das Ziel (rad/s)
const RETURN_DELAY_MOVING := 1.2
const RETURN_DELAY_STANDING := 3.0


func _ready() -> void:
	fov = 70.0
	near = 0.1
	far = Gfx.view_distance(1500.0)


## Ein Finger, der die Kamera dreht, gehört ihr bis zum Loslassen, auch wenn er über Knöpfe oder
## Menüs gleitet. Sonst ginge das Loslassen dort verloren und danach ließe sich nicht mehr wischen.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and _dragging and event.index == _drag_index:
		if not event.pressed:
			_dragging = false
	elif event is InputEventScreenDrag and _dragging and event.index == _drag_index:
		# Nicht event.relative: Im Browser verwechselt Godot dabei die Finger, sobald sich mehrere
		# gleichzeitig bewegen (Daumen auf dem Gas), und das Bild springt hin und her
		_rotate_by(event.position - _drag_at)
		_drag_at = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_mouse_drag = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		# Ein neuer Finger übernimmt, auch wenn das Loslassen des alten nie ankam
		if event.pressed and (hud == null or not hud.is_on_touch_control(event.position)):
			_dragging = true
			_drag_index = event.index
			_drag_at = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# Auf Touch-Geräten erzeugt der erste Finger auch Mausereignisse: die hier ignorieren
		_mouse_drag = not (hud and hud.touch_active())
	elif event is InputEventMouseMotion and _mouse_drag:
		_rotate_by(event.relative)


func _notification(what: int) -> void:
	# App oder Tab gewechselt: das Loslassen kommt dann nicht mehr an
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_dragging = false
		_mouse_drag = false


func _rotate_by(rel: Vector2) -> void:
	look_yaw = wrapf(look_yaw - rel.x * 0.008, -PI, PI)
	look_pitch = clampf(look_pitch + rel.y * 0.004, PITCH_MIN_COCKPIT if cockpit else PITCH_MIN, 0.6)
	_since_drag = 0.0


## Das Ziel hat sich um turn (rad) gedreht und look_yaw wurde um turn verringert: die
## Grundrichtung mitdrehen, damit die Ansicht stehen bleibt
func hold_view(turn: float) -> void:
	_dir = _dir.rotated(Vector3.UP, turn)
	_yaw -= turn
	if target:
		_pos = target.global_position + (_pos - target.global_position).rotated(Vector3.UP, turn)


## Sofort gerade hinter das Ziel, auch wenn vorher gewischt wurde
func snap_behind() -> void:
	look_yaw = 0.0
	look_pitch = 0.0
	_yaw = 0.0
	_pitch = 0.0
	_since_drag = 99.0
	snap()


func snap() -> void:
	if target == null:
		return
	_dir = _flat(target.global_basis.z)
	_pos = target.global_position - _dir * (distance + _extra()) + Vector3.UP * height
	_raise = 0.0
	_pull = 1.0
	global_position = _clear(_pos, INF)
	look_at(target.global_position + Vector3.UP, Vector3.UP)


## Der Monstertruck ist viel größer: Kamera etwas weiter weg
func _extra() -> float:
	return 2.0 if target is Car and not target.monster.is_empty() else 0.0


func _physics_process(delta: float) -> void:
	if target == null:
		return
	if Input.is_action_just_pressed("camera"):
		cockpit = not cockpit
		snap_behind()
	var kmh: float = absf(target.speed_kmh)   # Auto oder Spielfigur
	# Nach dem Loslassen gleitet die Kamera wieder hinter das Auto. Solange der Finger liegt,
	# bleibt sie stehen.
	_since_drag = 0.25 if (_dragging or _mouse_drag) and _since_drag > 0.25 else _since_drag + delta
	var dragging := _since_drag < 0.25
	# Zu Fuß dreht sich die laufende Figur selbst zur Kamera (Walker._face_camera)
	var walker_turns := target is Walker and kmh > 0.5
	# In der Ich-Perspektive zu Fuß bleibt der Blick, wo man hingeschaut hat
	if not dragging and not walker_turns and not (cockpit and target is Walker):
		var wait := RETURN_DELAY_MOVING if kmh > 5.0 else RETURN_DELAY_STANDING
		if _since_drag > wait:
			var k := 1.0 - exp(-delta * 2.5)
			look_yaw = lerp_angle(look_yaw, 0.0, k)
			look_pitch = lerpf(look_pitch, 0.0, k)
	var follow := 1.0 - exp(-delta * LOOK_SMOOTH)
	_yaw = lerp_angle(_yaw, look_yaw, follow)
	_pitch = lerpf(_pitch, look_pitch, follow)
	# Mit Nitro weitet sich der Blick: das Tempo ist zu spüren
	var nitro := 12.0 if target is Car and target.nitro_left > 0.0 else 0.0
	fov = lerpf(fov, 70.0 + clampf(kmh / 220.0, 0.0, 1.0) * 14.0 + nitro, 1.0 - exp(-delta * 3.0))

	if cockpit:
		near = 0.25 if target is Ride else 0.1
		var look := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
		global_transform = target.cockpit_xf() * Transform3D(look, Vector3.ZERO)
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
	if _nose_is_off(car_fwd, vel):
		want = vel.normalized() if vel.dot(_dir) > 0.0 else _dir
	var turn := _dir.signed_angle_to(want, Vector3.UP) * (1.0 - exp(-delta * 4.0))
	_dir = _flat(_dir.rotated(Vector3.UP, clampf(turn, -TURN_MAX * delta, TURN_MAX * delta)))
	var view_dir := _dir.rotated(Vector3.UP, _yaw)
	var dist := (distance + _extra()) * GameSettings.cam_dist
	var lift := height + GameSettings.cam_angle * 6.0 * GameSettings.cam_dist
	var desired := target.global_position - _dir * dist + Vector3.UP * lift
	if flying:
		# Beim Steigen etwas tiefer, beim Sinken höher, und bei hohem Tempo nicht zurückfallen
		var v3: Vector3 = target.linear_velocity
		desired.y -= clampf(v3.y / maxf(v3.length(), 20.0), -0.7, 0.7) * dist * 0.6
		_pos += v3 * delta * 0.94
	elif target is Car and target.in_flip():
		_pos += target.linear_velocity * delta * 0.8      # nah dran bleiben: der Salto ist zu sehen
	_pos = _pos.lerp(desired, 1.0 - exp(-delta * 8.0))
	# Erst danach um das Auto drehen: So folgt die Kamera dem Finger ohne Umweg, auch bei Tempo und im Sprung
	var off := (_pos - target.global_position).rotated(Vector3.UP, _yaw)
	off = Vector3(off.x * cos(_pitch), off.y + sin(_pitch) * dist, off.z * cos(_pitch))
	global_position = _clear(target.global_position + off, delta)
	if room.size != Vector3.ZERO:
		var inner := room.grow(-0.35)
		global_position = global_position.clamp(inner.position, inner.end)
	look_at(target.global_position + Vector3.UP * 1.1 + view_dir * 2.0, Vector3.UP)
	if _loop_blend > 0.0:
		_follow_loop(in_loop)


## Motorrad und Monstertruck drehen sich nach Sprung oder Sturz manchmal quer oder rückwärts, obwohl sie
## weiter vorwärts fliegen oder rollen. Dann zählt die Fahrtrichtung, sonst stünde die Kamera davor.
func _nose_is_off(fwd: Vector3, vel: Vector3) -> bool:
	return target is Car and target.can_flip() and not target.reverse_mode and vel.length() > 5.0 and vel.normalized().dot(fwd) < 0.5


## Im Looping fährt die Kamera wie in der Achterbahn hinter dem Auto mit, danach gleitet sie zurück
func _follow_loop(in_loop: bool) -> void:
	if in_loop:
		var b := target.global_basis.orthonormalized()
		var ahead := b.z.rotated(b.y, _yaw)
		var at := target.global_position - ahead * (distance + _extra()) + b.y * (height + 0.6)
		_loop_view = Transform3D(Basis.looking_at(target.global_position + b.y * 1.1 + ahead * 2.0 - at, b.y), at)
	else:
		_loop_view.origin += target.linear_velocity * get_physics_process_delta_time()
	global_transform = global_transform.orthonormalized().interpolate_with(_loop_view, smoothstep(0.0, 1.0, _loop_blend))


## Boden oder Wasser unter der Kamera, mit Abstand
func _floor_y(p: Vector3) -> float:
	var y := Terrain.surface(p.x, p.z) + GROUND_GAP
	return maxf(y, Terrain.WATER_Y + WATER_GAP) if Terrain.is_water(p.x, p.z) else y


## Von hier muss die Kamera freie Sicht haben: knapp über dem Dach oder dem Kopf. So landet sie
## auch dicht vor einer Wand über dem Auto und nicht darin.
func _pivot() -> Vector3:
	var up := 1.9
	if target is Car:
		up = maxf(target.roof_height() + 0.45, 1.6)
	elif target is Ride:
		up = maxf(height * 0.8, 1.9)
	return target.global_position + Vector3.UP * up


## Kameraposition ohne Hindernisse: über Hügel hebt sich die Kamera, vor Wänden rückt sie heran.
## delta = INF: sofort, ohne weiches Zurückgleiten.
func _clear(want: Vector3, delta: float) -> Vector3:
	if room.size != Vector3.ZERO:
		return want
	var pivot := _pivot()
	var need := 0.0
	for i in range(1, 9):
		var t := i / 8.0
		var q := pivot.lerp(want, t)
		# Nah am Auto genügt weniger Abstand zum Boden
		need = maxf(need, (_floor_y(q) - GROUND_GAP * (1.0 - t) - q.y) / t)
	need = minf(need, pivot.distance_to(want))
	_raise = lerpf(_raise, need, 1.0 - exp(-delta * (12.0 if need > _raise else 3.0)))
	var p := want + Vector3.UP * _raise
	var free := _free_part(pivot, p)
	_pull = free if free < _pull else lerpf(_pull, free, 1.0 - exp(-delta * 3.0))
	p = pivot.lerp(p, _pull)
	p.y = maxf(p.y, _floor_y(p))
	return p


## Wie weit ist der Weg von a nach b frei (0..1)? Erst wenn zwei von drei Strahlen nebeneinander
## etwas treffen, ist es eine Wand. Masten und Schilder lassen die Kamera in Ruhe.
func _free_part(a: Vector3, b: Vector3) -> float:
	var way := b - a
	var dist := way.length()
	if dist < 0.1:
		return 1.0
	var side := way.cross(Vector3.UP).normalized() * 0.4
	var hits := 0
	var nearest := dist
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var d := _wall_distance(a + off, b + off + way / dist * WALL_GAP)
		if d < INF:
			hits += 1
			nearest = minf(nearest, d - WALL_GAP)
	return clampf(nearest / dist, 0.05, 1.0) if hits >= 2 else 1.0


## Abstand bis zur ersten festen Wand (INF = keine). Autos und andere bewegliche Körper zählen nicht.
func _wall_distance(from: Vector3, to: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, to, Terrain.SOLID)
	var skip: Array[RID] = []
	for i in 4:
		q.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return INF
		var col: Object = hit.collider
		if col is StaticBody3D and not col is AnimatableBody3D and not target.is_ancestor_of(col):
			return from.distance_to(hit.position)
		skip.append(hit.rid)
	return INF


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	if v.length() < 0.001:
		return Vector3.FORWARD
	return v.normalized()
