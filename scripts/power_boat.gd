class_name PowerBoat
extends Boat
## Sportboot (kind "speed") und Yacht (kind "yacht"). Sie gehören jemandem: wer sie will,
## muss das Schloss knacken (siehe Boat.owner_state und BoatTheft).

const SPECS := {
	"speed": {"mesh": "speedboat", "gas": 17.0, "sq": 0.012, "lin": 0.2, "turn": 1.35, "bow": 4.3, "half": 1.1, "lean": 0.02, "pitch": 0.13,
		"cam": 10.0, "cam_h": 3.2, "exit": 2.2, "seat": Vector3(0.45, 0.88, -0.35), "eye": Vector3(0.45, 1.75, -0.2), "stand": false},
	"yacht": {"mesh": "yacht", "gas": 9.0, "sq": 0.012, "lin": 0.25, "turn": 0.75, "bow": 6.2, "half": 1.9, "lean": 0.012, "pitch": 0.05,
		"cam": 15.0, "cam_h": 5.0, "exit": 3.2, "seat": Vector3(0, 0.96, -3.3), "eye": Vector3(0, 3.0, 0.4), "stand": true},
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
	lean = _spec.lean
	pitch_max = _spec.pitch
	float_y = 0.02
	cam_distance = _spec.cam
	cam_height = _spec.cam_h
	exit_side = _spec.exit
	enter_radius = 8.5
	super()


func eye() -> Vector3:
	return _spec.eye


func _build() -> void:
	var m: Node3D = load("res://assets/models/craft/%s.glb" % _spec.mesh).instantiate()
	_hull.add_child(m)
	CarModel.real_paint(m, color)


func _make_person() -> Node3D:
	if _spec.stand:
		var p := PersonModel.build(GameSettings.shirt_color(), Color(0.15, 0.15, 0.2))
		p.position = _spec.seat
		return p
	return PersonModel.build_rider({"hip": _spec.seat + Vector3(0, 0.1, 0), "lean": 0.0, "thigh": Vector3(0, 0.05, 1), "shin": Vector3(0, -0.8, 0.5),
		"arm": Vector3(0, -0.75, 0.6), "hand": Vector3(0, 0.1, 1.0), "spread": 0.1, "arm_in": 0.05, "hand_in": 0.1}, GameSettings.shirt_color())
