extends SceneTree
## Test für das Zurückfallen von den Vorderrädern (ohne Bildschirm):
##   godot --headless --fixed-fps 120 -s tests/nose_test.gd
## Prüft: Jedes Fahrzeug, das bei Tempo 90 nur auf den Vorderrädern fährt (Nase 30° nach unten), fällt
## mit Gas, Bremse, Lenken und ohne alles schnell wieder auf alle Räder
## und kippt geradeaus nicht um.

const LANE := 90.0
const MODES := ["gas", "bremse", "lenken", "nichts"]
const TILT := 30.0
const SPEED := 25.0
const LIMIT := 1.5          ## Sekunden bis alle Achsen wieder unten sind
const END := 480

var runs: Array[Dictionary] = []
var fails: Array[String] = []
var f := 0


func _initialize() -> void:
	SaveGame.disabled = true
	InputSetup.setup()
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	sb.add_child(cs)
	root.add_child(sb)
	for id in CarData.BIKES + CarData.ORDER:
		for mode in MODES:
			var c := Car.new()
			c.model_id = id
			c.is_player = false
			root.add_child(c)
			runs.append({"car": c, "mode": mode, "nose": 0})


func _place(c: Car, x: float) -> void:
	var b := Basis(Vector3.RIGHT, deg_to_rad(TILT))
	# Vorderräder knapp über dem Boden
	var low := 0.0
	for w in c.front_wheels:
		low = minf(low, (b * (w.position + Vector3.DOWN * (w.wheel_radius + 0.1))).y)
	c.global_transform = Transform3D(b, Vector3(x, 0.05 - low, 0))
	c.linear_velocity = Vector3(0, 0, SPEED)


func _physics_process(_d: float) -> bool:
	f += 1
	if f == 2:
		for i in runs.size():
			_place(runs[i].car, i * LANE)
	if f < 3:
		return false
	for r in runs:
		var c: Car = r.car
		c.ai_gas = 1.0 if r.mode in ["gas", "lenken"] else 0.0
		c.ai_brake = 1.0 if r.mode == "bremse" else 0.0
		c.ai_steer = 1.0 if r.mode == "lenken" else 0.0
		if c.global_basis.z.y < -0.15:
			r.nose += 1
	if f < END:
		return false
	var worst := 0.0
	for r in runs:
		var c: Car = r.car
		var s: float = r.nose / 120.0
		worst = maxf(worst, s)
		if s > LIMIT:
			fails.append("%s (%s): %.1f s auf den Vorderrädern" % [c.model_id, r.mode, s])
		# Beim Lenken nicht geprüft: hohe Autos kippen bei Tempo 90 in engen Kurven auch auf ebener Straße um
		if r.mode != "lenken" and c.global_basis.y.y < 0.8:
			fails.append("%s (%s): umgekippt" % [c.model_id, r.mode])
	print("%d Fahrten, längste auf den Vorderrädern %.1f s" % [runs.size(), worst])
	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	return true
