class_name WaterNav
extends RefCounted
## Wegsuche für Boote: Raster über alle Seen und Flüsse. Stege, Schiffe und flaches Ufer sind gesperrt.

const CELL := 5.0
const CLEAR := 4.0             ## so viel Platz braucht ein Boot nach allen Seiten
const WIDE := 9.0              ## mit so viel Platz fährt es sich bequem: solche Wege werden bevorzugt
const NARROW_COST := 2.5
const SNAP := 8                ## so viele Felder weit wird freies Wasser neben dem Boot gesucht

var _astar := AStarGrid2D.new()


func _init() -> void:
	_astar.region = Rect2i(0, 0, int((Terrain.X1 - Terrain.X0) / CELL), int((Terrain.Z1 - Terrain.Z0) / CELL))
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.offset = Vector2(Terrain.X0 + CELL * 0.5, Terrain.Z0 + CELL * 0.5)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	_astar.fill_solid_region(_astar.region, true)
	# Felder des Geländes, deren Ecken alle trocken sind, gleich überspringen (das ist fast die ganze Karte)
	var per := int(Terrain.STEP / CELL)
	var g := Terrain._grid
	var nx := Terrain._nx
	for tz in Terrain._nz - 1:
		for tx in nx - 1:
			var i := tz * nx + tx
			if minf(minf(g[i], g[i + 1]), minf(g[i + nx], g[i + nx + 1])) < Terrain.WATER_Y:
				for k in per * per:
					_open(Vector2i(tx * per + k % per, tz * per + k / per))


## Feld freigeben, wenn ein Boot dort genug Wasser um sich hat
func _open(id: Vector2i) -> void:
	var p := _astar.get_point_position(id)
	if Terrain.boat_depth(p.x, p.y) < 1.0 or not _free(p, CLEAR):
		return
	_astar.set_point_solid(id, false)
	if not _free(p, WIDE):
		_astar.set_point_weight_scale(id, NARROW_COST)


static func _free(p: Vector2, r: float) -> bool:
	for k in 8:
		var q := p + Vector2(r, 0).rotated(k * TAU / 8.0)
		if Terrain.boat_depth(q.x, q.y) < Boat.SINK_MIN:
			return false
	return true


func _cell(p: Vector3) -> Vector2i:
	var r := _astar.region
	return Vector2i(((Vector2(p.x, p.z) - Vector2(Terrain.X0, Terrain.Z0)) / CELL).floor()).clamp(r.position, r.end - Vector2i.ONE)


## Nächstes befahrbares Feld neben p, (-1, -1) = keins
func _open_cell(p: Vector3) -> Vector2i:
	var c := _cell(p)
	var best := Vector2i(-1, -1)
	var bd := INF
	for iz in range(-SNAP, SNAP + 1):
		for ix in range(-SNAP, SNAP + 1):
			var id := c + Vector2i(ix, iz)
			if _astar.is_in_boundsv(id) and not _astar.is_point_solid(id):
				var d := _astar.get_point_position(id).distance_squared_to(Vector2(p.x, p.z))
				if d < bd:
					bd = d
					best = id
	return best


## Weg übers Wasser von p nach q. Liegt q an Land, endet er an der nächsten erreichbaren Stelle am Ufer.
func find_path(p: Vector3, q: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := _open_cell(p)
	if from.x < 0:
		return out
	var ids := _astar.get_id_path(from, _cell(q), true)
	out.append(Vector3(p.x, Terrain.WATER_Y, p.z))
	# Treppen im Raster glätten: immer so weit geradeaus wie möglich
	var i := 0
	while i < ids.size() - 1:
		var j := i + 1
		while j + 1 < ids.size() and _straight(ids[i], ids[j + 1]):
			j += 1
		_append(out, ids[j])
		i = j
	if ids.size() == 1:
		_append(out, ids[0])
	if Terrain.boat_depth(q.x, q.z) >= Boat.SINK_MIN and not ids.is_empty() and ids[-1] == _cell(q):
		out[-1] = Vector3(q.x, Terrain.WATER_Y, q.z)
	return out


func _append(out: PackedVector3Array, id: Vector2i) -> void:
	var v := _astar.get_point_position(id)
	out.append(Vector3(v.x, Terrain.WATER_Y, v.y))


## Freie Fahrt zwischen zwei Feldern, ohne dabei enger ans Ufer zu kommen als an den beiden Enden
func _straight(a: Vector2i, b: Vector2i) -> bool:
	var most := maxf(_astar.get_point_weight_scale(a), _astar.get_point_weight_scale(b))
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for k in range(1, n):
		var id := Vector2i((Vector2(a).lerp(Vector2(b), float(k) / n)).round())
		if _astar.is_point_solid(id) or _astar.get_point_weight_scale(id) > most:
			return false
	return true
