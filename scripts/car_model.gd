class_name CarModel
extends RefCounted
## Hilfen für die 3D-Automodelle (Kenney Car Kit, CC0).

const PAINT_SHADER := preload("res://scripts/car_paint.gdshader")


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
