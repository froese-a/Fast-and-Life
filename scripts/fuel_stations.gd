class_name FuelStations
extends Node3D
## Tankstellen von "Dune Oil" (erfundene Marke, auch an der Börse).
## Der Literpreis hängt am Aktienkurs von Dune Oil.

const NAME := "Dune Oil Tankstelle"
const COLOR := Color(1.0, 0.55, 0.15)
const TOW_PRICE := 250

var stations: Array[Vector3] = []


func setup(points: Array[Vector3], dirs: Array[Vector3]) -> void:
	for k in points.size():
		_build(points[k], dirs[k])
		stations.append(points[k])


## Nächste Tankstelle zu p
func nearest(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for s in stations:
		var d := s.distance_to(p)
		if d < bd:
			bd = d
			best = s
	return best


func near(p: Vector3, max_dist := 11.0) -> bool:
	return nearest(p).distance_to(p) < max_dist


static func price_per_liter(market: Market) -> float:
	var dune := market.price("DUNE") if market else 60.0
	return clampf(1.6 * dune / 60.0, 0.9, 4.0)


func _build(pos: Vector3, dir: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), pos)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.9, 0.88)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.15, 0.17)
	var orange := StandardMaterial3D.new()
	orange.albedo_color = COLOR
	orange.emission_enabled = true
	orange.emission = COLOR
	orange.emission_energy_multiplier = 1.8
	# Dach auf vier Säulen
	_box(root, Vector3(14, 0.6, 10), Vector3(0, 5.2, 0), white)
	_box(root, Vector3(14.2, 0.35, 10.2), Vector3(0, 4.85, 0), orange)
	for x in [-5.5, 5.5]:
		for z in [-3.5, 3.5]:
			_box(root, Vector3(0.4, 4.9, 0.4), Vector3(x, 2.45, z), white)
	# Zapfsäulen
	for x in [-3.0, 3.0]:
		_box(root, Vector3(0.9, 1.6, 0.6), Vector3(x, 0.8, 0), dark)
		_box(root, Vector3(0.92, 0.3, 0.62), Vector3(x, 1.45, 0), orange)
	# Leuchtschild
	var sign := Label3D.new()
	sign.text = "DUNE OIL"
	sign.font_size = 160
	sign.pixel_size = 0.012
	sign.modulate = Color(1, 0.7, 0.3)
	sign.outline_size = 24
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.position = Vector3(0, 7.0, 0)
	root.add_child(sign)
	# Kollision für die Säulen
	var body := StaticBody3D.new()
	root.add_child(body)
	for x in [-5.5, 5.5]:
		for z in [-3.5, 3.5]:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(0.4, 4.9, 0.4)
			cs.shape = sh
			cs.position = Vector3(x, 2.45, z)
			body.add_child(cs)
	for x in [-3.0, 3.0]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.9, 1.6, 0.6)
		cs.shape = sh
		cs.position = Vector3(x, 0.8, 0)
		body.add_child(cs)
	# Boden
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 16)
	pad.mesh = pm
	var padm := StandardMaterial3D.new()
	padm.albedo_color = Color(0.32, 0.31, 0.33)
	pad.material_override = padm
	pad.position = Vector3(0, 0.02, 0)
	root.add_child(pad)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
