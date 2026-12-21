class_name CarModel
extends RefCounted
## Hilfen für die 3D-Automodelle (Kenney Car Kit, CC0).

const PAINT_SHADER := preload("res://scripts/car_paint.gdshader")
## Supersportwagen: Khronos Car Concept (CC BY 4.0, aufbereitet mit tools/build_concept_car.gd).
## Die leichte Version ist für Bots und geparkte Autos.
const REAL_PAINT_SHADER := preload("res://scripts/car_paint_real.gdshader")
const REAL := "res://assets/models/cars/concept.glb"
const REAL_LITE := "res://assets/models/cars/concept_lite.glb"


## Pfad zum Automodell. "concept" (Supersportwagen) gibt es voll (detail) und leicht.
## Alle anderen sind erfundene Alltagsautos aus OpenX Assets (assets/models/cars/real/).
static func car_path(mesh: String, detail := true) -> String:
	if mesh == "concept":
		return REAL if detail else REAL_LITE
	return "res://assets/models/cars/%s.glb" % mesh


static func is_real(scene: Node) -> bool:
	return scene.find_child("chassis", true, false) != null


## Eigene Kopie eines Materials der Karosserie (z. B. "Paint", "Brakelight") an allen Stellen einsetzen
static func real_material(scene: Node, mat_name: String) -> StandardMaterial3D:
	var out: StandardMaterial3D = null
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si) as StandardMaterial3D
			if m and m.resource_name == mat_name:
				if out == null:
					out = m.duplicate()
				mi.set_surface_override_material(si, out)
	return out


## Lackfarbe auf das realistische Modell (mit Schmutz und Beulen wie beim alten Lack)
static func real_paint(scene: Node, col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = REAL_PAINT_SHADER
	m.set_shader_parameter("paint", col)
	var found := false
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var sm: Material = mi.mesh.surface_get_material(si)
			if sm and sm.resource_name == "Paint":
				mi.set_surface_override_material(si, m)
				found = true
	return m if found else null


## Umriss eines Modells (alle Meshes zusammen), in Modell-Koordinaten
static func aabb(root: Node3D) -> AABB:
	var acc := [null]
	_aabb(root, Transform3D(), acc)
	return acc[0] if acc[0] != null else AABB(Vector3(-0.7, 0, -1.3), Vector3(1.4, 1.3, 2.6))


static func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	for c in n.get_children():
		var t := xf
		if c is Node3D:
			t = xf * c.transform
		if c is MeshInstance3D and c.mesh:
			var a: AABB = t * c.mesh.get_aabb()
			acc[0] = a if acc[0] == null else acc[0].merge(a)
		_aabb(c, t, acc)


## Lack-Material: key ist die Grundfarbe des Modells als Hex ("" = nicht umfärben)
static func paint_material(scene: Node, key: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PAINT_SHADER
	var body := scene.find_child("body", true, false) as MeshInstance3D
	if body and body.mesh:
		var src := body.mesh.surface_get_material(0) as BaseMaterial3D
		if src:
			mat.set_shader_parameter("tex", src.albedo_texture)
	mat.set_shader_parameter("recolor", key != "")
	if key != "":
		var k := Color.html(key)
		mat.set_shader_parameter("key_hsv", Vector3(k.h, k.s, k.v))
	return mat


static var _mesh_cache := {}

## Alle Meshes einer .glb-Datei zu einem Mesh zusammenfassen (für MultiMesh)
static func merged_mesh(path: String) -> ArrayMesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var root: Node3D = load(path).instantiate()
	var tools := {}     # Material -> SurfaceTool
	_collect(root, Transform3D(), tools)
	var out := ArrayMesh.new()
	for mat in tools:
		var st: SurfaceTool = tools[mat]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	root.free()
	_mesh_cache[path] = out
	return out


static func _collect(n: Node, xf: Transform3D, tools: Dictionary) -> void:
	for c in n.get_children():
		var t := xf
		if c is Node3D:
			t = xf * c.transform
		if c is MeshInstance3D and c.mesh:
			for si in c.mesh.get_surface_count():
				var mat: Material = c.get_active_material(si)
				if not tools.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					tools[mat] = st
				tools[mat].append_from(c.mesh, si, t)
		_collect(c, t, tools)


static var _puff: GradientTexture2D

## Weiche, runde Rauch-/Feuerwolke als Textur (ohne sie sind Partikel eckige Kästen)
static func puff_texture() -> GradientTexture2D:
	if _puff == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_puff = GradientTexture2D.new()
		_puff.gradient = g
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
		_puff.width = 64
		_puff.height = 64
	return _puff


## Fahrersitz je Modell: [vorn/hinten als Anteil der Länge, Hüfthöhe als Anteil der Höhe]
const DRIVER_SEAT := {
	"concept": Vector2(-0.02, 0.3),
	"van_1992": Vector2(0.27, 0.37),
	"suv_1965": Vector2(-0.02, 0.4),
	"compact_2007": Vector2(0.02, 0.42),
}


static func driver_seat(mesh: String) -> Vector2:
	return DRIVER_SEAT.get(mesh.get_file(), Vector2(0.04, 0.34))
