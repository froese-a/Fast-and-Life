class_name RepairPacks
extends Node3D
## Seltene Reparaturpakete, die in der Stadt herumliegen. Wer eines einsammelt,
## hat es im Gepäck. Bei 100 % Schaden wird das Auto damit automatisch repariert.

signal collected

const COUNT := 3                  ## so viele liegen gleichzeitig herum
const RESPAWN_TIME := 240.0       ## Sekunden, bis ein eingesammeltes Paket ersetzt wird
const PICKUP_DIST := 3.0

var city: City
var player: Node3D
var _packs: Array[Node3D] = []
var _timers: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _spin := 0.0


func setup(c: City) -> void:
	city = c
	_rng.randomize()
	for i in COUNT:
		_spawn()


func _spawn() -> void:
	var b := city.bounds()
	var p := Vector3(b.position.x + _rng.randf() * b.size.x, 0.0, b.position.y + _rng.randf() * b.size.y)
	var pose: Dictionary = city.nearest_road_pose(p)
	var pos: Vector3 = pose.pos + Vector3(_rng.randf_range(-1.5, 1.5), 0.0, _rng.randf_range(-1.5, 1.5))
	var n := _make_crate()
	add_child(n)
	n.global_position = pos + Vector3(0, 1.0, 0)
	_packs.append(n)


func _make_crate() -> Node3D:
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.55, 0.7)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 1.0, 0.45)
	mat.emission_energy_multiplier = 0.6
	box.material_override = mat
	root.add_child(box)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.1, 0.8, 0.3)
	red.emission_enabled = true
	red.emission = Color(0.1, 0.9, 0.3)
	for dims in [Vector3(0.45, 0.58, 0.14), Vector3(0.14, 0.58, 0.45)]:
		var cross := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = dims
		cross.mesh = cm
		cross.material_override = red
		root.add_child(cross)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 1.0, 0.5)
	glow.omni_range = 7.0
	glow.light_energy = 1.2
	root.add_child(glow)
	return root


func _process(delta: float) -> void:
	_spin += delta
	var i := _packs.size() - 1
	while i >= 0:
		var n := _packs[i]
		n.rotation.y = _spin * 1.6
		n.position.y += sin(_spin * 2.0 + i) * delta * 0.15
		if player != null and n.global_position.distance_to(player.global_position) < PICKUP_DIST:
			n.queue_free()
			_packs.remove_at(i)
			_timers.append(RESPAWN_TIME)
			collected.emit()
		i -= 1
	for k in range(_timers.size() - 1, -1, -1):
		_timers[k] -= delta
		if _timers[k] <= 0.0:
			_timers.remove_at(k)
			_spawn()


func nearest_distance(p: Vector3) -> float:
	var d := INF
	for n in _packs:
		d = minf(d, n.global_position.distance_to(p))
	return d
