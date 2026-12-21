class_name Mine
extends Node3D
## Bergwerk am Westrand: Plateau mit Anlage, daneben ein stufenförmiger Tagebau.
## Das Gelände dafür macht Terrain, hier stehen die Gebäude, Silos und Erzhaufen.

var _body: StaticBody3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 99
	_body = StaticBody3D.new()
	add_child(_body)
	var c := Terrain.MINE_C
	# Anlage auf dem Plateau (y = 0)
	_building(Vector3(c.x + 10, 0, c.y + 50), Vector3(34, 9, 18), Color(0.55, 0.57, 0.6))     # Werkhalle
	_building(Vector3(c.x - 50, 0, c.y + 55), Vector3(14, 7, 10), Color(0.8, 0.75, 0.6))      # Verwaltung
	_building(Vector3(c.x - 50, 0, c.y + 30), Vector3(10, 5, 8), Color(0.85, 0.8, 0.65))      # Kantine
	for k in 3:
		_silo(Vector3(c.x + 55 + k * 13, 0, c.y - 10), 5.5, 22.0)
	_headframe(Vector3(c.x - 10, 0, c.y - 30))
	for k in 5:
		_pile(Vector3(c.x + 20 + _rng.randf_range(-35, 35), 0, c.y - 60 + _rng.randf_range(-12, 12)), _rng.randf_range(7, 13))
	for k in 3:
		_truck(Vector3(c.x - 60 + k * 16, 0, c.y - 15), _rng.randf_range(-0.3, 0.3))
	_conveyor(Vector3(c.x + 20, 0, c.y - 85), Vector3(c.x + 40, 0, c.y - 20))
	_tunnel(Vector3(c.x - 78, 0, c.y - 8))
	# Schild an der Zufahrt
	var sign_mesh := _box(Vector3(14, 3, 0.5), Vector3(c.x - 100, 6.0, c.y + 74), Color(0.9, 0.75, 0.1))
	add_child(sign_mesh)
	for sx in [-6.0, 6.0]:
		add_child(_box(Vector3(0.6, 6, 0.6), Vector3(c.x - 100 + sx, 3.0, c.y + 74), Color(0.3, 0.3, 0.32)))
	var lbl := Label3D.new()
	lbl.text = "BERGWERK  Dune Rock Mining"
	lbl.font_size = 56
	lbl.pixel_size = 0.018
	lbl.modulate = Color(0.1, 0.08, 0.02)
	lbl.position = Vector3(c.x - 100, 6.0, c.y + 74.35)
	lbl.rotation.y = 0.0
	add_child(lbl)


func _mat(col: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(col)
	mi.mesh = bm
	mi.position = pos
	return mi


func _collide(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	_body.add_child(cs)


func _building(base: Vector3, size: Vector3, col: Color) -> void:
	add_child(_box(size, base + Vector3(0, size.y * 0.5, 0), col))
	add_child(_box(size + Vector3(0.6, 0.5, 0.6), base + Vector3(0, size.y + 0.25, 0), col.darkened(0.25)))   # Dach
	add_child(_box(Vector3(size.x * 0.7, 0.2, 0.1), base + Vector3(0, size.y * 0.6, size.z * 0.5 + 0.05), Color(0.2, 0.3, 0.4)))  # Fensterband
	_collide(size, base + Vector3(0, size.y * 0.5, 0))


func _silo(base: Vector3, r: float, h: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.material = _mat(Color(0.7, 0.72, 0.74), 0.5)
	mi.mesh = cm
	mi.position = base + Vector3(0, h * 0.5, 0)
	add_child(mi)
	var cap := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = r
	cone.height = 4.0
	cone.material = _mat(Color(0.5, 0.5, 0.55))
	cap.mesh = cone
	cap.position = base + Vector3(0, h + 2.0, 0)
	add_child(cap)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = base + Vector3(0, h * 0.5, 0)
	_body.add_child(cs)


func _headframe(base: Vector3) -> void:
	# Fördergerüst: zwei schräge Stützen, Rad oben, Maschinenhaus
	var steel := Color(0.25, 0.27, 0.3)
	for sx in [-1.0, 1.0]:
		var leg := _box(Vector3(1.0, 34, 1.0), base + Vector3(sx * 5.0, 17, 0), steel)
		leg.rotation.z = -sx * 0.12
		add_child(leg)
	add_child(_box(Vector3(12, 1.2, 1.2), base + Vector3(0, 34, 0), steel))
	for k in 3:
		add_child(_box(Vector3(10, 0.6, 0.6), base + Vector3(0, 8 + k * 9, 0), steel))
	var wheel := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 4.0
	wm.bottom_radius = 4.0
	wm.height = 0.8
	wm.material = _mat(Color(0.8, 0.5, 0.1))
	wheel.mesh = wm
	wheel.rotation.z = PI * 0.5
	wheel.position = base + Vector3(0, 35.5, 0)
	add_child(wheel)
	_building(base + Vector3(0, 0, 14), Vector3(12, 6, 8), Color(0.5, 0.52, 0.56))
	_collide(Vector3(12, 34, 3), base + Vector3(0, 17, 0))


func _pile(base: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = r
	cm.height = r * 0.8
	cm.radial_segments = 10
	cm.material = _mat(Color(0.28, 0.24, 0.22) if _rng.randf() < 0.6 else Color(0.5, 0.36, 0.25), 1.0)
	mi.mesh = cm
	mi.position = base + Vector3(0, r * 0.4, 0)
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r * 0.6
	sh.height = r * 0.7
	cs.shape = sh
	cs.position = mi.position
	_body.add_child(cs)


func _truck(base: Vector3, yaw: float) -> void:
	# Großer gelber Muldenkipper (einfach aus Kisten und Rädern)
	var t := Node3D.new()
	t.position = base
	t.rotation.y = yaw
	add_child(t)
	t.add_child(_box(Vector3(5.5, 1.2, 9), Vector3(0, 2.2, 0), Color(0.95, 0.75, 0.1)))
	t.add_child(_box(Vector3(5.2, 2.0, 5), Vector3(0, 3.6, -1.6), Color(0.9, 0.7, 0.08)))
	t.add_child(_box(Vector3(4.0, 2.2, 2.2), Vector3(0, 3.7, 3.3), Color(0.95, 0.75, 0.1)))
	t.add_child(_box(Vector3(3.6, 0.9, 0.1), Vector3(0, 4.0, 4.45), Color(0.15, 0.2, 0.3)))
	for sx in [-2.5, 2.5]:
		for sz in [-3.0, 3.2]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.6
			cm.bottom_radius = 1.6
			cm.height = 1.2
			cm.material = _mat(Color(0.08, 0.08, 0.09), 0.9)
			w.mesh = cm
			w.rotation.z = PI * 0.5
			w.position = Vector3(sx, 1.6, sz)
			t.add_child(w)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5.6, 4.6, 9.2)
	cs.shape = bs
	cs.position = base + Vector3(0, 2.8, 0)
	cs.rotation.y = yaw
	_body.add_child(cs)


func _conveyor(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	var belt := _box(Vector3(2.0, 0.6, len), mid + Vector3(0, 6, 0), Color(0.2, 0.2, 0.22))
	belt.look_at_from_position(belt.position, b + Vector3(0, 6, 0))
	add_child(belt)
	for k in 5:
		var p := a.lerp(b, k / 4.0)
		add_child(_box(Vector3(0.6, 6, 0.6), p + Vector3(0, 3, 0), Color(0.35, 0.35, 0.38)))


func _tunnel(base: Vector3) -> void:
	# Stolleneingang: Holzrahmen vor einer dunklen Öffnung (steht am Plateaurand)
	var wood := Color(0.42, 0.28, 0.14)
	add_child(_box(Vector3(1.2, 6, 1.2), base + Vector3(-4, 3, 0), wood))
	add_child(_box(Vector3(1.2, 6, 1.2), base + Vector3(4, 3, 0), wood))
	add_child(_box(Vector3(10.5, 1.2, 1.4), base + Vector3(0, 6.3, 0), wood))
	add_child(_box(Vector3(7, 5.5, 0.4), base + Vector3(0, 2.8, -0.3), Color(0.02, 0.02, 0.03)))
	for k in 6:
		add_child(_box(Vector3(2.6, 0.12, 0.3), base + Vector3(0, 0.07, 3 + k * 3.0), Color(0.3, 0.3, 0.32)))
	_collide(Vector3(7, 5.5, 0.6), base + Vector3(0, 2.8, -0.3))
