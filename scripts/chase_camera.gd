class_name ChaseCamera
extends Camera3D
## Kamera hinter dem Auto, optional Motorhauben-Sicht (Taste C).

var target: Car
var cockpit := false
var distance := 6.8
var height := 2.3
var _dir := Vector3.FORWARD


func _ready() -> void:
	fov = 70.0
	near = 0.1
	far = 1500.0


func snap() -> void:
	if target == null:
		return
	_dir = _flat(target.global_basis.z)
	global_position = target.global_position - _dir * distance + Vector3.UP * height
	look_at(target.global_position + Vector3.UP, Vector3.UP)


func _physics_process(delta: float) -> void:
	if target == null:
		return
	if Input.is_action_just_pressed("camera"):
		cockpit = not cockpit
		snap()
	var kmh := absf(target.speed_kmh)
	fov = lerpf(fov, 70.0 + clampf(kmh / 220.0, 0.0, 1.0) * 14.0, 1.0 - exp(-delta * 3.0))

	if cockpit:
		var seat := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 1.25, 0.8))
		global_transform = target.global_transform * seat
		return

	var car_fwd := _flat(target.global_basis.z)
	var vel := target.linear_velocity
	vel.y = 0.0
	var want := car_fwd
	# Beim Driften schaut die Kamera etwas in Fahrtrichtung
	if vel.length() > 4.0 and vel.dot(car_fwd) > 0.0:
		want = car_fwd.lerp(vel.normalized(), 0.35).normalized()
	_dir = _flat(_dir.lerp(want, 1.0 - exp(-delta * 4.0)))
	var desired := target.global_position - _dir * distance + Vector3.UP * height
	global_position = global_position.lerp(desired, 1.0 - exp(-delta * 8.0))
	if global_position.y < 0.5:
		global_position.y = 0.5
	look_at(target.global_position + Vector3.UP * 1.1 + _dir * 2.0, Vector3.UP)


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	if v.length() < 0.001:
		return Vector3.FORWARD
	return v.normalized()
