extends SceneTree
## Test für das Kippen in engen Kurven (ohne Bildschirm):
##   godot --headless --fixed-fps 120 -s tests/tip_test.gd
## Prüft: Bei Tempo 60 bis 180 mit halbem und vollem Lenkeinschlag, auch im Slalom, darf jedes Auto
## kippen, fällt aber nie um und steht nach der Kurve
## wieder auf allen Rädern. Hohe Autos legen sich dabei sichtbar auf zwei Räder.

const LANE := 400.0
const SPEEDS := [60.0, 90.0, 130.0, 180.0]
const STEER := ["halb", "voll", "slalom"]
const START := 90
const STRAIGHT := 600       ## ab hier geradeaus: alle Räder müssen wieder herunter
const END := 780
const MAX_TILT := 50.0      ## Grad, darüber gilt es als umgefallen
const MIN_LEAN := 15.0      ## Grad, so weit legen sich diese Autos mindestens
const TALL := ["mesa_canyon", "grizzly_brute", "grizzly_basalt", "grizzly_obsidian", "grizzly_goliath"]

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
	for id in CarData.ORDER:
		for kmh in SPEEDS:
			for steer in STEER:
				var c := Car.new()
				c.model_id = id
				c.is_player = false
				var n := runs.size()
				c.position = Vector3((n % 24) * LANE, 1.2, (n / 24) * LANE)
				c.collision_layer = 0
				root.add_child(c)
				runs.append({"car": c, "kmh": kmh, "steer": steer, "tilt": 0.0})


func _physics_process(_d: float) -> bool:
	f += 1
	if f < START:
		return false
	for r in runs:
		var c: Car = r.car
		if f == START:
			c.linear_velocity = Vector3(0, 0, r.kmh / 3.6)
		c.ai_gas = 1.0 if c.speed_kmh < r.kmh else 0.0
		match r.steer:
			"halb": c.ai_steer = 0.5
			"voll": c.ai_steer = 1.0
			"slalom": c.ai_steer = 1.0 if (f - START) % 180 < 90 else -1.0
		if f >= STRAIGHT:
			c.ai_steer = 0.0
			c.ai_gas = 0.0
		var tilt := rad_to_deg(Vector3.UP.angle_to(c.global_basis.y))
		r.tilt = maxf(r.tilt, tilt)
	if f < END:
		return false
	var lean := {}
	for r in runs:
		var id: String = r.car.model_id
		lean[id] = maxf(lean.get(id, 0.0), r.tilt)
		if r.tilt > MAX_TILT:
			fails.append("%s (%d km/h, %s): umgekippt" % [id, r.kmh, r.steer])
		elif rad_to_deg(Vector3.UP.angle_to(r.car.global_basis.y)) > 5.0:
			fails.append("%s (%d km/h, %s): fällt nach der Kurve nicht zurück" % [id, r.kmh, r.steer])
	for id in lean:
		print("%-18s höchstens %.0f°" % [id, lean[id]])
	for id in TALL:
		if lean[id] < MIN_LEAN:
			fails.append("%s: legt sich nicht mehr auf zwei Räder" % id)
	print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	return true
