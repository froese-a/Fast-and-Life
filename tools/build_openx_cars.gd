extends SceneTree
## Bereitet die erfundenen Alltagsautos aus "OpenX Assets" (Dogan Ulus, MPL-2.0;
## Modelle von Daniel Zhabotinsky, CC BY 4.0) für das Spiel auf.
## Aufruf (einmalig, Ergebnis liegt im Repo):
##   godot --headless -s tools/build_openx_cars.gd -- /pfad/zu/vehicles
## Ergebnis: assets/models/cars/real/<name>.glb
## - Front zeigt nach +Z, links ist +X (wie bei den anderen Automodellen)
## - Karosserie je Material zu einem Mesh zusammengefasst ("chassis")
## - Räder als eigene Knoten "wheel-front-left" usw. mit Drehpunkt in der Radmitte
## - Bremssättel als eigenes Mesh "caliper" im Radknoten (dreht sich nicht mit)
## - Lack heißt "Paint", Bremslichter "Brakelight", Blinker "Signallight", Scheinwerfer "Headlight"

const NAMES := ["generic_compact_2007", "generic_hatchback_2007", "generic_hatchback_2011", "generic_sedan_1990",
	"generic_sedan_1991", "generic_sedan_1994", "generic_sedan_1995", "generic_sedan_1998", "generic_sedan_1999",
	"generic_sedan_2003", "generic_suv_1965", "generic_van_1992", "generic_wagon_1980"]
const OUT_DIR := "res://assets/models/cars/real/"

var _light_mats := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src_dir: String = args[0] if args.size() > 0 else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for n in NAMES:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file("%s/%s/%s.glb" % [src_dir, n, n], state) != OK:
			push_error("Kann %s nicht laden" % n)
			continue
		var scene: Node3D = doc.generate_scene(state)
		_save(_build(scene), OUT_DIR + n.trim_prefix("generic_") + ".glb")
	quit()


func _light(kind: String) -> StandardMaterial3D:
	if not _light_mats.has(kind):
		var col: Color = {"Headlight": Color(1, 0.97, 0.9), "Brakelight": Color(0.55, 0.02, 0.02), "Signallight": Color(0.55, 0.32, 0.04)}[kind]
		var m := StandardMaterial3D.new()
		m.resource_name = kind
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.2 if kind == "Headlight" else 0.4
		m.roughness = 0.1
		_light_mats[kind] = m
	return _light_mats[kind]


func _mat_for(mesh_name: String, m: Material) -> Material:
	if mesh_name.begins_with("Light_Brake") or mesh_name.begins_with("Light_Tail"):
		return _light("Brakelight")
	if mesh_name.begins_with("Light_Indicator"):
		return _light("Signallight")
	if mesh_name.begins_with("Light_Low_Beam") or mesh_name.begins_with("Light_High_Beam"):
		return _light("Headlight")
	if m and m.resource_name == "Body":
		m.resource_name = "Paint"
	return m


func _build(src_root: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Car"
	var wheels := {}
	var body := []
	_collect(src_root, Transform3D(), "", wheels, body)
	# Quelle: vorne +X, rechts +Z  ->  Spiel: vorne +Z, links +X
	var fix := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)
	var bmi := MeshInstance3D.new()
	bmi.name = "chassis"
	bmi.mesh = _merge(body, fix)
	root.add_child(bmi)
	for k in wheels:
		var parts: Array = wheels[k].parts
		var c: Vector3 = fix * wheels[k].center
		var front := String(k).begins_with("Grp_Wheel_0")
		var side := "left" if c.x > 0.0 else "right"
		var wn := Node3D.new()
		wn.name = "wheel-%s-%s" % ["front" if front else "back", side]
		wn.position = c
		root.add_child(wn)
		var spin := []
		var still := []
		for e in parts:
			(still if e[2] else spin).append([e[0], Transform3D(Basis(), -c) * fix * e[1]])
		var wmi := MeshInstance3D.new()
		wmi.name = "tire"
		wmi.mesh = _merge(spin, Transform3D())
		wn.add_child(wmi)
		if not still.is_empty():
			var cmi := MeshInstance3D.new()
			cmi.name = "caliper"
			cmi.mesh = _merge(still, Transform3D())
			wn.add_child(cmi)
	for c in root.get_children():
		_own(c, root)
	return root


func _own(n: Node, owner_node: Node) -> void:
	n.owner = owner_node
	for c in n.get_children():
		_own(c, owner_node)


## still: Teil hängt nur am Lenk-Knoten (Bremssattel), dreht sich also nicht mit dem Rad
func _collect(n: Node, xf: Transform3D, wheel: String, wheels: Dictionary, body: Array, still := false) -> void:
	for c in n.get_children():
		var t := xf
		if c is Node3D:
			t = xf * c.transform
		var nm := String(c.name)
		if nm.begins_with("Grp_Eyepoint"):
			continue
		var w := wheel
		var st := still
		if wheel != "" and nm.begins_with("Grp_Wheel_Steering_"):
			st = not nm.contains("Rotating")
		if wheel == "" and nm.begins_with("Grp_Wheel_") and not nm.contains("Steering"):
			w = nm
			wheels[w] = {"center": t.origin, "parts": []}
		if c is MeshInstance3D and c.mesh:
			if w != "":
				wheels[w].parts.append([c, t, st])
			else:
				body.append([c, t])
		_collect(c, t, w, wheels, body, st)


func _merge(list: Array, fix: Transform3D) -> ArrayMesh:
	var tools := {}
	for e in list:
		var mi: MeshInstance3D = e[0]
		for si in mi.mesh.get_surface_count():
			var src_mat := mi.mesh.surface_get_material(si)
			# Schrift auf dem Nummernschild weglassen, nur das leere Schild bleibt
			if src_mat and src_mat.resource_name in ["License_Plate_Black", "License_Plate_Blue"]:
				continue
			var mat: Material = _mat_for(String(mi.name), src_mat)
			if not tools.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mat] = st
			var st2 := SurfaceTool.new()
			st2.create_from(mi.mesh, si)
			st2.set_material(mat)
			var tmp := st2.commit()
			tools[mat].append_from(tmp, 0, fix * e[1])
	var out := ArrayMesh.new()
	for mat in tools:
		tools[mat].index()
		tools[mat].commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


func _save(root: Node3D, path: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_scene(root, state)
	var err := doc.write_to_filesystem(state, ProjectSettings.globalize_path(path))
	print("gespeichert ", path, " err=", err)
