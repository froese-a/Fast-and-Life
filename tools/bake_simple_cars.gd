extends SceneTree
## Vereinfachte Autos für die Ferne: Karosserie und Räder eines Modells als EIN Mesh mit EINER
## Oberfläche (Farben als Vertexfarbe) und wenigen Dreiecken. Statt etwa 30 Zeichenaufrufen je
## Auto ist es dann nur noch einer. Alpha 0 = Lack (Farbe kommt vom Auto), 1 = feste Farbe.
## Nach dem Ändern eines Automodells neu ausführen:
##   godot --headless -s tools/bake_simple_cars.gd
## Höchstens so viele Dreiecke je Teil. Jedes Material wird einzeln vereinfacht, damit Blech und
## Scheiben keine Löcher bekommen.
const TRIS_PAINT := 3000
const TRIS_OTHER := 700


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(CarLod.DIR)
	var done := {}
	for id in CarData.MODELS:
		var mesh_id: String = CarData.get_model(id).mesh
		if done.has(mesh_id):
			continue
		done[mesh_id] = true
		_bake(mesh_id)
	quit()


func _bake(mesh_id: String) -> void:
	var src := CarModel.merged_mesh(CarModel.car_path(mesh_id, false))
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var before := 0
	var after := 0
	for si in src.get_surface_count():
		var m := src.surface_get_material(si) as BaseMaterial3D
		var col := m.albedo_color
		if col.a < 0.9:
			if col.get_luminance() > 0.2:
				continue     # klare Streuscheiben vor den Leuchten weglassen
			col = Color(0.04, 0.05, 0.06)
		if m.albedo_texture != null:
			col = Color(0.06, 0.06, 0.06)     # Reifenflanke
		# Vertexfarben liegen linear in der Datei
		col = col.srgb_to_linear()
		var is_paint := m.resource_name == "Paint"
		col.a = 0.0 if is_paint else 1.0
		var full := src.surface_get_arrays(si)
		var use := _simplify(full, TRIS_PAINT if is_paint else TRIS_OTHER)
		before += full[Mesh.ARRAY_VERTEX].size() / 3 if full[Mesh.ARRAY_INDEX] == null or full[Mesh.ARRAY_INDEX].is_empty() else full[Mesh.ARRAY_INDEX].size() / 3
		after += use.size() / 3
		for t in use:
			out.set_color(col)
			out.set_normal(t[1])
			out.add_vertex(t[0])
	out.index()
	# Noch gröbere Stufen für weit entfernte Autos, Godot wählt sie nach Größe im Bild
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out.commit_to_arrays())
	im.generate_lods(60.0, 25.0, [])
	ResourceSaver.save(im.get_mesh(), CarLod.path(mesh_id), ResourceSaver.FLAG_COMPRESS)
	print(mesh_id, ": ", before, " -> ", after, " Dreiecke")


## Liefert die Eckpunkte [Ort, Normale] der vereinfachten Dreiecke
func _simplify(full: Array, max_tris: int) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v: PackedVector3Array = full[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = full[Mesh.ARRAY_NORMAL]
	var idx := PackedInt32Array()
	if full[Mesh.ARRAY_INDEX] != null:
		idx = full[Mesh.ARRAY_INDEX]
	for k in (idx.size() if not idx.is_empty() else v.size()):
		var i := idx[k] if not idx.is_empty() else k
		st.set_normal(n[i])
		st.add_vertex(v[i])
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(60.0, 25.0, [])
	var arr := im.get_surface_arrays(0)
	var use: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if use.size() / 3 <= max_tris:
			break
		use = im.get_surface_lod_indices(0, l)
	var out := []
	for i in use:
		out.append([arr[Mesh.ARRAY_VERTEX][i], arr[Mesh.ARRAY_NORMAL][i]])
	return out
