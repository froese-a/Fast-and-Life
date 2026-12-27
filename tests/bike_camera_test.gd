extends SceneTree
## Test für Kamera und Spur der Motorräder im Stuntpark
##   godot --headless --fixed-fps 60 -s tests/bike_camera_test.gd -- --karte=stunt
## Prüft: Rollt ein Motorrad nach einem Sturz quer oder rückwärts weiter, bleibt die Kamera hinter der
## Fahrtrichtung und das Motorrad dreht sich wieder nach vorn. Schräg angefahrene Rampen ziehen es gerade.
## Beim Rückwärtsfahren mit der Bremse bleibt die Kamera hinter dem Motorrad.

const BIKES := ["b_phoenix", "b_blitz", "b_aether"]
const RAMP := Vector3(-90, 0, OnlineMap.LANE_Z0 + 4 * OnlineMap.LANE_GAP)    ## größte Rampe, Absprung in x-Richtung
const FREE := Vector3(-250, 0, OnlineMap.LANE_Z0 - OnlineMap.LANE_GAP * 0.5)  ## freie Spur zwischen den Bahnen

var main: Node3D
var car: Car
var frame := 0
var jobs: Array[Dictionary] = []
var job: Dictionary = {}
var t := 0.0
var cam_off := 0.0       ## größte Abweichung der Kamera von der Fahrtrichtung (Grad)
var jump := INF          ## Flugrichtung beim Absprung gegen die Rampe (Grad)
var fails: Array[String] = []


func _initialize() -> void:
	SaveGame.disabled = true
	for id in BIKES:
		for turn in [100.0, 180.0, -140.0]:
			jobs.append({"id": id, "spin": turn})
		for turn in [-25.0, -12.0, 12.0, 25.0]:
			jobs.append({"id": id, "ramp": turn})
		jobs.append({"id": id, "back": true})
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _off(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))


func _next() -> bool:
	Input.action_release("gas")
	Input.action_release("brake")
	if jobs.is_empty():
		print("FEHLER: ", "keine" if fails.is_empty() else "\n".join(fails))
		quit(0 if fails.is_empty() else 1)
		return true
	job = jobs.pop_front()
	main._spawn_car(job.id, Vector3.ZERO, Vector3.RIGHT)
	car = main.car
	car.controls_enabled = true
	t = 0.0
	cam_off = 0.0
	jump = INF
	if job.has("ramp"):
		var dir := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(job.ramp))
		car.place_at(RAMP - dir * 25.0, dir)
		car.linear_velocity = dir * 30.0
	else:
		car.place_at(FREE, Vector3.RIGHT)
	main.cam.snap_behind()
	return false


func _process(d: float) -> bool:
	frame += 1
	if frame < 20:
		return false
	if job.is_empty():
		return _next()
	t += d
	var v := car.linear_velocity
	var name := "%s %s" % [job.id, job]
	if job.has("ramp"):
		Input.action_press("gas")
		if not car._any_wheel_down() and car.global_position.y > 3.0:
			jump = absf(_off(v, Vector3.RIGHT))
		if jump == INF and t < 4.0:
			return false
		print("%s: springt %.0f° schräg ab" % [name, jump])
		_check(jump < 10.0, name + ": springt %.0f° schräg ab" % jump)
		return _next()
	if job.has("back"):
		Input.action_press("brake")
		if t < 3.0:
			return false
		var off := absf(_off(-main.cam.global_basis.z, car.global_basis.z))
		print("%s: %.0f km/h, Kamera %.0f° neben der Nase" % [name, car.speed_kmh, off])
		_check(car.speed_kmh < -3.0 and off < 15.0, name + ": Kamera beim Rückwärtsfahren")
		return _next()
	# Eine Sekunde ausfedern, dann wie nach einem Sturz verdreht weiterrollen
	if t < 1.0:
		return false
	if not job.has("go"):
		job["go"] = true
		car.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0 + deg_to_rad(job.spin)), car.global_position)
		car.linear_velocity = Vector3.RIGHT * 22.0
		return false
	cam_off = maxf(cam_off, absf(_off(-main.cam.global_basis.z, v)))
	if t < 3.0:
		return false
	var nose := absf(_off(car.global_basis.z, v))
	print("%s: Kamera höchstens %.0f° daneben, Nase am Ende %.0f°, %.0f km/h" % [name, cam_off, nose, car.speed_kmh])
	_check(cam_off < 60.0, name + ": Kamera %.0f° neben der Fahrtrichtung" % cam_off)
	_check(nose < 15.0 and car.speed_kmh > 15.0, name + ": rollt nicht wieder vorwärts (%.0f°, %.0f km/h)" % [nose, car.speed_kmh])
	return _next()
