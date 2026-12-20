class_name Decoration
extends Node3D
## Wüsten-Deko rund um die Strecke: Felsen, Kakteen, Reifenstapel
## (die Stadt selbst baut City).

var track: Track
var city: City
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2026
	_build_rocks_and_cacti()
	_build_tire_stacks()


func _free_spot(min_dist: float, radius: float) -> Vector3:
	for attempt in 30:
		var p := Vector3(_rng.randf_range(-radius, radius), 0, _rng.randf_range(-radius, radius))
		if track.distance_to_center(p) <= min_dist:
			continue
		if city and city.bounds().grow(25.0).has_point(Vector2(p.x, p.z)):
			continue
		if city and absf(p.x - City.CONNECTOR_X) < min_dist and p.z < City.CONNECTOR_Z_END + 10.0:
			continue
		return p
	return Vector3(radius, 0, radius)


func _build_rocks_and_cacti() -> void:
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.62, 0.4, 0.28)
	rock_mat.roughness = 0.95
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.4
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	rock_mesh.material = rock_mat

	var cactus_mat := StandardMaterial3D.new()
	cactus_mat.albedo_color = Color(0.25, 0.48, 0.24)
	var trunk := CapsuleMesh.new()
	trunk.radius = 0.35
	trunk.height = 4.0
	trunk.radial_segments = 8
	trunk.rings = 2
	trunk.material = cactus_mat

	var rocks := MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	rocks.mesh = rock_mesh
	rocks.instance_count = 160
	var cacti := MultiMesh.new()
	cacti.transform_format = MultiMesh.TRANSFORM_3D
	cacti.mesh = trunk
	cacti.instance_count = 140

	var body := StaticBody3D.new()
	add_child(body)
	for i in rocks.instance_count:
		var p := _free_spot(22.0, 600.0)
		var s := _rng.randf_range(0.8, 4.5)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * _rng.randf_range(0.8, 1.5), s * _rng.randf_range(0.5, 1.0), s))
		rocks.set_instance_transform(i, Transform3D(b, p + Vector3.UP * s * 0.2))
		if p.length() < 330.0:
			var cs := CollisionShape3D.new()
			var sh := SphereShape3D.new()
			sh.radius = s * 0.7
			cs.shape = sh
			cs.position = p
			body.add_child(cs)
	for i in cacti.instance_count:
		var p := _free_spot(18.0, 500.0)
		var h := _rng.randf_range(0.6, 1.4)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, h, 1))
		cacti.set_instance_transform(i, Transform3D(b, p + Vector3.UP * 2.0 * h))
		if p.length() < 330.0:
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.4
			sh.height = 4.0 * h
			cs.shape = sh
			cs.position = p + Vector3.UP * 2.0 * h
			body.add_child(cs)

	var mr := MultiMeshInstance3D.new()
	mr.multimesh = rocks
	add_child(mr)
	var mc := MultiMeshInstance3D.new()
	mc.multimesh = cacti
	add_child(mc)


func _build_tire_stacks() -> void:
	# Reifenstapel an der Außenseite enger Kurven als Orientierung
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.08)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.6
	mesh.bottom_radius = 0.6
	mesh.height = 1.2
	mesh.radial_segments = 12
	mesh.material = tire_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var spots: Array[Vector3] = []
	var step := 6.0
	var o := 0.0
	while o < track.length:
		var a := track.sample(o)
		var b := track.sample(o + 8.0)
		var turn: float = a.dir.signed_angle_to(b.dir, Vector3.UP)
		if absf(turn) > 0.07:
			var right: Vector3 = a.dir.cross(Vector3.UP).normalized()
			# Außenseite der Kurve
			var side := 1.0 if turn > 0.0 else -1.0
			spots.append(a.pos + right * side * (Track.ROAD_WIDTH * 0.5 + 6.0))
		o += step
	mm.instance_count = spots.size()
	var body := StaticBody3D.new()
	add_child(body)
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i] + Vector3.UP * 0.6))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.6
		sh.height = 1.2
		cs.shape = sh
		cs.position = spots[i] + Vector3.UP * 0.6
		body.add_child(cs)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)
