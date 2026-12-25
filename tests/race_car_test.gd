extends SceneTree
## Test für das legendäre Rennauto (ohne Bildschirm):
##   godot --headless --fixed-fps 60 -s tests/race_car_test.gd -- --karte=strecke
## Prüft: 3 Mio. und legendär, nur im Autohaus (nicht geparkt, nicht als Rennbot), lenkt schneller und
## enger als die anderen Hypercars, bricht dabei nicht aus und kippt nicht, fährt eine schnellere Runde.
const ID := "vortex_falcon"
const RIVAL := "halcyon_phantom"
const SPEEDS := [60.0, 120.0, 200.0]
const STEER_AT := 60          ## ab diesem Bild wird voll eingelenkt
const STEER_FOR := 180

class Road:
	extends RefCounted
	func is_on_road(_p: Vector3) -> bool:
		return true
	func nearest_road_pose(p: Vector3) -> Dictionary:
		return {"pos": p, "dir": Vector3(0, 0, 1)}

var main: Node3D
var fails: Array[String] = []
var f := 0
var cars := []
var laps := {}                ## Modell -> {car, bot, off, dist, t, time}


func _initialize() -> void:
	SaveGame.disabled = true
	var m := CarData.get_model(ID)
	_check(m.price == 3000000 and m.rarity == 4 and CarData.ORDER.has(ID), "Preis, Seltenheit oder Autohaus falsch")
	var rng := RandomNumberGenerator.new()
	for i in 5000:
		if CarData.random_parked(rng) == ID:
			_check(false, "steht geparkt herum")
			break
	for i in 50:
		if Race.bot_models(5, "pico").has(ID):
			_check(false, "fährt als Rennbot")
			break
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _car(id: String, roads: Object) -> Car:
	var c := Car.new()
	c.model_id = id
	c.is_player = false
	c.roads = roads
	main.add_child(c)
	return c


func _physics_process(delta: float) -> bool:
	f += 1
	if f == 5:
		_place()
	if f < 5:
		return false
	_corner(f - 5)
	return _lap(delta) and f > 5 + STEER_AT + STEER_FOR


## Große, leere Platte weit über der Karte für die Kurven, dazu beide Autos auf die Strecke
func _place() -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000, 1, 1000)
	cs.shape = bs
	sb.add_child(cs)
	main.add_child(sb)
	sb.position = Vector3(0, 499.5, 0)
	for id: String in [RIVAL, ID]:
		for v: float in SPEEDS:
			var c := _car(id, Road.new())
			c.position = Vector3(-1500.0 + cars.size() * 500.0, 500.6, 0)
			cars.append({"car": c, "id": id, "v": v, "yaw": [], "slip": 0.0, "up": 1.0, "speed": 0.0})
		# Beide fahren allein ihre Runde, ohne sich zu berühren
		var racer := _car(id, main)
		racer.collision_layer = 0
		racer.collision_mask &= ~2
		var bot := Race.RaceBot.new()
		bot.car = racer
		bot.track = main.track
		bot.skill = 1.0
		var s: Dictionary = main.track.sample(5.0)
		racer.place_at(s.pos, s.dir)
		laps[id] = {"car": racer, "bot": bot, "last": 5.0, "dist": 0.0, "t": 0.0, "time": 0.0}
	main.car.place_at(Vector3(0, 0, 0), Vector3(0, 0, 1))      # steht sonst auf der Strecke im Weg
	laps[ID].car.add_collision_exception_with(laps[RIVAL].car)


func _corner(k: int) -> void:
	if k > STEER_AT + STEER_FOR:
		return
	for e in cars:
		var c: Car = e.car
		if k == STEER_AT - 30:
			c.linear_velocity = Vector3(0, 0, e.v / 3.6)
		var flat := Vector3(c.linear_velocity.x, 0, c.linear_velocity.z)
		c.ai_gas = clampf((e.v - flat.length() * 3.6) * 0.3 + 0.3, 0.0, 1.0) if k > STEER_AT - 30 else 0.0
		if k < STEER_AT:
			continue
		c.ai_steer = 1.0
		e.yaw.append(c.angular_velocity.y)
		e.up = minf(e.up, c.global_basis.y.y)
		if k > STEER_AT + 60:
			e.slip = maxf(e.slip, absf(rad_to_deg(c.global_basis.z.signed_angle_to(flat, Vector3.UP))))
			e.speed += flat.length()
	if k < STEER_AT + STEER_FOR:
		return
	for e in cars:
		var tail: Array = e.yaw.slice(61)
		var turn: float = tail.reduce(func(a, b): return a + b, 0.0) / tail.size()
		e.radius = e.speed / tail.size() / turn
		e.quick = rad_to_deg(e.yaw[15])      # Drehung eine Viertelsekunde nach dem Einlenken (Grad/s)
		print("%s mit %d km/h: Kurvenradius %.0f m, nach 0,25 s dreht es %.0f°/s, Driftwinkel %.0f°" % [e.id, e.v, e.radius, e.quick, e.slip])
	for i in SPEEDS.size():
		var a: Dictionary = cars[i]
		var b: Dictionary = cars[i + SPEEDS.size()]
		_check(b.radius < a.radius * 0.95, "lenkt bei %d km/h nicht enger" % a.v)
		_check(b.quick > a.quick * 1.1, "lenkt bei %d km/h nicht schneller ein" % a.v)
		_check(b.slip < 20.0 and b.up > 0.95, "bricht aus oder kippt bei %d km/h" % a.v)
	_check(cars[5].radius < cars[2].radius * 0.7, "lenkt bei hohem Tempo nicht viel enger")
	for e in cars:
		e.car.queue_free()


## Eine Runde aus dem Stand, gefahren vom Rennbot. true = beide fertig
func _lap(delta: float) -> bool:
	var ready := true
	for id: String in laps:
		var l: Dictionary = laps[id]
		if l.time > 0.0:
			continue
		l.bot.drive([], delta)
		l.t += delta
		var off: float = main.track.offset_of(l.car.global_position)
		l.dist += wrapf(off - l.last, -main.track.length * 0.5, main.track.length * 0.5)
		l.last = off
		if l.dist >= main.track.length or l.t > 150.0:
			l.time = l.t
			l.car.freeze = true
			print("%s: Runde in %.2f s, Schaden %.0f" % [id, l.t, l.car.damage])
		else:
			ready = false
	if ready and f > 5 + STEER_AT + STEER_FOR:
		_check(laps[ID].time < laps[RIVAL].time, "Runde nicht schneller")
		print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
	return ready
