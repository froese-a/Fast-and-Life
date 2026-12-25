class_name BoatWake
extends Node3D
## Schaum und Gischt eines Boots: Kielwasser als breiter werdendes Band, Bugwelle an beiden Seiten,
## Spritzer beim Aufprall.
## Entsteht erst, wenn das Boot in der Nähe fährt.

const SHOW_DIST := 160.0
static var _foam_mat: StandardMaterial3D
static var _spray_mat: StandardMaterial3D

const LIFE := 3.6             ## so lange (s) bleibt das Kielwasser sichtbar
const GAP := 1.0              ## Abstand (m) zwischen zwei Punkten des Bands
const ACROSS := [[-1.0, 0.0], [-0.72, 0.85], [0.0, 0.45], [0.72, 0.85], [1.0, 0.0]]     ## quer: Lage, Deckkraft

var _boat: Boat
var _trail: MeshInstance3D
var _bow: Array[CPUParticles3D] = []
## Spur des Hecks, neueste zuletzt: [Ort, Richtung quer, Alter, Stärke, zurückgelegter Weg]
var _pts: Array = []
var _way := 0.0


func setup(b: Boat) -> void:
	_boat = b


## In jedem Schritt: Spur verlängern und altern lassen, Bugwelle je nach Tempo
func update(delta: float) -> void:
	var v := absf(_boat.speed)
	var on := v > 1.5 and _near()
	if _trail == null:
		if not on:
			return
		_create()
	for p in _pts:
		p[2] += delta
	while not _pts.is_empty() and _pts[0][2] > LIFE:
		_pts.pop_front()
	if on:
		var at := _boat.global_position - _boat.global_basis.z * _boat.stern * 0.95 * signf(_boat.speed)
		at.y = Terrain.WATER_Y + 0.04
		var far: float = INF if _pts.is_empty() else at.distance_to(_pts[-1][0])
		if far > 8.0:
			_pts.clear()          # versetzt worden
		if far > GAP:
			_way += minf(far, GAP * 2.0)
			_pts.append([at, _boat.global_basis.x, 0.0, clampf(v / 9.0, 0.2, 1.25), _way])
	var k := clampf(v / 18.0, 0.0, 1.0)
	for i in _bow.size():
		var s := _bow[i]
		s.emitting = on and _boat.speed > 5.0
		if s.emitting:
			# Tröpfchen fliegen zur Seite und ein Stück mit dem Boot mit
			var dir := Vector3((-1.0 if i == 0 else 1.0) * (1.4 + 2.2 * k), 1.0 + 1.6 * k, _boat.speed * 0.55)
			s.direction = dir.normalized()
			s.initial_velocity_min = dir.length() * 0.8
			s.initial_velocity_max = dir.length() * 1.15
			s.color = Color(1, 1, 1, 0.3 + 0.5 * k)


func _process(_delta: float) -> void:
	if _trail == null or (_pts.size() < 2 and _trail.mesh == null):
		return
	_trail.mesh = _ribbon()


func _ribbon() -> ArrayMesh:
	var n := _pts.size()
	if n < 2:
		return null
	var m := ACROSS.size()
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n:
		var p: Array = _pts[i]
		var age: float = p[2] / LIFE
		var half: float = _boat.half_width * (0.75 + 1.7 * sqrt(age))
		var fade: float = p[3] * (1.0 - age) * (0.0 if i == 0 else 1.0)
		for q in ACROSS:
			verts.append(p[0] + p[1] * half * q[0])
			cols.append(Color(1, 1, 1, fade * lerpf(q[1], q[1] * q[1] * 1.2, age)))
			uvs.append(Vector2(q[0] * half * 0.3, p[4] * 0.3))
		if i > 0:
			for j in m - 1:
				var a := (i - 1) * m + j
				idx.append_array([a, a + 1, a + m, a + 1, a + m + 1, a + m])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func _near() -> bool:
	if _boat.is_player or _boat.main == null:
		return true
	return _boat.main.avatar != null and _boat.main.avatar.global_position.distance_squared_to(_boat.global_position) < SHOW_DIST * SHOW_DIST


## Fleckiger Schaum, nahtlos wiederholbar
static func _foam_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.045
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.fractal_octaves = 3
	var src := noise.get_seamless_image(128, 128)
	var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.12, 0.75, src.get_pixel(x, y).r)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _materials() -> void:
	if _foam_mat != null:
		return
	_foam_mat = StandardMaterial3D.new()
	_foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam_mat.vertex_color_use_as_albedo = true
	_foam_mat.albedo_color = Color(0.9, 0.96, 1.0)
	_foam_mat.disable_fog = true
	_foam_mat.albedo_texture = _foam_texture()
	_foam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_foam_mat.render_priority = 1        # über dem durchsichtigen Wasser
	_spray_mat = _foam_mat.duplicate()
	_spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_spray_mat.albedo_texture = CarModel.puff_texture()
	_spray_mat.render_priority = 2


func _emitter(amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _spray_mat
	p.mesh = q
	p.amount = maxi(amount / 2, 4) if Gfx.low or Gfx.is_mobile() else amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	return p


func _create() -> void:
	_materials()
	_trail = MeshInstance3D.new()
	_trail.top_level = true
	_trail.material_override = _foam_mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	_trail.global_transform = Transform3D()
	for side in [-1.0, 1.0]:
		var s := _emitter(60, 0.45, 0.16 + _boat.half_width * 0.05)
		s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		s.emission_box_extents = Vector3(0.12, 0.04, _boat.bow * 0.28)
		s.spread = 12.0
		s.gravity = Vector3(0, -9.0, 0)
		s.scale_amount_min = 0.5
		s.scale_amount_max = 1.7
		s.position = Vector3(side * _boat.half_width * 0.85, 0.08, _boat.bow * 0.2)
		add_child(s)
		_bow.append(s)


## Einmaliger Spritzer an der Stelle at, je härter der Aufprall (m/s), desto höher
func splash(at: Vector3, hard: float) -> void:
	if not _near():
		return
	_materials()
	var p := _emitter(90, 0.9, 0.3)
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = clampf(2.0 + hard * 0.5, 3.0, 8.0)
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	p.color = Color(0.95, 0.98, 1.0, 0.7)
	p.top_level = true
	add_child(p)
	p.global_position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.emitting = true
	p.finished.connect(p.queue_free)
