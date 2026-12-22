class_name PersonModel
extends RefCounted
## Spielfigur und Passanten: menschliche 3D-Modelle mit Skelett und echten
## Lauf-/Renn-Animationen (Quaternius "Ultimate Modular Characters", CC0).
## Das T-Shirt (bzw. der Pullover) bekommt die gewählte Farbe, die Hose die zweite Farbe.

const MODELS := ["res://assets/models/people/man.glb", "res://assets/models/people/man_hoodie.glb", "res://assets/models/people/woman.glb"]
## Welche Fläche ist Oberteil bzw. Hose: [Mesh-Endung, Flächennummer]
const SHIRT := ["_Body", 1]
const PANTS := {"res://assets/models/people/man.glb": ["_Legs", 0], "res://assets/models/people/man_hoodie.glb": ["_Legs", 1], "res://assets/models/people/woman.glb": ["_Legs", 0]}


## variant: 0 = Spieler (Mann, T-Shirt), -1 = zufällig
static func build(shirt: Color, pants: Color, _skin := Color(0.9, 0.72, 0.58), variant := 0) -> Node3D:
	var path: String = MODELS[randi() % MODELS.size()] if variant < 0 else MODELS[clampi(variant, 0, MODELS.size() - 1)]
	var root: Node3D = load(path).instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.mesh = smooth_mesh(mi.mesh, path + ":" + mi.name)
		if mi.name.ends_with(SHIRT[0]):
			_recolor(mi, SHIRT[1], shirt, 0.75)
		var pk: Array = PANTS[path]
		if mi.name.ends_with(pk[0]):
			_recolor(mi, pk[1], pants.lightened(0.15), 0.85)
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si) as BaseMaterial3D
			if m and m.resource_name.begins_with("Skin"):
				var sm := m.duplicate() as BaseMaterial3D
				sm.roughness = 0.6
				sm.rim_enabled = true      # weicher Lichtsaum wie bei Haut
				sm.rim = 0.25
				sm.rim_tint = 0.6
				mi.set_surface_override_material(si, sm)
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		for a in ["Idle", "Walk", "Run"]:
			if ap.has_animation(a):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")
	root.set_meta("anim", ap)
	return root


## Sitzender Fahrer für ein Auto. size: Maße des Autos (Breite, Höhe, Länge) in Metern.
## Auto-Koordinaten: vorn = +Z, links = +X (Fahrersitz links), Boden y = 0.
## seat: [Sitz vorn/hinten als Anteil der Länge, Hüfthöhe als Anteil der Höhe]
static func build_driver(size: Vector3, shirt: Color, variant := -1, seat := Vector2(0.04, 0.34)) -> Node3D:
	var p := build(shirt, Color(0.15, 0.15, 0.2), Color(), variant)
	var sc := 0.94
	p.scale = Vector3.ONE * sc
	var hip_y := size.y * seat.y
	p.position = Vector3(size.x * 0.21, hip_y - 0.93 * sc, size.z * seat.x)
	var sp := SitPose.attach(p)
	sp.thigh_dir = Vector3(0, 0.08, 1.0)
	sp.shin_dir = Vector3(0, -0.75, 0.65)
	sp.arms_forward = 1.0
	sp.upper_arm_dir = Vector3(0, -0.4, 0.9)
	sp.lower_arm_dir = Vector3(0, 0.3, 1.0)
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Fahrer auf einem Motorrad oder Jetski. pose: {hip (Hüfte im Fahrzeug), lean (Oberkörper nach
## vorn, rad), thigh, shin, arm, hand (Richtungen im Fahrzeug, vorn = +Z), spread, arm_in, hand_in}
static func build_rider(pose: Dictionary, shirt: Color, variant := 0) -> Node3D:
	var p := build(shirt, Color(0.12, 0.12, 0.16), Color(), variant)
	var sc := 0.94
	var tilt := Basis(Vector3.RIGHT, pose.lean)
	p.transform = Transform3D(tilt.scaled(Vector3.ONE * sc), pose.hip - tilt * Vector3(0, 0.93 * sc, 0))
	var sp := SitPose.attach(p)
	var inv := tilt.inverse()
	sp.thigh_dir = inv * (pose.thigh as Vector3)
	sp.shin_dir = inv * (pose.shin as Vector3)
	sp.upper_arm_dir = inv * (pose.arm as Vector3)
	sp.lower_arm_dir = inv * (pose.hand as Vector3)
	sp.arms_forward = 1.0
	sp.leg_spread = pose.spread
	sp.arm_in = pose.arm_in
	sp.hand_in = pose.hand_in
	return p


## phase wird nicht mehr gebraucht (die Animation läuft selbst), amount 0..1: Tempo
static func animate(root: Node3D, _phase: float, amount: float) -> void:
	var ap: AnimationPlayer = root.get_meta("anim", null)
	if ap == null:
		return
	var want := "Idle"
	if amount > 0.75:
		want = "Run"
	elif amount > 0.08:
		want = "Walk"
	if ap.current_animation != want:
		ap.play(want, 0.2)
	# Schritte passen zum Tempo, damit die Füße nicht rutschen
	if want == "Walk":
		ap.speed_scale = clampf(amount / 0.5, 0.6, 1.4)
	elif want == "Run":
		ap.speed_scale = clampf(amount, 0.8, 1.3)
	else:
		ap.speed_scale = 1.0


## Animation passend zum echten Tempo (m/s): die Füße setzen dort auf, wo sich die Figur
## hinbewegt, statt über den Boden zu rutschen. Bis ~2,4 m/s Gehen, darüber Laufen.
static func animate_speed(root: Node3D, mps: float) -> void:
	var ap: AnimationPlayer = root.get_meta("anim", null)
	if ap == null:
		return
	var want := "Idle"
	if mps > WALK_MAX:
		want = "Run"
	elif mps > 0.15:
		want = "Walk"
	if ap.current_animation != want:
		ap.play(want, 0.2)
	if want == "Idle":
		ap.speed_scale = 1.0
	else:
		ap.speed_scale = clampf(mps / natural_speed(ap, want), 0.5, 2.6)


const WALK_MAX := 2.4

static var _nat_cache := {}

## Tempo (m/s), bei dem die Animation ohne Rutschen läuft: Weg des Fußes während er am
## Boden steht, zwei Schritte pro Durchlauf
static func natural_speed(ap: AnimationPlayer, anim: String) -> float:
	var a := ap.get_animation(anim)
	if a == null:
		return 1.3
	if _nat_cache.has(a):
		return _nat_cache[a]
	var v := 1.3 if anim == "Walk" else 2.6
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).ends_with(":Foot.L"):
			var zmin := INF
			var zmax := -INF
			for i in 60:
				var p: Vector3 = a.position_track_interpolate(t, a.length * i / 60.0)
				zmin = minf(zmin, p.z)
				zmax = maxf(zmax, p.z)
			if zmax > zmin:
				v = 2.0 * (zmax - zmin) / a.length
			break
	_nat_cache[a] = v
	return v


static func _recolor(mi: MeshInstance3D, surface: int, col: Color, rough: float) -> void:
	if surface >= mi.mesh.get_surface_count():
		return
	var src := mi.get_active_material(surface) as BaseMaterial3D
	var m: BaseMaterial3D = src.duplicate() if src else StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	mi.set_surface_override_material(surface, m)


static var _smooth_cache := {}

## Weiche Schattierung statt sichtbarer Ecken: Normalen über alle Flächen mitteln,
## die sich einen Eckpunkt teilen (auch über Naht-Kanten der Textur hinweg).
## Augen, Brauen und Haare bleiben mit harten Kanten, sonst verschwimmen sie.
static func smooth_mesh(mesh: Mesh, key: String) -> Mesh:
	if _smooth_cache.has(key):
		return _smooth_cache[key]
	var src := mesh as ArrayMesh
	if src == null:
		return mesh
	var out := ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for si in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(si)
		var mat := src.surface_get_material(si)
		var mname := mat.resource_name if mat else ""
		if not (mname.begins_with("Eye") or mname.begins_with("Hair")):
			_smooth_normals(arr)
		var fmt := src.surface_get_format(si)
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr, [], {}, fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(si, mat)
		out.surface_set_name(si, src.surface_get_name(si))
	_smooth_cache[key] = out
	return out


static func _smooth_normals(arr: Array) -> void:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var n := verts.size()
	if idx.is_empty():
		idx.resize(n)
		for i in n:
			idx[i] = i
	# Eckpunkte an gleicher Stelle zusammenfassen
	var group := PackedInt32Array()
	group.resize(n)
	var seen := {}
	for i in n:
		var k := Vector3i(roundi(verts[i].x * 10000.0), roundi(verts[i].y * 10000.0), roundi(verts[i].z * 10000.0))
		if not seen.has(k):
			seen[k] = seen.size()
		group[i] = seen[k]
	var acc := PackedVector3Array()
	acc.resize(seen.size())
	for t in range(0, idx.size() - 2, 3):
		var a := verts[idx[t]]
		var b := verts[idx[t + 1]]
		var c := verts[idx[t + 2]]
		var fn := (c - a).cross(b - a)     # Länge = Flächengewicht
		for j in 3:
			acc[group[idx[t + j]]] += fn
	var nrm := PackedVector3Array()
	nrm.resize(n)
	var old: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in n:
		var v := acc[group[i]]
		var nn := v.normalized() if v.length_squared() > 0.0 else Vector3.UP
		# Gleiche Richtung wie das Original behalten
		if old.size() == n and nn.dot(old[i]) < 0.0:
			nn = -nn
		nrm[i] = nn
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = null
