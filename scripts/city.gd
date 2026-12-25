class_name City
extends Node3D
## Die Stadt: eine erfundene Version von Las Vegas.
## Statt eines strengen Rasters ist das Straßennetz ein Graph mit geschwungenen
## Straßen, Kreuzungen mit Ampeln, T-Kreuzungen und Brücken über den Fluss, der
## durch die Stadt fließt. Dazu Hochhäuser, Parks, Parkplätze, Rampen zum
## Springen und die besonderen Orte (Bank, Garage, Kasino ...).
## Eine Zubringerstraße führt nach Süden zur Rennstrecke, eine nach Westen zum Bergwerk.

const AREA := Rect2(-470, -1090, 1230, 670)   # muss zu Terrain.FLAT[0] passen
const SMALL_AREA := Rect2(-90, -960, 520, 540)   # kleine Karte: Innenstadt bis zum Südrand
const NO_AREA := Rect2(1e6, 1e6, 0, 0)       # Karte ohne Stadt: weit weg, nichts liegt darin
const ROAD_W := 14.0
const LANE := 3.5             # Abstand der Fahrspur von der Straßenmitte
const SIDEWALK := 4.0
const RAMP_W := 3.6
const STOP_DIST := 10.0       # Haltelinie: Abstand von der Kreuzungsmitte
const CONNECTOR_X := 80.0     # Zubringer zur Rennstrecke (Ende an der Strecke)
const CONNECTOR_Z_END := -150.0
const CONNECTOR_Z_END_SMALL := -250.0        # kleine Karte: endet am Stunt-Park
const MINE_END := Vector2(-530, -560)
const AIRPORT_GATE := Vector2(-300, -368)    # Ende der Zufahrt zum Flughafen
const HARBOR_GATE := Vector2(352, -300)      # Ende der Zufahrt zum Hafen
const BRIDGE_H := 2.6         # Höhe der Brückenfahrbahn über dem Boden
const BRIDGE_RAMP := 16.0     # Länge der Auffahrt auf eine Brücke
const DOWNTOWN := Vector2(150, -760)
const GI := 13                # Knoten im Grundgitter (Ost-West)
const GJ := 8                 # Knoten im Grundgitter (Nord-Süd)
const NODE_WATER := 50.0      # so weit müssen Kreuzungen vom Wasser weg sein

## Ampelphasen: 0 = Nord-Süd grün, 1 = Nord-Süd gelb, 2 = Ost-West grün, 3 = Ost-West gelb
const PHASE_TIMES := [11.0, 2.5, 11.0, 2.5]
var light_phase := 0
var _phase_time := 0.0
var _lights: Array = []   # [{ "axis": "ns"/"ew", "red": Mesh, "yellow": Mesh, "green": Mesh }]
var _mat_off: StandardMaterial3D
var _mat_red: StandardMaterial3D
var _mat_yellow: StandardMaterial3D
var _mat_green: StandardMaterial3D

## Straßennetz: Knoten (Kreuzungen, Kurven, Enden) und Kanten (Straßen)
var nodes: Array[Vector3] = []
var node_edges: Array = []          ## pro Knoten: Nummern der Kanten
var light_nodes: Array[int] = []    ## Kreuzungen mit Ampel
## Kanten: {a, b, pts (PackedVector3Array von a nach b, mit Höhe auf Brücken), cum (Bogenlänge),
## len, kind ("street", "connector", "mine", "site"), bridge (Vector2 Start/Ende der Brücke, x < 0: keine),
## lanes ([Spur a->b, Spur b->a] als PackedVector3Array), col (Gitterspalte oder -1)}
var edges: Array = []
var _small_grid := Rect2i()         ## kleine Karte: belegter Teil des Gitters
var grid_node := {}                 ## Gitterposition (Vector2i) -> Knoten
var connector_edge := -1
var mine_edge := -1
## Landebahn und Stege als Linien für die Karten (von Flughafen und Hafen eingetragen)
var site_lines: Array = []
## Rampen zum Springen: {pos, dir}
var ramps: Array = []
## Feste Plätze für Nitro-Flaschen im Stunt-Park (siehe Nitros)
var nitro_spots: Array[Vector3] = []

## Ort des Autohändlers (Parkplatz)
var dealer_pos := Vector3.ZERO
## Alle Gebäude: {name, kind, rect (Rect2 in x/z um die Mitte, Größe ungedreht), rot (Drehung), color, model}
## kind: "dealer", "bank", "garage", "police", "casino", "hotel", "office", "park", "parking", "stunt", ...
var buildings: Array = []
## Parkplätze {c (Mitte), half, rot} und markierte Stellplätze {pos, dir}
var parking_lots: Array = []
var parking_slots: Array = []
var park_palm_spots: Array[Vector3] = []
## Alle Palmen (Fuß des Stamms), jede hat einen festen Stamm
var palm_spots: Array[Vector3] = []
const PALM_TRUNK_RADIUS := 0.45
## Ampel umgefahren: liegt so lange, dann steht sie wieder (wenn niemand in der Nähe ist)
const LIGHT_RESPAWN_TIME := 45.0
## Besondere Orte: Name und Art
const LANDMARKS := [
	["home", "Deine Garage", "home"],
	["bank", "Vegas Bank (Sparkonto)", "bank"],
	["casino", "Golden Dune Casino", "casino"],
	["garage", "Turbo Garage (Tuning)", "garage"],
	["police", "Polizeipräsidium", "police"],
	["fence", "Rusty Joe's Schrottplatz (Hehler)", "fence"],
	["clothes", "Neon Threads (Kleiderladen)", "clothes"],
	["paint", "Blitzlack (Lackiererei)", "paint"],
]
const NAME_A := ["Golden", "Silver", "Neon", "Desert", "Lucky", "Royal", "Sunset", "Crystal", "Cactus",
	"Coyote", "Diamond", "Velvet", "Starlight", "Copper", "Flamingo", "Comet", "Mesa", "Oasis", "Canyon", "Jackpot"]
const NAME_B := [["Tower", "office"], ["Plaza", "office"], ["Hotel", "hotel"], ["Casino", "casino"],
	["Suites", "hotel"], ["Center", "office"], ["Lofts", "office"], ["Palace", "casino"], ["Inn", "hotel"]]
const NEON := [Color(1, 0.2, 0.7), Color(0.2, 0.85, 1), Color(1, 0.75, 0.2), Color(0.6, 0.3, 1), Color(0.3, 1, 0.5)]
var _rng := RandomNumberGenerator.new()

# Belegte Flächen (für Gebäude, Parks, Rampen): [Mitte, halbe Größe, Drehung]
var _occ: Array = []
var _occ_grid := {}
const OCC_CELL := 60.0
# Abstand zur nächsten Straße und zum Wasser als Raster über der Stadt (schnelle Abfragen)
const FRES := 4.0
const FCAP := 24.0
var _fnx := 0
var _fnz := 0
var _road_field := PackedFloat32Array()
var _water_field := PackedFloat32Array()
const WRES := 8.0
var _wnx := 0
var _wnz := 0
# Straßenstücke nach Rasterzelle (für die nächste Straße)
const SEG_CELL := 40.0
var _seg_grid := {}
# Gebäude gesammelt pro Modell und Stadtteil, am Ende als MultiMesh
var _batches := {}
var _neon_batches := {}
var _body: StaticBody3D


func _ready() -> void:
	_rng.seed = 77
	Terrain.PARKS = []
	_body = StaticBody3D.new()
	add_child(_body)
	_make_light_materials()
	_build_water_field()
	_build_network()
	_index_segments()
	_build_road_field()
	_build_roads()
	_build_bridges()
	_build_specials()
	_build_roadside_ramps()
	_build_frontage()
	_assign_landmarks()
	_limit_casinos(2 if Gfx.small_map else 8)
	if Gfx.has_track:
		_build_track_bank()
	_flush_buildings()
	_build_palms()
	_build_traffic_lights()
	Terrain.BUILT = _built_circles() if Gfx.small_map else []


## Alles Gebaute als Kreise [Mitte, Radius], daneben beginnen auf der kleinen Karte die Hügel
func _built_circles() -> Array:
	var out: Array = []
	for b in buildings:
		var r: Rect2 = b.rect
		# Lange Flächen (Stunt-Park) aus mehreren Kreisen
		var n := Vector2i((r.size / 40.0).ceil())
		var part := r.size / Vector2(n)
		for i in n.x:
			for j in n.y:
				var l := -r.size * 0.5 + part * Vector2(i + 0.5, j + 0.5)
				out.append([r.get_center() + l.rotated(b.get("rot", 0.0)), part.length() * 0.5])
	for e in edges:
		for k in range(0, e.pts.size(), 4):
			out.append([Vector2(e.pts[k].x, e.pts[k].z), ROAD_W * 0.5 + SIDEWALK])
	for n in nodes:
		out.append([Vector2(n.x, n.z), ROAD_W])
	return out


# ---------------------------------------------------------------- Abfragen

func bounds() -> Rect2:
	return area()


## Bebaute Fläche: ganze Stadt oder (kleine Karte) nur die Innenstadt
static func area() -> Rect2:
	if Gfx.site == "stadt":
		return OnlineMap.TOWN
	if not Gfx.has_city:
		return NO_AREA
	return SMALL_AREA if Gfx.small_map else AREA


## Häuser, Brücken und Rampen fest (true) oder durchlässig (für Tests auf freier Fläche)
func set_collision_enabled(on: bool) -> void:
	_body.collision_layer = 1 if on else 0


## Kreuzung im Grundgitter (i, j), oder die nächste vorhandene (für Tests und Bilder)
func node_pos(i: int, j: int) -> Vector3:
	var best := Vector3.ZERO
	var bd := 1 << 30
	if Gfx.small_map:
		# Dieselben Angaben auf das kleinere Gitter verteilen
		i = _small_grid.position.x + roundi(float(i) / (GI - 1) * _small_grid.size.x)
		j = _small_grid.position.y + roundi(float(j) / (GJ - 1) * _small_grid.size.y)
	for k: Vector2i in grid_node:
		var d := absi(k.x - i) + absi(k.y - j)
		if d < bd:
			bd = d
			best = nodes[grid_node[k]]
	return best


func in_city(p: Vector3) -> bool:
	return area().has_point(Vector2(p.x, p.z))


## Liegt ein Punkt auf befestigtem Boden der Stadt (Straßen, Gehwege, Plätze)?
func is_on_road(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	if area().has_point(v) and Terrain.height(p.x, p.z) > -0.25:
		return true
	if in_stunt_park(v):
		return true
	if Gfx.has_track and TRACK_BANK.has_point(v):
		return true
	return road_dist(v) <= ROAD_W * 0.5 + SIDEWALK


## Abstand zur Mittellinie der nächsten Straße (bis etwa 24 m genau, sonst größer)
func road_dist(v: Vector2) -> float:
	var fx := (v.x - AREA.position.x) / FRES
	var fz := (v.y - AREA.position.y) / FRES
	if fx >= 0.0 and fz >= 0.0 and fx < _fnx - 1 and fz < _fnz - 1 and not _road_field.is_empty():
		var ix := int(fx)
		var iz := int(fz)
		var tx := fx - ix
		var tz := fz - iz
		var i := iz * _fnx + ix
		return lerpf(lerpf(_road_field[i], _road_field[i + 1], tx), lerpf(_road_field[i + _fnx], _road_field[i + _fnx + 1], tx), tz)
	var n := _nearest(v, SEG_CELL)
	return n[0]


## Art der Straße an einer Stelle ("street", "connector", "mine") oder "" abseits der Straßen
func road_kind_at(p: Vector3) -> String:
	var n := _nearest(Vector2(p.x, p.z), SEG_CELL)
	if n[1] >= 0 and n[0] < ROAD_W * 0.5 + 2.0:
		return edges[n[1]].kind
	return ""


## Nächste Stelle auf einer Fahrspur, mit Fahrtrichtung (für "Auto zurücksetzen").
func nearest_road_pose(p: Vector3) -> Dictionary:
	var v := Vector2(p.x, p.z)
	var n := _nearest(v, SEG_CELL * 2.0)
	if n[1] < 0:
		n = _nearest_all(v)
	var e: Dictionary = edges[n[1]]
	var cum: PackedFloat32Array = e.cum
	var s: float = cum[n[2]] + (cum[n[2] + 1] - cum[n[2]]) * n[3]
	s = clampf(s, 3.0, e.len - 3.0)
	var ps := pose_at(n[1], s)
	var right: Vector3 = ps.right
	var pa: Vector3 = ps.pos + right * LANE
	var pb: Vector3 = ps.pos - right * LANE
	var q := Vector3(p.x, 0, p.z)
	var da := Vector3(pa.x, 0, pa.z).distance_to(q)
	var db := Vector3(pb.x, 0, pb.z).distance_to(q)
	if da <= db:
		return {"pos": pa, "dir": ps.dir, "d": da}
	return {"pos": pb, "dir": -ps.dir, "d": db}


## Zufällige Stelle auf einer Fahrspur (für Dinge zum Einsammeln)
func random_road_point(rng: RandomNumberGenerator) -> Vector3:
	var b := bounds()
	return nearest_road_pose(Vector3(b.position.x + rng.randf() * b.size.x, 0.0, b.position.y + rng.randf() * b.size.y)).pos


## Punkt auf einer Straße: Bogenlänge s ab Knoten a. Gibt pos (Mitte), dir (Richtung a -> b) und right zurück.
func pose_at(ei: int, s: float) -> Dictionary:
	var e: Dictionary = edges[ei]
	var cum: PackedFloat32Array = e.cum
	var pts: PackedVector3Array = e.pts
	s = clampf(s, 0.0, e.len)
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := maxf(cum[hi] - cum[lo], 0.001)
	var p := pts[lo].lerp(pts[hi], clampf((s - cum[lo]) / seg, 0.0, 1.0))
	# Richtung geglättet über ein paar Meter, damit Kurven weich bleiben
	var a := _point_at(ei, s - 2.0)
	var b := _point_at(ei, s + 2.0)
	var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	if d.length() < 0.5:
		d = Vector3(pts[hi].x - pts[lo].x, 0, pts[hi].z - pts[lo].z).normalized()
	return {"pos": p, "dir": d, "right": d.cross(Vector3.UP)}


func _point_at(ei: int, s: float) -> Vector3:
	var e: Dictionary = edges[ei]
	var cum: PackedFloat32Array = e.cum
	var pts: PackedVector3Array = e.pts
	s = clampf(s, 0.0, e.len)
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := maxf(cum[hi] - cum[lo], 0.001)
	return pts[lo].lerp(pts[hi], clampf((s - cum[lo]) / seg, 0.0, 1.0))


## Andere Seite einer Kante
func other_node(ei: int, n: int) -> int:
	return edges[ei].b if edges[ei].a == n else edges[ei].a


## Fahrspur einer Kante, wenn man an Knoten n losfährt (Punkte von Haltelinie zu Haltelinie)
func lane_from(ei: int, n: int) -> PackedVector3Array:
	return edges[ei].lanes[0] if edges[ei].a == n else edges[ei].lanes[1]


## Darf der Verkehr diese Straße nutzen?
func is_traffic_edge(ei: int) -> bool:
	return edges[ei].kind == "street"


## Ampel-Achse für eine Fahrtrichtung: "ns" (eher Nord-Süd) oder "ew"
static func light_axis(dir: Vector3) -> String:
	return "ns" if absf(dir.z) > absf(dir.x) else "ew"


## Darf ein Auto auf dieser Achse fahren? axis: "ns" (entlang z) oder "ew" (entlang x)
func is_green(axis: String) -> bool:
	if axis == "ns":
		return light_phase == 0
	return light_phase == 2


## Kreuzung mit Ampel, auf der der Punkt gerade ist (-1 = keine)
func intersection_at(p: Vector3, radius := ROAD_W * 0.5) -> int:
	for n in light_nodes:
		var q := nodes[n]
		if absf(q.x - p.x) < radius and absf(q.z - p.z) < radius:
			return n
	return -1


## Stelle kurz vor einer Kreuzung auf der Fahrspur einer Zufahrt: {pos, dir, axis}
func approach_pose(n: int, ei: int, dist: float) -> Dictionary:
	var e: Dictionary = edges[ei]
	var s: float = e.len - dist if e.b == n else dist
	var ps := pose_at(ei, s)
	var dir: Vector3 = ps.dir if e.b == n else -ps.dir
	return {"pos": ps.pos + dir.cross(Vector3.UP) * LANE, "dir": dir, "axis": light_axis(dir)}


## Freie Stelle am Straßenrand zum Parken: {pos, dir} oder {} (rng: Zufall des Aufrufers)
func random_curb_spot(rng: RandomNumberGenerator) -> Dictionary:
	for attempt in 12:
		var ei := rng.randi() % edges.size()
		var e: Dictionary = edges[ei]
		if e.kind != "street" or e.len < 60.0:
			continue
		var s := rng.randf_range(22.0, e.len - 22.0)
		var br: Vector2 = e.bridge
		if br.x >= 0.0 and s > br.x - BRIDGE_RAMP - 8.0 and s < br.y + BRIDGE_RAMP + 8.0:
			continue
		var ps := pose_at(ei, s)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var dir: Vector3 = ps.dir * side
		var pos: Vector3 = ps.pos + dir.cross(Vector3.UP) * (ROAD_W * 0.5 - 1.3)
		if ramp_near(pos, 12.0):
			continue
		return {"pos": pos, "dir": dir}
	return {}


func ramp_near(p: Vector3, r: float) -> bool:
	for rp in ramps:
		if Vector2(rp.pos.x, rp.pos.z).distance_to(Vector2(p.x, p.z)) < r:
			return true
	return false


## Gebäude in der Nähe eines Punktes (Abstand zur Grundfläche), oder {} wenn keins nah genug
func building_near(p: Vector3, max_dist: float) -> Dictionary:
	var best := {}
	var best_d := max_dist
	var v := Vector2(p.x, p.z)
	for b in buildings:
		var r: Rect2 = b.rect
		var c := r.get_center()
		var rad := r.size.length() * 0.5
		if absf(v.x - c.x) > rad + max_dist or absf(v.y - c.y) > rad + max_dist:
			continue
		var l := (v - c).rotated(-float(b.get("rot", 0.0)))
		var dx := maxf(absf(l.x) - r.size.x * 0.5, 0.0)
		var dz := maxf(absf(l.y) - r.size.y * 0.5, 0.0)
		var dist := Vector2(dx, dz).length()
		if dist < best_d:
			best_d = dist
			best = b
	return best


## Ecken der Grundfläche eines Gebäudes (x, z)
static func building_corners(b: Dictionary) -> PackedVector2Array:
	var r: Rect2 = b.rect
	var c := r.get_center()
	var h := r.size * 0.5
	var rot: float = b.get("rot", 0.0)
	return PackedVector2Array([c + Vector2(-h.x, -h.y).rotated(rot), c + Vector2(h.x, -h.y).rotated(rot),
		c + Vector2(h.x, h.y).rotated(rot), c + Vector2(-h.x, h.y).rotated(rot)])


## Linien aller Straßen für die Karten (x, z)
func road_lines() -> Array:
	var out := []
	for e in edges:
		var line := PackedVector2Array()
		var pts: PackedVector3Array = e.pts
		for k in range(0, pts.size(), 2):
			line.append(Vector2(pts[k].x, pts[k].z))
		if (pts.size() - 1) % 2 != 0:
			line.append(Vector2(pts[pts.size() - 1].x, pts[pts.size() - 1].z))
		out.append(line)
	out.append_array(site_lines)
	return out


func _process(delta: float) -> void:
	_phase_time += delta
	if _phase_time >= PHASE_TIMES[light_phase]:
		_phase_time = 0.0
		light_phase = (light_phase + 1) % 4
		_update_light_visuals()
	_update_fallen_lights(delta)


# ---------------------------------------------------------------- Straßennetz

## Sanfte Verbiegung des Grundgitters: daraus werden geschwungene Straßen
static func _warp(p: Vector2) -> Vector2:
	var dx := 24.0 * sin(p.y / 70.0 + p.x / 310.0 + 0.7) + 9.0 * sin(p.x / 47.0 - p.y / 120.0)
	var dz := 24.0 * sin(p.x / 75.0 - p.y / 280.0 + 2.1) + 9.0 * sin(p.y / 51.0 + p.x / 140.0)
	return Vector2(dx, dz)


func _spacing(a: float, b: float, n: int) -> Array:
	var w := []
	var sum := 0.0
	for k in n - 1:
		w.append(_rng.randf_range(0.8, 1.25))
		sum += w[-1]
	var out := [a]
	for k in n - 1:
		out.append(out[-1] + (b - a) * w[k] / sum)
	return out


func _water(v: Vector2) -> float:
	var fx := (v.x - AREA.position.x) / WRES
	var fz := (v.y - AREA.position.y) / WRES
	if fx < 0.0 or fz < 0.0 or fx >= _wnx - 1 or fz >= _wnz - 1:
		return Terrain.water_dist(v.x, v.y)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * _wnx + ix
	return lerpf(lerpf(_water_field[i], _water_field[i + 1], tx), lerpf(_water_field[i + _wnx], _water_field[i + _wnx + 1], tx), tz)


func _build_water_field() -> void:
	_wnx = int(AREA.size.x / WRES) + 2
	_wnz = int(AREA.size.y / WRES) + 2
	_water_field.resize(_wnx * _wnz)
	for iz in _wnz:
		for ix in _wnx:
			_water_field[iz * _wnx + ix] = Terrain.water_dist(AREA.position.x + ix * WRES, AREA.position.y + iz * WRES)


## Trockener, ebener Stadtboden mit Abstand m zum Wasser?
func _dry(v: Vector2, m: float) -> bool:
	if not AREA.grow(-4.0).has_point(v):
		return false
	if v.distance_to(Terrain.PIT_C) < Terrain.PIT_R * 1.05 + 10.0:
		return false
	return _water(v) > m


func _build_network() -> void:
	var xs := _spacing(AREA.position.x + 34.0, AREA.end.x - 34.0, GI)
	var zs := _spacing(AREA.position.y + 34.0, AREA.end.y - 34.0, GJ)
	var base := {}     # Vector2i -> Basis-Position im Gitter
	var gone := {}     # Gitterpunkte, die wegen Wasser fehlen
	for i in GI:
		for j in GJ:
			var b := Vector2(xs[i], zs[j])
			var p := b + _warp(b)
			if not area().has_point(p):
				continue
			if not AREA.grow(-14.0).has_point(p) or not _dry(p, NODE_WATER):
				gone[Vector2i(i, j)] = b
				continue
			base[Vector2i(i, j)] = b
	# Ecken und ein paar Randknoten weglassen, damit der Stadtrand unregelmäßig wird
	for k: Vector2i in base.keys():
		var border := int(k.x == 0) + int(k.x == GI - 1) + int(k.y == 0) + int(k.y == GJ - 1)
		if (border == 2 and _rng.randf() < 0.75) or (border == 1 and _rng.randf() < 0.14):
			base.erase(k)
	# Kandidaten: Nachbarn im Gitter, dazu Brücken über fehlende (nasse) Knoten hinweg
	var cand := []     # [ka, kb, pts2, bridge]
	for k: Vector2i in base.keys():
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if base.has(k + d):
				var e := _make_edge(base[k], base[k + d], true)
				if not e.is_empty():
					cand.append([k, k + d, e.pts, e.bridge])
	var crossed := {}
	for k: Vector2i in base.keys():
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			for span in [2, 3]:
				var kb: Vector2i = k + d * span
				if not base.has(kb):
					continue
				var ok := true
				for m in range(1, span):
					if not gone.has(k + d * m) or crossed.has(k + d * m):
						ok = false
				if not ok:
					continue
				var e := _make_edge(base[k], base[kb], false)
				if e.is_empty():
					continue
				for m in range(1, span):
					crossed[k + d * m] = true
				cand.append([k, kb, e.pts, e.bridge])
				break
	# Ein paar Straßen zufällig weglassen (große Blöcke, T-Kreuzungen), solange alles verbunden bleibt
	var adj := {}
	for c in cand:
		adj.get_or_add(c[0], []).append(c[1])
		adj.get_or_add(c[1], []).append(c[0])
	var order := range(cand.size())
	for k in range(order.size() - 1, 0, -1):
		var r := _rng.randi() % (k + 1)
		var t: int = order[k]
		order[k] = order[r]
		order[r] = t
	var removed := {}
	var budget := int(cand.size() * 0.1)
	for ci in order:
		if budget <= 0:
			break
		var c: Array = cand[ci]
		if c[3].x >= 0.0:
			continue
		if adj[c[0]].size() < 3 or adj[c[1]].size() < 3:
			continue
		adj[c[0]].erase(c[1])
		adj[c[1]].erase(c[0])
		if _connected(adj, c[0], c[1]):
			removed[ci] = true
			budget -= 1
		else:
			adj[c[0]].append(c[1])
			adj[c[1]].append(c[0])
	# Größte zusammenhängende Gruppe behalten
	var comp := {}
	var best_root: Variant = null
	var best_size := 0
	for k in adj.keys():
		if comp.has(k):
			continue
		var stack: Array = [k]
		var members := 0
		comp[k] = k
		while not stack.is_empty():
			var u = stack.pop_back()
			members += 1
			for v in adj[u]:
				if not comp.has(v):
					comp[v] = k
					stack.append(v)
		if members > best_size:
			best_size = members
			best_root = k
	var ids := {}
	var keys: Array = adj.keys()
	keys.sort_custom(func(p, q): return p.y < q.y or (p.y == q.y and p.x < q.x))
	for k in keys:
		if comp[k] != best_root:
			continue
		var b: Vector2 = base[k]
		var p := b + _warp(b)
		ids[k] = _add_node(Vector3(p.x, 0, p.y))
	grid_node = ids
	if not ids.is_empty():
		_small_grid = Rect2i(ids.keys()[0], Vector2i.ZERO)
		for k: Vector2i in ids:
			_small_grid = _small_grid.expand(k)
	for ci in cand.size():
		var c: Array = cand[ci]
		if removed.has(ci) or not ids.has(c[0]) or not ids.has(c[1]):
			continue
		var col: int = c[0].x if c[0].x == c[1].x else -1
		_add_edge(ids[c[0]], ids[c[1]], c[2], "street", c[3], col)
	# Zubringer zur Rennstrecke: vom passenden Knoten am Südrand nach Süden
	var best := -1
	var bd := INF
	for n in nodes.size():
		var p := nodes[n]
		var d := absf(p.x - CONNECTOR_X) + absf(p.z - (AREA.end.y - 40.0)) * 0.6
		if d < bd and p.x > 35.0 and p.x < 125.0:
			bd = d
			best = n
	if best >= 0:
		var p0 := Vector2(nodes[best].x, nodes[best].z)
		var pts := _bezier(p0, p0 + Vector2(0, 80), Vector2(CONNECTOR_X, -320), Vector2(CONNECTOR_X, CONNECTOR_Z_END))
		if not Gfx.has_track:
			while pts[-1].y > CONNECTOR_Z_END_SMALL:
				pts.remove_at(pts.size() - 1)
		var end := _add_node(Vector3(pts[-1].x, 0, pts[-1].y))
		connector_edge = _add_edge(best, end, pts, "connector", Vector2(-1, -1), -1)
	# Straße zum Bergwerk: vom westlichsten passenden Knoten
	best = -1
	bd = INF
	for n in nodes.size():
		var p := nodes[n]
		var d := absf(p.x - (AREA.position.x + 30.0)) + absf(p.z - MINE_END.y) * 1.5
		if d < bd and p.z > -605.0 and p.z < -515.0:
			bd = d
			best = n
	if best >= 0 and Gfx.has_mine:
		var p0 := Vector2(nodes[best].x, nodes[best].z)
		var pts := _bezier(p0, p0 + Vector2(-45, 0), MINE_END + Vector2(35, 0), MINE_END)
		var end := _add_node(Vector3(MINE_END.x, 0, MINE_END.y))
		mine_edge = _add_edge(best, end, pts, "mine", Vector2(-1, -1), -1)
	if Gfx.has_airport:
		_site_road(AIRPORT_GATE, Vector2(0, 40), Vector2(0, -30), "site")
	if Gfx.has_harbor:
		_site_road(HARBOR_GATE, Vector2(10, 70), Vector2(-50, 0), "site")
	for n in nodes.size():
		if node_edges[n].size() >= 3:
			light_nodes.append(n)


## Zufahrt zu Flughafen oder Hafen vom nächsten Knoten am Südrand der Stadt
func _site_road(gate: Vector2, t0: Vector2, t1: Vector2, kind: String) -> void:
	var best := -1
	var bd := INF
	for n in nodes.size():
		var v := Vector2(nodes[n].x, nodes[n].z)
		if v.y < AREA.end.y - 75.0 or v.y > AREA.end.y or node_edges[n].size() > 3:
			continue
		if v.distance_to(gate) < bd:
			bd = v.distance_to(gate)
			best = n
	if best < 0:
		return
	var p0 := Vector2(nodes[best].x, nodes[best].z)
	var end := _add_node(Vector3(gate.x, 0, gate.y))
	_add_edge(best, end, _bezier(p0, p0 + t0, gate + t1, gate), kind, Vector2(-1, -1), -1)


func _connected(adj: Dictionary, a, b) -> bool:
	var seen := {a: true}
	var stack: Array = [a]
	while not stack.is_empty():
		var u = stack.pop_back()
		if u == b:
			return true
		for v in adj[u]:
			if not seen.has(v):
				seen[v] = true
				stack.append(v)
	return false


## Straße zwischen zwei Gitterpunkten: Punkte entlang der verbogenen Linie.
## Kreuzt sie Wasser, wird sie eine Brücke (nur wenn an beiden Enden Platz für die Auffahrt ist).
func _make_edge(ba: Vector2, bb: Vector2, may_bend: bool) -> Dictionary:
	var n := maxi(4, ceili(ba.distance_to(bb) / 4.0))
	var perp := (bb - ba).normalized().orthogonal()
	var bulge := 0.0
	if may_bend and _rng.randf() < 0.45:
		bulge = _rng.randf_range(-11.0, 11.0)
	var pts := PackedVector2Array()
	for pass_no in 2:
		pts.clear()
		for k in n + 1:
			var t := float(k) / n
			var b := ba.lerp(bb, t)
			pts.append(b + _warp(b) + perp * bulge * sin(PI * t))
		if bulge == 0.0:
			break
		# Brücken bleiben gerade
		var wet := false
		for p in pts:
			if _water(p) < 16.0:
				wet = true
		if not wet:
			break
		bulge = 0.0
	var s := 0.0
	var s0 := -1.0
	var s1 := -1.0
	for k in pts.size():
		if k > 0:
			s += pts[k].distance_to(pts[k - 1])
		var p := pts[k]
		if not AREA.grow(-8.0).has_point(p) or p.distance_to(Terrain.PIT_C) < Terrain.PIT_R * 1.05 + 10.0:
			return {}
		if _water(p) < 16.0:
			if s0 < 0.0:
				s0 = s
			s1 = s
	var bridge := Vector2(-1, -1)
	if s0 >= 0.0:
		var need := STOP_DIST + 6.0 + BRIDGE_RAMP
		if s0 - 3.0 < need or s - s1 - 3.0 < need or s1 - s0 > 150.0:
			return {}
		bridge = Vector2(s0 - 3.0, s1 + 3.0)
	return {"pts": pts, "bridge": bridge}


func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var approx := p0.distance_to(p1) + p1.distance_to(p2) + p2.distance_to(p3)
	var n := maxi(4, ceili(approx / 4.0))
	for k in n + 1:
		var t := float(k) / n
		var u := 1.0 - t
		out.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	return out


func _add_node(p: Vector3) -> int:
	nodes.append(p)
	node_edges.append([])
	return nodes.size() - 1


func _add_edge(a: int, b: int, pts2: PackedVector2Array, kind: String, bridge: Vector2, col: int) -> int:
	if bridge.x >= 0.0:
		pts2 = _densify_ramps(pts2, bridge)
	var cum := PackedFloat32Array()
	cum.resize(pts2.size())
	var s := 0.0
	for k in pts2.size():
		if k > 0:
			s += pts2[k].distance_to(pts2[k - 1])
		cum[k] = s
	var pts := PackedVector3Array()
	pts.resize(pts2.size())
	for k in pts2.size():
		pts[k] = Vector3(pts2[k].x, _bridge_y(bridge, cum[k]), pts2[k].y)
	pts[0] = Vector3(nodes[a].x, 0, nodes[a].z)
	pts[pts.size() - 1] = Vector3(nodes[b].x, 0, nodes[b].z)
	var e := {"a": a, "b": b, "pts": pts, "cum": cum, "len": s, "kind": kind, "bridge": bridge, "col": col, "lanes": []}
	edges.append(e)
	var ei := edges.size() - 1
	node_edges[a].append(ei)
	node_edges[b].append(ei)
	e.lanes = [_lane(ei, true), _lane(ei, false)]
	return ei


## An den Brückenauffahrten alle 1 m einen Stützpunkt einfügen. Sonst ist die Auffahrt nur
## aus wenigen geraden Stücken (alle 4 bis 5 m) mit Knicken gebaut, und an einem Knick prallt
## ein schnelles Auto wie an einer Wand zurück.
static func _densify_ramps(pts2: PackedVector2Array, bridge: Vector2) -> PackedVector2Array:
	var zones := [Vector2(bridge.x - BRIDGE_RAMP - 2.0, bridge.x + 2.0), Vector2(bridge.y - 2.0, bridge.y + BRIDGE_RAMP + 2.0)]
	var out := PackedVector2Array()
	out.append(pts2[0])
	var s := 0.0
	for k in range(1, pts2.size()):
		var a := pts2[k - 1]
		var b := pts2[k]
		var seg := a.distance_to(b)
		var in_ramp := false
		for z: Vector2 in zones:
			if s < z.y and s + seg > z.x:
				in_ramp = true
		if in_ramp and seg > 1.0:
			var n := ceili(seg / 1.0)
			for i in range(1, n):
				out.append(a.lerp(b, float(i) / n))
		out.append(b)
		s += seg
	return out


static func _bridge_y(b: Vector2, s: float) -> float:
	if b.x < 0.0:
		return 0.0
	return BRIDGE_H * smoothstep(b.x - BRIDGE_RAMP, b.x, s) * (1.0 - smoothstep(b.y, b.y + BRIDGE_RAMP, s))


## Fahrspur (rechts) von Haltelinie zu Haltelinie
func _lane(ei: int, forward: bool) -> PackedVector3Array:
	var e: Dictionary = edges[ei]
	var cum: PackedFloat32Array = e.cum
	var out := PackedVector3Array()
	var s0 := minf(STOP_DIST, e.len * 0.3)
	var s1: float = e.len - s0
	var ss := [s0]
	for k in cum.size():
		if cum[k] > s0 + 1.0 and cum[k] < s1 - 1.0:
			ss.append(cum[k])
	ss.append(s1)
	for s in ss:
		var ps := pose_at(ei, s)
		out.append(ps.pos + ps.right * (LANE if forward else -LANE))
	if not forward:
		out.reverse()
	return out


func _index_segments() -> void:
	for ei in edges.size():
		var pts: PackedVector3Array = edges[ei].pts
		for k in pts.size() - 1:
			var a := Vector2(pts[k].x, pts[k].z)
			var b := Vector2(pts[k + 1].x, pts[k + 1].z)
			var c0 := Vector2i(floori(minf(a.x, b.x) / SEG_CELL), floori(minf(a.y, b.y) / SEG_CELL))
			var c1 := Vector2i(floori(maxf(a.x, b.x) / SEG_CELL), floori(maxf(a.y, b.y) / SEG_CELL))
			for cx in range(c0.x, c1.x + 1):
				for cz in range(c0.y, c1.y + 1):
					_seg_grid.get_or_add(Vector2i(cx, cz), []).append(Vector2i(ei, k))


## Nächstes Straßenstück: [Abstand, Kante, Stück, t] (Kante -1 = nichts im Umkreis)
func _nearest(p: Vector2, maxr: float) -> Array:
	var best := [INF, -1, 0, 0.0]
	var r := ceili(maxr / SEG_CELL)
	var c := Vector2i(floori(p.x / SEG_CELL), floori(p.y / SEG_CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var lst = _seg_grid.get(c + Vector2i(dx, dz))
			if lst == null:
				continue
			for sk: Vector2i in lst:
				_check_seg(best, p, sk.x, sk.y)
	return best


func _nearest_all(p: Vector2) -> Array:
	var best := [INF, -1, 0, 0.0]
	for ei in edges.size():
		for k in edges[ei].pts.size() - 1:
			_check_seg(best, p, ei, k)
	return best


func _check_seg(best: Array, p: Vector2, ei: int, k: int) -> void:
	var pts: PackedVector3Array = edges[ei].pts
	var a := Vector2(pts[k].x, pts[k].z)
	var ab := Vector2(pts[k + 1].x, pts[k + 1].z) - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	var d := p.distance_to(a + ab * t)
	if d < best[0]:
		best[0] = d
		best[1] = ei
		best[2] = k
		best[3] = t


func _build_road_field() -> void:
	_fnx = int(AREA.size.x / FRES) + 2
	_fnz = int(AREA.size.y / FRES) + 2
	var field := PackedFloat32Array()
	field.resize(_fnx * _fnz)
	field.fill(FCAP)
	for e in edges:
		var pts: PackedVector3Array = e.pts
		for k in pts.size() - 1:
			var a := Vector2(pts[k].x, pts[k].z)
			var b := Vector2(pts[k + 1].x, pts[k + 1].z)
			var ab := b - a
			var l2 := maxf(ab.length_squared(), 1e-6)
			var ix0 := maxi(int((minf(a.x, b.x) - FCAP - AREA.position.x) / FRES), 0)
			var ix1 := mini(int((maxf(a.x, b.x) + FCAP - AREA.position.x) / FRES) + 1, _fnx - 1)
			var iz0 := maxi(int((minf(a.y, b.y) - FCAP - AREA.position.y) / FRES), 0)
			var iz1 := mini(int((maxf(a.y, b.y) + FCAP - AREA.position.y) / FRES) + 1, _fnz - 1)
			for iz in range(iz0, iz1 + 1):
				var z := AREA.position.y + iz * FRES
				var row := iz * _fnx
				for ix in range(ix0, ix1 + 1):
					var q := Vector2(AREA.position.x + ix * FRES, z)
					var t := clampf((q - a).dot(ab) / l2, 0.0, 1.0)
					var d := q.distance_to(a + ab * t)
					if d < field[row + ix]:
						field[row + ix] = d
	_road_field = field


# ---------------------------------------------------------------- Straßen

func _build_roads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var asphalt := Color(0.3, 0.3, 0.32)
	var walk := Color(0.4, 0.39, 0.37)
	var line := Color(0.92, 0.92, 0.88)
	var yellow := Color(0.95, 0.75, 0.15)
	var h := ROAD_W * 0.5
	for ei in edges.size():
		var e: Dictionary = edges[ei]
		var L: float = e.len
		_strip(st, ei, 0.0, L, -h - SIDEWALK, h + SIDEWALK, 0.02, walk)
		_strip(st, ei, 0.0, L, -h, h, 0.04, asphalt)
		# Mittellinie doppelt gelb, Haltelinien vor Ampelkreuzungen
		var sa := STOP_DIST + 1.0 if node_edges[e.a].size() >= 2 else 1.0
		var sb := L - (STOP_DIST + 1.0 if node_edges[e.b].size() >= 2 else 1.0)
		if sb > sa:
			_strip(st, ei, sa, sb, -0.3, -0.1, 0.05, yellow)
			_strip(st, ei, sa, sb, 0.1, 0.3, 0.05, yellow)
		if node_edges[e.b].size() >= 3:
			_strip(st, ei, L - STOP_DIST + 0.5, L - STOP_DIST + 0.9, 0.0, h, 0.05, line)
		if node_edges[e.a].size() >= 3:
			_strip(st, ei, STOP_DIST - 0.9, STOP_DIST - 0.5, -h, 0.0, 0.05, line)
	for n in nodes.size():
		_disc(st, nodes[n], (h + SIDEWALK) * 1.22, 0.021, walk)
		_disc(st, nodes[n], h * 1.12, 0.041, asphalt)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Band entlang einer Straße von Bogenlänge s0 bis s1, seitlich von o0 bis o1 (rechts positiv)
func _strip(st: SurfaceTool, ei: int, s0: float, s1: float, o0: float, o1: float, dy: float, col: Color) -> void:
	var cum: PackedFloat32Array = edges[ei].cum
	var ss := [s0]
	for k in cum.size():
		if cum[k] > s0 + 0.3 and cum[k] < s1 - 0.3:
			ss.append(cum[k])
	ss.append(s1)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for k in ss.size():
		var ps := pose_at(ei, ss[k])
		var up := Vector3.UP * dy
		var l: Vector3 = ps.pos + ps.right * o0 + up
		var r: Vector3 = ps.pos + ps.right * o1 + up
		if k > 0:
			for v in [prev_l, prev_r, r, prev_l, r, l]:
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		prev_l = l
		prev_r = r


func _disc(st: SurfaceTool, c: Vector3, r: float, y: float, col: Color) -> void:
	var n := 20
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		for v in [c, c + Vector3(cos(a0), 0, sin(a0)) * r, c + Vector3(cos(a1), 0, sin(a1)) * r]:
			st.set_color(col)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x, y, v.z))


func _rect(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	var p := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.add_vertex(p[k])


## Gedrehtes Rechteck auf dem Boden (lokale Koordinaten um Mitte c, Drehung rot)
func _orect(st: SurfaceTool, c: Vector2, rot: float, l0: Vector2, l1: Vector2, y: float, col: Color) -> void:
	var p := [Vector2(l0.x, l0.y), Vector2(l1.x, l0.y), Vector2(l1.x, l1.y), Vector2(l0.x, l1.y)]
	for k in [0, 1, 2, 0, 2, 3]:
		var w: Vector2 = c + p[k].rotated(rot)
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(w.x, y, w.y))


# ---------------------------------------------------------------- Brücken

func _build_bridges() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var concrete := Color(0.62, 0.6, 0.57)
	var dark := Color(0.42, 0.41, 0.4)
	var faces := PackedVector3Array()
	var w := ROAD_W * 0.5 + SIDEWALK
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(1.6, 1.0, 1.6)
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = concrete
	var pillars := []
	for ei in edges.size():
		var br: Vector2 = edges[ei].bridge
		if br.x < 0.0:
			continue
		var s0 := br.x - BRIDGE_RAMP
		var s1 := br.y + BRIDGE_RAMP
		var ss := []
		var s := s0
		while s < s1:
			ss.append(s)
			s += 2.0
		ss.append(s1)
		for k in range(1, ss.size()):
			var pa := pose_at(ei, ss[k - 1])
			var pb := pose_at(ei, ss[k])
			var span: bool = ss[k] > br.x and ss[k - 1] < br.y
			for side in [-1.0, 1.0]:
				# Brüstung (1 m hoch) und Seitenwand bis zum Boden bzw. unter die Fahrbahn
				var oa: Vector3 = pa.pos + pa.right * w * side
				var ob: Vector3 = pb.pos + pb.right * w * side
				var ia: Vector3 = pa.pos + pa.right * (w - 0.5) * side
				var ib: Vector3 = pb.pos + pb.right * (w - 0.5) * side
				var top := Vector3.UP * 1.0
				var bot_a := Vector3(oa.x, oa.y - 1.1 if span else -1.0, oa.z)
				var bot_b := Vector3(ob.x, ob.y - 1.1 if span else -1.0, ob.z)
				_quad(st, ia + top, ib + top, ob + top, oa + top, concrete)
				_quad(st, ia, ib, ib + top, ia + top, concrete)
				_quad(st, oa + top, ob + top, bot_b, bot_a, dark if span else concrete)
				for v in [ia, ib, ib + top, ia, ib + top, ia + top]:
					faces.append(v)
			if span:
				var la: Vector3 = pa.pos - pa.right * w + Vector3.DOWN * 1.1
				var ra: Vector3 = pa.pos + pa.right * w + Vector3.DOWN * 1.1
				var lb: Vector3 = pb.pos - pb.right * w + Vector3.DOWN * 1.1
				var rb: Vector3 = pb.pos + pb.right * w + Vector3.DOWN * 1.1
				_quad(st, la, ra, rb, lb, dark)
			# Fahrbahn als Kollision (auch die Auffahrten)
			var l0: Vector3 = pa.pos - pa.right * w
			var r0: Vector3 = pa.pos + pa.right * w
			var l1: Vector3 = pb.pos - pb.right * w
			var r1: Vector3 = pb.pos + pb.right * w
			for v in [l0, r0, r1, l0, r1, l1]:
				faces.append(v)
		# Pfeiler im Wasser
		s = br.x + 6.0
		while s < br.y - 4.0:
			var ps := pose_at(ei, s)
			for side in [-1.0, 1.0]:
				var p: Vector3 = ps.pos + ps.right * (ROAD_W * 0.35) * side
				pillars.append(p)
			s += 14.0
	if faces.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)
	for p in pillars:
		var top: float = p.y - 1.0
		var bottom := Terrain.BED - 1.0
		var pm := MeshInstance3D.new()
		pm.mesh = pillar_mesh
		pm.material_override = pillar_mat
		pm.scale = Vector3(1, top - bottom, 1)
		pm.position = Vector3(p.x, (top + bottom) * 0.5, p.z)
		add_child(pm)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.length() < 0.5:
		n = Vector3.UP
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


# ---------------------------------------------------------------- Flächen und Platzbedarf

func _occupy(c: Vector2, half: Vector2, rot: float) -> void:
	_occ.append([c, half, rot])
	var idx := _occ.size() - 1
	var r := half.length()
	var c0 := Vector2i(floori((c.x - r) / OCC_CELL), floori((c.y - r) / OCC_CELL))
	var c1 := Vector2i(floori((c.x + r) / OCC_CELL), floori((c.y + r) / OCC_CELL))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			_occ_grid.get_or_add(Vector2i(cx, cz), []).append(idx)


func _overlaps(c: Vector2, half: Vector2, rot: float, margin: float) -> bool:
	var r := half.length() + margin
	var c0 := Vector2i(floori((c.x - r) / OCC_CELL), floori((c.y - r) / OCC_CELL))
	var c1 := Vector2i(floori((c.x + r) / OCC_CELL), floori((c.y + r) / OCC_CELL))
	var seen := {}
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var lst = _occ_grid.get(Vector2i(cx, cz))
			if lst == null:
				continue
			for i in lst:
				if seen.has(i):
					continue
				seen[i] = true
				var o: Array = _occ[i]
				if _obb_hit(c, half + Vector2(margin, margin), rot, o[0], o[1], o[2]):
					return true
	return false


## Überschneiden sich zwei gedrehte Rechtecke? (Trennachsen-Test)
static func _obb_hit(ca: Vector2, ha: Vector2, ra: float, cb: Vector2, hb: Vector2, rb: float) -> bool:
	var d := cb - ca
	if d.length() > ha.length() + hb.length():
		return false
	var axes := [Vector2.RIGHT.rotated(ra), Vector2.DOWN.rotated(ra), Vector2.RIGHT.rotated(rb), Vector2.DOWN.rotated(rb)]
	var au: Vector2 = axes[0]
	var av: Vector2 = axes[1]
	var bu: Vector2 = axes[2]
	var bv: Vector2 = axes[3]
	for ax: Vector2 in axes:
		var pa := ha.x * absf(au.dot(ax)) + ha.y * absf(av.dot(ax))
		var pb := hb.x * absf(bu.dot(ax)) + hb.y * absf(bv.dot(ax))
		if absf(d.dot(ax)) > pa + pb:
			return false
	return true


## Passt ein Rechteck hierhin? (Abstand zu allen Straßen, trocken, frei)
func _lot_ok(c: Vector2, half: Vector2, rot: float, clearance: float, margin: float) -> bool:
	var pts := [Vector2.ZERO]
	for sx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		pts.append(Vector2(sx * half.x, -half.y))
		pts.append(Vector2(sx * half.x, half.y))
	for sz in [-0.5, 0.0, 0.5]:
		pts.append(Vector2(-half.x, sz * half.y))
		pts.append(Vector2(half.x, sz * half.y))
	for l: Vector2 in pts:
		var w := c + l.rotated(rot)
		if road_dist(w) < clearance:
			return false
		if not _dry(w, 15.0):
			return false
	if _overlaps(c, half, rot, margin):
		return false
	return true


## Größtes Quadrat, das um die Mitte eines Blocks passt (halbe Seitenlänge, 0 = keins)
func _fit_half(c: Vector2, rot: float, lo: float, hi: float) -> float:
	var clearance := ROAD_W * 0.5 + SIDEWALK + 1.0
	if not _lot_ok(c, Vector2(lo, lo), rot, clearance, 2.0):
		return 0.0
	for it in 7:
		var mid := (lo + hi) * 0.5
		if _lot_ok(c, Vector2(mid, mid), rot, clearance, 2.0):
			lo = mid
		else:
			hi = mid
	return lo


# ---------------------------------------------------------------- Besondere Blöcke

## Blöcke: Mitte der vier Eckknoten, ausgerichtet am Gitter, die innersten zuerst
func _cells(center: Vector2) -> Array:
	var cells := []
	var grid := grid_node
	for i in GI - 1:
		for j in GJ - 1:
			var ks := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var ok := true
			for k in ks:
				if not grid.has(k):
					ok = false
			if not ok:
				continue
			var p: Array = []
			for k in ks:
				var n: Vector3 = nodes[grid[k]]
				p.append(Vector2(n.x, n.z))
			var c: Vector2 = (p[0] + p[1] + p[2] + p[3]) * 0.25
			var v: Vector2 = (p[1] - p[0]) + (p[2] - p[3])
			var rot := v.angle()
			var half := _fit_half(c, rot, 16.0, 46.0)
			if half >= 20.0:
				cells.append({"c": c, "rot": rot, "half": half, "d": c.distance_to(center)})
	cells.sort_custom(func(a, b): return a.d < b.d)
	return cells


func _build_specials() -> void:
	var cells := _cells(DOWNTOWN)
	var used: Array = []
	var pick := func(from: int, to: int, min_gap: float, same: Array) -> Dictionary:
		for k in range(from, mini(to, cells.size())):
			var cl: Dictionary = cells[k]
			if used.has(cl):
				continue
			var far := true
			for o in same:
				if o.c.distance_to(cl.c) < min_gap:
					far = false
			if far:
				used.append(cl)
				same.append(cl)
				return cl
		return {}
	# Autohaus zentral, dazu Parks, Parkplätze, Hochhäuser
	var spec: Array = []
	var cl_dealer: Dictionary = pick.call(0, 12, 0.0, spec)
	if not cl_dealer.is_empty():
		_build_dealer(cl_dealer)
	_build_stunt_park()
	# Zwei Plätze am Stadtrand (früher Stunt-Parks) sind jetzt Parkplätze, gebaut nach den anderen
	var edge_lots: Array = []
	for k in (0 if Gfx.small_map else 2):
		pick.call(cells.size() / 2, cells.size(), 450.0, edge_lots)
	# Kleiner Parkplatz am Straßenrand (früher Tankstelle). Er belegt genau deren Fläche, damit
	# alle anderen Gebäude an ihrem Platz bleiben.
	var cl_small: Dictionary = pick.call(cells.size() / 3, cells.size(), 0.0, [])
	if not cl_small.is_empty():
		cl_small = _small_lot(cl_small)
	var parks: Array = []
	for k in (1 if Gfx.small_map else 4):
		var cl: Dictionary = pick.call(0, cells.size(), 260.0, parks)
		if not cl.is_empty():
			_build_park(cl)
	var megas: Array = []
	for k in (1 if Gfx.small_map else 5):
		var cl: Dictionary = pick.call(0, cells.size(), 130.0, megas)
		if not cl.is_empty():
			_mega_tower(cl)
	var lots: Array = []
	for k in (1 if Gfx.small_map else 8):
		var cl: Dictionary = pick.call(0, cells.size(), 170.0, lots)
		if not cl.is_empty():
			_build_parking(cl)
	for cl: Dictionary in edge_lots:
		_build_parking(cl)
	if not cl_small.is_empty():
		_build_parking(cl_small)


## Nur ein paar Kasinos ohne festen Ort (alle Kasinos stehen auf der Karte), der Rest sind Hotels
func _limit_casinos(keep: int) -> void:
	var n := 0
	for b in buildings:
		if b.kind != "casino" or LANDMARKS.any(func(l): return l[1] == b.name):
			continue
		n += 1
		if n > keep:
			b.kind = "hotel"
			b.name = "%s Hotel" % NAME_A[_rng.randi() % NAME_A.size()]


## Die besonderen Orte (Bank, Kasino ...) sind große Gebäude an den Straßen nahe der Innenstadt,
## nicht alle nebeneinander. Die Lichtsäule davor baut main.gd (entrance_spot).
func _assign_landmarks(list := LANDMARKS, gap := 85.0 if Gfx.small_map else 170.0) -> void:
	var cands := []
	for bi in buildings.size():
		var b: Dictionary = buildings[bi]
		if not b.kind in ["office", "hotel", "casino"] or b.get("mega", false):
			continue
		var r: Rect2 = b.rect
		var c := r.get_center()
		if c.distance_to(DOWNTOWN) > 480.0:
			continue
		cands.append([-(r.size.x * r.size.y) + c.distance_to(DOWNTOWN) * 1.2, bi])
	cands.sort()
	var taken: Array = []
	for lm in list:
		for cd in cands:
			var b: Dictionary = buildings[cd[1]]
			var c: Vector2 = b.rect.get_center()
			var ok := true
			for o in taken:
				if o.distance_to(c) < gap:
					ok = false
			if lm[2] in ["garage", "fence", "clothes", "home", "paint"] and b.height > 45.0:
				ok = false
			# Die Lichtsäule muss direkt vor dem Haus an der Straße stehen
			if ok and road_dist(_entrance_edge(b)) > ROAD_W * 0.5 + 2.0:
				ok = false
			if not ok:
				continue
			taken.append(c)
			b.name = lm[1]
			b.kind = lm[2]
			break


## Freie Stelle mitten auf dem Gehweg, möglichst nah an p und auf derselben Straßenseite.
## Nie auf einer Fahrbahn (auch nicht der Querstraße), einer Rampe, Brücke, Palme oder Ampel.
## avoid: Stellen, zu denen gap Meter Abstand bleiben soll (andere Lichtsäulen).
## Gibt es in der Nähe keine Straße, bleibt p, wie es ist.
func sidewalk_spot(p: Vector2, avoid := PackedVector2Array(), gap := 0.0) -> Vector2:
	var n := _nearest(p, SEG_CELL)
	if n[1] < 0 or n[0] > SEG_CELL:
		return p
	var e: Dictionary = edges[n[1]]
	var cum: PackedFloat32Array = e.cum
	var s0: float = lerpf(cum[n[2]], cum[n[2] + 1], n[3])
	var ps0 := pose_at(n[1], s0)
	var side := 1.0 if (p - Vector2(ps0.pos.x, ps0.pos.z)).dot(Vector2(ps0.right.x, ps0.right.z)) >= 0.0 else -1.0
	var off := ROAD_W * 0.5 + SIDEWALK * 0.5
	var br: Vector2 = e.bridge
	for k in 40:
		# Erst hier, dann abwechselnd vor und zurück, immer 2 m weiter
		var s := s0 + ceilf(k * 0.5) * 2.0 * (1.0 if k % 2 == 0 else -1.0)
		if s < 2.0 or s > e.len - 2.0:
			continue
		if br.x >= 0.0 and s > br.x - BRIDGE_RAMP - 2.0 and s < br.y + BRIDGE_RAMP + 2.0:
			continue
		var ps := pose_at(n[1], s)
		for sd: float in [side, -side]:
			var w: Vector3 = ps.pos + ps.right * off * sd
			var q := Vector2(w.x, w.z)
			if _sidewalk_free(q) and not Array(avoid).any(func(o: Vector2): return o.distance_to(q) < gap):
				return q
	return p


func _sidewalk_free(q: Vector2) -> bool:
	if _nearest(q, SEG_CELL)[0] < ROAD_W * 0.5 + 1.5 or ramp_near(Vector3(q.x, 0, q.y), 8.0):
		return false
	for t in palm_spots:
		if Vector2(t.x, t.z).distance_to(q) < 2.2:
			return false
	for l in _lights:
		var o: Vector3 = l.home.origin
		if Vector2(o.x, o.z).distance_to(q) < 2.2:
			return false
	return true


## Stelle für die Lichtsäule eines Ortes: vor der Seite, die zur nächsten Straße zeigt,
## auf dem Gehweg.
func entrance_spot(b: Dictionary, avoid := PackedVector2Array(), gap := 0.0) -> Vector2:
	return sidewalk_spot(_entrance_edge(b), avoid, gap)


## Straßenrand vor dem Eingang
func _entrance_edge(b: Dictionary) -> Vector2:
	var c: Vector2 = b.rect.get_center()
	var rot: float = b.get("rot", 0.0)
	var half: Vector2 = b.rect.size * 0.5
	var best := Vector2(0, -1)
	var bd := INF
	for l in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var q: Vector2 = c + Vector2(l.x * (half.x + 6.0), l.y * (half.y + 6.0)).rotated(rot)
		var d := road_dist(q)
		if d < bd:
			bd = d
			best = l
	# Von der Fassade nach außen gehen, bis der Gehweg zu Ende ist (Straßenrand)
	var out := 3.0
	while out < 24.0:
		var q: Vector2 = c + Vector2(best.x * (half.x + out), best.y * (half.y + out)).rotated(rot)
		if road_dist(q) <= ROAD_W * 0.5 + 1.0:
			break
		out += 1.0
	return c + Vector2(best.x * (half.x + out), best.y * (half.y + out)).rotated(rot)


func _xf(c: Vector2, rot: float, l: Vector2, y := 0.0) -> Vector3:
	var w := c + l.rotated(rot)
	return Vector3(w.x, y, w.y)


static func _basis(rot: float) -> Basis:
	return Basis(Vector3.UP, -rot)


## Richtung von der Mitte zur nächsten Straße (lokal, eine der vier Seiten)
func _road_side(c: Vector2, rot: float, half: float) -> Vector2:
	var best := Vector2(0, -1)
	var bd := INF
	for l in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var d := road_dist(c + (l * (half + 8.0)).rotated(rot))
		if d < bd:
			bd = d
			best = l
	return best


func _mega_tower(cl: Dictionary) -> void:
	var s: float = cl.half * 2.0 * 0.62
	var bh := _rng.randf_range(150.0, 185.0)
	var bname := "%s Tower" % NAME_A[_rng.randi() % NAME_A.size()]
	_add_building(cl.c, s, s, cl.rot, bh, bname, "hotel", NEON[_rng.randi() % NEON.size()], false)
	buildings[-1]["mega"] = true


## Parkplatz mit markierten Stellplätzen und Plätzen für geparkte Autos
func _build_parking(cl: Dictionary) -> void:
	var c: Vector2 = cl.c
	var rot: float = cl.rot
	var half: float = minf(cl.half + 3.0, 42.0)
	var size := half * 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_orect(st, c, rot, Vector2(-half, -half), Vector2(half, half), 0.05, Color(0.24, 0.24, 0.27))
	var line := Color(0.92, 0.92, 0.88)
	var stall_w := 3.0
	var stall_l := 5.6
	var n := int((size - 10.0) / stall_w)
	var sx := -n * stall_w * 0.5
	var rows := [-half + 6.0, half - 6.0 - stall_l]
	for r in 2:
		var rz: float = rows[r]
		var lz: float = rz - 0.1 if r == 1 else rz + stall_l - 0.1
		_orect(st, c, rot, Vector2(sx, lz), Vector2(sx + n * stall_w, lz + 0.2), 0.06, line)
		for k in n + 1:
			_orect(st, c, rot, Vector2(sx + k * stall_w - 0.08, rz), Vector2(sx + k * stall_w + 0.08, rz + stall_l), 0.06, line)
		for k in n:
			var pos := _xf(c, rot, Vector2(sx + (k + 0.5) * stall_w, rz + stall_l * 0.5))
			# Autos stehen mit der Nase zur Mitte
			var dir := _basis(rot) * (Vector3(0, 0, 1) if r == 0 else Vector3(0, 0, -1))
			parking_slots.append({"pos": pos, "dir": dir})
	for k in 3:
		var ax := -half + size * (0.25 + 0.25 * k)
		_orect(st, c, rot, Vector2(ax - 2.0, -0.2), Vector2(ax + 2.0, 0.2), 0.06, Color(0.9, 0.9, 0.9, 1))
	_add_flat_mesh(st, 0.9)
	_occupy(c, Vector2(half, half), rot)
	parking_lots.append({"c": c, "half": half, "rot": rot})
	var pname := "Parkplatz %s" % ["Nord", "Mitte", "Süd", "West", "Ost", "Am Fluss", "Neon", "Wüste", "Palmen", "Sonne"][(parking_lots.size() - 1) % 10]
	buildings.append({"name": pname, "kind": "parking", "color": Color(0.35, 0.65, 1.0), "model": "",
		"rect": Rect2(c - Vector2(half, half), Vector2(size, size)), "rot": rot})


func _add_flat_mesh(st: SurfaceTool, rough: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Kleiner Wüstenpark mit Brunnen, Wegen und Palmen
func _build_park(cl: Dictionary) -> void:
	var c: Vector2 = cl.c
	var rot: float = cl.rot
	var half: float = minf(cl.half, 40.0)
	var f := half / 29.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_orect(st, c, rot, Vector2(-half, -half), Vector2(half, half), 0.05, Color(0.5, 0.62, 0.38))
	_orect(st, c, rot, Vector2(-2, -half), Vector2(2, half), 0.06, Color(0.78, 0.7, 0.55))
	_orect(st, c, rot, Vector2(-half, -2), Vector2(half, 2), 0.06, Color(0.78, 0.7, 0.55))
	_add_flat_mesh(st, 1.0)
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
	basin.position = Vector3(c.x, 0.45, c.y)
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
	water.position = Vector3(c.x, 0.9, c.y)
	add_child(water)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 7.2
	sh.height = 1.0
	cs.shape = sh
	cs.position = Vector3(c.x, 0.5, c.y)
	_body.add_child(cs)
	Terrain.PARKS.append([c, half, rot])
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
			var wp := _xf(c, rot, Vector2(sx * 22.0 * f, sz * 27.0 * f))
			wall.position = Vector3(wp.x, Terrain.height(wp.x, wp.z) + 0.55, wp.z)
			wall.basis = _basis(rot)
			add_child(wall)
			var wcs := CollisionShape3D.new()
			var wsh := BoxShape3D.new()
			wsh.size = bm2.size
			wcs.shape = wsh
			wcs.transform = wall.transform
			_body.add_child(wcs)
	# Palmen in den vier Ecken des Parks
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			for k in 2:
				var pp := _xf(c, rot, Vector2(sx * (14.0 + k * 9.0) * f, sz * (14.0 + (1 - k) * 9.0) * f))
				pp.y = Terrain.height(pp.x, pp.z)
				park_palm_spots.append(pp)
	_occupy(c, Vector2(half, half), rot)
	buildings.append({"name": "Mirage Park", "kind": "park", "color": Color(0.4, 0.9, 0.5), "model": "",
		"rect": Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), "rot": rot})


func _build_dealer(cl: Dictionary) -> void:
	var c: Vector2 = cl.c
	var rot: float = cl.rot
	var half: float = minf(cl.half, 36.0)
	var size := half * 2.0
	dealer_pos = Vector3(c.x, 0, c.y)
	buildings.append({"name": "Autohaus Sunset Motors", "kind": "dealer", "color": Color(0.3, 0.9, 1.0), "model": "res://assets/models/cars/sedan-sports.glb",
		"rect": Rect2(c - Vector2(half, half), Vector2(size, size)), "rot": rot})
	# Gebäude und Vorplatz (scripts/dealership.gd), Front zur nächsten Straße
	var side := _road_side(c, rot, half).rotated(rot)
	var d := Dealership.new()
	d.name = "Dealership"
	d.position = dealer_pos
	d.rotation.y = atan2(side.x, side.y)
	d.build(half)
	add_child(d)
	for s in d.shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s[0]
		cs.transform = d.transform * s[1]
		_body.add_child(cs)
	for p in d.palm_spots:
		park_palm_spots.append(d.transform * Vector3(p.x, 0, p.y))
	_occupy(c, Vector2(half, half), rot)


## Stunt-Park in der Wüste am Zubringer zur Rennstrecke: viel Anlauf und Auslauf, jede Bahn ist
## mindestens 22 m von der nächsten weg. Auf der anderen Seite des Zubringers liegt die Halfpipe.
## Alle Stellen hier sind Koordinaten im Park: längs (nach Osten) und quer (nach Süden) ab STUNT_C.
const STUNT_C := Vector2(-87, -308)
const STUNT_HALF := Vector2(164, 91)
const STUNT_ROT := 0.087      # parallel zum Zubringer
## Bahnen: Beginn der Rampe (längs, quer), Richtung, Länge, Breite, Höhe. Die erste ist die größte.
const STUNT_RAMPS := [
	[Vector2(-20, -23), 1.0, 16.0, 8.0, 4.2],
	[Vector2(90, -53), -1.0, 12.0, 6.0, 3.2],
	[Vector2(90, 5), -1.0, 10.0, 5.0, 2.5],
	[Vector2(-55, -81), 1.0, 7.0, 4.0, 1.4],
	[Vector2(65, -81), 1.0, 9.0, 5.0, 2.0],
	[Vector2(125, 29), -1.0, 7.0, 4.0, 1.4],
	[Vector2(5, 29), -1.0, 9.0, 5.0, 2.0],
]
const STUNT_LOOP := Vector2(30, 51)
const STUNT_KICK := Vector2(70, 79)           # Salto-Rampe, Absprung nach Westen
const STUNT_PIPE := Vector2(246, -15)         # Mitte der Halfpipe, die Rinne läuft quer
const STUNT_PIPE_HALF := Vector2(HalfPipe.SIDE + 1.0, HalfPipe.HALF_LEN + 28.0)     # asphaltierte Fläche
const STUNT_NITROS := [
	Vector2(-90, -23), Vector2(130, -53), Vector2(-120, -81), Vector2(135, 5), Vector2(-60, 45.5),
	Vector2(100, 56.5), Vector2(125, 79), Vector2(246, -45), Vector2(246, 15),
]


func _build_stunt_park() -> void:
	var c := STUNT_C
	var rot := STUNT_ROT
	var half := STUNT_HALF
	var orange := Color(1.0, 0.55, 0.15)
	var white := Color(0.9, 0.9, 0.86)
	var asphalt := Color(0.33, 0.31, 0.3)
	var pipe_c := _stunt_at(STUNT_PIPE)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_orect(st, c, rot, -half, half, 0.03, asphalt)
	_orect(st, pipe_c, rot, -STUNT_PIPE_HALF, STUNT_PIPE_HALF, 0.03, asphalt)
	# Orange Linien zwischen den Bahnen
	for z: float in [-67.0, -38.0, -9.0, 17.0, 37.0, 67.0]:
		_orect(st, c, rot, Vector2(-half.x + 6, z - 0.3), Vector2(half.x - 6, z + 0.3), 0.05, orange)
	_add_flat_mesh(st, 0.85)
	for r: Array in STUNT_RAMPS:
		_ramp(_xf(c, rot, r[0]), _basis(rot) * Vector3(r[1], 0, 0), r[2], r[3], r[4])
	_occupy(c, half, rot)
	_occupy(pipe_c, STUNT_PIPE_HALF, rot)
	buildings.append({"name": "Stunt-Park", "kind": "stunt", "color": orange, "model": "",
		"rect": Rect2(c - half, half * 2.0), "rot": rot})
	# Looping, Salto-Rampe und Halfpipe wie auf der Karte Stuntpark, gebaut in Koordinaten des Parks
	var park := Node3D.new()
	park.name = "StuntPark"
	park.transform = Transform3D(_basis(rot), Vector3(c.x, 0, c.y))
	add_child(park)
	var sb := SiteBuilder.new()
	var l := LoopTrack.new()
	l.name = "Looping"
	l.position = Vector3(STUNT_LOOP.x, 0, STUNT_LOOP.y)
	park.add_child(l)
	for dir in [1.0, -1.0]:
		var x: float = STUNT_LOOP.x - dir * (LoopTrack.R + 12.0)
		while absf(x) < half.x - 6.0:
			sb.arrow(x, STUNT_LOOP.y - dir * LoopTrack.SHIFT * 0.5, dir, white)
			x -= dir * 30.0
	HalfPipe.kicker(sb, Vector3(STUNT_KICK.x, 0, STUNT_KICK.y), -1.0)
	for x: float in [90.0, 120.0, 150.0]:
		sb.arrow(x, STUNT_KICK.y, -1.0, white)
	sb.commit(park)
	var pipe := HalfPipe.new()
	pipe.name = "Halfpipe"
	pipe.position = Vector3(STUNT_PIPE.x, 0, STUNT_PIPE.y)
	pipe.rotation.y = PI / 2.0
	park.add_child(pipe)
	# Linien für die Karten
	var to_map := Transform2D(rot, c)
	var ring := PackedVector2Array([STUNT_LOOP + Vector2(-60, -LoopTrack.SHIFT * 0.5)])
	for k in 25:
		ring.append(STUNT_LOOP + Vector2.from_angle(-PI / 2.0 + TAU * k / 24.0) * 9.0)
	ring.append(STUNT_LOOP + Vector2(60, LoopTrack.SHIFT * 0.5))
	site_lines.append(to_map * ring)
	site_lines.append(to_map * PackedVector2Array([STUNT_KICK, STUNT_KICK - Vector2(HalfPipe.KICK_LEN, 0)]))
	for line in HalfPipe.map_lines():
		site_lines.append(Transform2D(rot + PI / 2.0, pipe_c) * line)
	_stunt_place("Looping", "loop", Color(0.2, 0.85, 1.0), Rect2(_stunt_at(STUNT_LOOP) - Vector2(LoopTrack.R, 12.0), Vector2(LoopTrack.R, 12.0) * 2.0),
		_stunt_at(STUNT_LOOP + Vector2(-50, -14)), rot)
	_stunt_place("Halfpipe", "halfpipe", HalfPipe.PINK, Rect2(pipe_c - STUNT_PIPE_HALF, STUNT_PIPE_HALF * 2.0),
		_stunt_at(STUNT_PIPE + Vector2(-18, HalfPipe.HALF_LEN + 12.0)), rot)
	for v: Vector2 in STUNT_NITROS:
		var q := _stunt_at(v)
		nitro_spots.append(Vector3(q.x, 0, q.y))


## Stelle im Stunt-Park (längs, quer) als Ort in der Welt (x, z)
static func _stunt_at(v: Vector2) -> Vector2:
	return STUNT_C + v.rotated(STUNT_ROT)


## Ort mit Banner und Punkt auf den Karten (Lichtsäule nur mit Aktion: main.BEACON_KINDS)
func _stunt_place(title: String, kind: String, col: Color, rect: Rect2, spot: Vector2, rot := 0.0) -> void:
	buildings.append({"name": title, "kind": kind, "color": col, "model": "", "rect": rect, "rot": rot, "spot": spot})


func in_stunt_park(v: Vector2) -> bool:
	var l := (v - STUNT_C).rotated(-STUNT_ROT)
	var p := (l - STUNT_PIPE).abs()
	return (absf(l.x) <= STUNT_HALF.x and absf(l.y) <= STUNT_HALF.y) or (p.x <= STUNT_PIPE_HALF.x and p.y <= STUNT_PIPE_HALF.y)


## Fläche von 28 x 28 m an der Straßenseite eines Blocks (gleich belegt, gebaut wird später)
func _small_lot(cl: Dictionary) -> Dictionary:
	var l: Vector2 = _road_side(cl.c, cl.rot, cl.half) * (cl.half - 9.0)
	var c: Vector2 = cl.c + l.rotated(cl.rot)
	_occupy(c, Vector2(14, 14), cl.rot)
	return {"c": c, "rot": cl.rot, "half": 11.0}     # _build_parking gibt 3 m dazu


## Rampe (Keil): beginnt bei base am Boden, steigt in Richtung dir auf Höhe h
func _ramp(base: Vector3, dir: Vector3, length: float, width: float, height: float) -> void:
	dir = Vector3(dir.x, 0, dir.z).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	base.y = 0.0
	var p0 := base - right * width * 0.5
	var p1 := base + right * width * 0.5
	var q0 := p0 + dir * length
	var q1 := p1 + dir * length
	var r0 := q0 + Vector3.UP * height
	var r1 := q1 + Vector3.UP * height
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yellow := Color(0.98, 0.72, 0.1)
	var black := Color(0.12, 0.12, 0.13)
	var side_col := Color(0.75, 0.3, 0.12)
	# Fahrfläche mit Warnstreifen
	var bands := 6
	for k in bands:
		var t0 := float(k) / bands
		var t1 := float(k + 1) / bands
		_quad(st, p0.lerp(r0, t0), p1.lerp(r1, t0), p1.lerp(r1, t1), p0.lerp(r0, t1), yellow if k % 2 == 0 else black)
	_quad(st, q0, r0, r1, q1, side_col)
	for v in [p0, r0, q0]:
		st.set_color(side_col)
		st.set_normal(-right)
		st.add_vertex(v)
	for v in [p1, q1, r1]:
		st.set_color(side_col)
		st.set_normal(right)
		st.add_vertex(v)
	_add_flat_mesh(st, 0.6)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([p0, p1, q0, q1, r0, r1])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	var corners: Array[Vector2] = []
	for v in [p0, p1, q0, q1]:
		corners.append(Vector2(v.x, v.z))
	ramps.append({"pos": base + dir * length * 0.5, "dir": dir, "corners": corners})
	var c2 := Vector2(base.x + dir.x * length * 0.5, base.z + dir.z * length * 0.5)
	_occupy(c2, Vector2(length * 0.5 + 1.0, width * 0.5 + 1.0), Vector2(dir.x, dir.z).angle())


## Liegt die Rampe ganz neben allen Fahrbahnen?
func _ramp_clear(base: Vector3, dir: Vector3, length: float) -> bool:
	var right := dir.cross(Vector3.UP)
	for a in [0.0, 0.5, 1.0]:
		for b in [-0.5, 0.5]:
			var q: Vector3 = base + dir * length * a + right * RAMP_W * b
			if _nearest(Vector2(q.x, q.z), 30.0)[0] < ROAD_W * 0.5 + 0.2:
				return false
	return true


## Kleine Rampen am Straßenrand, ab und zu in der ganzen Stadt
func _build_roadside_ramps() -> void:
	var order := range(edges.size())
	for k in range(order.size() - 1, 0, -1):
		var r := _rng.randi() % (k + 1)
		var t: int = order[k]
		order[k] = order[r]
		order[r] = t
	var placed := 0
	for ei in order:
		if placed >= (5 if Gfx.small_map else 12):
			break
		var e: Dictionary = edges[ei]
		if e.kind != "street" or e.len < 75.0 or e.bridge.x >= 0.0:
			continue
		var s: float = e.len * _rng.randf_range(0.4, 0.6)
		var ps := pose_at(ei, s)
		var forward := _rng.randf() < 0.5
		var dir: Vector3 = ps.dir if forward else -ps.dir
		var right := dir.cross(Vector3.UP)
		var hi := _rng.randf() < 0.35
		var length := 7.0 if not hi else 9.0
		# Rampe steht neben der Fahrbahn auf dem Gehweg, nicht auf der Straße
		var base: Vector3 = ps.pos + right * (ROAD_W * 0.5 + RAMP_W * 0.5 + 0.4) - dir * length * 0.5
		if not _ramp_clear(base, dir, length):
			continue
		var too_close := false
		for rp in ramps:
			if Vector2(rp.pos.x, rp.pos.z).distance_to(Vector2(base.x, base.z)) < 140.0:
				too_close = true
		if too_close:
			continue
		_ramp(base, dir, length, RAMP_W, 1.3 if not hi else 2.0)
		placed += 1


# ---------------------------------------------------------------- Gebäude an den Straßen

func _build_frontage() -> void:
	for row in 2:
		_frontage_row(ROAD_W * 0.5 + SIDEWALK + 1.5 + row * 30.0)


func _frontage_row(setback: float) -> void:
	for ei in edges.size():
		var e: Dictionary = edges[ei]
		if e.kind in ["mine", "site"]:
			continue
		for side in [1.0, -1.0]:
			var s := _rng.randf_range(2.0, 8.0)
			while s < e.len - 8.0:
				var center_d := Vector2(e.pts[0].x, e.pts[0].z).distance_to(DOWNTOWN)
				var big := clampf(1.0 - center_d / 700.0, 0.0, 1.0)
				var w := _rng.randf_range(16.0, 30.0 + 8.0 * big)
				var d := _rng.randf_range(15.0, 26.0 + 10.0 * big)
				var placed := false
				for attempt in 2:
					if attempt == 1:
						w *= 0.65
						d *= 0.75
					var mid := s + w * 0.5
					if mid > e.len - 4.0:
						break
					var ps := pose_at(ei, mid)
					var t := Vector2(ps.dir.x, ps.dir.z)
					var nrm: Vector2 = Vector2(-t.y, t.x) * side
					var p := Vector2(ps.pos.x, ps.pos.z)
					var c: Vector2 = p + nrm * (setback + d * 0.5)
					var rot := t.angle()
					if _lot_ok(c, Vector2(w, d) * 0.5, rot, ROAD_W * 0.5 + SIDEWALK + 0.8, 1.2):
						_frontage_building(c, w, d, rot, side > 0.0)
						placed = true
						break
				if placed:
					s += w + _rng.randf_range(2.5, 6.0)
					if _rng.randf() < 0.06:
						s += _rng.randf_range(10.0, 20.0)   # kleiner Platz
				else:
					s += 3.0


func _frontage_building(c: Vector2, w: float, d: float, rot: float, flip: bool) -> void:
	var center_dist := c.distance_to(DOWNTOWN)
	var tall := clampf(1.0 - center_dist / 520.0, 0.12, 1.0)
	var area_f := clampf(w * d / 600.0, 0.7, 1.5)
	var bh := (_rng.randf_range(12.0, 30.0) + tall * _rng.randf_range(10.0, 90.0)) * area_f
	var nb: Array = NAME_B[_rng.randi() % NAME_B.size()]
	var bname := "%s %s" % [NAME_A[_rng.randi() % NAME_A.size()], nb[0]]
	_add_building(c, w, d, rot, bh, bname, nb[1], NEON[_rng.randi() % NEON.size()], flip)


## Hochhaus-Modelle (Kenney City Kit Commercial, CC0)
const BUILDING_MODELS := ["building-a", "building-b", "building-d", "building-f", "building-g", "building-h",
	"building-i", "building-l", "building-m", "building-n", "building-skyscraper-a", "building-skyscraper-b",
	"building-skyscraper-c", "building-skyscraper-d", "building-skyscraper-e"]
## Wo die Modelle wirklich Wände haben: Rechtecke im 8x8-Raster ihrer Grundfläche
## [x0, z0, x1, z1] (früher war die Kollision ein Quader über alles, daher unsichtbare Hindernisse
## an Vordächern, Durchgängen und Einbuchtungen).
const COLLIDERS := {
	"building-a": [[1, 0, 8, 8], [0, 1, 1, 8]],
	"building-b": [[5, 0, 8, 1], [1, 1, 8, 8], [0, 4, 1, 8]],
	"building-d": [[0, 0, 8, 8]],
	"building-f": [[0, 1, 8, 8]],
	"building-g": [[1, 0, 8, 8], [0, 4, 1, 7]],
	"building-h": [[0, 1, 8, 8]],
	"building-i": [[0, 0, 8, 8]],
	"building-l": [[3, 0, 5, 1], [1, 1, 8, 8], [0, 3, 1, 5]],
	"building-m": [[0, 0, 8, 8]],
	"building-n": [[2, 1, 8, 8]],
	"building-skyscraper-a": [[1, 0, 7, 8], [0, 1, 1, 7], [7, 1, 8, 7]],
	"building-skyscraper-b": [[1, 0, 7, 8], [0, 1, 1, 7], [7, 1, 8, 7]],
	"building-skyscraper-c": [[0, 1, 8, 8]],
	"building-skyscraper-d": [[0, 1, 8, 8]],
	"building-skyscraper-e": [[0, 0, 8, 8]],
}
## Erdgeschoss genauer (aus den Modellen berechnet, tools/bake_building_colliders.gd):
## Pro Modell Stufen [Höhe als Anteil der Modellhöhe, Rechtecke im 128x128-Raster]; genommen wird die
## höchste Stufe unter GROUND_SLICE_H. Gilt bis GROUND_COLLIDER_H über dem Boden, darüber COLLIDERS.
const GROUND_GRID := 128.0
const GROUND_COLLIDER_H := 4.0
## Bis zu dieser Höhe (Meter) zählt, was ein Auto trifft (Sims und Vorsprünge darüber nicht)
const GROUND_SLICE_H := 1.2
const COLLIDERS_GROUND := {
	"building-a": [[0.004,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[8,13,21,15]]],[0.01,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[8,13,21,15]]],[0.02,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[8,13,21,15]]],[0.035,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[8,13,21,15]]],[0.05,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[0,21,128,26],[8,13,21,15]]],[0.075,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[0,21,128,26],[8,13,21,15]]],[0.1,[[7,16,128,128],[6,15,21,126],[55,13,79,16],[113,13,126,16],[0,21,128,26],[8,13,21,15]]]],
	"building-b": [[0.004,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[76,7,121,15],[19,68,37,70],[73,11,125,15],[55,68,128,70],[22,19,27,24],[80,3,118,7],[71,13,128,15],[78,5,119,7],[75,9,123,11]]],[0.01,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[76,7,121,15],[19,68,37,70],[73,11,125,15],[55,68,128,70],[22,19,27,24],[80,3,118,7],[71,13,128,15],[78,5,119,7],[75,9,123,11]]],[0.02,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[75,8,122,15],[19,68,37,70],[55,68,128,70],[22,19,27,24],[78,5,119,8],[72,12,126,15],[80,3,118,5],[74,10,124,12],[71,13,128,15]]],[0.035,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[75,8,122,15],[18,68,37,70],[55,68,128,70],[22,19,27,24],[79,4,119,8],[72,12,126,15],[78,6,121,8],[74,10,124,12],[71,13,128,15]]],[0.05,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[75,8,122,15],[18,68,37,70],[55,68,128,70],[22,19,27,24],[79,4,119,8],[72,12,126,15],[78,6,121,8],[74,10,124,12],[71,13,128,15]]],[0.075,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[75,8,122,15],[18,68,37,70],[55,68,128,70],[22,19,27,24],[79,4,119,8],[72,12,126,15],[78,6,121,8],[74,10,124,12],[71,13,128,15]]],[0.1,[[69,15,128,128],[17,70,128,128],[82,0,116,15],[75,8,122,15],[18,68,37,70],[55,68,128,70],[22,19,27,24],[79,4,119,8],[72,12,126,15],[78,6,121,8],[74,10,124,12],[71,13,128,15]]]],
	"building-d": [[0.004,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,125,5],[112,3,128,5]]],[0.01,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,125,5],[112,3,128,5]]],[0.02,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,125,5],[112,3,128,5]]],[0.035,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,126,5]]],[0.05,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,126,5]]],[0.075,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,126,5]]],[0.1,[[0,5,128,122],[2,5,126,123],[51,2,77,5],[2,2,16,5],[112,2,126,5]]]],
	"building-f": [[0.004,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]],[0.01,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]],[0.02,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]],[0.035,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]],[0.05,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]],[0.075,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]],[0.1,[[0,21,128,123],[66,0,123,124],[64,4,125,124],[3,21,125,124],[2,18,16,21],[51,18,126,21]]]],
	"building-g": [[0.004,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[114,6,128,122]]],[0.01,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[114,6,128,122]]],[0.02,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[114,6,128,122]]],[0.035,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[12,14,128,18],[13,13,16,19],[114,6,128,122]]],[0.05,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[12,14,128,18],[13,13,16,19],[114,6,128,122]]],[0.075,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[12,14,128,18],[13,13,16,19],[114,6,128,122]]],[0.1,[[17,8,128,121],[19,8,126,123],[62,5,84,8],[19,5,31,8],[114,5,126,8],[12,14,128,18],[13,13,16,19],[114,6,128,122]]]],
	"building-h": [[0.004,[[8,18,128,123],[6,18,29,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[13,6,18,10],[116,6,121,10]]],[0.01,[[8,18,128,123],[6,18,29,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[13,6,18,10],[116,6,121,10]]],[0.02,[[8,18,128,123],[6,18,29,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[13,6,18,10],[116,6,121,10]]],[0.035,[[8,18,128,123],[6,18,29,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[13,6,18,10],[116,6,121,10]]],[0.05,[[8,18,128,123],[6,18,29,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[0,24,128,28],[13,6,18,10],[116,6,121,10]]],[0.075,[[8,18,128,123],[6,18,29,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[0,24,128,28],[13,6,18,10],[116,6,121,10]]],[0.1,[[8,18,128,123],[6,18,33,121],[48,16,86,18],[8,16,29,18],[106,16,126,18],[0,24,128,28],[13,6,18,10],[116,6,121,10],[7,17,33,122]]]],
	"building-i": [[0.004,[[0,6,128,125],[2,6,57,128],[71,6,126,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]],[0.01,[[0,6,128,125],[2,6,57,128],[71,6,126,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]],[0.02,[[0,6,128,125],[2,6,57,128],[71,6,126,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]],[0.035,[[0,6,128,125],[2,6,57,128],[71,6,126,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]],[0.05,[[0,6,128,125],[2,6,57,128],[71,6,126,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]],[0.075,[[0,6,128,125],[65,6,126,128],[2,6,57,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]],[0.1,[[0,6,128,125],[65,6,126,128],[2,6,57,128],[35,4,52,6],[76,4,93,6],[0,4,11,126],[117,4,128,126]]]],
	"building-l": [[0.004,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]],[0.01,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]],[0.02,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]],[0.035,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]],[0.05,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]],[0.075,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]],[0.1,[[12,14,128,125],[76,14,128,128],[13,14,64,128],[43,12,59,14],[81,12,97,14],[118,12,128,14],[14,12,22,14]]]],
	"building-m": [[0.004,[[0,2,128,126],[0,2,57,128],[71,2,128,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]],[0.01,[[0,2,128,126],[0,2,57,128],[71,2,128,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]],[0.02,[[0,2,128,126],[0,2,57,128],[71,2,128,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]],[0.035,[[0,2,128,126],[67,2,128,128],[0,2,57,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]],[0.05,[[0,2,128,126],[67,2,128,128],[0,2,57,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]],[0.075,[[0,2,128,126],[67,2,128,128],[0,2,57,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]],[0.1,[[0,2,128,126],[67,2,128,128],[0,2,57,128],[35,0,52,2],[76,0,93,2],[0,0,11,2],[117,0,128,2]]]],
	"building-n": [[0.004,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]],[0.01,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]],[0.02,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]],[0.035,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]],[0.05,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]],[0.075,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]],[0.1,[[37,15,128,128],[38,12,66,15],[100,12,128,15],[0,30,4,33],[0,108,4,111],[98,2,101,5],[65,2,67,5]]]],
	"building-skyscraper-a": [[0.004,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.01,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.02,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.035,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.05,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123],[59,14,62,16]]],[0.075,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123],[59,14,62,16]]],[0.1,[[5,15,123,121],[7,5,46,123],[82,5,121,123],[7,15,121,123],[5,7,48,15],[80,7,123,15]]]],
	"building-skyscraper-b": [[0.004,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.01,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.02,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.035,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.05,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.075,[[5,16,123,121],[7,5,46,123],[82,5,121,123],[5,7,48,16],[80,7,123,16],[7,15,58,123],[70,15,121,123]]],[0.1,[[5,7,123,121],[7,5,46,123],[82,5,121,123],[7,7,58,123],[70,7,121,123]]]],
	"building-skyscraper-c": [[0.004,[[0,22,128,125],[3,13,47,128],[82,13,125,128],[3,22,58,128],[71,22,125,128],[0,13,13,22],[82,13,128,22],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8],[2,21,53,126],[76,21,126,126]]],[0.01,[[0,22,128,125],[3,13,47,128],[82,13,125,128],[3,22,58,128],[71,22,125,128],[0,13,13,22],[82,13,128,22],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8],[2,21,53,126],[76,21,126,126]]],[0.02,[[0,22,128,125],[3,13,47,128],[82,13,125,128],[3,22,58,128],[71,22,125,128],[0,13,13,22],[82,13,128,22],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8],[2,21,53,126],[76,21,126,126]]],[0.035,[[0,22,128,125],[3,13,47,128],[82,13,125,128],[3,22,58,128],[71,22,125,128],[0,13,13,22],[82,13,128,22],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8],[2,21,53,126],[76,21,126,126]]],[0.05,[[0,22,128,125],[3,13,47,128],[82,13,125,128],[3,22,58,128],[71,22,125,128],[0,13,13,22],[82,13,128,22],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8],[2,21,53,126],[76,21,126,126]]],[0.075,[[0,22,128,125],[3,13,47,128],[82,13,125,128],[3,22,58,128],[71,22,125,128],[0,13,13,22],[82,13,128,22],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8],[2,21,53,126],[76,21,126,126]]],[0.1,[[0,13,128,125],[3,13,58,128],[71,13,125,128],[3,11,13,13],[83,11,93,13],[36,11,45,13],[116,11,125,13],[47,4,51,8],[78,4,82,8]]]],
	"building-skyscraper-d": [[0.004,[[2,24,128,125],[4,15,47,128],[82,15,125,128],[114,13,128,24],[2,12,13,126],[83,11,93,15],[4,22,55,128],[74,22,125,128],[36,11,45,15],[116,11,125,13],[47,4,51,8],[78,4,82,8],[3,11,13,12],[4,24,58,128],[71,24,125,128],[34,13,47,15],[76,21,126,126],[82,13,95,15],[2,21,53,22],[63,22,66,24]]],[0.01,[[2,24,128,125],[4,15,47,128],[82,15,125,128],[114,13,128,24],[2,12,13,126],[83,11,93,15],[4,22,55,128],[74,22,125,128],[36,11,45,15],[116,11,125,13],[47,4,51,8],[78,4,82,8],[3,11,13,12],[4,24,58,128],[71,24,125,128],[34,13,47,15],[76,21,126,126],[82,13,95,15],[2,21,53,22],[63,22,66,24]]],[0.02,[[2,24,128,125],[4,15,47,128],[82,15,125,128],[114,13,128,24],[2,12,13,126],[83,11,93,15],[4,22,55,128],[74,22,125,128],[36,11,45,15],[116,11,125,13],[47,4,51,8],[78,4,82,8],[3,11,13,12],[4,24,58,128],[71,24,125,128],[34,13,47,15],[76,21,126,126],[82,13,95,15],[2,21,53,22],[63,22,66,24]]],[0.035,[[2,24,128,125],[4,15,47,128],[82,15,125,128],[114,13,128,24],[2,12,13,126],[83,11,93,15],[4,22,55,128],[74,22,125,128],[36,11,45,15],[116,11,125,13],[47,4,51,8],[78,4,82,8],[3,11,13,12],[4,24,58,128],[71,24,125,128],[34,13,47,15],[76,21,126,126],[82,13,95,15],[2,21,53,22],[63,22,66,24]]],[0.05,[[2,21,128,125],[83,11,125,128],[4,11,45,128],[4,21,125,128],[2,13,47,126],[82,13,128,21],[47,4,51,8],[78,4,82,8]]],[0.075,[[2,13,128,125],[4,13,125,128],[3,11,45,126],[83,11,125,13],[47,4,51,8],[78,4,82,8]]],[0.1,[[2,13,128,125],[4,13,125,128],[3,11,45,126],[83,11,125,13],[47,4,51,8],[78,4,82,8]]]],
	"building-skyscraper-e": [[0.004,[[5,2,128,126],[5,2,60,128],[73,2,128,128],[78,0,95,2],[39,0,55,2],[5,0,16,2],[118,0,128,2]]],[0.01,[[5,2,128,126],[5,2,60,128],[73,2,128,128],[78,0,95,2],[39,0,55,2],[5,0,16,2],[118,0,128,2]]],[0.02,[[5,2,128,126],[5,2,60,128],[73,2,128,128],[78,0,95,2],[39,0,55,2],[5,0,16,2],[118,0,128,2]]],[0.035,[[5,2,128,126],[5,2,60,128],[73,2,128,128],[78,0,95,2],[39,0,55,2],[5,0,16,2],[118,0,128,2]]],[0.05,[[5,2,128,126],[5,2,60,128],[73,2,128,128],[78,0,95,2],[39,0,55,2],[5,0,16,2],[118,0,128,2]]],[0.075,[[5,2,128,126],[5,2,60,128],[73,2,128,128],[78,0,95,2],[39,0,55,2],[5,0,16,2],[118,0,128,2]]],[0.1,[[5,0,128,128]]]],
}
var _model_aabbs := {}


func _model_aabb(name: String) -> AABB:
	if not _model_aabbs.has(name):
		_model_aabbs[name] = CarModel.merged_mesh("res://assets/models/city/%s.glb" % name).get_aabb()
	return _model_aabbs[name]


## Gebäude aus einem passenden 3D-Modell, auf Breite w (lokal x), Höhe bh und Tiefe d (lokal z) gestreckt
func _add_building(c: Vector2, w: float, d: float, rot: float, bh: float, bname: String, kind: String, col: Color, flip: bool) -> void:
	var aspect := bh / ((w + d) * 0.5)
	var cands := []
	for k in BUILDING_MODELS:
		var sz := _model_aabb(k).size
		var a := sz.y / ((sz.x + sz.z) * 0.5)
		cands.append([absf(log(a / aspect)), k])
	cands.sort_custom(func(x, y): return x[0] < y[0])
	var pick: String = cands[_rng.randi() % mini(3, cands.size())][1]
	var ab := _model_aabb(pick)
	var sc := Vector3(w / ab.size.x, bh / ab.size.y, d / ab.size.z)
	var rb := _basis(rot)
	if flip:
		rb = rb * Basis(Vector3.UP, PI)
	var b := rb * Basis.from_scale(sc)
	var mc := ab.get_center()
	var origin := Vector3(c.x, 0, c.y) - b * Vector3(mc.x, ab.position.y, mc.z)
	var chunk := Vector2i(floori(c.x / 300.0), floori(c.y / 300.0))
	var key := "%s|%d|%d" % [pick, chunk.x, chunk.y]
	if not _batches.has(key):
		_batches[key] = {"model": pick, "xf": [], "seed": []}
	_batches[key].xf.append(Transform3D(b, origin))
	_batches[key].seed.append(_rng.randf_range(0.01, 1.0))
	# Kollision nur dort, wo das Modell wirklich Wände hat: unten genau (da fährt man ran),
	# darüber gröber
	var gh := minf(GROUND_COLLIDER_H, bh)
	var level: Array = COLLIDERS_GROUND[pick][0]
	for lv: Array in COLLIDERS_GROUND[pick]:
		if float(lv[0]) * bh <= GROUND_SLICE_H:
			level = lv
	for box: Array in level[1]:
		_add_building_box(box, GROUND_GRID, 0.0, gh, ab, sc, b, rb, origin, w, d)
	if bh > gh:
		for box: Array in COLLIDERS[pick]:
			_add_building_box(box, 8.0, gh, bh, ab, sc, b, rb, origin, w, d)
	# Neonband und Fensterbänder
	if _rng.randf() < 0.55:
		_neon_add(NEON[_rng.randi() % NEON.size()], Transform3D(_basis(rot) * Basis.from_scale(Vector3(w + 0.3, 1.2, d + 0.3)), Vector3(c.x, bh - 2.5, c.y)))
	if bh > 40.0 and _rng.randf() < 0.7:
		var sp := c + Vector2(w * 0.5, 0).rotated(rot)
		_neon_add(NEON[_rng.randi() % NEON.size()], Transform3D(_basis(rot) * Basis.from_scale(Vector3(0.6, bh * 0.7, d + 0.4)), Vector3(sp.x, bh * 0.4, sp.y)))
	_occupy(c, Vector2(w, d) * 0.5, rot)
	buildings.append({"name": bname, "kind": kind, "color": col, "rot": rot, "height": bh,
		"rect": Rect2(c - Vector2(w, d) * 0.5, Vector2(w, d)), "model": "res://assets/models/city/%s.glb" % pick})


## Ein Kollisionsquader: box = [x0, z0, x1, z1] im Raster grid der Grundfläche, von Höhe y0 bis y1 (Meter)
func _add_building_box(box: Array, grid: float, y0: float, y1: float, ab: AABB, sc: Vector3, b: Basis, rb: Basis, origin: Vector3, w: float, d: float) -> void:
	var fx: float = (box[0] + box[2]) / (2.0 * grid)
	var fz: float = (box[1] + box[3]) / (2.0 * grid)
	var local := Vector3(ab.position.x + fx * ab.size.x, ab.position.y + (y0 + y1) * 0.5 / sc.y, ab.position.z + fz * ab.size.z)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# Feines Raster: Randzellen enthalten die Wand irgendwo, im Mittel eine halbe Zelle innen
	var inset := 0.5 if grid > 8.0 else 0.0
	shape.size = Vector3(maxf(box[2] - box[0] - inset, 0.5) / grid * w, y1 - y0, maxf(box[3] - box[1] - inset, 0.5) / grid * d)
	cs.shape = shape
	cs.transform = Transform3D(rb, b * local + origin)
	_body.add_child(cs)


func _neon_add(col: Color, xf: Transform3D) -> void:
	var key := col.to_html()
	if not _neon_batches.has(key):
		_neon_batches[key] = {"color": col, "xf": []}
	_neon_batches[key].xf.append(xf)


## Alle Gebäude als MultiMesh pro Modell und Stadtteil (wenige Draw-Calls, auch im Browser flüssig)
func _flush_buildings() -> void:
	for key in _batches:
		var bt: Dictionary = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = CarModel.merged_mesh("res://assets/models/city/%s.glb" % bt.model)
		mm.instance_count = bt.xf.size()
		for k in bt.xf.size():
			mm.set_instance_transform(k, bt.xf[k])
			mm.set_instance_custom_data(k, Color(bt.seed[k], 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for key in _neon_batches:
		var nb: Dictionary = _neon_batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = nb.xf.size()
		for k in nb.xf.size():
			mm.set_instance_transform(k, nb.xf[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.albedo_color = nb.color
		m.emission_enabled = true
		m.emission = nb.color
		m.emission_energy_multiplier = 1.6
		mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_batches.clear()
	_neon_batches.clear()


## Palmen am Zubringer, entlang des "Strip" (Hauptstraße durch die Stadt) und in den Parks
## Steht hier nichts im Weg? Neben der einen Straße kann schon die Fahrbahn der nächsten sein
## (Einmündung, Kreuzung, Rennstrecke).
func _off_roads(p: Vector3) -> bool:
	var free := ROAD_W * 0.5 + 1.5
	var v := Vector2(p.x, p.z)
	if _nearest(v, SEG_CELL)[0] < free or (Gfx.has_track and p.z > CONNECTOR_Z_END - 25.0):
		return false
	return not nodes.any(func(n: Vector3): return Vector2(n.x, n.z).distance_to(v) < free)


func _build_palms() -> void:
	var spots: Array[Vector3] = []
	var off := ROAD_W * 0.5 + 2.0
	var strip_col := -1
	if connector_edge >= 0:
		for ei in node_edges[edges[connector_edge].a]:
			if edges[ei].col >= 0:
				strip_col = edges[ei].col
	for ei in edges.size():
		var e: Dictionary = edges[ei]
		var on_strip: bool = e.kind == "connector" or (strip_col >= 0 and e.col == strip_col)
		if not on_strip:
			continue
		var s := 14.0
		while s < e.len - 14.0:
			var br: Vector2 = e.bridge
			if br.x < 0.0 or s < br.x - BRIDGE_RAMP - 4.0 or s > br.y + BRIDGE_RAMP + 4.0:
				var ps := pose_at(ei, s)
				for side in [-1.0, 1.0]:
					var p: Vector3 = ps.pos + ps.right * off * side
					if Terrain.height(p.x, p.z) > -0.3 and not ramp_near(p, 8.0) and _off_roads(p):
						spots.append(Vector3(p.x, 0, p.z))
			s += 17.0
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
	for n in light_nodes:
		var c := nodes[n]
		# Für jede Zufahrt eine Ampel rechts vor der Kreuzung
		for ei in node_edges[n]:
			var e: Dictionary = edges[ei]
			var p := _light_spot(ei, n, h)
			var ps := pose_at(ei, e.len - STOP_DIST if e.b == n else STOP_DIST)
			var dir: Vector3 = ps.dir if e.b == n else -ps.dir      # Fahrtrichtung zur Kreuzung hin
			var light := _build_light(p, -dir, pole_mat)
			light["axis"] = light_axis(dir)
			_lights.append(light)
			light.detector.body_entered.connect(func(b: Node3D): _on_light_hit(light, b))
	_update_light_visuals()


## Platz für die Ampel rechts vor der Kreuzung, auf dem Gehweg und nie auf einer Fahrbahn.
## Bei spitzen Winkeln rückt sie weiter von der Kreuzung weg.
func _light_spot(ei: int, n: int, h: float) -> Vector3:
	var e: Dictionary = edges[ei]
	var back := 0.0
	while back <= 30.0:
		var d := STOP_DIST - 2.0 + back
		var s: float = clampf(e.len - d if e.b == n else d, 0.0, e.len)
		var ps := pose_at(ei, s)
		var dir: Vector3 = ps.dir if e.b == n else -ps.dir
		var right: Vector3 = dir.cross(Vector3.UP)
		for lat in [h, h + 1.2, h + 2.4]:
			var p: Vector3 = ps.pos + right * lat
			if _nearest(Vector2(p.x, p.z), 30.0)[0] >= ROAD_W * 0.5 + 0.8:
				p.y = 0.0
				return p
		back += 2.0
	var ps0 := pose_at(ei, e.len - STOP_DIST if e.b == n else STOP_DIST)
	var d0: Vector3 = ps0.dir if e.b == n else -ps0.dir
	var p0: Vector3 = ps0.pos + d0.cross(Vector3.UP) * (h + 2.4)
	p0.y = 0.0
	return p0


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


# ---------------------------------------------------------------- Boxen und Bank an den Rennstrecken

const BOX_SIZE := Vector2(26, 18)
const SHUTTER := Color(0.32, 0.34, 0.38)
const BANK_COLOR := Color(0.3, 0.75, 1.0)
## Vorplatz der Bank an der Rennstrecke der großen Karte (x, z), zwischen Start und Zubringer
const TRACK_BANK := Rect2(8, -199, 40, 45)
const TRACK_BANK_FRONT := -178.0


## Filiale der Vegas Bank gegenüber der Rennstrecke, die in der Stadt gibt es weiterhin
func _build_track_bank() -> void:
	var sb := SiteBuilder.new()
	# Der Vorplatz reicht bis unter den Rand der Strecke
	sb.floor_rect(TRACK_BANK, 0.02, Color(0.34, 0.34, 0.36))
	_build_bank(sb, TRACK_BANK.get_center().x, TRACK_BANK_FRONT)
	sb.commit(self)


## Box mit drei Rolltoren, Dach und Leuchtband
func _build_box(sb: SiteBuilder, bname: String, kind: String, x: float, col: Color, front: float) -> void:
	_build_box_shell(sb, bname, kind, x, col, front)
	for k in 3:
		var gx := x + (k - 1) * 8.2
		sb.box(Vector3(gx, 0, front), Vector3(6.8, 4.2, 0.16), SHUTTER)
		for r in range(1, 6):
			sb.box(Vector3(gx, r * 0.7, front + 0.06), Vector3(6.8, 0.06, 0.12), SHUTTER.darkened(0.35))


## Bankfiliale: gleiche Halle, vorn Glas zwischen hellen Säulen
func _build_bank(sb: SiteBuilder, x: float, front: float) -> void:
	_build_box_shell(sb, "Vegas Bank (Sparkonto)", "bank", x, BANK_COLOR, front)
	sb.box(Vector3(x, 0.3, front), Vector3(BOX_SIZE.x - 2.0, 4.1, 0.16), Color(0.16, 0.26, 0.36), false, 0.0, "glass")
	for k in 6:
		sb.cyl(Vector3(x + (k - 2.5) * 4.8, 0, front + 0.6), 0.5, 0.42, 4.7, Color(0.95, 0.93, 0.87), true)
	# Tür in der Mitte
	sb.box(Vector3(x, 0, front + 0.06), Vector3(3.0, 3.2, 0.16), Color(0.75, 0.6, 0.25))
	sb.box(Vector3(x, 0, front + 0.12), Vector3(2.6, 3.0, 0.16), Color(0.1, 0.16, 0.22), false, 0.0, "glass")


## Halle mit Dach, Leuchtband und Schild, dazu der Eintrag für Karte und Lichtsäule
func _build_box_shell(sb: SiteBuilder, bname: String, kind: String, x: float, col: Color, front: float) -> void:
	var c := Vector3(x, 0, front - BOX_SIZE.y * 0.5)
	sb.box(c, Vector3(BOX_SIZE.x, 5.4, BOX_SIZE.y), Color(0.86, 0.86, 0.88), true)
	sb.box(c + Vector3(0, 5.4, 0.8), Vector3(BOX_SIZE.x + 1.2, 0.5, BOX_SIZE.y + 2.8), Color(0.22, 0.23, 0.27))
	sb.box(Vector3(x, 4.75, front + 0.05), Vector3(BOX_SIZE.x, 0.3, 0.2), col, false, 0.0, "light")
	# Schild auf dem Dach
	sb.box(Vector3(x, 5.9, front + 1.0), Vector3(15, 2.2, 0.3), Color(0.08, 0.08, 0.11))
	sb.label(bname.get_slice(" (", 0).to_upper(), Vector3(x, 7.0, front + 1.18), 0.0, 72, col)
	buildings.append({"name": bname, "kind": kind, "color": col, "model": "", "rot": 0.0, "height": 5.9,
		"rect": Rect2(c.x - BOX_SIZE.x * 0.5, c.z - BOX_SIZE.y * 0.5, BOX_SIZE.x, BOX_SIZE.y),
		"spot": Vector2(x, front + 4.0)})
