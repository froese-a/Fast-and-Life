class_name PowerBoat
extends Boat
## Sportboot (kind "speed") und Yacht (kind "yacht"). Sie gehören jemandem: wer sie will,
## muss das Schloss knacken (siehe Boat.owner_state und BoatTheft).

const SPECS := {
	"speed": {"mesh": "speedboat", "gas": 17.0, "sq": 0.012, "lin": 0.2, "turn": 1.35, "bow": 4.4, "stern": 3.9, "half": 1.18, "mass": 2400.0, "lean": 0.015, "pitch": 0.11,
		"cam": 10.0, "cam_h": 3.2, "exit": 2.2, "seat": Vector3(0.45, 0.7, -0.6)},
	"yacht": {"mesh": "yacht", "gas": 9.0, "sq": 0.012, "lin": 0.25, "turn": 0.75, "bow": 6.2, "stern": 6.4, "half": 1.95, "mass": 14000.0, "lean": 0.008, "pitch": 0.035,
		"cam": 15.0, "cam_h": 5.0, "exit": 3.2, "seat": Vector3(0.55, 1.36, 0.56)},
}
var _spec: Dictionary


func _ready() -> void:
	_spec = SPECS[kind]
	gas_force = _spec.gas
	drag_sq = _spec.sq
	drag_lin = _spec.lin
	turn = _spec.turn
	bow = _spec.bow
	half_width = _spec.half
	stern = _spec.stern
	mass = _spec.mass
	seat = _spec.seat
	lean = _spec.lean
	pitch_max = _spec.pitch
	cam_distance = _spec.cam
	cam_height = _spec.cam_h
	exit_side = _spec.exit
	enter_radius = 8.5
	super()


func _build() -> void:
	var m: Node3D = load("res://assets/models/craft/%s.glb" % _spec.mesh).instantiate()
	_hull.add_child(m)
	CarModel.real_paint(m, color)
