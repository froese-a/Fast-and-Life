extends SceneTree
## Test für die Spur auf Rampen (ohne Bildschirm):
##   godot --headless --fixed-fps 120 -s tests/ramp_line_test.gd
## Prüft: Jedes Motorrad fährt bei Tempo 100 bis 280 ohne Lenken gerade über eine große Rampe, auch
## am Rand angefahren, und dreht sich im Sprung nicht. Schräg angefahren dreht es sich höchstens gerade zur
## Rampe hin, nie weiter weg. Mit Lenken fährt es auf der
## Rampe weiter eine Kurve. Der Monstertruck dreht sich auch auf den schmalen Rampen des Stunt-Parks
## nicht, wenn er sie nur mit den Rädern einer Seite trifft.

const LANE := 60.0
const BIG := [14.0, 10.0, 4.5]      ## [Länge, Breite, Höhe]
const NARROW := [[7.0, 4.0, 1.4], [9.0, 5.0, 2.0], [16.0, 8.0, 4.2]]    ## wie im Stunt-Park
const TRUCK := "grizzly_titan"
const TRUCK_WAYS := [[0.0, 0.0, 0.0], [2.0, 0.0, 0.0], [-2.0, 0.0, 0.0], [0.0, 5.0, 0.0], [0.0, -10.0, 0.0]]
const SPEEDS := [100.0, 160.0, 220.0, 280.0]
const WAYS := [[0.0, 0.0, 0.0], [1.5, 0.0, 0.0], [0.0, 4.0, 0.0], [0.0, -10.0, 0.0], [0.0, 0.0, 1.0]]  ## [seitlich, schräg (Grad), Lenken]
const RAMP_Z := 60.0
const START := 60
const END := 900

var runs: Array[Dictionary] = []
var fails: Array[String] = []
var f := 0


func _initialize() -> void:
	SaveGame.disabled = true
	InputSetup.setup()
	var sb := StaticBody3D.new()
	var floor := CollisionShape3D.new()
	floor.shape = WorldBoundaryShape3D.new()
	sb.add_child(floor)
	for id in CarData.BIKES:
		for way in WAYS:
			for kmh in SPEEDS:
				_add(sb, id, kmh, way, BIG)
	for ramp in NARROW:
		for way in TRUCK_WAYS:
			for kmh in SPEEDS:
				_add(sb, TRUCK, kmh, way, ramp)
	root.add_child(sb)


func _add(sb: StaticBody3D, id: String, kmh: float, way: Array, ramp: Array) -> void:
	# Mit Nitro geht es höchstens etwas über das Spitzentempo hinaus
	var v := minf(kmh, CarData.get_model(id).top_kmh * 1.3)
	var x := runs.size() * LANE
	var pts := PackedVector3Array()
	for sx in [-0.5, 0.5]:
		pts.append(Vector3(x + sx * ramp[1], 0, RAMP_Z))
		pts.append(Vector3(x + sx * ramp[1], 0, RAMP_Z + ramp[0]))
		pts.append(Vector3(x + sx * ramp[1], ramp[2], RAMP_Z + ramp[0]))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	sb.add_child(cs)
	var c := Car.new()
	c.model_id = id
	c.is_player = false
	root.add_child(c)
	runs.append({"car": c, "x": x, "kmh": v, "way": way, "len": ramp[0], "turn": 0.0, "air": 0.0, "flew": false, "done": false})


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 2:
		for r in runs:
			var dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(r.way[1]))
			r.car.place_at(Vector3(r.x + r.way[0], 0, RAMP_Z) - dir * 25.0, dir)
			r["dir"] = dir
	if f < START:
		return false
	for r in runs:
		var c: Car = r.car
		if f == START:
			c.linear_velocity = r.dir * r.kmh / 3.6
		if r.done:
			continue
		c.ai_gas = 1.0
		var on_ramp: bool = c.position.z > RAMP_Z + 1.0 and c.position.z < RAMP_Z + r.len
		c.ai_steer = r.way[2] if on_ramp else 0.0
		var down: bool = (c.front_wheels + c.rear_wheels).any(func(w): return w.is_in_contact())
		# Richtung aus der Querachse, damit die Neigung nicht mitzählt
		var yaw := rad_to_deg(r.dir.signed_angle_to(c.global_basis.x.cross(Vector3.UP), Vector3.UP))
		if c.is_bike and r.way[1] != 0.0:
			# Schräg angefahren zieht die Rampe das Motorrad gerade: bis dorthin darf es sich drehen
			yaw -= clampf(yaw, minf(0.0, -r.way[1]), maxf(0.0, -r.way[1]))
		if c.position.z > RAMP_Z + r.len and not down:
			r.flew = true
			r.air = yaw if absf(yaw) > absf(r.air) else r.air
		elif r.flew:
			r.done = true
		elif absf(yaw) > absf(r.turn):
			r.turn = yaw
	if f < END:
		return false
	_check()
	return true


func _check() -> void:
	var worst := [0.0, 0.0]
	var truck := 0.0
	var least := 999.0
	for r in runs:
		var what := "%s (%d km/h, %s)" % [r.car.model_id, r.kmh, r.way]
		if not r.flew:
			fails.append(what + ": kein Sprung")
			continue
		if r.way[2] != 0.0:
			least = minf(least, r.air)
			if r.air < 3.0:
				fails.append(what + ": lenkt auf der Rampe nicht")
			continue
		if not r.car.is_bike:
			truck = maxf(truck, maxf(absf(r.turn), absf(r.air)))
		else:
			worst = [maxf(worst[0], absf(r.turn)), maxf(worst[1], absf(r.air))]
		if absf(r.turn) > 10.0 or absf(r.air) > (4.0 if r.car.is_bike else 12.0):
			fails.append("%s: dreht sich von selbst, Rampe %.0f°, Sprung %.0f°" % [what, r.turn, r.air])
	print("%d Sprünge. Ohne Lenken höchstens %.1f° auf der Rampe und %.1f° im Sprung, mit Lenken mindestens %.1f°" % [runs.size(), worst[0], worst[1], least])
	print("Monstertruck ohne Lenken höchstens %.1f° verdreht" % truck)
	print("FEHLER: ", "keine" if fails.is_empty() else "%d: %s" % [fails.size(), ", ".join(fails.slice(0, 12))])
