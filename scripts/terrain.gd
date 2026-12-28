class_name Terrain
extends Node3D
## Gelände: flach in Stadt und Rennstrecke, außen Hügel und Berge, dazu Seen und Flüsse.
## Höhe und Wasser lassen sich überall mit Terrain.height() und Terrain.depth() abfragen.

const WATER_Y := -0.6
## Die Werte hier fragen die Karte selbst ab (Gfx.read_...): Je nachdem, welches Skript zuerst lädt, sind
## die fertigen Schalter in Gfx noch leer.
## Rand der Welt. Kleine Karte: nur die Stadt, der Stunt-Park und ein Ring aus Hügeln
static var X0 := -380.0 if Gfx._read_small_map() else (OnlineMap.WORLD.position.x if Gfx.read_site() == "stadt" else (-600.0 if (Gfx._read_map() == "strecke" or Gfx.read_site() != "") else -1200.0))
static var X1 := 680.0 if Gfx._read_small_map() else (OnlineMap.WORLD.end.x if Gfx.read_site() == "stadt" else (600.0 if (Gfx._read_map() == "strecke" or Gfx.read_site() != "") else 1200.0))
static var Z0 := -1200.0 if Gfx._read_small_map() else (OnlineMap.WORLD.position.y if Gfx.read_site() == "stadt" else (-600.0 if (Gfx._read_map() == "strecke" or Gfx.read_site() != "") else -1300.0))
static var Z1 := -20.0 if Gfx._read_small_map() else (OnlineMap.WORLD.end.y if Gfx.read_site() == "stadt" else (600.0 if (Gfx._read_map() == "strecke" or Gfx.read_site() != "") else 1100.0))
## Die Wasseroberfläche ist nur für das Schwebe-Bike fest, auf einer eigenen Kollisionsebene.
## Abfragen, die nur festen Boden suchen, nehmen SOLID als Maske.
const WATER_LAYER := 1 << 9
const SOLID := 0xFFFFFFFF & ~WATER_LAYER
const HILLS := &"hills"          ## Gruppe des Geländes: Hügel zählen für Motorräder nicht als Rampe
const STEP := 10.0
const BED := -4.5

## Seen: Mitte, Radius in x, Radius in z
static var LAKES: Array = LAKES_SMALL if Gfx.small_map else LAKES_BIG
const LAKES_BIG := [
	[Vector2(560, -250), 150.0, 105.0],
	[Vector2(-190, -1005), 82.0, 52.0],      # Stadtsee im Nordwesten der Stadt
	[Vector2(-560, 250), 125.0, 90.0],
	[Vector2(380, 640), 85.0, 60.0],
	[Vector2(-300, 820), 90.0, 65.0],
]
## Kleine Karte: Der Fluss endet in einem Teich zwischen den Hügeln (gleiche Reihenfolge wie oben)
const LAKES_SMALL := [
	[Vector2(545, -400), 58.0, 48.0],
	[Vector2(-190, -1005), 82.0, 52.0],
]
## Flüsse: Punkte, halbe Breite. Zusammen verbinden sie alle Seen zu einer Kette:
## Stadtsee -> (durch die Stadt) -> Ostsee -> Südostsee -> Südsee -> Westsee
static var RIVERS: Array = RIVERS_SMALL if Gfx.small_map else RIVERS_BIG
const RIVERS_BIG := [
	[[Vector2(-125, -985), Vector2(-40, -950), Vector2(40, -880), Vector2(140, -815), Vector2(250, -760),
		Vector2(340, -680), Vector2(410, -585), Vector2(470, -480), Vector2(520, -370)], 11.0],
	[[Vector2(320, 680), Vector2(180, 745), Vector2(40, 785), Vector2(-110, 800), Vector2(-225, 812)], 13.0],
	[[Vector2(860, -800), Vector2(760, -600), Vector2(660, -420), Vector2(590, -300)], 15.0],
	[[Vector2(530, -150), Vector2(470, 50), Vector2(420, 250), Vector2(395, 420), Vector2(380, 590)], 15.0],
	[[Vector2(-860, -250), Vector2(-700, -60), Vector2(-600, 140)], 14.0],
	[[Vector2(-530, 320), Vector2(-450, 500), Vector2(-390, 700), Vector2(-320, 780)], 14.0],
]
const RIVERS_SMALL := [
	[[Vector2(-125, -985), Vector2(-40, -950), Vector2(40, -880), Vector2(140, -815), Vector2(250, -760),
		Vector2(340, -680), Vector2(410, -585), Vector2(470, -480), Vector2(520, -420)], 11.0],
]
## Flache Zonen (Stadt, Rennstrecke, Zubringer): Rect2 mit Rand
const FLAT := [
	Rect2(-470, -1090, 1230, 670),     # Stadt (City.AREA)
	Rect2(-245, -205, 510, 450),
	Rect2(20, -430, 120, 250),
	# Bergwerk: Plateau und Zufahrt von der Stadt
	Rect2(-780, -700, 260, 260),
	Rect2(-540, -620, 200, 120),
	Rect2(-810, -405, 545, 195),       # Flughafen
	Rect2(225, -430, 200, 250),        # Hafen
	Rect2(-265, -430, 375, 230),       # Stunt-Park (City.STUNT_C)
	Rect2(90, -430, 150, 230),         # Halfpipe des Stunt-Parks (City.STUNT_PIPE)
]
static var FLAT_TRACK: Rect2 = OnlineMap.FLAT[Gfx.read_site()] if Gfx.read_site() != "" else Rect2(-260, -230, 540, 490)   ## Karte nur mit Rennstrecke
## Kleine Karte: Hier beginnen die Hügel direkt hinter den letzten Häusern. City trägt dafür vor dem
## Bau des Geländes alles Gebaute als Kreise ein: [Mitte (Vector2), Radius]
static var BUILT: Array = []
const HILL_START := 16.0      ## so viele Meter bleibt es hinter Häusern und Straßen eben
const HILL_FULL := 105.0      ## ab hier sind die Hügel so hoch, wie sie werden
static var _built_dist := PackedFloat32Array()   ## Abstand zum Gebauten pro Gitterpunkt
const FLAT_AIRPORT := 5
const FLAT_HARBOR := 6
const FLAT_STUNT := 7
const FLAT_PIPE := 8
## Stege, Kai und Schiffe im Wasser (x, z), vom Hafen eingetragen: Boote prallen daran ab
static var PIERS: Array[Rect2] = []
## Bergwerk: Mitte des Plateaus und der Grube
const MINE_C := Vector2(-650, -570)
const PIT_C := Vector2(-650, -870)
const PIT_R := 170.0
const PIT_DEPTH := 48.0
## Parks der Stadt, von City eingetragen: [Mitte (Vector2), halbe Seitenlänge, Drehung].
## Sie bekommen sanfte Hügel.
static var PARKS: Array = []
const PARK_HILL := 1.3   ## Höhe der Hügel im Park (m)

static var _noise: FastNoiseLite
static var _warp: FastNoiseLite
static var _grid := PackedFloat32Array()
static var _nx := 0
static var _nz := 0


static func _init_noise() -> void:
	if _noise != null:
		return
	_noise = FastNoiseLite.new()
	_noise.seed = 77
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.frequency = 0.0042
	_warp = FastNoiseLite.new()
	_warp.seed = 5
	_warp.frequency = 0.011


## Sanfte Hügel im Ring um den Brunnen eines Parks (Wege bleiben eben)
static func _park_h(x: float, z: float) -> float:
	var out := 0.0
	for pk: Array in PARKS:
		var half: float = pk[1]
		var l: Vector2 = (Vector2(x, z) - pk[0]).rotated(-pk[2])
		if absf(l.x) > half or absf(l.y) > half:
			continue
		var q := maxf(absf(l.x), absf(l.y)) / half
		# Flache Hügel (höchstens etwa 12° steil), damit Autos drüberfahren können;
		# außen bleibt ein ebener Rand für die Mauern
		var m := smoothstep(0.24, 0.5, q) * (1.0 - smoothstep(0.6, 0.86, q))
		var path := minf(absf(l.x), absf(l.y))
		m *= smoothstep(2.6, 9.0, path)
		out = maxf(out, PARK_HILL * m)
	return out


## Tagebau: stufenförmige Grube (flache Rampen, damit man hineinfahren kann)
static func _pit_h(pr: float) -> float:
	var s := (1.0 - pr) * 5.0
	var stair := floorf(s) + smoothstep(0.25, 1.0, s - floorf(s))
	return -PIT_DEPTH * stair / 5.0


## Abstand zum Gebauten für jeden Gitterpunkt (weiter weg als HILL_FULL: genau HILL_FULL)
static func _measure_built() -> void:
	_built_dist.resize(_nx * _nz)
	_built_dist.fill(HILL_FULL)
	for b: Array in BUILT:
		var c: Vector2 = b[0]
		var reach: float = b[1] + HILL_FULL
		for iz in range(maxi(ceili((c.y - reach - Z0) / STEP), 0), mini(floori((c.y + reach - Z0) / STEP), _nz - 1) + 1):
			for ix in range(maxi(ceili((c.x - reach - X0) / STEP), 0), mini(floori((c.x + reach - X0) / STEP), _nx - 1) + 1):
				var i := iz * _nx + ix
				var d := maxf(c.distance_to(Vector2(X0 + ix * STEP, Z0 + iz * STEP)) - b[1], 0.0)
				if d < _built_dist[i]:
					_built_dist[i] = d


static func _built_dist_at(x: float, z: float) -> float:
	return _built_dist[roundi((z - Z0) / STEP) * _nx + roundi((x - X0) / STEP)]


static func _flat_dist(x: float, z: float) -> float:
	if not _built_dist.is_empty():
		return maxf(_built_dist_at(x, z) - HILL_START, 0.0)
	var best := INF
	for r: Rect2 in ([FLAT_TRACK] if Gfx.track_only else FLAT):
		var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
		var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
		best = minf(best, sqrt(dx * dx + dz * dz))
	return best


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Abstand zum Wasserrand (negativ = im Wasserbecken)
static func water_dist(x: float, z: float) -> float:
	if Gfx.track_only:
		return INF     # nur Wüste
	_init_noise()
	var w := Vector2(_warp.get_noise_2d(x, z), _warp.get_noise_2d(z + 400.0, x - 300.0)) * 38.0
	var p := Vector2(x, z) + w
	var best := INF
	for l in LAKES:
		var c: Vector2 = l[0]
		var q := (p - c)
		var r := sqrt(q.x * q.x / (l[1] * l[1]) + q.y * q.y / (l[2] * l[2]))
		best = minf(best, (r - 1.0) * minf(l[1], l[2]))
	for rv in RIVERS:
		var pts: Array = rv[0]
		for i in pts.size() - 1:
			best = minf(best, _seg_dist(p, pts[i], pts[i + 1]) - float(rv[1]))
	return best


static func _compute(x: float, z: float) -> float:
	_init_noise()
	var d := _flat_dist(x, z)
	var h := 0.0
	if d > 0.0 and Gfx.small_map:
		var val := _noise.get_noise_2d(x * 1.6, z * 1.6) * 0.5 + 0.5
		h = smoothstep(0.0, HILL_FULL - HILL_START, d) * (12.0 + 75.0 * pow(clampf(val, 0.0, 1.0), 1.7))
		# Zum Rand hin höher, damit man nicht über das Ende der Welt schaut
		var e := minf(minf(x - X0, X1 - x), minf(z - Z0, Z1 - z))
		h += (smoothstep(130.0, 20.0, e) * 45.0 + smoothstep(55.0, 0.0, e) * 50.0) * smoothstep(0.0, 80.0, d)
	elif d > 0.0:
		var amp := smoothstep(10.0, 200.0, d)
		var val := _noise.get_noise_2d(x, z) * 0.5 + 0.5
		h = amp * (6.0 + 95.0 * pow(clampf(val, 0.0, 1.0), 2.2))
		var e := minf(minf(x - X0, X1 - x), minf(z - Z0, Z1 - z))
		h += smoothstep(260.0, 40.0, e) * (55.0 if Gfx.track_only else 140.0) * smoothstep(0.0, 120.0, d)
	h += _park_h(x, z)
	var pr := Vector2(x, z).distance_to(PIT_C) / PIT_R
	if pr < 1.35 and Gfx.has_mine:
		h *= smoothstep(1.0, 1.35, pr)
		if pr < 1.0:
			h += _pit_h(pr)
	var dw := water_dist(x, z)
	if dw < 80.0:
		h *= smoothstep(8.0, 80.0, dw)
		var t := 1.0 - smoothstep(-2.0, 14.0, dw)
		h = lerpf(h, BED, t)
	return h


## Höhe des Geländes an einer Stelle (aus dem fertigen Gitter, sonst berechnet)
static func height(x: float, z: float) -> float:
	if _grid.is_empty():
		return _compute(x, z)
	var fx := clampf((x - X0) / STEP, 0.0, _nx - 1.001)
	var fz := clampf((z - Z0) / STEP, 0.0, _nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := _grid[iz * _nx + ix]
	var b := _grid[iz * _nx + ix + 1]
	var c := _grid[(iz + 1) * _nx + ix]
	var e := _grid[(iz + 1) * _nx + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, e, tx), tz)


## Genaue Höhe der sichtbaren Fläche: jedes Gitterfeld besteht aus zwei Dreiecken (siehe _build_mesh).
## height() rundet dazwischen ab und liegt an steilen Kanten bis zu einigen Metern daneben.
static func surface(x: float, z: float) -> float:
	if _grid.is_empty():
		return _compute(x, z)
	var fx := clampf((x - X0) / STEP, 0.0, _nx - 1.001)
	var fz := clampf((z - Z0) / STEP, 0.0, _nz - 1.001)
	var i := int(fz) * _nx + int(fx)
	var tx := fx - int(fx)
	var tz := fz - int(fz)
	var b := _grid[i + 1]
	var c := _grid[i + _nx]
	if tx + tz <= 1.0:
		var a := _grid[i]
		return a + (b - a) * tx + (c - a) * tz
	var d := _grid[i + _nx + 1]
	return d + (c - d) * (1.0 - tx) + (b - d) * (1.0 - tz)


## Wassertiefe an einer Stelle (0 = trocken)
static func depth(x: float, z: float) -> float:
	if in_pit(x, z):
		return 0.0
	return maxf(WATER_Y - height(x, z), 0.0)


## Wassertiefe für etwas an Position p: auf einer Brücke (hoch über dem Wasser) ist man trocken
static func depth_at(p: Vector3) -> float:
	if p.y > WATER_Y + 1.0:
		return 0.0
	return depth(p.x, p.z)


## Wassertiefe für Boote: an Stegen und Schiffen ist kein Durchkommen
static func boat_depth(x: float, z: float) -> float:
	var p := Vector2(x, z)
	for r in PIERS:
		if r.has_point(p):
			return 0.0
	return depth(x, z)


## Flughafen, Hafen und Stunt-Park haben eigene, ebene Flächen (keine Felsen, kein Sand)
static func is_site(x: float, z: float, margin := 0.0) -> bool:
	var p := Vector2(x, z)
	if Gfx.track_only:
		return OnlineMap.is_built(p, margin) if Gfx.site != "" else RacePark.is_built(p, margin)
	return (Gfx.has_airport and FLAT[FLAT_AIRPORT].grow(margin).has_point(p)) \
		or (Gfx.has_harbor and FLAT[FLAT_HARBOR].grow(margin).has_point(p)) \
		or FLAT[FLAT_STUNT].grow(margin).has_point(p) or FLAT[FLAT_PIPE].grow(margin).has_point(p) \
		or (Gfx.has_track and City.TRACK_BANK.grow(margin).has_point(p))


static func in_pit(x: float, z: float) -> bool:
	return Gfx.has_mine and Vector2(x, z).distance_to(PIT_C) < PIT_R * 1.4


static func is_water(x: float, z: float) -> bool:
	return height(x, z) < WATER_Y and not in_pit(x, z)


func _ready() -> void:
	_init_noise()
	_nx = int((X1 - X0) / STEP) + 1
	_nz = int((Z1 - Z0) / STEP) + 1
	_built_dist.clear()
	if Gfx.small_map:
		_measure_built()
	_grid.resize(_nx * _nz)
	for iz in _nz:
		for ix in _nx:
			_grid[iz * _nx + ix] = _compute(X0 + ix * STEP, Z0 + iz * STEP)
	_build_mesh()
	_build_collision()
	_build_water()


func _build_mesh() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(_nx * _nz)
	norms.resize(_nx * _nz)
	cols.resize(_nx * _nz)
	for iz in _nz:
		for ix in _nx:
			var i := iz * _nx + ix
			var h := _grid[i]
			var x := X0 + ix * STEP
			var z := Z0 + iz * STEP
			verts[i] = Vector3(x, h, z)
			var hl := _grid[iz * _nx + maxi(ix - 1, 0)]
			var hr := _grid[iz * _nx + mini(ix + 1, _nx - 1)]
			var hu := _grid[maxi(iz - 1, 0) * _nx + ix]
			var hd := _grid[mini(iz + 1, _nz - 1) * _nx + ix]
			var n := Vector3(hl - hr, 2.0 * STEP, hu - hd).normalized()
			norms[i] = n
			cols[i] = _color(x, z, h, n)
	for iz in _nz - 1:
		for ix in _nx - 1:
			var a := iz * _nx + ix
			var b := a + 1
			var c := a + _nx
			var d := c + 1
			idx.append_array([a, c, b, b, c, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Gfx.surface_material(true, Color.WHITE, true)
	mi.custom_aabb = AABB(Vector3(X0, -10, Z0), Vector3(X1 - X0, 300, Z1 - Z0))
	add_child(mi)


func _color(x: float, z: float, h: float, n: Vector3) -> Color:
	var sand := Color(0.74, 0.58, 0.42)
	for k in (range(3, 5) if Gfx.has_mine else []):
		var fr: Rect2 = FLAT[k]
		if fr.has_point(Vector2(x, z)):
			return Color(0.52, 0.49, 0.46) if k == 3 else Color(0.5, 0.42, 0.34)
	for pk: Array in PARKS:
		var l: Vector2 = (Vector2(x, z) - pk[0]).rotated(-pk[2])
		if absf(l.x) <= pk[1] and absf(l.y) <= pk[1]:
			return Color(0.48, 0.6, 0.36).lerp(Color(0.62, 0.55, 0.42), clampf(_park_h(x, z) / 14.0, 0.0, 0.4))
	var pr := Vector2(x, z).distance_to(PIT_C) / PIT_R
	if pr < 1.0 and Gfx.has_mine:
		var sb := (1.0 - pr) * 5.0
		var band := floorf(sb)
		var cc := Color(0.62, 0.36, 0.22).lerp(Color(0.2, 0.15, 0.14), band / 5.0)
		return cc.lerp(Color(0.75, 0.6, 0.45), 0.55 * (1.0 - smoothstep(0.0, 0.3, sb - band)))
	if Gfx.small_map and h == 0.0 and _flat_dist(x, z) == 0.0:
		# Pflaster zwischen den Häusern, nach außen und am Stunt-Park Sand
		var town := smoothstep(HILL_START, 5.0, _built_dist_at(x, z)) * smoothstep(-415.0, -435.0, z)
		return sand.lerp(Color(0.5, 0.48, 0.45), town)
	if h == 0.0 and _flat_dist(x, z) == 0.0:
		if City.area().has_point(Vector2(x, z)):
			return Color(0.5, 0.48, 0.45)     # Stadt: Beton und Pflaster zwischen den Häusern
		return sand
	var c := sand
	var slope := 1.0 - n.y
	var rock := Color(0.55, 0.43, 0.34).lerp(Color(0.46, 0.41, 0.38), clampf(h / 110.0, 0.0, 1.0))
	c = c.lerp(rock, clampf(h / 25.0 + slope * 2.5, 0.0, 1.0))
	if h > 115.0:
		c = c.lerp(Color(0.86, 0.86, 0.88), clampf((h - 115.0) / 35.0, 0.0, 0.85))   # Schnee auf den Gipfeln
	if h < 6.0:
		var dw := water_dist(x, z)
		if dw < 45.0:
			c = c.lerp(Color(0.46, 0.55, 0.30), clampf((45.0 - dw) / 30.0, 0.0, 0.8) * (1.0 - slope * 2.0))   # Grün am Ufer
	if h < WATER_Y and not in_pit(x, z):
		c = c.lerp(Color(0.4, 0.36, 0.28), 0.8)
	return c


func _build_collision() -> void:
	# Dreiecksnetz-Kollision (HeightMapShape3D wird von Jolt bei dieser Größe falsch gelesen)
	var tris := PackedVector3Array()
	tris.resize((_nx - 1) * (_nz - 1) * 6)
	var k := 0
	for iz in _nz - 1:
		for ix in _nx - 1:
			var a := Vector3(X0 + ix * STEP, _grid[iz * _nx + ix], Z0 + iz * STEP)
			var b := Vector3(a.x + STEP, _grid[iz * _nx + ix + 1], a.z)
			var c := Vector3(a.x, _grid[(iz + 1) * _nx + ix], a.z + STEP)
			var d := Vector3(a.x + STEP, _grid[(iz + 1) * _nx + ix + 1], a.z + STEP)
			tris[k] = a
			tris[k + 1] = c
			tris[k + 2] = b
			tris[k + 3] = b
			tris[k + 4] = c
			tris[k + 5] = d
			k += 6
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(tris)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_to_group(HILLS)
	body.add_child(cs)
	add_child(body)


func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var any := false
	for iz in _nz - 1:
		for ix in _nx - 1:
			var a := _grid[iz * _nx + ix]
			var b := _grid[iz * _nx + ix + 1]
			var c := _grid[(iz + 1) * _nx + ix]
			var d := _grid[(iz + 1) * _nx + ix + 1]
			if minf(minf(a, b), minf(c, d)) >= WATER_Y or in_pit(X0 + (ix + 0.5) * STEP, Z0 + (iz + 0.5) * STEP):
				continue
			any = true
			var x := X0 + ix * STEP
			var z := Z0 + iz * STEP
			for v in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				st.add_vertex(Vector3(x + v.x * STEP, WATER_Y, z + v.y * STEP))
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/water.gdshader")
	m.set_shader_parameter("noise_nrm", Gfx.noise_textures()[1])
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(mi.mesh.get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = WATER_LAYER
	body.collision_mask = 0
	body.add_child(cs)
	add_child(body)


## Kleines Übersichtsbild für die große Karte (Wasser blau, Berge schattiert)
## Farben der großen Karte
const MAP_WATER := Color(0.56, 0.8, 0.93)
const MAP_SAND := Color(0.79, 0.67, 0.46)


static func overview_texture() -> ImageTexture:
	var img := Image.create(_nx, _nz, false, Image.FORMAT_RGBA8)
	for iz in _nz:
		for ix in _nx:
			var h := _grid[iz * _nx + ix]
			var col: Color
			if h < WATER_Y and not in_pit(X0 + ix * STEP, Z0 + iz * STEP):
				col = MAP_WATER if h > -3.0 else MAP_WATER.darkened(0.08)
			else:
				var hl := _grid[iz * _nx + maxi(ix - 1, 0)]
				var hr := _grid[iz * _nx + mini(ix + 1, _nx - 1)]
				var hu := _grid[maxi(iz - 1, 0) * _nx + ix]
				var hd := _grid[mini(iz + 1, _nz - 1) * _nx + ix]
				# Sand in einem ruhigen Gelbbraun, Hügel nur leicht schattiert
				var shade := clampf(((hl - hr) * 0.6 + (hu - hd) * 0.4) * 0.03, -0.3, 0.3)
				col = MAP_SAND.lerp(MAP_SAND.darkened(0.25), clampf(h / 160.0, 0.0, 1.0))
				col = col.lightened(shade * 0.35) if shade > 0.0 else col.darkened(-shade * 0.35)
				col.a = 1.0
			img.set_pixel(ix, iz, col)
	return ImageTexture.create_from_image(img)


## Wasserfelder im Umkreis (für die Minikarte): Liste von Mittelpunkten (x, z)
static func water_cells(center: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if _grid.is_empty():
		return out
	var ix0 := maxi(int((center.x - radius - X0) / STEP), 0)
	var ix1 := mini(int((center.x + radius - X0) / STEP) + 1, _nx - 2)
	var iz0 := maxi(int((center.y - radius - Z0) / STEP), 0)
	var iz1 := mini(int((center.y + radius - Z0) / STEP) + 1, _nz - 2)
	for iz in range(iz0, iz1 + 1):
		for ix in range(ix0, ix1 + 1):
			var i := iz * _nx + ix
			if _grid[i] < WATER_Y and _grid[i + 1] < WATER_Y and _grid[i + _nx] < WATER_Y and _grid[i + _nx + 1] < WATER_Y and not in_pit(X0 + ix * STEP, Z0 + iz * STEP):
				out.append(Vector2(X0 + ix * STEP, Z0 + iz * STEP))
	return out
