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
		return REAL if detail and not Gfx.low else REAL_LITE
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
## race: Rennstreifen und Startnummer dazu
static func real_paint(scene: Node, col: Color, race := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = REAL_PAINT_SHADER
	m.set_shader_parameter("paint", col)
	m.set_shader_parameter("race", race)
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


static var _lamp_cache := {}

## Leuchten eines realistischen Modells nach Seite getrennt, in Modell-Koordinaten.
## Ergebnis: {"Signallight": {"LF": ArrayMesh, ...}, "Headlight": {"LF": AABB, ...}}
## L = links (+X), R = rechts, F = vorne (+Z), B = hinten.
## Die Blinker-Meshes sind etwas aufgebläht, damit sie leuchtend über der Leuchte des Modells liegen.
static func lamps(path: String, scene: Node3D) -> Dictionary:
	if _lamp_cache.has(path):
		return _lamp_cache[path]
	var tris := {}      # Quadrant -> PackedVector3Array (je 3 Punkte ein Dreieck)
	var norms := {}
	var boxes := {}     # "Headlight LF" -> AABB
	_lamp_collect(scene, Transform3D(), tris, norms, boxes)
	var sig := {}
	for q in tris:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v: PackedVector3Array = tris[q]
		var n: PackedVector3Array = norms[q]
		for i in v.size():
			st.set_normal(n[i])
			st.add_vertex(v[i] + n[i] * 0.004)
		sig[q] = st.commit()
	var out := {"Signallight": sig, "boxes": boxes}
	_lamp_cache[path] = out
	return out


static func _lamp_collect(n: Node, xf: Transform3D, tris: Dictionary, norms: Dictionary, boxes: Dictionary) -> void:
	for c in n.get_children():
		var t := xf
		if c is Node3D:
			t = xf * c.transform
		if String(c.name).begins_with("wheel"):
			continue
		if c is MeshInstance3D and c.mesh:
			for si in c.mesh.get_surface_count():
				var m: Material = c.mesh.surface_get_material(si)
				var nm: String = m.resource_name if m else ""
				if not nm in ["Signallight", "Headlight", "Brakelight"]:
					continue
				var arr: Array = c.mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				if idx.is_empty():
					idx = PackedInt32Array(range(verts.size()))
				var nb := t.basis.inverse().transposed()
				for i in range(0, idx.size() - 2, 3):
					var a := t * verts[idx[i]]
					var b := t * verts[idx[i + 1]]
					var d := t * verts[idx[i + 2]]
					var cen := (a + b + d) / 3.0
					var q := ("L" if cen.x > 0.0 else "R") + ("F" if cen.z > 0.0 else "B")
					var key := nm + " " + q
					boxes[key] = AABB(a, Vector3.ZERO) if not boxes.has(key) else boxes[key]
					boxes[key] = boxes[key].expand(a).expand(b).expand(d)
					if nm != "Signallight":
						continue
					if not tris.has(q):
						tris[q] = PackedVector3Array()
						norms[q] = PackedVector3Array()
					for j in 3:
						var vi := idx[i + j]
						tris[q].append(t * verts[vi])
						norms[q].append((nb * nrm[vi]).normalized() if nrm.size() > vi else Vector3.UP)
		_lamp_collect(c, t, tris, norms, boxes)


static var _pickup_cache := {}

## Macht aus einem realistischen Modell einen Pickup: alles hinter dem Fahrerhaus (z < cut)
## oberhalb der Gürtellinie (y > belt) fällt weg, die Karosserie darunter wird zur Ladefläche.
## Rückgabe: {"belt", "cut", "top"} in Modell-Koordinaten (top = Dachhöhe am Schnitt).
static func make_pickup(scene: Node3D, path: String, belt: float, cut: float, depth: float) -> Dictionary:
	var key := "%s#%s#%s#%s" % [path, belt, cut, depth]
	if not _pickup_cache.has(key):
		# Innenraum hinter dem Fahrerhaus (Sitze usw.) fällt auch weg, die Außenwände bleiben
		var box := aabb(scene)
		var cx := box.get_center().x
		var inner := box.size.x * 0.5 - 0.2
		var floor_y := belt - depth
		var z_end := box.position.z + 0.2
		var meshes := {}
		var top := belt
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("wheel") or String(mi.get_parent().name).begins_with("wheel"):
				continue
			var out := ArrayMesh.new()
			for si in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				if idx.is_empty():
					idx = PackedInt32Array(range(verts.size()))
				var keep := PackedInt32Array()
				for i in range(0, idx.size() - 2, 3):
					var a := verts[idx[i]]
					var b := verts[idx[i + 1]]
					var c := verts[idx[i + 2]]
					var cen := (a + b + c) / 3.0
					if cen.z < cut and maxf(a.y, maxf(b.y, c.y)) > belt:
						continue
					if cen.z < cut - 0.05 and cen.z > z_end and absf(cen.x - cx) < inner and cen.y > floor_y:
						continue
					if absf(cen.z - cut) < 0.25:
						top = maxf(top, maxf(a.y, maxf(b.y, c.y)))
					keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
				if keep.is_empty():
					continue
				arr[Mesh.ARRAY_INDEX] = keep
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(si))
			meshes[str(scene.get_path_to(mi))] = out
		_pickup_cache[key] = {"meshes": meshes, "info": {"belt": belt, "cut": cut, "top": top}}
	var e: Dictionary = _pickup_cache[key]
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var rel := str(scene.get_path_to(mi))
		if e.meshes.has(rel):
			mi.mesh = e.meshes[rel]
	return e.info


static var _profile_cache := {}

## Umriss der Karosserie ohne Räder (Modell-Koordinaten):
## roof = Dachfläche (oberste Punkte), rear_top = Höhe der Karosserie ganz hinten
static func body_profile(path: String, scene: Node3D) -> Dictionary:
	if _profile_cache.has(path):
		return _profile_cache[path]
	var pts := PackedVector3Array()
	_profile_collect(scene, Transform3D(), pts)
	var box := AABB(pts[0], Vector3.ZERO) if pts.size() > 0 else AABB(Vector3(-0.8, 0, -2), Vector3(1.6, 1.4, 4))
	for v in pts:
		box = box.expand(v)
	var top := box.end.y
	var roof := AABB()
	var roof_set := false
	var rear_top := box.position.y + box.size.y * 0.6
	var rear_z := box.position.z + box.size.z * 0.1
	for v in pts:
		if v.y > top - box.size.y * 0.06:
			roof = roof.expand(v) if roof_set else AABB(v, Vector3.ZERO)
			roof_set = true
		if v.z < rear_z:
			rear_top = maxf(rear_top, v.y) if v.y < top - 0.05 else rear_top
	# Höhe der Motorhaube (vorderes Viertel, Mitte)
	var hood := box.position.y + box.size.y * 0.5
	var cx := box.get_center().x
	for v in pts:
		if v.z > box.end.z - box.size.z * 0.25 and absf(v.x - cx) < box.size.x * 0.2 and v.y < top - box.size.y * 0.15:
			hood = maxf(hood, v.y)
	var out := {"roof": roof, "rear_top": rear_top, "box": box, "hood": hood}
	_profile_cache[path] = out
	return out


static func _profile_collect(n: Node, xf: Transform3D, pts: PackedVector3Array) -> void:
	for c in n.get_children():
		if String(c.name).begins_with("wheel"):
			continue
		var t := xf
		if c is Node3D:
			t = xf * c.transform
		if c is MeshInstance3D and c.mesh:
			for si in c.mesh.get_surface_count():
				var verts: PackedVector3Array = c.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				for i in range(0, verts.size(), 3):
					pts.append(t * verts[i])
		_profile_collect(c, t, pts)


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


## Sitzhaltung auf den Motorrädern (siehe PersonModel.build_rider)
const RIDER_POSE := {
	"sport": {"hip": Vector3(0, 0.92, -0.33), "lean": 0.62, "thigh": Vector3(0, -0.35, 0.9), "shin": Vector3(0, -0.75, -0.65),
		"arm": Vector3(0, -0.75, 0.65), "hand": Vector3(0, -0.35, 0.9), "spread": 0.32, "arm_in": -0.22, "hand_in": 0.05},
	"cruiser": {"hip": Vector3(0, 0.80, -0.36), "lean": -0.06, "thigh": Vector3(0, -0.25, 0.95), "shin": Vector3(0, -0.8, 0.5),
		"arm": Vector3(0, -0.85, 0.55), "hand": Vector3(0, 0.0, 0.98), "spread": 0.34, "arm_in": -0.2, "hand_in": -0.12},
	"enduro": {"hip": Vector3(0, 1.05, -0.26), "lean": 0.24, "thigh": Vector3(0, -0.55, 0.85), "shin": Vector3(0, -0.95, -0.35),
		"arm": Vector3(0, -0.85, 0.5), "hand": Vector3(0, -0.4, 0.9), "spread": 0.3, "arm_in": -0.35, "hand_in": -0.02},
	"scooter": {"hip": Vector3(0, 0.87, -0.42), "lean": 0.02, "thigh": Vector3(0, -0.12, 0.95), "shin": Vector3(0, -0.98, 0.15),
		"arm": Vector3(0, -0.8, 0.6), "hand": Vector3(0, -0.05, 0.98), "spread": 0.16, "arm_in": -0.2, "hand_in": -0.02},
	"naked": {"hip": Vector3(0, 0.92, -0.34), "lean": 0.34, "thigh": Vector3(0, -0.35, 0.9), "shin": Vector3(0, -0.85, -0.5),
		"arm": Vector3(0, -0.75, 0.6), "hand": Vector3(0, -0.3, 0.9), "spread": 0.32, "arm_in": -0.3, "hand_in": -0.02},
	"hover": {"hip": Vector3(0, 1.06, -0.52), "lean": 0.7, "thigh": Vector3(0, -0.35, 0.9), "shin": Vector3(0, -0.6, -0.8),
		"arm": Vector3(0, -0.75, 0.65), "hand": Vector3(0, -0.35, 0.9), "spread": 0.32, "arm_in": -0.22, "hand_in": 0.05},
}


static func rider_pose(mesh: String) -> Dictionary:
	var key := mesh.get_file()
	return RIDER_POSE["enduro" if key.begins_with("cross") else key]


static func driver_seat(mesh: String) -> Vector2:
	return DRIVER_SEAT.get(mesh.get_file(), Vector2(0.04, 0.34))


## Blick über die Motorhaube: [vorn als Anteil der halben Länge, Höhe als Anteil der Höhe].
## Die Stelle liegt bei jedem Modell vor der Windschutzscheibe (Test: tests/camera_test.gd).
const HOOD_EYE := {
	"concept": Vector2(0.52, 0.98),
	"compact_2007": Vector2(0.72, 0.75),
	"van_1992": Vector2(0.8, 0.9),
	"hatchback_2007": Vector2(0.52, 0.86),
	"hatchback_2011": Vector2(0.52, 0.86),
}


static func hood_eye(mesh: String, half_length: float, height: float) -> Vector3:
	var e: Vector2 = HOOD_EYE.get(mesh.get_file(), Vector2(0.45, 0.86))
	return Vector3(0, height * e.y, half_length * e.x)
