extends SceneTree
## Test für Wheelies (ohne Bildschirm):
##   godot --headless --fixed-fps 120 -s tests/wheelie_test.gd
## Prüft: Jedes Motorrad hebt bei Vollgas das Vorderrad, überschlägt sich nicht (auch nicht mit Nitro)
## und kommt wieder herunter, mit wenig Gas bleibt es unten. Jedes Fahrzeug lenkt mit den
## Vorderrädern in der Luft so wie am Boden, und ohne Lenken fährt es geradeaus.

const LANE := 90.0
const START := 60           ## Schritte, bis alle Fahrzeuge ruhig stehen
const STEER_AT := 120       ## danach wird gelenkt
const STEER_END := 240
const END := 1080

var fails: Array[String] = []
var bikes: Array[Dictionary] = []    ## Vollgas geradeaus: {car, nitro, gas, up, top}
var turns: Array[Dictionary] = []    ## Kurve: {car, up (Nase oben), steer, yaw, air, tilt}
var lane := 0
var f := 0


func _initialize() -> void:
	SaveGame.disabled = true
	InputSetup.setup()
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	sb.add_child(cs)
	root.add_child(sb)
	for id in CarData.BIKES:
		for mode in ["gas", "nitro", "sanft"]:
			var c := _add(id)
			bikes.append({"car": c, "mode": mode, "up": 0, "top": 0.0})
	for id in CarData.BIKES + CarData.ORDER:
		for mode in [[true, 1.0], [false, 1.0], [true, -1.0], [true, 0.0]]:
			turns.append({"car": _add(id), "up": mode[0], "steer": mode[1], "yaw": 0.0, "air": 0, "tilt": 1.0})


func _add(id: String) -> Car:
	var c := Car.new()
	c.model_id = id
	c.is_player = false
	c.position = Vector3(lane * LANE, 1.2, 0)
	lane += 1
	root.add_child(c)
	return c


func _physics_process(d: float) -> bool:
	f += 1
	if f < START:
		return false
	for b in bikes:
		_drive_bike(b)
	if f <= STEER_END:
		for e in turns:
			_drive_turn(e, d)
	elif f == STEER_END + 1:
		_check_turns()
		for e in turns:
			e.car.queue_free()
	if f < END:
		return false
	_check_bikes()
	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	return true


func _drive_bike(b: Dictionary) -> void:
	var c: Car = b.car
	c.ai_gas = 0.4 if b.mode == "sanft" else 1.0
	if b.mode == "nitro" and f == START + 240:
		# Nitro zündet sonst nur beim Spieler
		c.is_player = true
		Input.action_press("gas", 1.0)
		if not c.use_nitro():
			fails.append("%s: Nitro zündet nicht" % c.model_id)
	if c._front_up():
		b.up += 1
	b.top = maxf(b.top, rad_to_deg(asin(clampf(c.global_basis.z.y, -1.0, 1.0))))


func _drive_turn(e: Dictionary, d: float) -> void:
	var c: Car = e.car
	if f == START:
		c.linear_velocity = Vector3(0, 0, 12)
	c.ai_gas = 0.2
	# Nase hochhalten, bei Autos genauso wie bei Motorrädern (dort hebt sie sonst nur eine Rampe an)
	if e.up:
		c._update_wheelie(d, c.mass * 8.0, 1.0, false)
	if f < STEER_AT:
		return
	c.ai_steer = e.steer
	e.yaw += c.angular_velocity.y * d
	e.tilt = minf(e.tilt, Vector3.UP.dot(c.global_basis.x.cross(Vector3.UP).cross(c.global_basis.x).normalized()))
	if c._front_up():
		e.air += 1


func _check_turns() -> void:
	var steps := STEER_END - STEER_AT
	for i in range(0, turns.size(), 4):
		var id: String = turns[i].car.model_id
		var left := rad_to_deg(turns[i].yaw)
		var ground := rad_to_deg(turns[i + 1].yaw)
		var right := rad_to_deg(turns[i + 2].yaw)
		var straight := rad_to_deg(turns[i + 3].yaw)
		print("%-18s Kurve im Wheelie: links %.0f°, rechts %.0f°, geradeaus %.1f°, am Boden links %.0f°" % [id, left, right, straight, ground])
		for k in [0, 2, 3]:
			if turns[i + k].air < steps * 0.9:
				fails.append("%s: Vorderräder nicht oben (%d von %d)" % [id, turns[i + k].air, steps])
			if turns[i + k].tilt < 0.8:
				fails.append("%s: kippt im Wheelie zur Seite" % id)
		if left < ground * 0.6 or -right < ground * 0.6 or left > ground * 1.5 or -right > ground * 1.5:
			fails.append("%s: lenkt im Wheelie anders als am Boden" % id)
		if absf(straight) > 2.0:
			fails.append("%s: fährt im Wheelie nicht geradeaus" % id)


func _check_bikes() -> void:
	for b in bikes:
		var c: Car = b.car
		var s: float = b.up / 120.0
		print("%-10s %-6s Wheelie %.1f s, höchstens %.0f°, am Ende %.0f km/h" % [c.model_id, b.mode, s, b.top, c.speed_kmh])
		if c.is_hover:
			if b.up > 0:
				fails.append("%s: Schwebe-Bike macht einen Wheelie" % c.model_id)
			continue
		if b.mode == "sanft":
			if b.up > 0:
				fails.append("%s: Wheelie schon mit wenig Gas" % c.model_id)
			continue
		if s < 1.0 or b.top < 8.0:
			fails.append("%s: kein Wheelie bei Vollgas" % c.model_id)
		if b.top > 45.0:
			fails.append("%s: überschlägt sich fast (%.0f°)" % [c.model_id, b.top])
		if c._front_up():
			fails.append("%s: Vorderrad kommt nicht wieder herunter" % c.model_id)
