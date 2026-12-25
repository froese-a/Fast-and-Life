class_name BoatCrash
extends RefCounted
## Zusammenstöße auf dem Wasser: Boote, Jetskis und schwimmende Wasserflugzeuge.
## Jeder Rumpf ist von oben gesehen ein Balken mit runden Enden, vorn schmaler. Leichte Boote
## fliegen weg, schwere schieben. Aufgerufen von Boats in jedem Physikschritt.

const BOUNCE := 0.35
const LOUD := 1.2            ## ab diesem Tempo (m/s) gibt es Lärm und Gischt
const PLANE := {"bow": 3.6, "stern": 4.0, "half": 1.7}      ## Schwimmer des Wasserflugzeugs


static func step(boats: Boats) -> void:
	var list := boats.list
	var planes: Array = []
	if boats.main != null and boats.main.fleet != null:
		planes = boats.main.fleet.list.filter(func(a): return a.kind == "seaplane" and not a.airborne and absf(a.global_position.y - Terrain.WATER_Y) < 1.5)
	for i in list.size():
		var a := list[i]
		if not is_instance_valid(a):
			continue
		for p: Aircraft in planes:
			if _near(a, p, a.bow + PLANE.stern):
				_hit(boats, a, p)
		# Liegende Boote stoßen sich nicht gegenseitig, das spart fast alle Vergleiche
		if not _moving(a):
			continue
		for j in list.size():
			var b := list[j]
			if j != i and is_instance_valid(b) and (j > i or not _moving(b)) and _near(a, b, a.bow + b.bow + 0.5):
				_hit(boats, a, b)


static func _moving(b: Boat) -> bool:
	return b.is_player or b.linear_velocity.length_squared() > 0.0025 or absf(b._spin) > 0.02


static func _near(a: Node3D, b: Node3D, d: float) -> bool:
	var x := a.global_position.x - b.global_position.x
	var z := a.global_position.z - b.global_position.z
	return x * x + z * z < d * d


## Rumpf als Strecke: [hinten, vorn, Radius hinten, Radius vorn]
static func _hull(n: Node3D) -> Array:
	var boat := n as Boat
	var half: float = boat.half_width if boat else PLANE.half
	var bow: float = boat.bow if boat else PLANE.bow
	var stern: float = boat.stern if boat else PLANE.stern
	var f := Vector2(n.global_basis.z.x, n.global_basis.z.z).normalized()
	var c := Vector2(n.global_position.x, n.global_position.z)
	var tip := half * 0.45
	return [c - f * (stern - half), c + f * (bow - tip), half, tip]


## Dicke des Rumpfs an der Stelle q: bis zur Mitte voll, dann schmaler
static func _radius(h: Array, q: Vector2) -> float:
	var t: float = (q - h[0]).length() / (h[1] - h[0]).length()
	return lerpf(h[2], h[3], clampf((t - 0.5) * 2.0, 0.0, 1.0))


## Berührung zweier Rümpfe: {n: Richtung von b nach a, depth, at} oder leer
static func contact(a: Node3D, b: Node3D) -> Dictionary:
	var ha := _hull(a)
	var hb := _hull(b)
	var q := Geometry2D.get_closest_points_between_segments(ha[0], ha[1], hb[0], hb[1])
	var d := q[0] - q[1]
	var depth := _radius(ha, q[0]) + _radius(hb, q[1]) - d.length()
	if depth <= 0.0:
		return {}
	var n := d.normalized()
	if d.length() < 0.01:
		n = (((ha[0] + ha[1]) - (hb[0] + hb[1])) * 0.5).normalized()
		if n == Vector2.ZERO:
			n = Vector2.RIGHT
	return {"n": n, "depth": depth, "at": (q[0] + q[1]) * 0.5}


## b darf ein Wasserflugzeug sein: das gibt nicht nach
static func _hit(boats: Boats, a: Boat, b: Node3D) -> void:
	var c := contact(a, b)
	if c.is_empty():
		return
	var n: Vector2 = c.n
	var other := b as Boat
	var ma := 1.0 / a.mass
	var mb := 1.0 / other.mass if other else 0.0
	# Auseinanderschieben: das leichtere weicht mehr. Kann eins nicht weg (Ufer), geht das andere.
	var push: Vector3 = Vector3(n.x, 0, n.y) * (c.depth + 0.005)
	var share := ma / (ma + mb)
	var moved := a.try_move(a.global_position + push * share, a.rotation.y)
	if other:
		var rest := 1.0 - share if moved else 1.0
		if not other.try_move(other.global_position - push * rest, other.rotation.y) and moved:
			a.try_move(a.global_position + push * (1.0 - share), a.rotation.y)
	# Stoß an der Berührstelle, mit Drehung
	var ra: Vector2 = c.at - Vector2(a.global_position.x, a.global_position.z)
	var rb: Vector2 = c.at - Vector2(b.global_position.x, b.global_position.z)
	var va := _point_vel(a, ra)
	var vb := _point_vel(b, rb)
	var into := -(va - vb).dot(n)
	if into <= 0.0:
		return
	var ta := ra.y * n.x - ra.x * n.y
	var tb := rb.y * n.x - rb.x * n.y
	var ia := _spin_ease(a)
	var ib := _spin_ease(other) if other else 0.0
	var j := (1.0 + (BOUNCE if into > 1.0 else 0.0)) * into / (ma + mb + ta * ta * ia + tb * tb * ib)
	a.bump(Vector3(n.x, 0, n.y) * j * ma, ta * j * ia)
	if other:
		other.bump(-Vector3(n.x, 0, n.y) * j * mb, -tb * j * ib)
	if into < LOUD:
		return
	for boat: Boat in [a, other]:
		if boat and into > 2.5:
			boat.stun = 1.5
	boats.crashed.emit(a, b, into)
	a.splash(Vector3(c.at.x, Terrain.WATER_Y + 0.2, c.at.y), into)
	if boats.main != null and boats.main.audio != null and (a.is_player or b.get("is_player")):
		boats.main.audio.boat_crash(into * 3.6)


## Kehrwert des Trägheitsmoments
static func _spin_ease(b: Boat) -> float:
	var l := b.bow + b.stern
	return 12.0 / (b.mass * l * l)


static func _point_vel(n: Node3D, r: Vector2) -> Vector2:
	var v: Vector3 = n.linear_velocity
	var w := 0.0
	if n is Boat:
		v = n._vel
		w = n._yaw_rate + n._spin
	return Vector2(v.x, v.z) + Vector2(r.y, -r.x) * w
