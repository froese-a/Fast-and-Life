class_name Track
extends Node3D
## Die Teststrecke: eine geschlossene Runde in der Wüste vor Las Vegas.
## Die Straße wird aus einer Kurve (Curve3D) im Code erzeugt.

const ROAD_WIDTH := 14.0
const CURB_WIDTH := 1.2
const SAMPLE_STEP := 2.5

## Eckpunkte der Strecke (x, z) in Metern. Die Kurve läuft weich hindurch.
const POINTS := [
	Vector2(0, -150), Vector2(120, -160), Vector2(200, -120), Vector2(220, -40),
	Vector2(170, 20), Vector2(100, 30), Vector2(60, 80), Vector2(90, 150),
	Vector2(40, 200), Vector2(-60, 190), Vector2(-120, 130), Vector2(-100, 60),
	Vector2(-170, 10), Vector2(-200, -80), Vector2(-140, -140),
]

## Rennbahn zum Online-Spielen: länger und schneller, mit zwei langen Geraden
const POINTS_ONLINE := [
	Vector2(0, -180), Vector2(140, -182), Vector2(260, -165), Vector2(320, -95), Vector2(300, -10),
	Vector2(220, 25), Vector2(130, 0), Vector2(50, 20), Vector2(30, 100), Vector2(90, 160),
	Vector2(190, 165), Vector2(250, 215), Vector2(215, 285), Vector2(110, 300), Vector2(-10, 285),
	Vector2(-90, 220), Vector2(-110, 130), Vector2(-170, 70), Vector2(-260, 60), Vector2(-320, 0),
	Vector2(-325, -90), Vector2(-260, -160), Vector2(-140, -180),
]

var curve := Curve3D.new()
var length := 0.0


func _ready() -> void:
	_build_curve()
	if not Gfx.has_track:
		return       # Karte ohne Rennstrecke: is_on_road ist überall falsch
	_build_road_mesh()
	_build_start_line()


func _build_curve() -> void:
	# Catmull-Rom-Spline als Bezier: weiche Kurven durch alle Punkte.
	var points := POINTS_ONLINE if Gfx.online == "rennbahn" else POINTS
	var n := points.size()
	curve.bake_interval = 1.0
	for i in n:
		var p := _p3(points[i])
		var prev := _p3(points[(i - 1 + n) % n])
		var next := _p3(points[(i + 1) % n])
		var t := (next - prev) / 6.0
		curve.add_point(p, -t, t)
	# Punkt 0 noch einmal ans Ende, damit die Runde geschlossen ist.
	var p0 := _p3(points[0])
	var t0 := (_p3(points[1]) - _p3(points[n - 1])) / 6.0
	curve.add_point(p0, -t0, t0)
	length = curve.get_baked_length()


func _p3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0.0, v.y)


## Position und Fahrtrichtung an einer Stelle der Strecke (in Metern ab Start).
func sample(offset: float) -> Dictionary:
	offset = fposmod(offset, length)
	var pos := curve.sample_baked(offset)
	var ahead := curve.sample_baked(fposmod(offset + 1.0, length))
	var behind := curve.sample_baked(fposmod(offset - 1.0, length))
	var dir := (ahead - behind)
	dir.y = 0.0
	return {"pos": pos, "dir": dir.normalized()}


## Wie weit (in Metern ab Start) ist ein Punkt entlang der Strecke?
func offset_of(world_pos: Vector3) -> float:
	var local := to_local(world_pos)
	local.y = 0.0
	return curve.get_closest_offset(local)


## Abstand eines Punktes zur Straßenmitte.
func distance_to_center(world_pos: Vector3) -> float:
	if not Gfx.has_track:
		return INF
	var local := to_local(world_pos)
	local.y = 0.0
	return local.distance_to(curve.get_closest_point(local))


func is_on_road(world_pos: Vector3) -> bool:
	return distance_to_center(world_pos) <= ROAD_WIDTH * 0.5 + CURB_WIDTH


func _build_road_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var asphalt := Color(0.28, 0.28, 0.3)
	var line := Color(0.92, 0.92, 0.88)
	var red := Color(0.85, 0.12, 0.1)
	var white := Color(0.95, 0.95, 0.95)
	var half := ROAD_WIDTH * 0.5
	# Querschnitt: [von, bis, Farbe] (Abstand von der Mitte, negativ = links)
	var steps := int(ceil(length / SAMPLE_STEP))
	var prev: Array = []
	for i in steps + 1:
		var s := sample(i * SAMPLE_STEP)
		var pos: Vector3 = s.pos
		var right: Vector3 = s.dir.cross(Vector3.UP).normalized()
		var stripe := (i / 2) % 2 == 0
		var curb_col := red if stripe else white
		var bands := [
			[-half - CURB_WIDTH, -half, curb_col, 0.035],
			[-half, -half + 0.3, line, 0.03],
			[-half + 0.3, half - 0.3, asphalt, 0.03],
			[half - 0.3, half, line, 0.03],
			[half, half + CURB_WIDTH, curb_col, 0.035],
		]
		# Gestrichelte Mittellinie (in der Lücke asphaltfarben)
		bands.append([-0.15, 0.15, line if (i / 3) % 2 == 0 else asphalt, 0.04])
		var cur := []
		for b in bands.size():
			var a: Vector3 = pos + right * bands[b][0] + Vector3.UP * bands[b][3]
			var c: Vector3 = pos + right * bands[b][1] + Vector3.UP * bands[b][3]
			cur.append([a, c])
			if not prev.is_empty():
				_quad(st, prev[b][0], prev[b][1], c, a, bands[b][2])
		prev = cur
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


func _build_start_line() -> void:
	var s := sample(0.0)
	var pos: Vector3 = s.pos
	var dir: Vector3 = s.dir
	var right := dir.cross(Vector3.UP).normalized()
	var basis := Basis(right, Vector3.UP, -dir)
	# Schachbrett-Startlinie
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.05)
	var whitem := StandardMaterial3D.new()
	whitem.albedo_color = Color(0.95, 0.95, 0.95)
	var cells := 14
	var cw := ROAD_WIDTH / cells
	for row in 2:
		for col in cells:
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(cw, 0.02, cw)
			box.mesh = bm
			box.material_override = black if (row + col) % 2 == 0 else whitem
			var lx := -ROAD_WIDTH * 0.5 + cw * (col + 0.5)
			var lz := (row - 0.5) * cw
			box.position = pos + right * lx + dir * lz + Vector3.UP * 0.045
			box.basis = basis
			box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(box)
	# Torbogen mit Neon-Schriftzug
	var gantry := Node3D.new()
	gantry.transform = Transform3D(basis, pos)
	add_child(gantry)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.2, 0.24)
	steel.metallic = 0.7
	steel.roughness = 0.35
	for side in [-1, 1]:
		var pillar := _box(Vector3(0.8, 8.0, 0.8), steel)
		pillar.position = Vector3(side * (ROAD_WIDTH * 0.5 + 2.0), 4.0, 0)
		gantry.add_child(pillar)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.8, 8.0, 0.8)
		cs.shape = shape
		body.add_child(cs)
		body.position = pillar.position
		gantry.add_child(body)
	var beam := _box(Vector3(ROAD_WIDTH + 4.8, 1.6, 0.6), steel)
	beam.position = Vector3(0, 7.6, 0)
	gantry.add_child(beam)
	for face in [1, -1]:
		var label := Label3D.new()
		label.text = "FAST AND LIFE"
		label.font_size = 96
		label.outline_size = 18
		label.pixel_size = 0.012
		label.modulate = Color(1.0, 0.25, 0.75)
		label.outline_modulate = Color(0.25, 0.0, 0.2)
		label.position = Vector3(0, 7.6, 0.32 * face)
		if face == -1:
			label.rotation.y = PI
		label.shaded = false
		gantry.add_child(label)


func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi
