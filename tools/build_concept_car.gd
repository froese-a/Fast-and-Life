extends SceneTree
## Bereitet das Khronos-Konzeptauto (CC BY 4.0) für das Spiel auf.
## Aufruf (einmalig, Ergebnis liegt im Repo):
##   godot --headless -s tools/build_concept_car.gd -- /pfad/zu/CarConcept.glb
## Ergebnis:
##   assets/models/cars/concept.glb       volles Modell (Spielerauto, Autohaus, Garage)
##   assets/models/cars/concept_lite.glb  leichtes Modell (Verkehr, Bots, Polizei, geparkte Autos)
## - Khronos-Logos und -Schriftzüge entfernt (die Marken sind nicht Teil der Lizenz)
## - Teile, die man nie sieht, entfernt (Motorraum, Scheibenwischer, Pedale ...)
## - Räder als eigene Knoten "wheel-front-left" usw. mit Drehpunkt in der Radmitte
## - Vorderräder sind im Original 30° eingeschlagen: sie werden geradegestellt
##   (sonst eiern sie, wenn sie sich drehen)
## - Bremssättel als eigenes Mesh "caliper" im Radknoten (dreht sich nicht mit)
## - Front zeigt nach +Z wie bei den anderen Automodellen

const OUT := "res://assets/models/cars/concept.glb"
const OUT_LITE := "res://assets/models/cars/concept_lite.glb"

## Teile, die ganz wegfallen
const DROP := ["BodyWindshieldWipers", "BodyWindshieldWipersBase", "License Plate", "InteriorSteeringEmblem",
	"Engine", "Axles", "BodyHoodInterior01", "BodyHoodInterior02", "BodyHoodUnder", "InteriorRearHatch",
	"InteriorRearPanels", "InteriorPedalAccel", "InteriorPedalAccelArm", "InteriorPedalBrake",
	"InteriorPedalBrakeArm", "InteriorFloormats", "InteriorCage"]
var _wheel_xf := {}   # Radname -> Welttransform des Radknotens im Original

## In der leichten Version zusätzlich weg (Innenraum und Bremsen)
const DROP_LITE_PREFIX := ["Interior", "BrakePad", "BrakeDisc", "Handle", "Gasket"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src: String = args[0] if args.size() > 0 else ""
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(src, state) != OK:
		push_error("Kann %s nicht laden" % src)
		quit(1)
		return
	var scene: Node3D = doc.generate_scene(state)
	_fix_materials(scene)
	_save(_build(scene, false), OUT)
	_save(_build(scene, true), OUT_LITE)
	quit()


func _fix_materials(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si) as StandardMaterial3D
			if m == null:
				continue
			# Logos raus: die Textur mit dem Khronos-Schriftzug wird nirgends mehr benutzt
			if m.albedo_texture and m.albedo_texture.resource_name.begins_with("Khronos"):
				m.albedo_texture = null
			if m.emission_texture and m.emission_texture.resource_name.begins_with("Khronos"):
				m.emission_texture = null
			# Kleiner Download: keine großen AO-/ORM-Texturen, nur kleine Normalen für Reifen und Bremsscheiben
			m.ao_enabled = false
			m.ao_texture = null
			m.roughness_texture = null
			m.metallic_texture = null
			if m.normal_texture and not (m.resource_name in ["Tireside", "Tiretread", "Disc"]):
				m.normal_enabled = false
				m.normal_texture = null
			for t in [m.albedo_texture, m.normal_texture, m.emission_texture]:
				if t is ImageTexture and t.get_width() > 512:
					var img: Image = t.get_image()
					img.resize(512, 512 * img.get_height() / img.get_width())
					t.set_image(img)
			var nm := m.resource_name
			if nm.begins_with("Paint 1"):
				m.resource_name = "Paint"
			elif nm.begins_with("Paint 2"):
				m.resource_name = "Trim"
			elif nm == "Glass":
				m.albedo_color = Color(0.05, 0.06, 0.07, 0.55)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.metallic = 0.6
				m.roughness = 0.04
			elif nm == "Mirror":
				m.albedo_color = Color(0.8, 0.8, 0.82)
				m.metallic = 1.0
				m.roughness = 0.02
			elif nm in ["Headlight", "Brakelight", "Signallight"]:
				var col: Color = {"Headlight": Color(1, 0.97, 0.9), "Brakelight": Color(0.6, 0.02, 0.02), "Signallight": Color(0.5, 0.3, 0.05)}[nm]
				m.albedo_color = col
				m.emission_enabled = true
				m.emission = col
				m.emission_energy_multiplier = 1.5 if nm == "Headlight" else 0.4


func _dropped(name: String, lite: bool) -> bool:
	if name in DROP:
		return true
	if lite:
		for p in DROP_LITE_PREFIX:
			if name.contains(p) and not name.begins_with("InteriorSeats"):
				return true
	return false


func _build(src_root: Node3D, lite: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "ConceptCar"
	# Alle Meshes mit Welttransform einsammeln: Räder getrennt, der Rest ist Karosserie
	var wheels := {}      # Name -> Array von [MeshInstance3D, Transform3D]
	var body := []
	_wheel_xf.clear()
	_collect(src_root, Transform3D(), "", wheels, body, lite)
	# Front nach +Z drehen
	var fl := _center(wheels.get("WheelFrontL", []))
	var rl := _center(wheels.get("WheelRearL", []))
	var fix := Transform3D()
	if fl.z < rl.z:
		fix = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	# Karosserie: je Material ein Mesh (wenige Draw Calls)
	var body_mesh := _merge(body, fix)
	var bmi := MeshInstance3D.new()
	bmi.name = "chassis"
	bmi.mesh = body_mesh
	root.add_child(bmi)
	var radius := 0.35
	var names := {"WheelFrontL": "wheel-front-left", "WheelFrontR": "wheel-front-right", "WheelRearL": "wheel-back-left", "WheelRearR": "wheel-back-right"}
	var ref := {"WheelFrontL": "WheelRearL", "WheelFrontR": "WheelRearR"}
	for k in wheels:
		# Radknoten des Originals: Drehachse ist seine X-Achse.
		# Vorderräder bekommen die Lage des Hinterrads derselben Seite (geradeaus).
		var wx: Transform3D = _wheel_xf[k]
		var straight: Basis = (_wheel_xf[ref[k]] as Transform3D).basis if ref.has(k) else wx.basis
		var c: Vector3 = fix * wx.origin
		var to_local := Transform3D(fix.basis * straight, Vector3.ZERO) * wx.affine_inverse()
		var wn := Node3D.new()
		wn.name = names.get(k, k)
		wn.position = c
		root.add_child(wn)
		var spin := []
		var still := []
		for e in wheels[k]:
			(still if String(e[0].name).contains("BrakePad") else spin).append([e[0], to_local * e[1]])
		var wmi := MeshInstance3D.new()
		wmi.name = "tire"
		wmi.mesh = _merge(spin, Transform3D())
		radius = wmi.mesh.get_aabb().size.y * 0.5
		wn.add_child(wmi)
		if not still.is_empty():
			var cmi := MeshInstance3D.new()
			cmi.name = "caliper"
			cmi.mesh = _merge(still, Transform3D())
			wn.add_child(cmi)
	root.set_meta("wheel_radius", radius)
	for c in root.get_children():
		_own(c, root)
	return root


func _own(n: Node, owner_node: Node) -> void:
	n.owner = owner_node
	for c in n.get_children():
		_own(c, owner_node)


func _collect(n: Node, xf: Transform3D, wheel: String, wheels: Dictionary, body: Array, lite: bool) -> void:
	for c in n.get_children():
		var t := xf
		if c is Node3D:
			t = xf * c.transform
		if _dropped(String(c.name), lite):
			continue
		var w := wheel
		if String(c.name).begins_with("Wheel") and wheel == "":
			w = String(c.name)
			wheels[w] = []
			_wheel_xf[w] = t
		if c is MeshInstance3D and c.mesh:
			if w != "":
				wheels[w].append([c, t])
			else:
				body.append([c, t])
		_collect(c, t, w, wheels, body, lite)


func _box(list: Array) -> AABB:
	var acc = null
	for e in list:
		var a: AABB = e[1] * e[0].mesh.get_aabb()
		acc = a if acc == null else acc.merge(a)
	return acc if acc != null else AABB()


func _center(list: Array) -> Vector3:
	return _box(list).get_center()


func _merge(list: Array, fix: Transform3D) -> ArrayMesh:
	var tools := {}
	for e in list:
		var mi: MeshInstance3D = e[0]
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(si)
			if not tools.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mat] = st
			tools[mat].append_from(mi.mesh, si, fix * e[1])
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
	var tris := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			tris += mi.mesh.surface_get_array_len(si) / 3 if mi.mesh.surface_get_array_index_len(si) == 0 else mi.mesh.surface_get_array_index_len(si) / 3
	print("gespeichert ", path, " err=", err, " Dreiecke=", tris, " Radius=", root.get_meta("wheel_radius"))
