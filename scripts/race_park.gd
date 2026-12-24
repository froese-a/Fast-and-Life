class_name RacePark
extends City
## Karte "Nur Rennstrecke": statt der Stadt gibt es nur eine Boxengasse an der Start-Ziel-Geraden
## mit deiner Garage, der Turbo Garage und der Vegas Bank, dazu eine Tribüne. Es gibt keine Straßen, keinen
## Verkehr und keine Polizei. Alles, was sonst eine Straße sucht, bekommt hier die Boxengasse
## oder die Strecke.

const PIT := Rect2(-80, -210, 145, 45)             ## Boxengasse mit Garagen (x, z)
const PIT_FRONT := -187.0                          ## Tore der Boxen
const PIT_LANE := -177.0                           ## hier rollt man vor den Boxen entlang
const STAND := Rect2(-20, -133, 80, 14)            ## Tribüne auf der Innenseite
## Boxen: Name und Art wie in City.LANDMARKS
const BOXES := [
	["Deine Garage", "home", -36.0, Color(1.0, 0.8, 0.3)],
	["Turbo Garage (Tuning)", "garage", 12.0, Color(1.0, 0.45, 0.2)],
]

var track: Track


func _ready() -> void:
	_body = StaticBody3D.new()
	add_child(_body)
	# Punkte auf der Strecke statt Kreuzungen, damit niemand ins Leere greift
	for k in 24:
		_add_node(track.sample(track.length * k / 24.0).pos)
	_build_pit()


func _process(_delta: float) -> void:
	pass     # keine Ampeln


## Felsen und Kakteen bleiben hier weg
static func is_built(p: Vector2, margin := 0.0) -> bool:
	return PIT.grow(margin).has_point(p) or STAND.grow(margin).has_point(p)


func is_on_road(p: Vector3) -> bool:
	return PIT.has_point(Vector2(p.x, p.z))


## In der Boxengasse: Platz vor den Boxen, sonst die Strecke
func nearest_road_pose(p: Vector3) -> Dictionary:
	if PIT.has_point(Vector2(p.x, p.z)):
		var q := Vector3(clampf(p.x, PIT.position.x + 8.0, PIT.end.x - 8.0), 0, PIT_LANE)
		return {"pos": q, "dir": Vector3.RIGHT, "d": Vector3(p.x, 0, p.z).distance_to(q)}
	var t := track.sample(track.offset_of(p))
	t["d"] = Vector3(p.x, 0, p.z).distance_to(t.pos)
	return t


func random_road_point(rng: RandomNumberGenerator) -> Vector3:
	return track.sample(rng.randf() * track.length).pos


func random_curb_spot(_random: RandomNumberGenerator) -> Dictionary:
	return {}


# ---------------------------------------------------------------- Aufbau

func _build_pit() -> void:
	var sb := SiteBuilder.new()
	# Boden der Boxengasse: folgt außen dem Rand der Strecke
	var asphalt := Color(0.34, 0.34, 0.36)
	var o0 := track.length - 74.0
	var steps := 56
	var prev := []
	for k in steps + 1:
		var s := track.sample(o0 + k * 2.5)
		var left: Vector3 = Vector3.UP.cross(s.dir).normalized()
		var edge: Vector3 = s.pos + left * (Track.ROAD_WIDTH * 0.5 + Track.CURB_WIDTH)
		var cur := [Vector3(edge.x, 0.03, edge.z), Vector3(edge.x, 0.03, PIT.position.y)]
		if not prev.is_empty():
			sb._quad(sb._floor, prev[0], cur[0], cur[1], prev[1], Vector3.UP, asphalt)
		prev = cur
	# Linie zwischen Boxengasse und Stellplätzen
	sb.floor_rect(Rect2(PIT.position.x + 8, PIT_FRONT + 4.0, PIT.size.x - 16, 0.3), 0.045, Color(0.95, 0.95, 0.9))
	for b in BOXES:
		_build_box(sb, b[0], b[1], b[2], b[3], PIT_FRONT)
	_build_bank(sb, 48.0, PIT_FRONT)
	_build_stand(sb)
	sb.commit(self)


## Tribüne gegenüber der Boxengasse, bunte Sitzreihen
func _build_stand(sb: SiteBuilder, at := STAND) -> void:
	var rows := 6
	var cols := [Color(0.85, 0.2, 0.25), Color(0.92, 0.92, 0.94), Color(0.2, 0.4, 0.8)]
	var cx := at.get_center().x
	for r in rows:
		var z := at.position.y + 1.0 + r * 1.9
		var h := 0.8 + r * 0.8
		sb.box(Vector3(cx, 0, z), Vector3(at.size.x, h, 1.9), Color(0.62, 0.62, 0.65))
		for k in 10:
			sb.box(Vector3(at.position.x + 4.0 + k * 8.0, h, z + 0.3), Vector3(7.4, 0.45, 0.7), cols[(k + r / 2) % cols.size()])
	var depth := rows * 1.9
	var top := 0.8 + rows * 0.8
	sb.collide(Vector3(cx, 0, at.position.y + 0.05 + depth * 0.5), Vector3(at.size.x, top, depth))
	# Dach auf Stützen
	var back := at.position.y + depth + 0.4
	for k in 6:
		sb.box(Vector3(at.position.x + 2.0 + k * 15.2, 0, back), Vector3(0.4, 9.0, 0.4), Color(0.25, 0.26, 0.3), true)
	sb.box(Vector3(cx, 9.0, back - 5.0), Vector3(at.size.x + 2.0, 0.35, 11.5), Color(0.9, 0.9, 0.92))
	sb.box(Vector3(cx, 8.75, back - 10.7), Vector3(at.size.x + 2.0, 0.6, 0.2), Color(1.0, 0.25, 0.75), false, 0.0, "light")
