class_name Pedestrians
extends Node3D
## Fußgänger auf den Gehwegen der Stadt. Sie laufen die Straßen entlang, biegen an
## Kreuzungen ab und weichen aus, wenn ein Auto auf sie zukommt.
## Nur in der Nähe des Spielers unterwegs (spart Rechenzeit auf dem Handy).

const COUNT := 10            ## höchstens so viele, und das nur mitten in der Innenstadt
const MIN_COUNT := 2         ## am Stadtrand so wenige
const DENSE_RADIUS := 500.0  ## ab dieser Entfernung zur Innenstadt sind nur noch wenige unterwegs
const NEAR := 95.0           ## weiter weg: Fußgänger wird neu in der Nähe platziert
const ALWAYS_NEAR := 22.0    ## so nah läuft ein Fußgänger immer, auch hinter der Kamera
const WALK_OFFSET := 9.2     ## Abstand des Gehwegs von der Straßenmitte
const SHIRTS := [Color(0.85, 0.85, 0.82), Color(0.15, 0.2, 0.4), Color(0.6, 0.15, 0.15), Color(0.2, 0.4, 0.25),
	Color(0.95, 0.7, 0.2), Color(0.45, 0.3, 0.55), Color(0.3, 0.3, 0.32), Color(0.1, 0.5, 0.6)]
const PANTS := [Color(0.15, 0.15, 0.2), Color(0.25, 0.3, 0.45), Color(0.4, 0.35, 0.3), Color(0.1, 0.1, 0.1)]

var city: City
var player: Node3D
var main: Node
var people: Array = []       # {node, edge, s, side, dir, lat, pos, speed, flee, flee_dir, alert, down ...}
var hits := 0                ## angefahrene Fußgänger (für Aufgaben)

## Ein Fußgänger wurde angefahren (fliegt weg, bleibt kurz liegen, steht auf und rennt weg)
signal knocked(pos: Vector3, speed_kmh: float)

const DOWN_TIME := 3.5       ## so lange bleibt jemand liegen
const RUN_TIME := 5.0        ## danach rennt er weg und taucht woanders wieder auf
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9090
	for k in (COUNT if Gfx.has_city else 0):
		var n := PersonModel.build(SHIRTS[k % SHIRTS.size()], PANTS[k % PANTS.size()], Color(), k % 3)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		var p := {"node": n, "speed": _rng.randf_range(1.4, 1.9), "flee": 0.0, "flee_dir": Vector3.ZERO}
		people.append(p)
		_place(p, true)


## Wie belebt ist es hier? 1 = Innenstadt, 0.2 = Stadtrand
static func density(pos: Vector3) -> float:
	return clampf(1.0 - Vector2(pos.x, pos.z).distance_to(City.DOWNTOWN) / DENSE_RADIUS, 0.2, 1.0)


## So viele Fußgänger sind rund um diesen Ort unterwegs (Innenstadt mehr, außen weniger)
static func wanted_count(pos: Vector3) -> int:
	return clampi(roundi(COUNT * density(pos)), MIN_COUNT, COUNT)


## Setzt einen Fußgänger auf ein zufälliges Gehwegstück in der Nähe des Spielers
func _place(p: Dictionary, anywhere := false) -> void:
	var center := player.global_position if player else city.nodes[0]
	for t in 30:
		var ei := _rng.randi() % city.edges.size()
		var e: Dictionary = city.edges[ei]
		if e.kind != "street":
			continue
		var s := _rng.randf_range(4.0, e.len - 4.0)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := _walk_pos(ei, s, side, 0.0)
		var d := pos.distance_to(Vector3(center.x, pos.y, center.z))
		if d > NEAR - 10.0 or (not anywhere and d < 30.0):
			continue
		# Zur Innenstadt hin dichter, außen seltener
		if _rng.randf() > density(pos) and t < 25:
			continue
		p.edge = ei
		p.s = s
		p.side = side
		p.dir = -1.0 if _rng.randf() < 0.5 else 1.0
		p.lat = 0.0
		p.pos = pos
		p.flee = 0.0
		p.alert = _rng.randf() < 0.5     # nur jeder Zweite springt rechtzeitig zur Seite
		p.down = 0.0
		p.run = 0.0
		var nn: Node3D = p.node
		nn.rotation = Vector3(0, nn.rotation.y, 0)
		(p.node as Node3D).global_position = pos
		return
	(p.node as Node3D).visible = false


## Punkt auf dem Gehweg: Straße ei, Bogenlänge s, Seite, seitlich verschoben um lat
func _walk_pos(ei: int, s: float, side: float, lat: float) -> Vector3:
	var ps: Dictionary = city.pose_at(ei, s)
	return ps.pos + ps.right * (side * WALK_OFFSET + lat) + Vector3.UP * 0.03


func _process(delta: float) -> void:
	if city == null:
		return
	var center := player.global_position if player else Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	# Autos, vor denen man ausweichen muss: dein Auto und der Verkehr in der Nähe
	var threats := []
	if main and main.car and not main.on_foot:
		threats.append(main.car)
	var wanted := wanted_count(center)
	for k in people.size():
		var p: Dictionary = people[k]
		var n: Node3D = p.node
		# Am Stadtrand sind weniger Leute unterwegs: die überzähligen verschwinden außer Sicht
		if k >= wanted:
			if p.has("pos") and p.get("down", 0.0) <= 0.0 and p.get("run", 0.0) <= 0.0 \
					and (cam == null or not cam.is_position_in_frustum(p.pos + Vector3.UP)):
				p.erase("pos")
				n.visible = false
			if not p.has("pos"):
				continue
		if not p.has("pos"):
			if Engine.get_process_frames() % 15 == 0:
				_place(p, true)
			continue
		var pos: Vector3 = p.pos
		if Vector2(pos.x - center.x, pos.z - center.z).length() > NEAR:
			_place(p)
			continue
		n.visible = true
		# Angefahren: fliegt, liegt, rennt weg
		if p.get("down", 0.0) > 0.0 or p.get("run", 0.0) > 0.0:
			_update_knocked(p, delta)
			continue
		if main and main.car and not main.on_foot and main.riding == null and _hit_by(main.car, pos):
			_knock(p, main.car)
			continue
		# Außerhalb des Bildes (und nicht direkt neben dir) bleibt der Fußgänger stehen,
		# auch die Animation ruht. Spart Rechenzeit auf dem Handy.
		var near := Vector2(pos.x - center.x, pos.z - center.z).length() < ALWAYS_NEAR
		var seen := near or cam == null or cam.is_position_in_frustum(pos + Vector3.UP)
		var ap: AnimationPlayer = n.get_meta("anim", null)
		if ap and ap.active != seen:
			ap.active = seen
		if not seen:
			continue
		var speed: float = p.speed
		# Ausweichen: Auto kommt schnell näher
		if p.flee <= 0.0 and p.get("alert", true):
			for t in threats:
				var tv: Vector3 = t.linear_velocity
				var rel: Vector3 = pos - t.global_position
				rel.y = 0.0
				if rel.length() < 9.0 and tv.length() > 3.0 and tv.normalized().dot(rel.normalized()) > 0.5:
					p.flee = 1.4
					var sd := tv.cross(Vector3.UP).normalized()
					p.flee_dir = sd if sd.dot(rel) > 0.0 else -sd
		var e: Dictionary = city.edges[p.edge]
		var ps: Dictionary = city.pose_at(p.edge, p.s)
		var fwd: Vector3 = ps.dir * p.dir
		var move := fwd * speed
		if p.flee > 0.0:
			p.flee -= delta
			move = p.flee_dir * 5.5
			# seitliche Flucht als Verschiebung vom Gehweg merken
			p.lat += (p.flee_dir as Vector3).dot(ps.right) * 5.5 * delta
			p.s += (p.flee_dir as Vector3).dot(ps.dir) * 5.5 * delta
		else:
			p.s += speed * p.dir * delta
			p.lat = move_toward(p.lat, 0.0, delta * 1.5)
		# Ende des Gehwegs an der Kreuzung: um die Ecke auf die nächste Straße oder umdrehen
		if p.s < 0.0 or p.s > e.len:
			var at: int = e.a if p.s < 0.0 else e.b
			var opts := []
			for ei in city.node_edges[at]:
				if ei != p.edge and city.edges[ei].kind == "street":
					opts.append(ei)
			if opts.is_empty():
				p.dir = -p.dir
				p.s = clampf(p.s, 0.0, e.len)
			else:
				var next: int = opts[_rng.randi() % opts.size()]
				var ne: Dictionary = city.edges[next]
				var travel_side: float = p.side * p.dir    # rechts oder links in Gehrichtung bleibt
				p.edge = next
				p.s = 0.5 if ne.a == at else ne.len - 0.5
				p.dir = 1.0 if ne.a == at else -1.0
				p.side = travel_side * p.dir
		pos = _walk_pos(p.edge, clampf(p.s, 0.0, city.edges[p.edge].len), p.side, p.lat)
		p.pos = pos
		n.global_position = pos
		var look := move if move.length() > 0.1 else fwd
		n.rotation.y = lerp_angle(n.rotation.y, atan2(look.x, look.z), 1.0 - exp(-delta * 8.0))
		PersonModel.animate_speed(n, 5.5 if p.flee > 0.0 else speed)


# ---------------------------------------------------------------- Anfahren

## Steht der Fußgänger dort, wo das fahrende Auto gerade ist?
func _hit_by(car: Car, pos: Vector3) -> bool:
	if car.linear_velocity.length() < 3.5:      # unter etwa 12 km/h: nur anstupsen
		return false
	var local := car.global_transform.affine_inverse() * (pos + Vector3.UP * 0.9)
	return absf(local.x) < car._hw + 0.35 and absf(local.z) < car._hl + 0.35 and absf(local.y) < 2.0


func _knock(p: Dictionary, car: Car) -> void:
	var v: Vector3 = car.linear_velocity
	var spd := v.length()
	p.vel = v * 0.75 + Vector3.UP * (2.5 + spd * 0.22)
	p.spin = v.cross(Vector3.UP).normalized()
	p.ground = (p.pos as Vector3).y
	p.flying = true
	p.down = DOWN_TIME
	p.run = 0.0
	p.flee = 0.0
	hits += 1
	car.linear_velocity = v * 0.93
	knocked.emit(p.pos, spd * 3.6)


func _update_knocked(p: Dictionary, delta: float) -> void:
	var n: Node3D = p.node
	var pos: Vector3 = p.pos
	if p.get("flying", false):
		var vel: Vector3 = p.vel
		vel.y -= 18.0 * delta
		pos += vel * delta
		if (p.spin as Vector3).length() > 0.1:
			n.global_rotate(p.spin, -delta * 7.0)
		if pos.y <= p.ground and vel.y < 0.0:
			# Landung: flach auf dem Rücken liegen
			pos.y = p.ground
			p.flying = false
			var yaw := atan2(vel.x, vel.z)
			n.rotation = Vector3(-PI / 2.0, yaw, 0)
			PersonModel.animate_speed(n, 0.0)
		p.vel = vel
	elif p.down > 0.0:
		p.down -= delta
		if p.down <= 0.0:
			# Aufstehen und wegrennen
			n.rotation = Vector3(0, n.rotation.y + PI, 0)
			p.run = RUN_TIME
			var away := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
			p.run_dir = away
	else:
		p.run -= delta
		var dir: Vector3 = p.run_dir
		pos += dir * 5.0 * delta
		n.rotation.y = atan2(dir.x, dir.z)
		PersonModel.animate_speed(n, 5.0)
		if p.run <= 0.0:
			_place(p)
			return
	p.pos = pos
	n.global_position = pos
