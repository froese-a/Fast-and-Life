class_name Airport
extends Node3D
## Flughafen westlich der Rennstrecke: Landebahn (Ost-West), Rollweg, Vorfeld, Terminal, Tower,
## Hangars und zwei Hubschrauberplätze. Die Flugzeuge stellt AirFleet auf die Plätze in "spots".

const RUNWAY := Rect2(-785, -260, 500, 30)
const TAXI := Rect2(-785, -298, 515, 14)
const APRON := Rect2(-565, -402, 290, 104)
const TERMINAL := Vector3(-385, 0, -391)

## {kind, pos, yaw, color}
var spots := [
	{"kind": "jet", "pos": Vector3(-500, 0, -340), "yaw": 0.0, "color": Color(0.42, 0.46, 0.52)},
	{"kind": "jet", "pos": Vector3(-528, 0, -340), "yaw": 0.0, "color": Color(0.55, 0.12, 0.12)},
	{"kind": "bizjet", "pos": Vector3(-440, 0, -345), "yaw": 0.0, "color": Color(0.94, 0.95, 0.97)},
	{"kind": "bizjet", "pos": Vector3(-408, 0, -345), "yaw": 0.0, "color": Color(0.12, 0.2, 0.42)},
	{"kind": "heli", "pos": Vector3(-345, 0, -330), "yaw": 0.0, "color": Color(0.85, 0.15, 0.12)},
	{"kind": "heli", "pos": Vector3(-315, 0, -330), "yaw": 0.0, "color": Color(0.1, 0.35, 0.65)},
]


static func on_ground(p: Vector2) -> bool:
	return Gfx.has_airport and (RUNWAY.has_point(p) or TAXI.has_point(p) or APRON.has_point(p))


func _ready() -> void:
	var b := SiteBuilder.new()
	var asphalt := Color(0.2, 0.2, 0.22)
	var concrete := Color(0.47, 0.47, 0.48)
	var white := Color(0.95, 0.95, 0.95)
	var yellow := Color(0.95, 0.75, 0.1)
	b.floor_rect(APRON, 0.03, concrete)
	b.floor_rect(TAXI, 0.04, Color(0.3, 0.3, 0.32))
	for x in [-785.0, -545.0, -300.0]:
		b.floor_rect(Rect2(x, -286, 15, 28), 0.04, Color(0.3, 0.3, 0.32))
		b.floor_rect(Rect2(x + 7.2, -290, 0.6, 30), 0.08, yellow)
	b.floor_rect(Rect2(TAXI.position.x + 7, -291.3, TAXI.size.x - 22, 0.6), 0.08, yellow)
	b.floor_rect(RUNWAY, 0.05, asphalt)
	# Markierungen der Landebahn
	for z in [RUNWAY.position.y + 0.8, RUNWAY.end.y - 1.6]:
		b.floor_rect(Rect2(RUNWAY.position.x, z, RUNWAY.size.x, 0.8), 0.09, white)
	var x0 := RUNWAY.position.x + 60.0
	while x0 < RUNWAY.end.x - 60.0:
		b.floor_rect(Rect2(x0, -245.5, 14, 1.0), 0.09, white)
		x0 += 26.0
	for e in [RUNWAY.position.x + 6.0, RUNWAY.end.x - 26.0]:
		for k in 8:
			b.floor_rect(Rect2(e, -257.2 + k * 3.2, 20, 1.7), 0.09, white)
	b.label("09", Vector3(RUNWAY.position.x + 42, 0.12, -245), -PI / 2, 620, white, true)
	b.label("27", Vector3(RUNWAY.end.x - 42, 0.12, -245), PI / 2, 620, white, true)
	# Befeuerung: weiß an der Bahn, blau am Rollweg, grün und rot an den Enden
	var x1 := RUNWAY.position.x
	while x1 <= RUNWAY.end.x:
		for z in [RUNWAY.position.y - 1.2, RUNWAY.end.y + 1.2]:
			b.box(Vector3(x1, 0, z), Vector3(0.35, 0.3, 0.35), Color(1, 0.96, 0.8), false, 0.0, "light")
		b.box(Vector3(x1, 0, -299.0), Vector3(0.3, 0.3, 0.3), Color(0.25, 0.45, 1), false, 0.0, "light")
		x1 += 25.0
	for k in 10:
		b.box(Vector3(RUNWAY.position.x - 1.5, 0, -258.5 + k * 3), Vector3(0.35, 0.3, 0.35), Color(0.2, 1, 0.4), false, 0.0, "light")
		b.box(Vector3(RUNWAY.end.x + 1.5, 0, -258.5 + k * 3), Vector3(0.35, 0.3, 0.35), Color(1, 0.2, 0.15), false, 0.0, "light")
	# Standplätze
	for s in spots:
		var p: Vector3 = s.pos
		if s.kind == "heli":
			b.floor_ring(Vector2(p.x, p.z), 7.2, 8.0, 0.08, yellow)
			b.floor_ring(Vector2(p.x, p.z), 0.0, 7.2, 0.06, Color(0.36, 0.37, 0.4))
			for dx in [-2.2, 2.2]:
				b.floor_rect(Rect2(p.x + dx - 0.4, p.z - 3.2, 0.8, 6.4), 0.09, white)
			b.floor_rect(Rect2(p.x - 2.2, p.z - 0.4, 4.4, 0.8), 0.09, white)
		else:
			b.floor_rect(Rect2(p.x - 0.25, p.z - 8, 0.5, 58), 0.08, yellow)
			b.floor_rect(Rect2(p.x - 4, p.z - 8.4, 8, 0.5), 0.08, yellow)
	_terminal(b)
	_tower(b, Vector3(-452, 0, -388))
	b.hangar(Vector3(-498, 0, -384), 26, 28, 5.0, 4.5, Color(0.62, 0.66, 0.7), Color(0.4, 0.42, 0.45))
	b.hangar(Vector3(-532, 0, -384), 26, 28, 5.0, 4.5, Color(0.55, 0.6, 0.52), Color(0.38, 0.4, 0.38))
	_extras(b)
	b.commit(self)


func _terminal(b: SiteBuilder) -> void:
	var c := TERMINAL
	var white := Color(0.88, 0.89, 0.92)
	var glass := Color(0.25, 0.42, 0.55)
	b.box(c, Vector3(76, 9, 16), white, true)
	b.box(c + Vector3(0, 0.6, 0), Vector3(74, 3.2, 16.3), glass, false, 0.0, "glass")
	b.box(c + Vector3(0, 4.9, 0), Vector3(74, 3.0, 16.3), glass, false, 0.0, "glass")
	for k in 13:
		b.box(c + Vector3(-36 + k * 6, 0, 0), Vector3(0.5, 9, 16.7), white)
	# Dach mit Überstand, in der Mitte erhöht
	b.box(c + Vector3(0, 9, 1), Vector3(82, 0.8, 22), Color(0.96, 0.97, 1.0), true)
	b.box(c + Vector3(0, 9.8, 0), Vector3(34, 3.4, 13), white, true)
	b.box(c + Vector3(0, 10.4, 0), Vector3(33, 1.8, 13.3), glass, false, 0.0, "glass")
	b.box(c + Vector3(0, 13.2, 0), Vector3(38, 0.7, 17), Color(0.96, 0.97, 1.0))
	b.label("FLUGHAFEN LAS VEGAS", c + Vector3(0, 15.3, 7), 0.0, 170, Color(0.3, 0.75, 1))
	b.label("FLUGHAFEN LAS VEGAS", c + Vector3(0, 15.3, -7), PI, 170, Color(0.3, 0.75, 1))
	for dx in [-24.0, 0.0, 24.0]:
		b.box(c + Vector3(dx, 0, 8.3), Vector3(5, 3, 0.6), Color(0.12, 0.13, 0.16))
	# Fluggastbrücken zu den Privatjets
	for x in [-428.0, -396.0]:
		b.box(Vector3(x, 3.0, -371), Vector3(2.6, 2.6, 26), Color(0.8, 0.82, 0.85), true)
		b.box(Vector3(x, 3.7, -371), Vector3(2.8, 1.0, 24), glass, false, 0.0, "glass")
		b.box(Vector3(x, 0, -360), Vector3(1.0, 3.2, 1.0), Color(0.4, 0.42, 0.45), true)


func _tower(b: SiteBuilder, c: Vector3) -> void:
	b.box(c, Vector3(12, 5, 12), Color(0.75, 0.76, 0.8), true)
	b.cyl(c + Vector3(0, 5, 0), 2.8, 2.4, 19, Color(0.86, 0.87, 0.9), true)
	b.cyl(c + Vector3(0, 24, 0), 2.6, 5.0, 1.6, Color(0.7, 0.72, 0.76), true, 8)
	b.cyl(c + Vector3(0, 25.6, 0), 4.6, 5.4, 3.2, Color(0.22, 0.4, 0.5), false, 8, "glass")
	b.cyl(c + Vector3(0, 28.8, 0), 6.0, 5.6, 0.7, Color(0.92, 0.93, 0.96), true, 8)
	b.cyl(c + Vector3(0, 29.5, 0), 0.15, 0.08, 5.5, Color(0.8, 0.2, 0.2), false, 6)
	b.cyl(c + Vector3(0, 35, 0), 0.3, 0.3, 0.5, Color(1, 0.2, 0.1), false, 8, "light")


func _extras(b: SiteBuilder) -> void:
	# Windsack
	var w := Vector3(-560, 0, -275)
	b.cyl(w, 0.12, 0.1, 6.5, white_grey(), true, 6)
	for k in 5:
		b.beam(w + Vector3(0.1 + k * 0.7, 6.2 - k * 0.12, 0), w + Vector3(0.8 + k * 0.7, 6.1 - k * 0.12, 0), 0.9 - k * 0.12, Color(1, 0.4, 0.1) if k % 2 == 0 else Color(0.95, 0.95, 0.95))
	# Tankwagen
	var t := Vector3(-470, 0, -372)
	b.box(t + Vector3(0, 0.5, 2.8), Vector3(2.2, 2.0, 1.8), Color(0.95, 0.75, 0.1))
	b.box(t + Vector3(0, 1.4, 3.0), Vector3(2.0, 0.8, 1.6), Color(0.2, 0.3, 0.4), false, 0.0, "glass")
	b.box(t + Vector3(0, 0.8, -0.8), Vector3(2.2, 1.9, 5.2), Color(0.9, 0.9, 0.92))
	for z in [-2.6, -1.4, 2.6]:
		b.box(t + Vector3(0, 0, z), Vector3(2.3, 0.9, 0.9), Color(0.08, 0.08, 0.09))
	b.collide(t + Vector3(0, 0, 0.3), Vector3(2.3, 2.7, 7.0))
	# Gepäckwagen
	var g := Vector3(-372, 0, -372)
	for k in 4:
		var q := g + Vector3(-k * 3.2, 0, 0)
		b.box(q + Vector3(0, 0.4, 0), Vector3(2.6, 0.2, 1.5), Color(0.3, 0.32, 0.36))
		if k == 0:
			b.box(q + Vector3(0, 0.5, 0), Vector3(2.2, 0.8, 1.3), Color(0.2, 0.45, 0.8))
		else:
			for m in 3:
				b.box(q + Vector3(-0.8 + m * 0.8, 0.6, 0), Vector3(0.7, 0.5 + 0.2 * ((m + k) % 3), 1.1), [Color(0.6, 0.15, 0.15), Color(0.15, 0.25, 0.4), Color(0.35, 0.3, 0.2)][(m + k) % 3])
	# Flutlichtmasten am Vorfeld
	for x in [-562.0, -472.0, -280.0]:
		b.cyl(Vector3(x, 0, -396), 0.25, 0.15, 14, Color(0.6, 0.62, 0.65), true, 8)
		b.box(Vector3(x, 14, -396), Vector3(3.4, 0.7, 0.4), Color(1, 0.95, 0.8), false, 0.0, "light")


func white_grey() -> Color:
	return Color(0.85, 0.85, 0.87)
