class_name Nitros
extends Node3D
## Nitro-Flaschen zum Einsammeln: verstreut auf den Straßen der Stadt und auf der Rennstrecke.
## Wer mit dem Auto oder Motorrad darüberfährt, hat eine Flasche mehr im Vorrat (höchstens MAX).
## Gezündet wird mit der Leertaste (siehe Car.use_nitro).

signal collected
signal full          ## Vorrat ist voll, die Flasche bleibt liegen

const MAX := 3                    ## so viele Flaschen passen in den Vorrat
const CITY_COUNT := 20            ## so viele liegen gleichzeitig in der Stadt
const CITY_COUNT_SMALL := 8       ## kleine Karte
const TRACK_COUNT := 6            ## feste Plätze auf der Rennstrecke
const CITY_RESPAWN := 40.0        ## Sekunden, bis woanders in der Stadt eine neue liegt
const TRACK_RESPAWN := 20.0       ## Sekunden, bis sie auf der Rennstrecke wieder da ist
const PICKUP_DIST := 2.8
const MIN_GAP := 70.0             ## Mindestabstand zwischen zwei Flaschen in der Stadt
const COLOR := Color(0.15, 0.6, 1.0)

var city: City
var track: Track
var player: Node3D
var count := 0                    ## Flaschen im Vorrat (vom Spiel gesetzt)
## Je Flasche {node, pos, track (bool), wait (Sekunden bis zum Wiederkommen, 0 = liegt da)}
var bottles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _spin := 0.0
var _last_pos := Vector3.INF
var _full_wait := 0.0
var _parts: Array = []            ## [Mesh, Material, Transform], von allen Flaschen geteilt


static func city_count() -> int:
	if not Gfx.has_city:
		return 0
	return CITY_COUNT_SMALL if Gfx.small_map else CITY_COUNT


static func track_count() -> int:
	return TRACK_COUNT if Gfx.has_track else 0


func setup(c: City, t: Track) -> void:
	city = c
	track = t
	_rng.randomize()
	_build_parts()
	for i in track_count():
		var s := track.sample(track.length * (i + 0.5) / TRACK_COUNT)
		var right: Vector3 = s.dir.cross(Vector3.UP).normalized()
		_add(s.pos + right * (3.0 if i % 2 == 0 else -3.0), true)
	for i in city_count():
		_add(_city_spot(), false)


func _add(pos: Vector3, on_track: bool) -> void:
	var n := _make_bottle()
	add_child(n)
	n.position = pos
	bottles.append({"node": n, "pos": pos, "track": on_track, "wait": 0.0})


## Freie Stelle auf einer Fahrspur, nicht zu nah an anderen Flaschen oder am Spieler
func _city_spot() -> Vector3:
	var b := city.bounds()
	var pos := Vector3.ZERO
	for attempt in 12:
		var p := Vector3(b.position.x + _rng.randf() * b.size.x, 0.0, b.position.y + _rng.randf() * b.size.y)
		pos = city.nearest_road_pose(p).pos
		if player != null and player.global_position.distance_to(pos) < MIN_GAP:
			continue
		if bottles.all(func(o): return o.wait > 0.0 or pos.distance_to(o.pos) > MIN_GAP):
			break
	return pos


func _process(delta: float) -> void:
	_spin += delta
	_full_wait -= delta
	var here := player.global_position if is_instance_valid(player) else Vector3.INF
	# Weg seit dem letzten Bild prüfen: bei hohem Tempo springt das Auto sonst über die Flasche
	var from := here if _last_pos.distance_to(here) > 30.0 or not _last_pos.is_finite() else _last_pos
	_last_pos = here
	for b in bottles:
		var n: Node3D = b.node
		if b.wait > 0.0:
			b.wait -= delta
			if b.wait <= 0.0:
				b.wait = 0.0
				if not b.track:
					b.pos = _city_spot()
				n.position = b.pos
				n.visible = true
			continue
		var body: Node3D = n.get_child(0)
		body.rotation.y = _spin * 1.8
		body.position.y = 1.0 + sin(_spin * 2.2 + b.pos.x) * 0.12
		if not (player is Car) or not here.is_finite():
			continue
		if Geometry3D.get_closest_point_to_segment(b.pos, from, here).distance_to(b.pos) > PICKUP_DIST:
			continue
		if count >= MAX:
			if _full_wait <= 0.0:
				_full_wait = 6.0
				full.emit()
			continue
		b.wait = TRACK_RESPAWN if b.track else CITY_RESPAWN
		n.visible = false
		collected.emit()


# ---------------------------------------------------------------- Aussehen

func _make_bottle() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	for k in _parts.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _parts[k][0]
		mi.material_override = _parts[k][1]
		mi.transform = _parts[k][2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 220.0
		# Der letzte Teil ist der Lichtfleck: er liegt fest auf der Straße
		(root if k == _parts.size() - 1 else body).add_child(mi)
	return root


func _build_parts() -> void:
	var blue := StandardMaterial3D.new()
	blue.albedo_color = COLOR
	blue.metallic = 0.5
	blue.roughness = 0.25
	blue.emission_enabled = true
	blue.emission = COLOR
	blue.emission_energy_multiplier = 0.7
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.96, 0.97, 1.0)
	white.emission_enabled = true
	white.emission = Color(0.7, 0.85, 1.0)
	white.emission_energy_multiplier = 0.5
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.75, 0.77, 0.8)
	steel.metallic = 0.8
	steel.roughness = 0.3
	# Flasche leicht schräg, damit man beim Drehen ihre Form erkennt
	var tilt := Transform3D(Basis(Vector3(0, 0, 1), 0.35), Vector3.ZERO)
	var tank := CapsuleMesh.new()
	tank.radius = 0.27
	tank.height = 1.15
	_parts.append([tank, blue, tilt])
	_parts.append([_cylinder(0.28, 0.28, 0.3), white, tilt * Transform3D(Basis(), Vector3(0, 0.02, 0))])
	_parts.append([_cylinder(0.09, 0.12, 0.2), steel, tilt * Transform3D(Basis(), Vector3(0, 0.64, 0))])
	_parts.append([_cylinder(0.16, 0.16, 0.06), steel, tilt * Transform3D(Basis(), Vector3(0, 0.76, 0))])
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_texture = Car._soft_puff()
	glow.albedo_color = Color(COLOR.r, COLOR.g, COLOR.b, 0.8)
	var spot := QuadMesh.new()
	spot.size = Vector2(3.6, 3.6)
	_parts.append([spot, glow, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.08, 0))])


func _cylinder(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 16
	m.rings = 1
	return m
