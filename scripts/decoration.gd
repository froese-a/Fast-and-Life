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
	if Gfx.has_track:
		_build_tire_stacks()


func _free_spot(min_dist: float, radius: float) -> Vector3:
	if Gfx.small_map:
		return _free_hill_spot()
	for attempt in 30:
		var p := Vector3(_rng.randf_range(-radius, radius), 0, _rng.randf_range(-radius, radius))
		if track.distance_to_center(p) <= min_dist:
			continue
		if Terrain.is_site(p.x, p.z, 12.0):
			continue
		p.y = Terrain.height(p.x, p.z)
		if p.y < Terrain.WATER_Y + 0.4:
			continue
		if city and city.bounds().grow(25.0).has_point(Vector2(p.x, p.z)):
			continue
		if city and absf(p.x - City.CONNECTOR_X) < min_dist and p.z < City.CONNECTOR_Z_END + 10.0:
			continue
		return p
	return Vector3(0, -30, 0)


## Kleine Karte: Felsen und Kakteen nur auf den Hügeln rund um die Stadt
func _free_hill_spot() -> Vector3:
	for attempt in 60:
		var p := Vector3(_rng.randf_range(Terrain.X0 + 10.0, Terrain.X1 - 10.0), 0, _rng.randf_range(Terrain.Z0 + 10.0, Terrain.Z1 - 10.0))
		p.y = Terrain.height(p.x, p.z)
		if p.y > 0.8:
			return p
	return Vector3(0, -30, 0)


func _build_rocks_and_cacti() -> void:
	# 3D-Modelle aus dem Kenney Nature Kit (CC0)
	var rock_paths := ["rock_largeA", "rock_largeB", "rock_tallA"]
	var rock_mms := []
	var rocks_count := 110 if Gfx.small_map else 160
	var cacti_count := 120 if Gfx.small_map else 140
	for rk in rock_paths.size():
		var rp: String = rock_paths[rk]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CarModel.merged_mesh("res://assets/models/nature/%s.glb" % rp)
		mm.instance_count = (rocks_count - rk + rock_paths.size() - 1) / rock_paths.size()
		rock_mms.append(mm)
	var cactus_paths := ["cactus_tall", "cactus_short"]
	var cactus_mms := []
	for cp in cactus_paths:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CarModel.merged_mesh("res://assets/models/nature/%s.glb" % cp)
		mm.instance_count = cacti_count / 2
		cactus_mms.append(mm)

	var body := StaticBody3D.new()
	add_child(body)
	for i in rocks_count:
		var p := _free_spot(22.0, 600.0)
		var s := _rng.randf_range(0.8, 4.5)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * _rng.randf_range(1.6, 2.6), s * _rng.randf_range(1.6, 2.6), s * 2.0))
		rock_mms[i % rock_mms.size()].set_instance_transform(i / rock_mms.size(), Transform3D(b, p - Vector3.UP * 0.1))
		if Gfx.small_map or p.length() < 330.0:
			var cs := CollisionShape3D.new()
			var sh := SphereShape3D.new()
			sh.radius = s * 0.7
			cs.shape = sh
			cs.position = p
			body.add_child(cs)
	for i in cacti_count:
		var p := _free_spot(18.0, 500.0)
		var h := _rng.randf_range(0.6, 1.4)
		var sc := 5.5 * h
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
		cactus_mms[i % 2].set_instance_transform(i / 2, Transform3D(b, p))
		if Gfx.small_map or p.length() < 330.0:
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.4
			sh.height = 4.0 * h
			cs.shape = sh
			cs.position = p + Vector3.UP * 2.0 * h
			body.add_child(cs)

	for mm in rock_mms + cactus_mms:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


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
