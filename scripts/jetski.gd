class_name Jetski
extends Boat
## Jetski: schneller und wendiger als ein Boot, legt sich in die Kurve und zieht Gischt hinter sich her.

const MODEL := "res://assets/models/craft/jetski.glb"
const POSE := {"hip": Vector3(0, 0.76, -0.35), "lean": 0.22, "thigh": Vector3(0, -0.35, 0.9), "shin": Vector3(0, -1.0, -0.1),
	"arm": Vector3(0, -0.65, 0.75), "hand": Vector3(0, 0.0, 1.0), "spread": 0.42, "arm_in": -0.25, "hand_in": -0.02}
var _bar: Node3D
var _bar_rest := Basis()
var _spray: CPUParticles3D


func _init() -> void:
	kind = "jetski"
	gas_force = 19.0
	drag_lin = 0.28
	drag_sq = 0.013
	turn = 1.75
	bow = 1.7
	half_width = 0.6
	lean = 0.022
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
	_spray = CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = CarModel.puff_texture()
	q.material = mat
	_spray.mesh = q
	_spray.amount = 36
	_spray.lifetime = 0.7
	_spray.local_coords = false
	_spray.direction = Vector3(0, 0.7, -1)
	_spray.spread = 22.0
	_spray.initial_velocity_min = 3.0
	_spray.initial_velocity_max = 6.5
	_spray.gravity = Vector3(0, -9.0, 0)
	_spray.scale_amount_min = 0.5
	_spray.scale_amount_max = 1.5
	_spray.color = Color(0.95, 0.98, 1.0, 0.5)
	_spray.position = Vector3(0, 0.05, -1.7)
	_spray.emitting = false
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hull.add_child(_spray)


func _make_person() -> Node3D:
	return PersonModel.build_rider(POSE, GameSettings.shirt_color())


func _physics_process(delta: float) -> void:
	super(delta)
	_bar.basis = _bar_rest * Basis(Vector3.UP, steer_now * 0.45)
	_spray.emitting = is_player and speed > 5.0
