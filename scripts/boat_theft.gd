class_name BoatTheft
extends Node3D
## Fremde Boote: liegen am Hafen und auf den Seen, das Schloss muss man knacken (CrackUI).
## Danach zum eigenen Hangar bringen und dort behalten oder verkaufen.

const RESPAWN := 150.0         ## Sekunden, bis an einem leeren Liegeplatz wieder ein Boot liegt
const RESPAWN_DIST := 130.0    ## nur, wenn du nicht zuschaust
const LOST_DIST := 350.0       ## so weit weg gilt ein verlassenes geklautes Boot als verloren
const COLORS := [Color(0.75, 0.08, 0.1), Color(0.05, 0.2, 0.5), Color(0.05, 0.35, 0.32), Color(0.9, 0.55, 0.05), Color(0.1, 0.1, 0.13), Color(0.5, 0.1, 0.4)]

var main: Node3D
var hot: Boat                  ## das zuletzt geklaute Boot (noch nicht im Hangar)
var berths: Array = []         ## Liegeplätze: {kind, pos, yaw, boat, empty (Sekunden)}
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D) -> void:
	main = m
	_rng.randomize()
	if main.harbor != null:
		for b in Harbor.PRIVATE_BERTHS:
			_berth(b.kind, b.pos, b.yaw)
		for s in main.harbor.jetski_spots.slice(Boats.FREE_JETSKIS):
			_berth("jetski", s.pos, s.yaw)
	# Auf jedem anderen See ankert etwas in Ufernähe
	var kinds := ["yacht", "speed", "yacht", "speed", "jetski"]
	for k in range(1, Terrain.LAKES.size()):
		var l: Array = Terrain.LAKES[k]
		var c: Vector2 = l[0]
		_berth(kinds[k % kinds.size()], main.boats.water_spot(c + Vector2(0, -l[2] * 0.6)), PI / 2)
		_berth("speed" if k % 2 == 0 else "jetski", main.boats.water_spot(c + Vector2(l[1] * 0.1, l[2] * 0.55)), 0.4)
		_berth("jetski", main.boats.water_spot(c + Vector2(-l[1] * (0.35 if Gfx.small_map else 0.5), -8.0 if Gfx.small_map else 15.0)), 1.2)


func _berth(kind: String, pos: Vector3, yaw: float) -> void:
	var e := {"kind": kind, "pos": pos, "yaw": yaw, "boat": null, "empty": 0.0}
	berths.append(e)
	_fill(e)


func _fill(e: Dictionary) -> void:
	e.boat = main.boats.add_boat(e.kind, Vector3(e.pos.x, Terrain.WATER_Y, e.pos.z), COLORS[_rng.randi() % COLORS.size()], "private")
	e.boat.rotation.y = e.yaw
	e.empty = 0.0


## Schloss geknackt: das Boot gehört erst einmal dir. Liefert true, wenn der Alarm losgeht.
func steal(b: Boat, alarm: bool) -> bool:
	drop_hot()
	b.owner_state = "hot"
	hot = b
	for e in berths:
		if e.boat == b:
			e.boat = null
	return alarm or b.kind == "yacht" or _rng.randf() < 0.35 * Skills.police_factor(main.save)


## Navi übers Wasser zum eigenen Hangar starten: im geklauten oder eigenen Boot, ohne Fahndung.
## Auf der kleinen Karte gibt es keinen Hangar, also auch keine Route.
## Mit dem eigenen Boot bleibt ein Ziel, das man selbst gewählt hat, bestehen.
func route_to_hangar() -> void:
	var b := main.riding as Boat
	if b == null or main.hangar == null or main.crime.wanted > 0 or not (b.owner_state == "hot" or (b.owner_state == "mine" and not main.nav.has_target)):
		return
	main.nav.set_target(Hangar.DOCK, "Mein Hangar", Hangar.DOCK_R)
	main.crime.message.emit("Route zu deinem Hangar", Color(0.5, 1, 0.55))


## Geklautes Boot ist weg (verkauft, eingestellt, von der Polizei geholt oder zurückgelassen)
func drop_hot() -> void:
	if hot != null and is_instance_valid(hot):
		main.boats.remove(hot)
	hot = null


func _physics_process(delta: float) -> void:
	if main == null or main.avatar == null:
		return
	var p: Vector3 = main.avatar.global_position
	if hot != null and not hot.is_player and hot.global_position.distance_to(p) > LOST_DIST:
		drop_hot()
	for e in berths:
		if e.boat == null:
			e.empty += delta
			if e.empty > RESPAWN and p.distance_to(e.pos) > RESPAWN_DIST and not main.boats.occupied(e.pos):
				_fill(e)
