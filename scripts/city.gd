class_name City
extends Node3D
## Das erste Stadtviertel: Downtown von Las Vegas (erfundene Version).
## Straßenraster mit Ampelkreuzungen, Hochhäusern, Neon und einem Autohändler.
## Eine Zubringerstraße führt nach Süden zur Rennstrecke.

const NX := 5                 # Straßen in Nord-Süd-Richtung (entlang z)
const NZ := 5                 # Straßen in Ost-West-Richtung (entlang x)
const SPACING := 80.0         # Abstand der Straßen (Mitte zu Mitte)
const ORIGIN := Vector2(-160, -760)   # Kreuzung (0, 0) in x, z
const ROAD_W := 14.0
const LANE := 3.5             # Abstand der Fahrspur von der Straßenmitte
const SIDEWALK := 4.0
const CONNECTOR_X := 80.0     # Zubringer zur Rennstrecke
const CONNECTOR_Z_END := -150.0

## Ampelphasen: 0 = Nord-Süd grün, 1 = Nord-Süd gelb, 2 = Ost-West grün, 3 = Ost-West gelb
const PHASE_TIMES := [11.0, 2.5, 11.0, 2.5]
var light_phase := 0
var _phase_time := 0.0
var _lights: Array = []   # [{ "axis": "ns"/"ew", "red": Mesh, "yellow": Mesh, "green": Mesh }]
var _mat_off: StandardMaterial3D
var _mat_red: StandardMaterial3D
var _mat_yellow: StandardMaterial3D
var _mat_green: StandardMaterial3D

## Ort des Autohändlers (Parkplatz) und Blickrichtung zur Straße
var dealer_pos := Vector3.ZERO
## Alle Gebäude: {name, kind, rect (Rect2 in x/z), color}
## kind: "dealer", "exchange", "garage", "police", "casino", "hotel", "office"
var buildings: Array = []
## Besondere Gebäude in bestimmten Blöcken: [Block i, Block j, Name, Art]
const LANDMARKS := [
	[1, 1, "Vegas Exchange (Börse & Bank)", "exchange"],
	[0, 2, "Turbo Garage (Tuning)", "garage"],
	[3, 0, "Polizeipräsidium", "police"],
	[1, 3, "Golden Dune Casino", "casino"],
	[3, 3, "Rusty Joe's Schrottplatz (Hehler)", "fence"],
	[0, 0, "Dein Autohaus", "home"],
]
const NAME_A := ["Golden", "Silver", "Neon", "Desert", "Lucky", "Royal", "Sunset", "Crystal", "Cactus",
	"Coyote", "Diamond", "Velvet", "Starlight", "Copper", "Flamingo", "Comet", "Mesa", "Oasis", "Canyon", "Jackpot"]
const NAME_B := [["Tower", "office"], ["Plaza", "office"], ["Hotel", "hotel"], ["Casino", "casino"],
	["Suites", "hotel"], ["Center", "office"], ["Lofts", "office"], ["Palace", "casino"], ["Inn", "hotel"]]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	_make_light_materials()
	_build_roads()
	_build_blocks()
	_build_traffic_lights()


# ---------------------------------------------------------------- Abfragen

func node_pos(i: int, j: int) -> Vector3:
	return Vector3(ORIGIN.x + i * SPACING, 0, ORIGIN.y + j * SPACING)


func block_rect(i: int, j: int) -> Rect2:
	var c := node_pos(i, j)
	return Rect2(c.x, c.z, SPACING, SPACING)


func bounds() -> Rect2:
	var a := node_pos(0, 0)
	return Rect2(a.x - 20, a.z - 20, (NX - 1) * SPACING + 40, (NZ - 1) * SPACING + 40)


## Liegt ein Punkt auf einer Straße der Stadt?
func is_on_road(p: Vector3) -> bool:
	var a := node_pos(0, 0)
	var b := node_pos(NX - 1, NZ - 1)
	var half := ROAD_W * 0.5 + 0.5
	# Ganze Stadtfläche (Straßen, Gehwege, Parkplätze) zählt als befestigt
	var edge := ROAD_W * 0.5 + SIDEWALK
	if p.x >= a.x - edge and p.x <= b.x + edge and p.z >= a.z - edge and p.z <= b.z + edge:
		return true
	# Zubringer
	if absf(p.x - CONNECTOR_X) <= half and p.z >= b.z and p.z <= CONNECTOR_Z_END:
		return true
	return false


## Nächste Stelle auf einer Straße, mit Fahrtrichtung (für "Auto zurücksetzen").
func nearest_road_pose(p: Vector3) -> Dictionary:
	var best := {"pos": node_pos(0, 0), "dir": Vector3(1, 0, 0), "d": INF}
	var a := node_pos(0, 0)
	var b := node_pos(NX - 1, NZ - 1)
	for j in NZ:
		var z := a.z + j * SPACING
		var x := clampf(p.x, a.x, b.x)
		_consider(best, Vector3(x, 0, z + LANE), Vector3(1, 0, 0), p)
		_consider(best, Vector3(x, 0, z - LANE), Vector3(-1, 0, 0), p)
	for i in NX:
		var x := a.x + i * SPACING
		var z := clampf(p.z, a.z, b.z)
		_consider(best, Vector3(x - LANE, 0, z), Vector3(0, 0, 1), p)
		_consider(best, Vector3(x + LANE, 0, z), Vector3(0, 0, -1), p)
	var cz := clampf(p.z, b.z, CONNECTOR_Z_END - 10.0)
	_consider(best, Vector3(CONNECTOR_X - LANE, 0, cz), Vector3(0, 0, 1), p)
	_consider(best, Vector3(CONNECTOR_X + LANE, 0, cz), Vector3(0, 0, -1), p)
	return best


func _consider(best: Dictionary, pos: Vector3, dir: Vector3, p: Vector3) -> void:
	var d := pos.distance_to(Vector3(p.x, 0, p.z))
	# Fahrspur in Blickrichtung bevorzugen ist hier nicht nötig: nächster Punkt reicht
	if d < best.d:
		best.pos = pos
		best.dir = dir
		best.d = d


## Darf ein Auto auf dieser Achse fahren? axis: "ns" (entlang z) oder "ew" (entlang x)
func is_green(axis: String) -> bool:
	if axis == "ns":
		return light_phase == 0
	return light_phase == 2


func _process(delta: float) -> void:
	_phase_time += delta
	if _phase_time >= PHASE_TIMES[light_phase]:
		_phase_time = 0.0
		light_phase = (light_phase + 1) % 4
		_update_light_visuals()


# ---------------------------------------------------------------- Straßen

func _build_roads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var asphalt := Color(0.3, 0.3, 0.32)
	var walk := Color(0.4, 0.39, 0.37)
	var line := Color(0.92, 0.92, 0.88)
	var yellow := Color(0.95, 0.75, 0.15)
	var a := node_pos(0, 0)
	var b := node_pos(NX - 1, NZ - 1)
	var h := ROAD_W * 0.5
	# Gehweg-Fläche unter dem ganzen Raster
	_rect(st, a.x - h - SIDEWALK, a.z - h - SIDEWALK, b.x + h + SIDEWALK, b.z + h + SIDEWALK, 0.02, walk)
	# Straßen
	for j in NZ:
		var z := a.z + j * SPACING
		_rect(st, a.x - h, z - h, b.x + h, z + h, 0.04, asphalt)
	for i in NX:
		var x := a.x + i * SPACING
		_rect(st, x - h, a.z - h, x + h, b.z + h, 0.04, asphalt)
	# Zubringer zur Rennstrecke
	_rect(st, CONNECTOR_X - h, b.z, CONNECTOR_X + h, CONNECTOR_Z_END, 0.04, asphalt)
	# Mittellinien (doppelt gelb) zwischen den Kreuzungen, Haltelinien vor Kreuzungen
	for j in NZ:
		var z := a.z + j * SPACING
		for i in NX - 1:
			var x0 := a.x + i * SPACING + h
			var x1 := x0 + SPACING - ROAD_W
			_rect(st, x0 + 1, z - 0.3, x1 - 1, z - 0.1, 0.05, yellow)
			_rect(st, x0 + 1, z + 0.1, x1 - 1, z + 0.3, 0.05, yellow)
			_rect(st, x0 + 0.5, z, x0 + 0.9, z + h, 0.05, line)      # Haltelinie Richtung Westen
			_rect(st, x1 - 0.9, z - h, x1 - 0.5, z, 0.05, line)      # Haltelinie Richtung Osten
	for i in NX:
		var x := a.x + i * SPACING
		for j in NZ - 1:
			var z0 := a.z + j * SPACING + h
			var z1 := z0 + SPACING - ROAD_W
			_rect(st, x - 0.3, z0 + 1, x - 0.1, z1 - 1, 0.05, yellow)
			_rect(st, x + 0.1, z0 + 1, x + 0.3, z1 - 1, 0.05, yellow)
			_rect(st, x - h, z0 + 0.5, x, z0 + 0.9, 0.05, line)      # Haltelinie Richtung Norden (-z)
			_rect(st, x, z1 - 0.9, x + h, z1 - 0.5, 0.05, line)      # Haltelinie Richtung Süden (+z)
	var cz0 := b.z + h + 1
	_rect(st, CONNECTOR_X - 0.3, cz0, CONNECTOR_X - 0.1, CONNECTOR_Z_END - 8, 0.05, yellow)
	_rect(st, CONNECTOR_X + 0.1, cz0, CONNECTOR_X + 0.3, CONNECTOR_Z_END - 8, 0.05, yellow)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _rect(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	var p := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.add_vertex(p[k])


# ---------------------------------------------------------------- Häuserblöcke

func _build_blocks() -> void:
	var neon := [Color(1, 0.2, 0.7), Color(0.2, 0.85, 1), Color(1, 0.75, 0.2), Color(0.6, 0.3, 1), Color(0.3, 1, 0.5)]
	var facade := [Color(0.5, 0.48, 0.46), Color(0.36, 0.4, 0.46), Color(0.58, 0.5, 0.4), Color(0.26, 0.29, 0.34), Color(0.55, 0.36, 0.3)]
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.35, 0.45)
	glass.metallic = 0.7
	glass.roughness = 0.15
	var mats := []
	for c in facade:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		mats.append(m)
	mats.append(glass)
	var body := StaticBody3D.new()
	add_child(body)
	var h := ROAD_W * 0.5 + SIDEWALK
	for i in NX - 1:
		for j in NZ - 1:
			var c0 := node_pos(i, j)
			var x0 := c0.x + h
			var z0 := c0.z + h
			var size := SPACING - 2.0 * h    # bebaubare Fläche pro Block
			# Block mit dem Autohändler: frei lassen, Parkplatz
			if i == 2 and j == NZ - 2:
				_build_dealer(Vector3(x0 + size * 0.5, 0, z0 + size * 0.5), size)
				continue
			# 2x2 Gebäude pro Block mit zufälliger Höhe
			var half := size * 0.5
			for gx in 2:
				for gz in 2:
					if _rng.randf() < 0.12 and not (gx == 0 and gz == 1 and not _landmark(i, j).is_empty()):
						continue   # kleiner Platz
					var w := half - _rng.randf_range(2.0, 6.0)
					var d := half - _rng.randf_range(2.0, 6.0)
					var center_dist := Vector2(c0.x + SPACING * 0.5, c0.z + SPACING * 0.5).distance_to(Vector2(0, -600))
					var tall := clampf(1.0 - center_dist / 300.0, 0.15, 1.0)
					var bh := _rng.randf_range(12.0, 30.0) + tall * _rng.randf_range(10.0, 90.0)
					var cx := x0 + gx * half + half * 0.5
					var cz := z0 + gz * half + half * 0.5
					var mi := _building_model(w, bh, d)
					mi.position = Vector3(cx, bh * 0.5, cz)
					add_child(mi)
					var cs := CollisionShape3D.new()
					var shape := BoxShape3D.new()
					shape.size = Vector3(w, bh, d)
					cs.shape = shape
					cs.position = mi.position
					body.add_child(cs)
					# Name und Art des Gebäudes, Neonlicht am Boden
					var bname := ""
					var kind := ""
					var lm := _landmark(i, j)
					if not lm.is_empty() and gx == 0 and gz == 1:
						bname = lm[2]
						kind = lm[3]
					else:
						var nb: Array = NAME_B[_rng.randi() % NAME_B.size()]
						bname = "%s %s" % [NAME_A[_rng.randi() % NAME_A.size()], nb[0]]
						kind = nb[1]
					var ncol: Color = neon[_rng.randi() % neon.size()]
					_add_ground_neon(Vector3(cx, 0, cz), w, d, ncol)
					buildings.append({"name": bname, "kind": kind, "color": ncol,
						"rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d), "model": mi.get_meta("model")})
					# Neonband und Fensterbänder
					if _rng.randf() < 0.55:
						var col: Color = neon[_rng.randi() % neon.size()]
						var band := _neon_box(Vector3(w + 0.3, 1.2, d + 0.3), col)
						band.position = Vector3(0, bh * 0.5 - 2.5, 0)
						mi.add_child(band)
					if bh > 40.0 and _rng.randf() < 0.7:
						var col2: Color = neon[_rng.randi() % neon.size()]
						var stripe := _neon_box(Vector3(0.6, bh * 0.7, d + 0.4), col2)
						stripe.position = Vector3(w * 0.5, -bh * 0.1, 0)
						mi.add_child(stripe)
			# Schriftzug über dem Kasino des Blocks (falls es eins gibt)
			for bd in buildings:
				if bd.kind == "casino" and not bd.has("label") and block_rect(i, j).encloses(bd.rect):
					bd["label"] = true
					var lbl := Label3D.new()
					lbl.text = bd.name.to_upper()
					lbl.font_size = 140
					lbl.outline_size = 24
					lbl.pixel_size = 0.03
					lbl.modulate = bd.color
					lbl.outline_modulate = Color(0.1, 0, 0.1)
					lbl.shaded = false
					lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
					var rc: Vector2 = bd.rect.get_center()
					lbl.position = Vector3(rc.x, 30.0, rc.y)
					add_child(lbl)
					break
	# Laternen-Palmen an den Gehwegen der Hauptstraße (Zubringer-Achse)
	_build_palms()


## Hochhaus-Modelle (Kenney City Kit Commercial, CC0): Name -> Größe im Modell
const BUILDING_MODELS := {
	"building-a": Vector3(0.88, 1.29, 0.94), "building-b": Vector3(0.97, 1.29, 0.94),
	"building-d": Vector3(0.84, 1.29, 0.9), "building-f": Vector3(0.84, 1.69, 1.03),
	"building-g": Vector3(0.97, 1.69, 0.92), "building-h": Vector3(0.88, 1.29, 1.01),
	"building-i": Vector3(1.24, 1.68, 1.3), "building-l": Vector3(1.37, 2.27, 1.4),
	"building-m": Vector3(1.24, 3.15, 1.24), "building-n": Vector3(2.32, 2.48, 1.82),
	"building-skyscraper-a": Vector3(1.36, 2.88, 1.36), "building-skyscraper-b": Vector3(1.36, 4.48, 1.36),
	"building-skyscraper-c": Vector3(1.28, 4.08, 1.39), "building-skyscraper-d": Vector3(1.28, 5.47, 1.39),
	"building-skyscraper-e": Vector3(1.3, 4.08, 1.24),
}


## Gebäude aus einem passenden 3D-Modell, auf Breite w, Höhe h, Tiefe d gestreckt.
## Der Ursprung liegt in der Mitte (wie früher die Box).
func _building_model(w: float, h: float, d: float) -> Node3D:
	var aspect := h / ((w + d) * 0.5)
	# Modelle mit ähnlichem Verhältnis von Höhe zu Breite, eins davon zufällig
	var cands := []
	for k in BUILDING_MODELS:
		var sz: Vector3 = BUILDING_MODELS[k]
		var a := sz.y / ((sz.x + sz.z) * 0.5)
		cands.append([absf(log(a / aspect)), k])
	cands.sort_custom(func(x, y): return x[0] < y[0])
	var pick: String = cands[_rng.randi() % mini(3, cands.size())][1]
	var holder := Node3D.new()
	var scene: Node3D = load("res://assets/models/city/%s.glb" % pick).instantiate()
	var msz: Vector3 = BUILDING_MODELS[pick]
	scene.scale = Vector3(w / msz.x, h / msz.y, d / msz.z)
	scene.position = Vector3(0, -h * 0.5, 0)
	if _rng.randf() < 0.5:
		scene.rotation.y = PI
	holder.add_child(scene)
	holder.set_meta("model", "res://assets/models/city/%s.glb" % pick)
	return holder


func _landmark(i: int, j: int) -> Array:
	for lm in LANDMARKS:
		if lm[0] == i and lm[1] == j:
			return lm
	return []


## Leuchtender Neonstreifen rund um den Fuß eines Gebäudes, mit Lichtschein auf dem Gehweg
func _add_ground_neon(center: Vector3, w: float, d: float, col: Color) -> void:
	var strip := _neon_box(Vector3(w + 0.5, 0.35, d + 0.5), col)
	strip.position = center + Vector3.UP * 0.17
	add_child(strip)
	var glow := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w + 5.0, d + 5.0)
	glow.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.material_override = m
	glow.position = center + Vector3.UP * 0.06
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)


## Gebäude in der Nähe eines Punktes (Abstand zur Grundfläche), oder {} wenn keins nah genug
func building_near(p: Vector3, max_dist: float) -> Dictionary:
	var best := {}
	var best_d := max_dist
	for b in buildings:
		var r: Rect2 = b.rect
		var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
		var dz := maxf(maxf(r.position.y - p.z, 0.0), p.z - r.end.y)
		var dist := Vector2(dx, dz).length()
		if dist < best_d:
			best_d = dist
			best = b
	return best


func _neon_box(size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_palms() -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.45, 0.33, 0.2)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.2, 0.5, 0.2)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 9.0
	trunk.radial_segments = 6
	trunk.material = trunk_mat
	var crown := SphereMesh.new()
	crown.radius = 2.2
	crown.height = 1.4
	crown.radial_segments = 8
	crown.rings = 3
	crown.material = leaf_mat
	var a := node_pos(0, 0)
	var b := node_pos(NX - 1, NZ - 1)
	var spots: Array[Vector3] = []
	var off := ROAD_W * 0.5 + 2.0
	var z := b.z + 14.0
	while z < CONNECTOR_Z_END - 20.0:
		spots.append(Vector3(CONNECTOR_X - off, 0, z))
		spots.append(Vector3(CONNECTOR_X + off, 0, z))
		z += 18.0
	var mid := a.z + 2 * SPACING
	var x := a.x + 12.0
	while x < b.x - 10.0:
		if fposmod(x - a.x, SPACING) > 14.0 and fposmod(x - a.x, SPACING) < SPACING - 14.0:
			spots.append(Vector3(x, 0, mid - off))
			spots.append(Vector3(x, 0, mid + off))
		x += 16.0
	# Palmen aus dem Kenney Nature Kit (CC0), zwei Sorten abwechselnd
	var kinds := ["tree_palmTall", "tree_palmDetailedTall"]
	for kk in kinds.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CarModel.merged_mesh("res://assets/models/nature/%s.glb" % kinds[kk])
		var mine := []
		for k in spots.size():
			if k % kinds.size() == kk:
				mine.append(spots[k])
		mm.instance_count = mine.size()
		for k in mine.size():
			var sc := _rng.randf_range(6.0, 8.0)
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), mine[k]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


func _build_dealer(center: Vector3, size: float) -> void:
	dealer_pos = center
	buildings.append({"name": "Autohaus Sunset Motors", "kind": "dealer", "color": Color(0.3, 0.9, 1.0), "model": "res://assets/models/cars/sedan-sports.glb",
		"rect": Rect2(center.x - size * 0.5, center.z - size * 0.5, size, size)})
	_add_ground_neon(center + Vector3(0, 0, -size * 0.5 + 9.0), size * 0.8, 14.0, Color(0.3, 0.9, 1.0))
	# Parkplatz
	var lot := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	lot.mesh = pm
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.25, 0.25, 0.27)
	lot.material_override = lm
	lot.position = center + Vector3.UP * 0.05
	add_child(lot)
	# Showroom-Gebäude hinten auf dem Grundstück
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.7, 0.85, 0.6)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.5
	glass.roughness = 0.1
	var show := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(size * 0.8, 8.0, 14.0)
	show.mesh = sb
	show.material_override = glass
	show.position = center + Vector3(0, 4.0, -size * 0.5 + 9.0)
	add_child(show)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sb.size
	cs.shape = shape
	body.position = show.position
	body.add_child(cs)
	add_child(body)
	var sign := Label3D.new()
	sign.text = "AUTOHAUS SUNSET MOTORS"
	sign.font_size = 120
	sign.outline_size = 20
	sign.pixel_size = 0.025
	sign.modulate = Color(0.3, 0.9, 1.0)
	sign.shaded = false
	sign.position = show.position + Vector3(0, 6.5, 7.2)
	add_child(sign)


# ---------------------------------------------------------------- Ampeln

func _make_light_materials() -> void:
	_mat_off = StandardMaterial3D.new()
	_mat_off.albedo_color = Color(0.1, 0.1, 0.1)
	_mat_red = _glow(Color(1, 0.1, 0.05))
	_mat_yellow = _glow(Color(1, 0.75, 0.1))
	_mat_green = _glow(Color(0.2, 1, 0.3))


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	return m


func _build_traffic_lights() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.2, 0.2, 0.22)
	var h := ROAD_W * 0.5 + 1.0
	for i in NX:
		for j in NZ:
			var c := node_pos(i, j)
			# Für jede Zufahrt eine Ampel rechts vor der Kreuzung
			# Richtung des ankommenden Verkehrs: dir. Ampel steht rechts vorne.
			for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				# Gibt es überhaupt eine Zufahrt aus dieser Richtung?
				var from_i := i - int(dir.x)
				var from_j := j - int(dir.z)
				if from_i < 0 or from_i >= NX or from_j < 0 or from_j >= NZ:
					continue
				var right: Vector3 = dir.cross(Vector3.UP)
				var p: Vector3 = c - dir * h + right * h
				var light := _build_light(p, -dir, pole_mat)
				light["axis"] = "ns" if dir.x == 0 else "ew"
				_lights.append(light)
	_update_light_visuals()


func _build_light(p: Vector3, facing: Vector3, pole_mat: Material) -> Dictionary:
	var root := Node3D.new()
	root.position = p
	add_child(root)
	root.look_at(p + facing, Vector3.UP)   # -Z zeigt zum ankommenden Verkehr
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.1
	pm.bottom_radius = 0.12
	pm.height = 4.2
	pm.radial_segments = 6
	pole.mesh = pm
	pole.material_override = pole_mat
	pole.position = Vector3(0, 2.1, 0)
	root.add_child(pole)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 1.3, 0.35)
	box.mesh = bm
	box.material_override = pole_mat
	box.position = Vector3(0, 4.6, 0)
	root.add_child(box)
	var res := {}
	var names := ["red", "yellow", "green"]
	for k in 3:
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28
		sm.radial_segments = 8
		sm.rings = 4
		bulb.mesh = sm
		bulb.position = Vector3(0, 5.0 - k * 0.4, -0.2)
		root.add_child(bulb)
		res[names[k]] = bulb
	return res


func _update_light_visuals() -> void:
	for l in _lights:
		var state := "red"
		if l.axis == "ns":
			state = "green" if light_phase == 0 else ("yellow" if light_phase == 1 else "red")
		else:
			state = "green" if light_phase == 2 else ("yellow" if light_phase == 3 else "red")
		l.red.material_override = _mat_red if state == "red" else _mat_off
		l.yellow.material_override = _mat_yellow if state == "yellow" else _mat_off
		l.green.material_override = _mat_green if state == "green" else _mat_off
