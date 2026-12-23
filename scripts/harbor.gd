class_name Harbor
extends Node3D
## Hafen am Westufer des Ostsees: Kai mit Rampe, drei Stege, Frachtschiff, Kran, Lagerhallen
## und Leuchtturm. Hier liegen Jetskis, Leihboote und Wasserflugzeuge.

const TOP := 0.5                                   ## Höhe von Kai und Stegen
const QUAY := Rect2(372, -345, 36, 150)
const DECKS := [QUAY, Rect2(406, -303, 72, 6), Rect2(406, -265, 72, 6), Rect2(406, -227, 72, 6)]
const SHIP := Rect2(446, -316.5, 62, 13)

## Hier liegen fremde Boote mit Schloss (BoatTheft)
const PRIVATE_BERTHS := [
	{"kind": "yacht", "pos": Vector3(466, 0, -293.6), "yaw": PI / 2},
	{"kind": "speed", "pos": Vector3(444, 0, -294.4), "yaw": PI / 2},
	{"kind": "speed", "pos": Vector3(473, 0, -256.2), "yaw": PI / 2},
	{"kind": "jetski", "pos": Vector3(472, 0, -267.6), "yaw": PI / 2},
]

var jetski_spots := []
var boat_spots := []
var spots := [
	{"kind": "seaplane", "pos": Vector3(462, 0, -231.6), "yaw": PI / 2, "color": Color(0.95, 0.75, 0.12)},
	{"kind": "seaplane", "pos": Vector3(462, 0, -216.4), "yaw": PI / 2, "color": Color(0.85, 0.2, 0.18)},
	{"kind": "heli", "pos": Vector3(340, 0, -222), "yaw": PI / 2, "color": Color(0.95, 0.6, 0.1)},
]


static func register_piers() -> void:
	Terrain.PIERS = [SHIP]
	for d: Rect2 in DECKS:
		Terrain.PIERS.append(d)


static func on_ground(p: Vector2) -> bool:
	return Gfx.has_harbor and (Terrain.FLAT[Terrain.FLAT_HARBOR].has_point(p) or DECKS.any(func(d: Rect2): return d.has_point(p)))


## Platz auf dem nächsten Steg oder Kai (null = keiner in der Nähe)
static func deck_spot(p: Vector3, reach: float) -> Variant:
	if not Gfx.has_harbor:
		return null
	var v := Vector2(p.x, p.z)
	for d: Rect2 in DECKS:
		var i := d.grow(-1.2)
		var q := Vector2(clampf(v.x, i.position.x, i.end.x), clampf(v.y, i.position.y, i.end.y))
		if q.distance_to(v) < reach:
			return Vector3(q.x, TOP + 0.05, q.y)
	return null


func _init() -> void:
	register_piers()
	for k in 4:
		jetski_spots.append({"pos": Vector3(424 + k * 12, 0, -256.6 if k % 2 == 0 else -267.4), "yaw": PI / 2})
	boat_spots = [{"pos": Vector3(424, 0, -293), "yaw": PI / 2}, {"pos": Vector3(436, 0, -234.5), "yaw": PI / 2}]


func _ready() -> void:
	var b := SiteBuilder.new()
	var concrete := Color(0.5, 0.5, 0.5)
	b.floor_rect(Rect2(300, -350, 72, 150), 0.012, Color(0.4, 0.4, 0.41))
	# Kai mit Rampe auf der Landseite
	b.box(Vector3(QUAY.get_center().x, -6, QUAY.get_center().y), Vector3(QUAY.size.x, 6 + TOP, QUAY.size.y), concrete, true)
	var z0 := QUAY.position.y
	var z1 := QUAY.end.y
	b.floor_rect(QUAY, TOP + 0.01, concrete)
	b._quad(b._floor, Vector3(362, 0.015, z0), Vector3(372, TOP, z0), Vector3(372, TOP, z1), Vector3(362, 0.015, z1), Vector3.UP, concrete)
	var cs := CollisionShape3D.new()
	var ramp := ConvexPolygonShape3D.new()
	ramp.points = PackedVector3Array([Vector3(362, 0, z0), Vector3(372, TOP, z0), Vector3(372, -1, z0), Vector3(362, 0, z1), Vector3(372, TOP, z1), Vector3(372, -1, z1)])
	cs.shape = ramp
	b.body.add_child(cs)
	# gelbe Kante und Poller
	b.floor_rect(Rect2(407.2, z0, 0.6, QUAY.size.y), TOP + 0.03, Color(0.95, 0.75, 0.1))
	for k in 10:
		var pz := z0 + 8 + k * 15.0
		if not DECKS.any(func(d: Rect2): return d.grow(1).has_point(Vector2(407, pz))):
			b.cyl(Vector3(406.4, TOP, pz), 0.3, 0.38, 0.6, Color(0.15, 0.15, 0.17), true, 8)
	for k in range(1, DECKS.size()):
		_pier(b, DECKS[k])
	_ship(b)
	_crane(b, Vector3(396, TOP, -322))
	# Container
	var cols := [Color(0.75, 0.2, 0.15), Color(0.15, 0.4, 0.7), Color(0.9, 0.55, 0.1), Color(0.2, 0.55, 0.35), Color(0.6, 0.62, 0.65)]
	var n := 0
	for ix in 2:
		for iz in 3:
			for iy in 1 + (ix + iz * 2) % 3:
				_container(b, Vector3(379 + ix * 3.2, TOP + iy * 2.6, -336 + iz * 7.2), PI / 2, cols[n % cols.size()])
				n += 1
	for iz in 3:
		_container(b, Vector3(379, TOP, -218 + iz * 3.4), 0.0, cols[(iz + 2) % 5])
	_warehouse(b, Vector3(328, 0, -340), Vector3(36, 9, 20), Color(0.55, 0.25, 0.2), "LAGER 1")
	_warehouse(b, Vector3(322, 0, -264), Vector3(36, 9, 22), Color(0.25, 0.4, 0.5), "LAGER 2")
	_lighthouse(b, Vector3(401, TOP, -201))
	# Hafenmeister am Kai mit Schriftzug zur Straße
	b.box(Vector3(385, TOP, -282), Vector3(8, 4, 12), Color(0.93, 0.92, 0.88), true)
	b.box(Vector3(385, TOP + 1.2, -282), Vector3(8.2, 1.5, 10), Color(0.25, 0.42, 0.55), false, 0.0, "glass")
	b.box(Vector3(385, TOP + 4, -282), Vector3(9.4, 0.5, 13.4), Color(0.2, 0.35, 0.55), true)
	b.label("HAFEN", Vector3(380.2, TOP + 5.9, -282), -PI / 2, 150, Color(0.35, 0.9, 1))
	b.label("HAFEN", Vector3(389.8, TOP + 5.9, -282), PI / 2, 150, Color(0.35, 0.9, 1))
	# Hubschrauberplatz
	var h: Vector3 = spots[2].pos
	b.floor_ring(Vector2(h.x, h.z), 7.2, 8.0, 0.08, Color(0.95, 0.75, 0.1))
	b.floor_ring(Vector2(h.x, h.z), 0.0, 7.2, 0.06, Color(0.3, 0.31, 0.34))
	for dz in [-2.2, 2.2]:
		b.floor_rect(Rect2(h.x - 3.2, h.z + dz - 0.4, 6.4, 0.8), 0.09, Color(0.95, 0.95, 0.95))
	b.floor_rect(Rect2(h.x - 0.4, h.z - 2.2, 0.8, 4.4), 0.09, Color(0.95, 0.95, 0.95))
	b.commit(self)


func _pier(b: SiteBuilder, d: Rect2) -> void:
	var c := d.get_center()
	var wood := Color(0.5, 0.36, 0.24)
	b.box(Vector3(c.x, TOP - 0.35, c.y), Vector3(d.size.x, 0.35, d.size.y), wood)
	b.collide(Vector3(c.x, -1.4, c.y), Vector3(d.size.x, 1.4 + TOP, d.size.y))
	var x := d.position.x + 1.0
	while x < d.end.x:
		b.floor_rect(Rect2(x, d.position.y, 0.12, d.size.y), TOP + 0.02, wood.darkened(0.45))
		x += 1.8
	x = d.position.x + 5.0
	while x < d.end.x:
		for z in [d.position.y + 0.2, d.end.y - 0.2]:
			b.cyl(Vector3(x, -5, z), 0.22, 0.22, 5 + TOP + 0.75, wood.darkened(0.3), false, 8)
		x += 11.0
	# Laternen
	for lx in [d.position.x + 24.0, d.end.x - 2.0]:
		b.cyl(Vector3(lx, TOP, c.y), 0.08, 0.06, 3.0, Color(0.2, 0.2, 0.22), true, 6)
		b.cyl(Vector3(lx, TOP + 3.0, c.y), 0.2, 0.2, 0.35, Color(1, 0.9, 0.6), false, 8, "light")


func _ship(b: SiteBuilder) -> void:
	var z := SHIP.get_center().y
	var x0 := SHIP.position.x
	var poly := [Vector2(x0, z - 5), Vector2(x0 + 2, z - 6), Vector2(x0 + 50, z - 6), Vector2(x0 + 57, z - 3.6), Vector2(x0 + 62, z),
		Vector2(x0 + 57, z + 3.6), Vector2(x0 + 50, z + 6), Vector2(x0 + 2, z + 6), Vector2(x0, z + 5)]
	b.hull(poly, -4, 0.0, Color(0.5, 0.12, 0.1), Color(0.5, 0.12, 0.1))
	b.hull(poly, 0.0, 4.6, Color(0.1, 0.16, 0.26), Color(0.35, 0.36, 0.38))
	b.collide(Vector3(x0 + 26, -4, z), Vector3(52, 8.6, 12))
	b.collide(Vector3(x0 + 55, -4, z), Vector3(8, 8.6, 6))
	# Aufbau am Heck mit Brücke und Schornstein
	b.box(Vector3(x0 + 7, 4.6, z), Vector3(8, 8, 10), Color(0.94, 0.94, 0.95), true)
	b.box(Vector3(x0 + 7, 12.6, z), Vector3(6, 2.8, 12), Color(0.94, 0.94, 0.95), true)
	b.box(Vector3(x0 + 7.1, 13.2, z), Vector3(6.1, 1.3, 11), Color(0.2, 0.35, 0.45), false, 0.0, "glass")
	for y in [6.0, 8.6]:
		b.box(Vector3(x0 + 7.1, y, z), Vector3(8.1, 0.9, 8.6), Color(0.2, 0.35, 0.45), false, 0.0, "glass")
	b.cyl(Vector3(x0 + 3.2, 12.6, z), 1.3, 1.1, 5, Color(0.8, 0.25, 0.15), false, 12)
	b.beam(Vector3(x0 + 8, 15.4, z), Vector3(x0 + 8, 20, z), 0.25, Color(0.85, 0.85, 0.87))
	var cols := [Color(0.15, 0.4, 0.7), Color(0.75, 0.2, 0.15), Color(0.2, 0.55, 0.35), Color(0.9, 0.55, 0.1), Color(0.85, 0.85, 0.87)]
	for ix in 5:
		for iz in 4:
			for iy in 1 + (ix * 2 + iz) % 3:
				_container(b, Vector3(x0 + 16 + ix * 7.0, 4.6 + iy * 2.6, z - 4.05 + iz * 2.7), 0.0, cols[(ix * 3 + iz + iy * 2) % 5], false)
		b.collide(Vector3(x0 + 16 + ix * 7.0, 4.6, z), Vector3(6.2, 5.2, 10.6))
	b.label("MS LUCKY STAR", Vector3(x0 + 40, 2.6, z + 6.06), 0.0, 110, Color(0.9, 0.9, 0.92))
	b.label("MS LUCKY STAR", Vector3(x0 + 40, 2.6, z - 6.06), PI, 110, Color(0.9, 0.9, 0.92))


func _container(b: SiteBuilder, p: Vector3, yaw: float, col: Color, solid := true) -> void:
	b.box(p, Vector3(6.1, 2.55, 2.45), col, solid, yaw)
	for k in 6:
		var off := Vector3(-2.6 + k * 1.04, 0.15, 0).rotated(Vector3.UP, yaw)
		b.box(p + off, Vector3(0.28, 2.25, 2.55), col.darkened(0.18), false, yaw)


func _crane(b: SiteBuilder, c: Vector3) -> void:
	# Portalkran: vier Beine, Ausleger über das Wasser
	var y := Color(0.95, 0.7, 0.08)
	for sx in [-7.0, 7.0]:
		for sz in [-5.0, 5.0]:
			b.box(c + Vector3(sx, 0, sz), Vector3(1.1, 18, 1.1), y, true)
		b.beam(c + Vector3(sx, 6, -5), c + Vector3(sx, 17, 5), 0.5, y)
		b.beam(c + Vector3(sx, 17.5, -5), c + Vector3(sx, 17.5, 5), 1.2, y)
	for sz in [-3.0, 3.0]:
		b.beam(c + Vector3(-14, 19, sz), c + Vector3(40, 19, sz), 1.1, y)
	b.collide(c + Vector3(13, 18.3, 0), Vector3(54, 1.4, 7))
	for k in 10:
		b.beam(c + Vector3(-14 + k * 6, 19, -3), c + Vector3(-14 + k * 6, 19, 3), 0.5, y)
	b.beam(c + Vector3(0, 19, 0), c + Vector3(0, 28, 0), 0.9, y)
	b.beam(c + Vector3(0, 28, 0), c + Vector3(36, 19.4, 0), 0.25, Color(0.2, 0.2, 0.22))
	b.beam(c + Vector3(0, 28, 0), c + Vector3(-13, 19.4, 0), 0.25, Color(0.2, 0.2, 0.22))
	b.box(c + Vector3(6, 15.6, 0), Vector3(3, 2.6, 2.6), Color(0.9, 0.9, 0.92))
	b.box(c + Vector3(6.1, 16.2, 0), Vector3(3.1, 1.2, 2.4), Color(0.2, 0.35, 0.45), false, 0.0, "glass")
	b.beam(c + Vector3(24, 19, 0), c + Vector3(24, 11, 0), 0.12, Color(0.15, 0.15, 0.17))
	b.box(c + Vector3(24, 10.6, 0), Vector3(5, 0.5, 2.4), Color(0.8, 0.2, 0.1))


func _warehouse(b: SiteBuilder, c: Vector3, s: Vector3, col: Color, text: String) -> void:
	b.box(c, s, col, true)
	b.box(c + Vector3(0, s.y, 0), Vector3(s.x + 1, 0.6, s.z + 1), col.darkened(0.35))
	for k in 4:
		b.box(c + Vector3(-s.x * 0.36 + k * s.x * 0.24, s.y + 0.6, 0), Vector3(3, 0.9, s.z * 0.7), Color(0.5, 0.65, 0.75), false, 0.0, "glass")
	for side in [-1.0, 1.0]:
		for k in 3:
			b.box(c + Vector3((k - 1) * s.x * 0.3, 0, side * s.z * 0.5), Vector3(5, 5, 0.3), Color(0.8, 0.8, 0.82))
		b.label(text, c + Vector3(0, 7.2, side * (s.z * 0.5 + 0.1)), 0.0 if side > 0.0 else PI, 110, Color(0.95, 0.95, 0.95))


func _lighthouse(b: SiteBuilder, c: Vector3) -> void:
	var r := 2.4
	for k in 5:
		b.cyl(c + Vector3(0, k * 3.4, 0), r - k * 0.22, r - (k + 1) * 0.22, 3.4, Color(0.93, 0.93, 0.93) if k % 2 == 0 else Color(0.8, 0.15, 0.12))
	b.collide(c, Vector3(4.2, 17, 4.2))
	b.cyl(c + Vector3(0, 17, 0), 2.1, 2.1, 0.4, Color(0.2, 0.2, 0.22))
	b.cyl(c + Vector3(0, 17.4, 0), 1.0, 1.0, 1.8, Color(1, 0.93, 0.6), false, 10, "light")
	b.cyl(c + Vector3(0, 19.2, 0), 1.4, 0.1, 1.2, Color(0.8, 0.15, 0.12))
