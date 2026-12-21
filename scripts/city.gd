class_name City
extends Node3D
## Das erste Stadtviertel: Downtown von Las Vegas (erfundene Version).
## Straßenraster mit Ampelkreuzungen, Hochhäusern, Neon und einem Autohändler.
## Eine Zubringerstraße führt nach Süden zur Rennstrecke.

const NX := 8                 # Straßen in Nord-Süd-Richtung (entlang z)
const NZ := 7                 # Straßen in Ost-West-Richtung (entlang x)
const SPACING := 80.0         # Abstand der Straßen (Mitte zu Mitte)
const ORIGIN := Vector2(-320, -880)   # Kreuzung (0, 0) in x, z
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
## Parkplätze (Flächen) und markierte Stellplätze {pos, dir}
var parking_lots: Array[Rect2] = []
var parking_slots: Array = []
var park_palm_spots: Array[Vector3] = []
## Alle Palmen (Fuß des Stamms), jede hat einen festen Stamm
var palm_spots: Array[Vector3] = []
const PALM_TRUNK_RADIUS := 0.45
## Ampel umgefahren: liegt so lange, dann steht sie wieder (wenn niemand in der Nähe ist)
const LIGHT_RESPAWN_TIME := 45.0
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
	Terrain.PARKS = []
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
	_update_fallen_lights(delta)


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
			# Blockarten: Parkplatz, Park, Mega-Hochhaus oder gemischte Bebauung
			var btype := _block_type(i, j)
			if btype == "parking":
				_build_parking(c0)
				continue
			if btype == "park":
				_build_park(c0, size)
				continue
			var foot: Array = _footprints(x0, z0, size, btype == "mega")
			for gx in 1:
				for gz in foot.size():
					if gz > 0 and _rng.randf() < 0.1:
						continue   # kleiner Platz
					var fr: Rect2 = foot[gz]
					var w := fr.size.x
					var d := fr.size.y
					var center_dist := Vector2(c0.x + SPACING * 0.5, c0.z + SPACING * 0.5).distance_to(Vector2(-40, -640))
					var tall := clampf(1.0 - center_dist / 380.0, 0.15, 1.0)
					var area_f := clampf(w * d / (size * size * 0.3), 0.7, 1.5)
					var bh := (_rng.randf_range(12.0, 30.0) + tall * _rng.randf_range(10.0, 90.0)) * area_f
					if btype == "mega":
						bh = _rng.randf_range(150.0, 185.0)
					elif gz > 0 and not _landmark(i, j).is_empty():
						bh = minf(bh, 45.0)
					var cx := fr.position.x + w * 0.5
					var cz := fr.position.y + d * 0.5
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
					if not lm.is_empty() and gz == 0:
						bname = lm[2]
						kind = lm[3]
					elif btype == "mega":
						bname = "%s Tower" % NAME_A[_rng.randi() % NAME_A.size()]
						kind = "hotel"
					else:
						var nb: Array = NAME_B[_rng.randi() % NAME_B.size()]
						bname = "%s %s" % [NAME_A[_rng.randi() % NAME_A.size()], nb[0]]
						kind = nb[1]
					var ncol: Color = neon[_rng.randi() % neon.size()]
					if kind in PILLAR_KINDS:
						_add_entrance_pillar(Rect2(cx - w * 0.5, cz - d * 0.5, w, d), Rect2(x0, z0, size, size), ncol)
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
	# Laternen-Palmen an den Gehwegen der Hauptstraße (Zubringer-Achse)
	_build_palms()


## Art des Blocks (i, j). Die Blöcke mit Orten (LANDMARKS) und das Autohaus sind gemischt bebaut.
func _block_type(i: int, j: int) -> String:
	if [Vector2i(2, 1), Vector2i(0, 3), Vector2i(3, 2), Vector2i(5, 1), Vector2i(4, 4), Vector2i(1, 5), Vector2i(6, 3)].has(Vector2i(i, j)):
		return "parking"
	if [Vector2i(2, 2), Vector2i(5, 3), Vector2i(3, 4)].has(Vector2i(i, j)):
		return "park"
	if [Vector2i(1, 2), Vector2i(4, 0), Vector2i(5, 5), Vector2i(4, 2), Vector2i(6, 1)].has(Vector2i(i, j)):
		return "mega"
	return "mixed"


## Grundflächen der Gebäude eines Blocks: unterschiedlich groß, nie das gleiche Muster.
## Das erste ist immer das größte (dort steht ggf. der besondere Ort).
func _footprints(x0: float, z0: float, size: float, mega: bool) -> Array:
	var out: Array = []
	var gap := _rng.randf_range(3.0, 5.0)
	var m := 1.5
	if mega:
		var s := size * 0.62
		var off := (size - s) * 0.5
		out.append(Rect2(x0 + off, z0 + off, s, s))
		return out
	var fx := _rng.randf_range(0.4, 0.62)
	var fz := _rng.randf_range(0.38, 0.62)
	var variant := _rng.randi() % 5
	var raw: Array = []     # Rect2 relativ zu 0..size
	match variant:
		0:   # ein großes Gebäude und zwei schmale
			raw = [Rect2(0, 0, size * 0.64 - gap * 0.5, size),
				Rect2(size * 0.64 + gap * 0.5, 0, size * 0.36 - gap * 0.5, size * fz - gap * 0.5),
				Rect2(size * 0.64 + gap * 0.5, size * fz + gap * 0.5, size * 0.36 - gap * 0.5, size * (1.0 - fz) - gap * 0.5)]
		1:   # links ein langes, rechts zwei
			raw = [Rect2(0, 0, size * fx - gap * 0.5, size),
				Rect2(size * fx + gap * 0.5, 0, size * (1.0 - fx) - gap * 0.5, size * fz - gap * 0.5),
				Rect2(size * fx + gap * 0.5, size * fz + gap * 0.5, size * (1.0 - fx) - gap * 0.5, size * (1.0 - fz) - gap * 0.5)]
		2:   # oben ein langes, unten zwei
			raw = [Rect2(0, 0, size, size * fz - gap * 0.5),
				Rect2(0, size * fz + gap * 0.5, size * fx - gap * 0.5, size * (1.0 - fz) - gap * 0.5),
				Rect2(size * fx + gap * 0.5, size * fz + gap * 0.5, size * (1.0 - fx) - gap * 0.5, size * (1.0 - fz) - gap * 0.5)]
		3:   # U-Form mit offenem Hof
			var t := size * 0.34
			raw = [Rect2(0, 0, size, t),
				Rect2(0, t + gap, t, size - t - gap),
				Rect2(size - t, t + gap, t, size - t - gap)]
		_:   # vier ungleiche
			raw = [Rect2(0, 0, size * fx - gap * 0.5, size * fz - gap * 0.5),
				Rect2(size * fx + gap * 0.5, 0, size * (1.0 - fx) - gap * 0.5, size * fz - gap * 0.5),
				Rect2(0, size * fz + gap * 0.5, size * fx - gap * 0.5, size * (1.0 - fz) - gap * 0.5),
				Rect2(size * fx + gap * 0.5, size * fz + gap * 0.5, size * (1.0 - fx) - gap * 0.5, size * (1.0 - fz) - gap * 0.5)]
	# Zufällig spiegeln, damit nicht jeder Block gleich liegt
	var flip_x := _rng.randf() < 0.5
	var flip_z := _rng.randf() < 0.5
	raw.sort_custom(func(p, q): return p.size.x * p.size.y > q.size.x * q.size.y)
	for r in raw:
		var rx: float = size - r.position.x - r.size.x if flip_x else r.position.x
		var rz: float = size - r.position.y - r.size.y if flip_z else r.position.y
		out.append(Rect2(x0 + rx + m, z0 + rz + m, r.size.x - 2.0 * m, r.size.y - 2.0 * m))
	return out


## Parkplatz mit markierten Stellplätzen, Schranke-Schild und Plätzen für geparkte Autos
func _build_parking(c0: Vector3) -> void:
	var h := ROAD_W * 0.5
	var x0 := c0.x + h
	var z0 := c0.z + h
	var size := SPACING - ROAD_W          # bis an die Straßen
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rect(st, x0, z0, x0 + size, z0 + size, 0.05, Color(0.24, 0.24, 0.27))
	var line := Color(0.92, 0.92, 0.88)
	var stall_w := 3.0
	var stall_l := 5.6
	var n := int((size - 10.0) / stall_w)
	var sx := x0 + (size - n * stall_w) * 0.5
	var rows := [z0 + 6.0, z0 + size - 6.0 - stall_l]
	for r in 2:
		var rz: float = rows[r]
		_rect(st, sx, rz - 0.1 if r == 1 else rz + stall_l - 0.1, sx + n * stall_w, rz + 0.1 if r == 1 else rz + stall_l + 0.1, 0.06, line)
		for k in n + 1:
			_rect(st, sx + k * stall_w - 0.08, rz, sx + k * stall_w + 0.08, rz + stall_l, 0.06, line)
		for k in n:
			var pos := Vector3(sx + (k + 0.5) * stall_w, 0.0, rz + stall_l * 0.5)
			# Autos stehen mit der Nase zur Mitte
			var dir := Vector3(0, 0, 1) if r == 0 else Vector3(0, 0, -1)
			parking_slots.append({"pos": pos, "dir": dir})
	# Fahrbahnpfeile in der Mitte
	var mid := z0 + size * 0.5
	for k in 3:
		var ax := x0 + size * (0.25 + 0.25 * k)
		_rect(st, ax - 2.0, mid - 0.2, ax + 2.0, mid + 0.2, 0.06, Color(0.9, 0.9, 0.9, 1))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var rect := Rect2(x0, z0, size, size)
	parking_lots.append(rect)
	var pname := "Parkplatz %s" % ["Nord", "Mitte", "Süd", "West", "Ost"][parking_lots.size() % 5]
	buildings.append({"name": pname, "kind": "parking", "color": Color(0.35, 0.65, 1.0), "model": "", "rect": rect})
	# Leuchtschild "P" am Rand
	var sign := Label3D.new()
	sign.text = "P  PARKEN"
	sign.font_size = 120
	sign.outline_size = 20
	sign.pixel_size = 0.03
	sign.modulate = Color(0.35, 0.7, 1.0)
	sign.outline_modulate = Color(0, 0.05, 0.15)
	sign.shaded = false
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.position = Vector3(x0 + size * 0.5, 9.0, z0 + 1.0)
	add_child(sign)
	var pole := _neon_box(Vector3(0.4, 8.0, 0.4), Color(0.35, 0.7, 1.0))
	pole.position = Vector3(x0 + size * 0.5, 4.0, z0 + 1.0)
	add_child(pole)


## Kleiner Wüstenpark mit Brunnen, Wegen und Palmen
func _build_park(c0: Vector3, size: float) -> void:
	var h := ROAD_W * 0.5 + SIDEWALK
	var x0 := c0.x + h
	var z0 := c0.z + h
	var cx := x0 + size * 0.5
	var cz := z0 + size * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rect(st, x0, z0, x0 + size, z0 + size, 0.05, Color(0.5, 0.62, 0.38))
	_rect(st, cx - 2.0, z0, cx + 2.0, z0 + size, 0.06, Color(0.78, 0.7, 0.55))
	_rect(st, x0, cz - 2.0, x0 + size, cz + 2.0, 0.06, Color(0.78, 0.7, 0.55))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Brunnen
	var basin := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 7.0
	cm.bottom_radius = 7.5
	cm.height = 0.9
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.7, 0.68, 0.65)
	cm.material = bm
	basin.mesh = cm
	basin.position = Vector3(cx, 0.45, cz)
	add_child(basin)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 6.2
	wm.bottom_radius = 6.2
	wm.height = 0.1
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.2, 0.6, 0.9)
	wmat.emission_enabled = true
	wmat.emission = Color(0.1, 0.5, 0.9)
	wm.material = wmat
	water.mesh = wm
	water.position = Vector3(cx, 0.9, cz)
	add_child(water)
	var col := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 7.2
	sh.height = 1.0
	cs.shape = sh
	col.position = Vector3(cx, 0.5, cz)
	col.add_child(cs)
	add_child(col)
	# Niedrige Steinmauern zum Draufklettern (1,1 m hoch)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var wall := MeshInstance3D.new()
			var bm2 := BoxMesh.new()
			bm2.size = Vector3(10.0, 1.1, 1.2)
			var wmt := StandardMaterial3D.new()
			wmt.albedo_color = Color(0.62, 0.58, 0.52)
			bm2.material = wmt
			wall.mesh = bm2
			wall.position = Vector3(cx + sx * 22.0, Terrain.height(cx + sx * 22.0, cz + sz * 27.0) + 0.55, cz + sz * 22.0 + sz * 5.0)
			add_child(wall)
			var wcol := StaticBody3D.new()
			var wcs := CollisionShape3D.new()
			var wsh := BoxShape3D.new()
			wsh.size = bm2.size
			wcs.shape = wsh
			wcol.position = wall.position
			wcol.add_child(wcs)
			add_child(wcol)
	# Palmen in den vier Ecken des Parks
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			for k in 2:
				park_palm_spots.append(Vector3(cx + sx * (14.0 + k * 9.0), 0, cz + sz * (14.0 + (1 - k) * 9.0)))
				park_palm_spots[-1].y = Terrain.height(park_palm_spots[-1].x, park_palm_spots[-1].z)
	var rect := Rect2(x0, z0, size, size)
	Terrain.PARKS.append(rect)
	buildings.append({"name": "Mirage Park", "kind": "park", "color": Color(0.4, 0.9, 0.5), "model": "", "rect": rect})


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
const PILLAR_KINDS := ["exchange", "garage", "police", "casino", "fence", "home"]


## Kleine leuchtende Säule vor dem Eingang (zur nächsten Straße hin)
func _add_entrance_pillar(r: Rect2, block: Rect2, col: Color) -> void:
	var gaps := [r.position.x - block.position.x, block.end.x - r.end.x, r.position.y - block.position.y, block.end.y - r.end.y]
	var best := 0
	for k in 4:
		if gaps[k] < gaps[best]:
			best = k
	var c := r.get_center()
	var pos := Vector3.ZERO
	match best:
		0: pos = Vector3(block.position.x - 1.2, 0, c.y)
		1: pos = Vector3(block.end.x + 1.2, 0, c.y)
		2: pos = Vector3(c.x, 0, block.position.y - 1.2)
		_: pos = Vector3(c.x, 0, block.end.y + 1.2)
	var pillar := _neon_box(Vector3(0.5, 2.4, 0.5), col)
	pillar.position = pos + Vector3(0, 1.2, 0)
	add_child(pillar)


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
	m.emission_energy_multiplier = 1.6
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
	spots.append_array(park_palm_spots)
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
	# Stämme sind fest: man kann nicht mehr durch Palmen fahren
	var trunk_body := StaticBody3D.new()
	trunk_body.name = "PalmTrunks"
	add_child(trunk_body)
	for sp in spots:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = PALM_TRUNK_RADIUS
		sh.height = 6.0
		cs.shape = sh
		cs.position = sp + Vector3.UP * 3.0
		trunk_body.add_child(cs)
	palm_spots = spots


func _build_dealer(center: Vector3, size: float) -> void:
	dealer_pos = center
	buildings.append({"name": "Autohaus Sunset Motors", "kind": "dealer", "color": Color(0.3, 0.9, 1.0), "model": "res://assets/models/cars/sedan-sports.glb",
		"rect": Rect2(center.x - size * 0.5, center.z - size * 0.5, size, size)})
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
				light.detector.body_entered.connect(func(b: Node3D): _on_light_hit(light, b))
	_update_light_visuals()


func _build_light(p: Vector3, facing: Vector3, pole_mat: Material) -> Dictionary:
	# Die Ampel ist ein Physik-Körper, der erst beim Anfahren losgelassen wird.
	# Solange sie steht, kollidiert sie mit nichts (kein Betonpfosten-Effekt):
	# ein Auto fährt sie um, statt an ihr abzuprallen.
	var root := RigidBody3D.new()
	root.position = p
	root.mass = 60.0
	root.freeze = true
	root.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	root.collision_layer = 0
	root.collision_mask = 0
	add_child(root)
	root.look_at(p + facing, Vector3.UP)   # -Z zeigt zum ankommenden Verkehr
	var shape_pole := CollisionShape3D.new()
	var sp := BoxShape3D.new()
	sp.size = Vector3(0.24, 4.2, 0.24)
	shape_pole.shape = sp
	shape_pole.position = Vector3(0, 2.1, 0)
	root.add_child(shape_pole)
	var shape_box := CollisionShape3D.new()
	var sbx := BoxShape3D.new()
	sbx.size = Vector3(0.45, 1.3, 0.35)
	shape_box.shape = sbx
	shape_box.position = Vector3(0, 4.6, 0)
	root.add_child(shape_box)
	var det := Area3D.new()
	det.collision_layer = 0
	det.collision_mask = 1
	var dcs := CollisionShape3D.new()
	var dsh := CylinderShape3D.new()
	dsh.radius = 0.6
	dsh.height = 3.0
	dcs.shape = dsh
	dcs.position = Vector3(0, 1.5, 0)
	det.add_child(dcs)
	root.add_child(det)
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
	var res := {"body": root, "detector": det, "home": root.transform, "down": false, "down_time": 0.0}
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
		if l.down:
			continue
		var state := "red"
		if l.axis == "ns":
			state = "green" if light_phase == 0 else ("yellow" if light_phase == 1 else "red")
		else:
			state = "green" if light_phase == 2 else ("yellow" if light_phase == 3 else "red")
		l.red.material_override = _mat_red if state == "red" else _mat_off
		l.yellow.material_override = _mat_yellow if state == "yellow" else _mat_off
		l.green.material_override = _mat_green if state == "green" else _mat_off


## Ein Auto fährt in die Ampel: sie kippt in Fahrtrichtung um und geht aus.
func _on_light_hit(l: Dictionary, b: Node3D) -> void:
	if l.down or not (b is RigidBody3D):
		return
	var v: Vector3 = (b as RigidBody3D).linear_velocity
	v.y = 0.0
	if v.length() < 1.5:
		return
	l.down = true
	l.down_time = 0.0
	var body: RigidBody3D = l.body
	body.collision_layer = 2       # fällt auf den Boden, Autos schieben sie weg
	body.collision_mask = 1
	body.freeze = false
	var push := v.normalized() * clampf(v.length(), 3.0, 25.0) * body.mass * 0.6
	body.apply_impulse(push, Vector3.UP * 3.5)
	for k in ["red", "yellow", "green"]:
		l[k].material_override = _mat_off


func _update_fallen_lights(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for l in _lights:
		if not l.down:
			continue
		l.down_time += delta
		if l.down_time < LIGHT_RESPAWN_TIME:
			continue
		var home: Transform3D = l.home
		if cam and cam.global_position.distance_to(to_global(home.origin)) < 70.0:
			continue
		var body: RigidBody3D = l.body
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.transform = home
		l.down = false
		_update_light_visuals()
