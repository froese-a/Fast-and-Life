class_name AirFleet
extends Node3D
## Alle Flugzeuge und Hubschrauber auf Flughafen und Hafen. Wer eins stehen lässt und
## weggeht, findet es später wieder an seinem Platz.

const RETURN_DIST := 400.0

var main: Node3D
var list: Array[Aircraft] = []
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func add_spots(spots: Array) -> Array[Aircraft]:
	var out: Array[Aircraft] = []
	for s in spots:
		var a := Aircraft.new()
		a.kind = s.kind
		a.color = s.color
		a.main = main
		a.position = s.pos
		a.rotation.y = s.yaw
		add_child(a)
		list.append(a)
		out.append(a)
	return out


func near(p: Vector3) -> Aircraft:
	var best: Aircraft = null
	var bd := 3.2
	for a in list:
		if a.is_player or a.crashed:
			continue
		var d := a.distance_from(p)
		if d < bd:
			bd = d
			best = a
	return best


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < 2.0 or main == null or main.avatar == null:
		return
	_t = 0.0
	for a in list:
		if not a.is_player and not a.crashed and a.global_position.distance_to(a.home.origin) > 30.0 \
				and a.global_position.distance_to(main.avatar.global_position) > RETURN_DIST:
			a.reset_home()
