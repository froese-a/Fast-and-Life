class_name Jetski
extends Boat
## Jetski: schneller und wendiger als ein Boot, legt sich in die Kurve.

const MODEL := "res://assets/models/craft/jetski.glb"
const RIDER_POSE := {"hip": Vector3(0, 0.76, -0.35), "lean": 0.22, "thigh": Vector3(0, -0.35, 0.9), "shin": Vector3(0, -1.0, -0.1),
	"arm": Vector3(0, -0.65, 0.75), "hand": Vector3(0, 0.0, 1.0), "spread": 0.42, "arm_in": -0.25, "hand_in": -0.02}
var _bar: Node3D
var _bar_rest := Basis()


func _init() -> void:
	kind = "jetski"
	gas_force = 19.0
	drag_lin = 0.28
	drag_sq = 0.013
	turn = 1.75
	bow = 1.7
	stern = 1.7
	half_width = 0.6
	mass = 380.0
	lean = 0.022
	lean_max = 0.6
	pitch_max = 0.16
	float_y = -0.02
	cam_distance = 6.6
	cam_height = 2.5
	exit_side = 1.3
	enter_radius = 5.0


func enter_label() -> String:
	return "Schloss knacken" if owner_state == "private" else "Jetski nehmen"


func exit_label() -> String:
	return "Vom Jetski springen"


func eye() -> Vector3:
	return Vector3(0, 1.55, -0.05)


func _build() -> void:
	var m: Node3D = load(MODEL).instantiate()
	_hull.add_child(m)
	CarModel.real_paint(m, color)
	_bar = m.find_child("steer", true, false)
	_bar_rest = _bar.basis


func _make_person() -> Node3D:
	return PersonModel.build_rider(RIDER_POSE, GameSettings.shirt_color())


func _physics_process(delta: float) -> void:
	super(delta)
	_bar.basis = _bar_rest * Basis(Vector3.UP, steer_now * 0.45)
