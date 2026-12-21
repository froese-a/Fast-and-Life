class_name Walker
extends CharacterBody3D
## Der Spieler zu Fuß. Gas = vorwärts, Bremse = rückwärts, Lenken = drehen,
## Handbremse (Leertaste / P) = rennen.

const WALK := 3.6        ## m/s
const RUN := 7.0
const TURN := 2.4

var main: Node3D
var speed_kmh := 0.0
var linear_velocity := Vector3.ZERO
var touch_gas := 0.0
var touch_brake := 0.0
var _visual: Node3D
var _phase := 0.0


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
	floor_snap_length = 0.4


func _physics_process(delta: float) -> void:
	var blocked: bool = main != null and main.ui_blocked()
	var gas := 0.0
	var brk := 0.0
	var steer := 0.0
	var run := false
	if not blocked:
		gas = maxf(Input.get_action_strength("gas"), touch_gas)
		brk = maxf(Input.get_action_strength("brake"), touch_brake)
		steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		run = Input.is_action_pressed("handbrake")
		if GameSettings.steer_mode == "wheel" and main != null and main.hud != null:
			steer = clampf(steer + main.hud.wheel.value, -1.0, 1.0)
	rotation.y += steer * TURN * delta
	var fwd := global_basis.z
	var v := (gas - brk * 0.6) * (RUN if run else WALK)
	var target := fwd * v
	velocity.x = lerpf(velocity.x, target.x, 1.0 - exp(-delta * 12.0))
	velocity.z = lerpf(velocity.z, target.z, 1.0 - exp(-delta * 12.0))
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -1.0
	move_and_slide()
	linear_velocity = velocity
	var flat := Vector3(velocity.x, 0, velocity.z).length()
	speed_kmh = flat * 3.6
	_phase += flat * delta * 2.6
	PersonModel.animate(_visual, _phase, clampf(flat / 4.0, 0.0, 1.0))
