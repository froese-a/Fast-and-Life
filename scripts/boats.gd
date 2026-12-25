class_name Boats
extends Node3D
## Alle Boote auf den Seen und Flüssen: Leihboote zum Einsteigen, Ausflugsboote
## und Polizeiboote (die jagen dich, wenn du gesucht wirst und am Wasser bist).
## Kein Boot fährt durch ein anderes: Zusammenstöße rechnet BoatCrash.

## Zwei Boote (oder ein Boot und ein Wasserflugzeug) sind mit speed (m/s) zusammengestoßen
signal crashed(a: Boat, b: Node3D, speed: float)

var main: Node3D
var crime: Crime
var list: Array[Boat] = []
var _rng := RandomNumberGenerator.new()
var _check := 0.0
var _targets := {}       ## Boat -> Vector3 (Fahrziel)
var _retarget := {}      ## Boat -> Zeit bis neues Ziel
const MAX_EXTRA_POLICE := 3
const THINK := 6               ## so oft (in Schritten) entscheidet ein Boot ohne Spieler neu
var _step := 0
const FREE_JETSKIS := 2         ## so viele am Hafen darf jeder nehmen
const COLORS := [Color(0.85, 0.2, 0.2), Color(0.2, 0.45, 0.85), Color(0.95, 0.75, 0.15), Color(0.2, 0.65, 0.45), Color(0.9, 0.5, 0.15)]


func _ready() -> void:
	_rng.seed = 4242
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Leihboote: an jedem See und an jedem Fluss eins
	for l in Terrain.LAKES:
		var c: Vector2 = l[0]
		_spawn("rental", _water_spot(c + Vector2(l[1] * 0.45, 0)), _colour())
	for rv in Terrain.RIVERS:
		var pts: Array = rv[0]
		_spawn("rental", _water_spot(pts[pts.size() / 2]), _colour())
	# Freie Jetskis am Hafen (Missionen brauchen einen), auf der kleinen Karte im Stadtsee.
	# Die anderen gehören jemandem und lassen sich klauen (BoatTheft).
	if main != null and main.harbor != null:
		for s in main.harbor.jetski_spots.slice(0, FREE_JETSKIS):
			_spawn("jetski", s.pos, _colour()).rotation.y = s.yaw
		for s in main.harbor.boat_spots:
			_spawn("rental", s.pos, _colour()).rotation.y = s.yaw
	else:
		var jl: Array = Terrain.LAKES[1]
		var jc: Vector2 = jl[0]
		_spawn("jetski", _water_spot(jc + Vector2(-jl[1] * 0.5, 15.0)), _colour())
	# Ausflugsboote und Polizeiboote
	for k in (1 if Gfx.small_map else 6):
		var l: Array = Terrain.LAKES[1 if Gfx.small_map else k % Terrain.LAKES.size()]
		var c: Vector2 = l[0]
		var off := Vector2(_rng.randf_range(-0.5, 0.5) * l[1], _rng.randf_range(-0.5, 0.5) * l[2])
		_spawn("civil", _water_spot(c + off), _colour())
	for k in (1 if Gfx.small_map else 3):
		var l: Array = Terrain.LAKES[1 if Gfx.small_map else k]
		var c: Vector2 = l[0]
		_spawn("police", _water_spot(c - Vector2(l[1] * 0.3, 0)), Color.WHITE)


## Boot mit Besitzer hinzufügen (für BoatTheft und Hangar)
func add_boat(kind: String, pos: Vector3, col: Color, owner_state: String) -> Boat:
	var b := _spawn(kind, pos, col)
	b.owner_state = owner_state
	return b


func remove(b: Boat) -> void:
	list.erase(b)
	b.queue_free()


## Liegt an dieser Stelle schon ein Boot (zum Beispiel ein abgetriebenes)?
func occupied(p: Vector3) -> bool:
	return list.any(func(b: Boat) -> bool: return is_instance_valid(b) and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < 9.0)


func water_spot(p: Vector2) -> Vector3:
	return _water_spot(p)


func _colour() -> Color:
	return COLORS[_rng.randi() % COLORS.size()]


func _water_spot(p: Vector2) -> Vector3:
	## nächster tiefer Wasserpunkt um p
	for r in range(0, 200, 8):
		for a in 12:
			var q := p + Vector2(r, 0).rotated(a * TAU / 12.0)
			if Terrain.boat_depth(q.x, q.y) > 2.5:
				return Vector3(q.x, Terrain.WATER_Y, q.y)
	return Vector3(p.x, Terrain.WATER_Y, p.y)


func _spawn(kind: String, pos: Vector3, col: Color, extra := false) -> Boat:
	var b: Boat
	match kind:
		"jetski":
			b = Jetski.new()
		"speed", "yacht":
			b = PowerBoat.new()
		_:
			b = Boat.new()
	b.kind = kind
	b.color = col
	b.main = main
	add_child(b)
	b.global_position = pos
	b.rotation.y = _rng.randf() * TAU
	if kind == "police":
		b.set_meta("extra", extra)
	list.append(b)
	return b


## Nächstes Boot zum Einsteigen oder Knacken in der Nähe (oder null)
func rental_near(p: Vector3, r: float, locked := true) -> Boat:
	var best: Boat = null
	var bd := r
	for b in list:
		if is_instance_valid(b) and not b.kind in ["civil", "police"] and not b.is_player:
			if b.owner_state == "private" and not locked:
				continue
			# Abstand zur Bordwand, nicht zur Mitte (Yachten sind lang)
			var l := b.global_transform.affine_inverse() * p
			var d := Vector2(maxf(absf(l.x) - maxf(b.half_width - 1.1, 0.0), 0.0), maxf(absf(l.z) - maxf(b.bow - 3.0, 0.0), 0.0)).length()
			if d < bd:
				bd = d
				best = b
	return best


func nearest_police(p: Vector3) -> float:
	var best := INF
	for b in list:
		if is_instance_valid(b) and b.kind == "police":
			best = minf(best, b.global_position.distance_to(p))
	return best


## Tiefes Wasser in der Nähe von p suchen (leer = keins)
func find_water_near(p: Vector3, radius: float, min_dist := 0.0) -> Variant:
	var best: Variant = null
	var bd := radius
	var step := 12.0
	var n := int(radius / step)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var q: Vector2 = Vector2(p.x + ix * step, p.z + iz * step)
			var d: float = q.distance_to(Vector2(p.x, p.z))
			if d < bd and d >= min_dist and Terrain.depth(q.x, q.y) > 2.5:
				bd = d
				best = Vector3(q.x, Terrain.WATER_Y, q.y)
	return best


func _clear(from: Vector3, ang: float, dist: float) -> bool:
	var dir := Vector3(sin(ang), 0, cos(ang))
	for k in [8.0, 16.0, dist]:
		var q: Vector3 = from + dir * float(k)
		if Terrain.boat_depth(q.x, q.z) < 1.5:
			return false
	return true


## Fahrtrichtung zum Ziel, die nicht gegen das Ufer oder ein anderes Boot führt
func _steer_angle(b: Boat, want: float, skip: Node3D = null) -> float:
	var near := _near_boats(b, 30.0, skip)
	for off in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4]:
		if not _boat_ahead(b, near, want + off) and _clear(b.global_position, want + off, 26.0):
			return want + off
	return want + PI


## Liegt in dieser Richtung ein anderes Boot im Weg?
func _boat_ahead(b: Boat, near: Array[Boat], ang: float) -> bool:
	var dir := Vector3(sin(ang), 0, cos(ang))
	for o in near:
		var to := o.global_position - b.global_position
		var ahead := to.dot(dir)
		if ahead > 0.0 and absf(to.cross(dir).y) < b.half_width + maxf(o.half_width, o.bow * 0.7) + 1.5:
			return true
	return false


func _near_boats(b: Boat, dist: float, skip: Node3D = null) -> Array[Boat]:
	var out: Array[Boat] = []
	for o in list:
		if is_instance_valid(o) and o != b and o != skip and o.global_position.distance_squared_to(b.global_position) < dist * dist:
			out.append(o)
	return out


func _physics_process(delta: float) -> void:
	_check += delta
	if _check > 2.0:
		_check = 0.0
		_update_police()
	var player: Node3D = main.avatar if main != null else null
	BoatCrash.step(self)
	_step += 1
	for i in list.size():
		var b := list[i]
		if not is_instance_valid(b) or b.is_player or (_step + i) % THINK != 0:
			continue
		if b.kind in ["civil", "police"] and player != null:
			b.show_crew(b.global_position.distance_to(player.global_position) < Boat.CREW_DIST)
		match b.kind:
			"civil":
				_cruise(b, delta * THINK, 0.45)
			"police":
				if crime != null and crime.wanted > 0 and player != null and b.global_position.distance_to(player.global_position) < 300.0:
					_chase(b, player)
				else:
					b.siren_on = false
					_cruise(b, delta * THINK, 0.55)
			_:
				# Leihboote treiben aus
				b.ai_gas = 0.0
				b.ai_steer = 0.0


func _cruise(b: Boat, delta: float, gas: float) -> void:
	b.siren_on = false
	var t: Vector3 = _targets.get(b, Vector3.INF)
	var left: float = _retarget.get(b, 0.0) - delta
	_retarget[b] = left
	if t == Vector3.INF or left <= 0.0 or b.global_position.distance_to(t) < 20.0:
		for k in 12:
			var ang := _rng.randf() * TAU
			var d := _rng.randf_range(60.0, 180.0)
			var q := b.global_position + Vector3(sin(ang), 0, cos(ang)) * d
			if Terrain.depth(q.x, q.z) > 2.5 and _clear(b.global_position, ang, d):
				t = q
				break
		_targets[b] = t
		_retarget[b] = 25.0
	if t == Vector3.INF:
		b.ai_gas = 0.0
		b.ai_steer = 0.5
		return
	var to := t - b.global_position
	var want := atan2(to.x, to.z)
	var ang2 := _steer_angle(b, want)
	var diff := wrapf(ang2 - b.rotation.y, -PI, PI)
	b.ai_steer = clampf(diff * 2.0, -1.0, 1.0)
	b.ai_gas = gas * (0.5 if absf(diff) > 1.0 else 1.0)


func _chase(b: Boat, player: Node3D) -> void:
	b.siren_on = true
	var to := player.global_position - b.global_position
	to.y = 0.0
	var dist := to.length()
	var want := atan2(to.x, to.z)
	var ang := _steer_angle(b, want, main.riding)
	var diff := wrapf(ang - b.rotation.y, -PI, PI)
	b.ai_steer = clampf(diff * 2.5, -1.0, 1.0)
	if dist > 45.0:
		b.ai_gas = 1.0 if absf(diff) < 1.0 else 0.4
	elif dist > 14.0:
		b.ai_gas = 0.5
	else:
		b.ai_gas = -0.4 if b.speed > 3.0 else 0.0


## Bei Fahndung nahe am Wasser: Polizeiboote in der Nähe einsetzen, danach wieder abziehen
func _update_police() -> void:
	if main == null or crime == null:
		return
	var player: Node3D = main.avatar
	if player == null:
		return
	var extras := 0
	for b in list:
		if is_instance_valid(b) and b.kind == "police" and b.get_meta("extra", false):
			extras += 1
	if crime.wanted > 0:
		if nearest_police(player.global_position) > 220.0 and extras < MAX_EXTRA_POLICE:
			var w: Variant = find_water_near(player.global_position, 240.0, 70.0)
			if w != null:
				_spawn("police", w, Color.WHITE, true)
	elif extras > 0:
		for b in list.duplicate():
			if is_instance_valid(b) and b.kind == "police" and b.get_meta("extra", false) and b.global_position.distance_to(player.global_position) > 80.0:
				list.erase(b)
				b.queue_free()
