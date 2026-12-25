class_name Crime
extends Node3D
## Autodiebstahl, Polizei und Hehler.
## - Geparkte Autos in der Stadt lassen sich knacken (Minispiel).
## - Klauen geht auch mit Fahndung; in ein abgestelltes geklautes Auto steigt man ohne Knacken ein.
## - Teure Autos haben eine Alarmanlage, manchmal sieht ein Zeuge zu: Fahndung!
## - Fahndungsstufe 1 bis 5: mehr Streifenwagen, je länger die Flucht dauert, jede Stufe ein Wagen mehr.
## - Abhängen: eine Weile außer Reichweite bleiben. Erwischt: Auto weg, Strafe.
## - Beim Hehler (Schrottplatz) gibt es Geld für das geklaute Auto.
## Comic-haft: keine Gewalt gegen Personen.

signal message(text: String, col: Color)

const CURB_COUNT := 16          ## geparkte Autos am Straßenrand
const LOT_FILL := 0.6           ## so voll sind die Parkplätze (Anteil der Stellplätze)
const LOSE_DIST := 95.0
const BUST_DIST := 7.5

var main: Node3D           # Hauptszene (für Auto-Wechsel)
var city: City
var nav: Navigation

var parked: Array = []          # geparkte Autos (Car, eingefroren)
var cops: Array = []            # Streifenwagen
const MAX_STARS := 5
var wanted := 0                 # Fahndungsstufe 0..5
var stolen_car: Car             # aktuell gefahrenes geklautes Auto
var thefts := 0                 # so oft geklaut (Wiedereinsteigen zählt nicht)
var own_car: Car                # eigenes Auto, steht solange geparkt

## Polizeiaufmerksamkeit 0..1: bei 1 gibt es einen Stern mehr. Sinkt, wenn du eine Weile brav bist.
var attention := 0.0
var _calm_time := 0.0
var _ram_times := {}            # Auto -> Zeitpunkt, damit ein Unfall nur einmal zählt
const PED_ATTENTION := 0.35     ## Mensch angefahren: erst der dritte bringt einen Stern
const RAM_ATTENTION := 0.6      ## Auto angefahren: das zweite bringt einen Stern
const HARD_RAM_KMH := 70.0      ## ab diesem Tempo sofort ein Stern
const CALM_DELAY := 10.0
const CALM_RATE := 0.03         ## pro Sekunde

var _wanted_time := 0.0
var _out_of_sight := 0.0
var _seen := false
var busts := 0
const FENCE_MAX := 60000
var _bust_time := 0.0
var _siege_time := 0.0          # so lange steht ein Streifenwagen fest in deiner Nähe und du auch
const SIEGE_DIST := 35.0
const SIEGE_TIME := 8.0
var _route_timer := 0.0
var _cop_routes := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	# Parkplätze gut gefüllt: zufällige Stellplätze belegen
	var slots := city.parking_slots.duplicate()
	for k in range(slots.size() - 1, 0, -1):
		var j := _rng.randi_range(0, k)
		var tmp = slots[k]
		slots[k] = slots[j]
		slots[j] = tmp
	for k in roundi(slots.size() * LOT_FILL):
		_place_parked(slots[k].pos, slots[k].dir)
	for k in CURB_COUNT:
		_spawn_curb()


const PARKED_SHOW := 230.0      ## geparkte Autos weiter weg werden nicht gezeichnet
var _show_timer := 0.0


## Geparkte Autos weit weg ausblenden (weniger zu zeichnen auf dem Handy)
func _process(delta: float) -> void:
	_show_timer -= delta
	if _show_timer > 0.0 or main == null or main.avatar == null:
		return
	_show_timer = 0.25
	var p: Vector3 = main.avatar.global_position
	var simple_from := CarLod.distance(18.0, 35.0, 60.0)
	_clear_old_wrecks(p)
	for c in parked:
		if is_instance_valid(c):
			var d: float = c.global_position.distance_to(p)
			var show := d < PARKED_SHOW
			if c.visible != show:
				c.visible = show
			if show:
				c.set_simple(d > simple_from)


# ---------------------------------------------------------------- Geparkte Autos

const WRECK_KEEP_MS := 20000     ## so lange bleibt ein angefahrenes Auto mindestens liegen
const WRECK_FAR := 160.0         ## danach verschwindet es, sobald man so weit weg ist


## Ein Verkehrsauto wurde angefahren: daraus wird ein echtes Auto ohne Fahrer, das
## wegfliegt und danach herumsteht. Man kann es wie ein geparktes Auto knacken.
func add_wreck(model_id: String, paint: Color, xf: Transform3D, lin: Vector3, ang: Vector3) -> void:
	var c := Car.new()
	c.model_id = model_id
	c.is_player = false
	c.paint_override = paint
	add_child(c)
	c.global_transform = xf
	c.linear_velocity = lin
	c.angular_velocity = ang
	c.set_idle(true)
	c.brake = 6.0
	c.set_meta("bumped", Time.get_ticks_msec())
	c.set_meta("wreck", true)
	c.take_damage(clampf(lin.length() * 0.6, 3.0, 20.0))
	parked.append(c)


## Angefahrene Autos weit weg aufräumen; ein weggerammtes geparktes Auto wird ersetzt
func _clear_old_wrecks(p: Vector3) -> void:
	var now := Time.get_ticks_msec()
	for c in parked.duplicate():
		if not is_instance_valid(c) or not c.has_meta("bumped"):
			continue
		if now - int(c.get_meta("bumped")) < WRECK_KEEP_MS or c.global_position.distance_to(p) < WRECK_FAR:
			continue
		parked.erase(c)
		var was_parked: bool = not c.has_meta("wreck")
		c.queue_free()
		if was_parked:
			_spawn_parked()

## Ersatz für ein geklautes Auto: meist auf einen Parkplatz, sonst an den Straßenrand
func _spawn_parked() -> void:
	if not city.parking_slots.is_empty() and _rng.randf() < 0.8:
		for attempt in 12:
			var slot: Dictionary = city.parking_slots[_rng.randi() % city.parking_slots.size()]
			var free_slot := true
			for p in parked:
				if p.global_position.distance_to(slot.pos) < 2.5:
					free_slot = false
			if not free_slot:
				continue
			_place_parked(slot.pos, slot.dir)
			return
	_spawn_curb()


## Am Straßenrand zwischen zwei Kreuzungen
func _spawn_curb() -> void:
	for attempt in 20:
		var spot: Dictionary = city.random_curb_spot(_rng)
		if spot.is_empty():
			continue
		var pos: Vector3 = spot.pos
		var free := true
		for p in parked:
			if p.global_position.distance_to(pos) < 9.0:
				free = false
		if not free:
			continue
		_place_parked(pos, spot.dir)
		return


func _place_parked(pos: Vector3, dir: Vector3) -> void:
	var c := Car.new()
	c.model_id = CarData.random_parked(_rng)
	c.is_player = false
	c.freeze = true
	c.paint_override = Color.from_hsv(_rng.randf(), _rng.randf_range(0.3, 0.8), _rng.randf_range(0.3, 0.9))
	add_child(c)
	c.place_at(pos, dir)
	c.global_position.y = 0.0
	c.set_idle(true)
	parked.append(c)


## Geparktes Auto in der Nähe (nur wenn man fast steht)
func parked_near(p: Vector3) -> Car:
	for c in parked:
		if is_instance_valid(c) and c.global_position.distance_to(p) < 7.5:
			return c
	return null


static func car_value(id: String) -> int:
	# Wert für Diebstahl und Hehler: wie vor der Preiserhöhung (halber Neupreis)
	return int(CarData.get_model(id).price * 0.5)


## Schon einmal geklaut und nur abgestellt: steht offen, kein Knacken und kein Alarm
static func is_hot(c: Car) -> bool:
	return c.has_meta("hot")


## Diebstahl gelungen (oder zurück in ein schon geklautes Auto): in das Auto wechseln.
## Eine laufende Fahndung bleibt dabei mindestens so hoch, wie sie ist.
func steal(target: Car, alarm_triggered: bool) -> void:
	# Direkt aus einem geklauten Auto ins nächste: das alte bleibt stehen
	if stolen_car != null:
		main._abandon_stolen()
	var again := is_hot(target)
	target.set_meta("hot", true)
	# Sonst würde es nach dem Abstellen als altes Unfallauto weggeräumt
	target.remove_meta("bumped")
	parked.erase(target)
	target.visible = true
	target.set_simple(false)
	target.set_idle(false)
	own_car = main.car
	stolen_car = target
	main.switch_to_stolen(target)
	var m := CarData.get_model(target.model_id)
	var alarm: bool = not again and (alarm_triggered or m.rarity >= 2 or _rng.randf() < 0.35 * _police_factor())
	if alarm:
		set_wanted(maxi(wanted, 1))
	elif wanted == 0:
		route_to_fence()
	if not again:
		thefts += 1
		_spawn_parked()


## Navi zum Hehler starten (geklautes Auto, keine Fahndung)
func route_to_fence() -> void:
	if nav == null:
		return
	for b in city.buildings:
		if b.kind == "fence":
			var rc: Vector2 = b.rect.get_center()
			var rad: float = maxf(b.rect.size.x, b.rect.size.y) * 0.5 + 12.0
			nav.set_target(Vector3(rc.x, 0, rc.y), b.name, rad)
			message.emit("Route zu %s" % b.name, Color(0.5, 1, 0.55))
			return


## Beim Hehler abgeben: Geld je nach Wert und Schaden
func sell_to_fence() -> int:
	if stolen_car == null:
		return 0
	var value := car_value(stolen_car.model_id)
	var share := lerpf(0.4, 0.1, clampf(stolen_car.damage / 100.0, 0.0, 1.0))
	# Der Hehler hat nicht unbegrenzt Bargeld
	var pay := mini(int(round(value * share / 10.0) * 10), FENCE_MAX)
	main.restore_own_car(stolen_car.global_position)
	stolen_car = null
	return pay


# ---------------------------------------------------------------- Fahndung

## 1.0 ohne Upgrade, kleiner = die Polizei achtet weniger auf dich
func _police_factor() -> float:
	return Skills.police_factor(main.save)


func add_attention(amount: float) -> void:
	if main.in_event():      # gesperrte Straßen, die Polizei schaut nur zu
		return
	_calm_time = 0.0
	attention += amount * _police_factor()
	if attention >= 0.999:
		if wanted >= MAX_STARS:
			attention = 0.0
			return
		var rest := maxf(attention - 1.0, 0.0)
		set_wanted(wanted + 1)
		attention = rest


func on_ped_hit(_pos: Vector3, _kmh: float) -> void:
	add_attention(PED_ATTENTION)


func on_car_rammed(body: Node, kmh: float) -> void:
	# Im Rennen gehört Rempeln dazu
	if main.race.is_active():
		return
	var now := Time.get_ticks_msec()
	var id := body.get_instance_id()
	if now - int(_ram_times.get(id, -100000)) < 3000:
		return
	if _ram_times.size() > 40:
		_ram_times.clear()
	_ram_times[id] = now
	add_attention(1.0 if kmh >= HARD_RAM_KMH else RAM_ATTENTION)


func set_wanted(level: int) -> void:
	level = clampi(level, 0, MAX_STARS)
	if level == 0:
		attention = 0.0
	if level == wanted:
		return
	if level > 0 and wanted == 0:
		_wanted_time = 0.0
		_out_of_sight = 0.0
		_siege_time = 0.0
		_seen = false
	wanted = level
	if wanted == 0:
		for c in cops:
			if is_instance_valid(c):
				c.queue_free()
		cops.clear()
		_cop_routes.clear()
	else:
		while cops.size() < wanted:
			_spawn_cop()


func _spawn_cop() -> void:
	var player: Node3D = main.avatar
	# Startpunkt: Kreuzung in 120 bis 220 m Entfernung
	var best := Vector3.ZERO
	var found := false
	for attempt in 30:
		var n: Vector3 = city.nodes[_rng.randi() % city.nodes.size()]
		var d := n.distance_to(player.global_position)
		if d > 110.0 and d < 260.0:
			best = n
			found = true
			break
	if not found:
		var dirv := -player.global_basis.z
		best = main.nearest_road_pose(player.global_position + dirv * 150.0).pos
	var c := Car.new()
	c.model_id = "police"
	c.is_player = false
	c.roads = main
	c.siren_on = true
	add_child(c)
	c.set_driver(true, Color(0.07, 0.1, 0.24), 0)
	var to_player := (player.global_position - best)
	to_player.y = 0.0
	c.place_at(best, to_player.normalized())
	cops.append(c)


func _physics_process(delta: float) -> void:
	var player: Node3D = main.avatar
	if player == null:
		return
	_calm_time += delta
	if _calm_time > CALM_DELAY:
		attention = maxf(attention - CALM_RATE * delta, 0.0)
	if wanted <= 0:
		return
	_wanted_time += delta
	# Je länger die Flucht, desto höher die Stufe
	var level_by_time := 1 + int(_wanted_time * _police_factor() / 40.0)
	if level_by_time > wanted and wanted < MAX_STARS:
		set_wanted(mini(level_by_time, MAX_STARS))
	# Abhängen: kein Streifenwagen in der Nähe
	var nearest := INF
	for c in cops:
		if is_instance_valid(c):
			nearest = minf(nearest, c.global_position.distance_to(player.global_position))
	var boat_d := INF
	if main.boats != null:
		boat_d = main.boats.nearest_police(player.global_position)
		nearest = minf(nearest, boat_d)
	if nearest <= LOSE_DIST:
		_seen = true
	# Abhängen geht erst, wenn dich die Polizei einmal gesehen hat (oder nach 30 s)
	if nearest > LOSE_DIST and (_seen or _wanted_time > 30.0):
		_out_of_sight += delta
		if _out_of_sight > (6.0 + wanted * 3.0) * _police_factor():
			set_wanted(0)
			if stolen_car != null:
				route_to_fence()
			elif main.theft != null:
				main.theft.route_to_hangar()
			return
	else:
		_out_of_sight = 0.0
	# Erwischt: Streifenwagen direkt dran und du stehst fast
	_update_siege(player, delta)
	if (nearest < BUST_DIST or boat_d < 16.0 or _siege_time > SIEGE_TIME) and absf(player.speed_kmh) < 8.0:
		_bust_time += delta
		if _bust_time > 2.5:
			_busted()
			return
	else:
		_bust_time = maxf(_bust_time - delta, 0.0)
	_drive_cops(delta)


## Kommt kein Streifenwagen ganz heran (Mauer, Haus, geparkte Autos), holen dich die
## Polizisten zu Fuß, wenn du lange genug stehen bleibst. Nicht auf dem Wasser.
func _update_siege(player: Node3D, delta: float) -> void:
	var siege := false
	if absf(player.speed_kmh) < 8.0 and main.riding == null and Terrain.depth_at(player.global_position) < 1.0:
		for c in cops:
			if is_instance_valid(c) and absf(c.speed_kmh) < 5.0 and c.global_position.distance_to(player.global_position) < SIEGE_DIST:
				siege = true
	_siege_time = _siege_time + delta if siege else maxf(_siege_time - delta * 2.0, 0.0)


func busted_progress() -> float:
	return clampf(_bust_time / 2.5, 0.0, 1.0)


func _busted() -> void:
	if main.riding != null:
		main.force_exit_boat()
	var fine := 500 * wanted
	busts += 1
	Stats.add(main.save, "busts")
	Stats.add(main.save, "bust_fines", fine)
	_bust_time = 0.0
	set_wanted(0)
	var station := Vector3.ZERO
	for b in city.buildings:
		if b.kind == "police":
			var rc: Vector2 = b.rect.get_center()
			station = Vector3(rc.x, 0, rc.y)
	if stolen_car:
		main.restore_own_car(station)
		stolen_car = null
	else:
		var pose: Dictionary = city.nearest_road_pose(station)
		if main.on_foot:
			main.walker.global_position = pose.pos + Vector3(2, 0.4, 0)
		else:
			main.car.place_at(pose.pos, pose.dir)
	main.pay_fine("", fine, false)


## Streifenwagen an dein Auto anpassen: gegen ein schwaches Auto sind sie etwas langsamer
## und ziehen schlechter an als du. Starke Autos jagt die Polizei mit voller Leistung.
func _match_cops_to_player() -> void:
	var m := CarData.get_model("police")
	var top: float = m.top_kmh
	var accel: float = m.engine / m.mass
	# Nur während der Flucht: wer steht oder schleicht, wird normal schnell geholt
	if not main.on_foot and main.riding == null and main.car != null and absf(main.car.speed_kmh) > 30.0:
		var pc: Car = main.car
		var share := lerpf(0.85, 1.0, clampf((pc.top_speed_kmh - 160.0) / (top - 160.0), 0.0, 1.0))
		top = minf(top, pc.top_speed_kmh * share)
		accel = minf(accel, pc.engine_force_max / pc.mass * share)
	for c in cops:
		if is_instance_valid(c):
			c.top_speed_kmh = top
			c.engine_force_max = accel * c.mass


func _drive_cops(delta: float) -> void:
	var player: Node3D = main.avatar
	_route_timer -= delta
	var replan := _route_timer <= 0.0
	if replan:
		_route_timer = 0.6
		_match_cops_to_player()
	for c in cops:
		if not is_instance_valid(c):
			continue
		var cp: Vector3 = c.global_position
		var pp: Vector3 = player.global_position
		var d: float = cp.distance_to(pp)
		var target: Vector3 = pp + player.linear_velocity * 0.4
		if d > 35.0:
			if replan or not _cop_routes.has(c):
				_cop_routes[c] = nav.find_path(cp, pp)
			var route: PackedVector3Array = _cop_routes[c]
			# Nächsten Wegpunkt mindestens 12 m voraus wählen
			for p in route:
				if p.distance_to(cp) > 12.0:
					target = p
					break
		var to: Vector3 = c.to_local(target)
		var angle := atan2(to.x, to.z)
		c.ai_steer = clampf(angle * 2.2, -1.0, 1.0)
		var sharp := absf(angle) > 0.7
		var want_kmh := 70.0 if sharp else 160.0
		if d < 6.0:
			# Direkt dran: nicht schieben, sondern abbremsen und dich stellen
			want_kmh = maxf(absf(player.speed_kmh) - 8.0, 0.0)
		elif d < 20.0:
			want_kmh = maxf(absf(player.speed_kmh) + 8.0, 15.0)
		if to.z < 0.0 and d < 25.0:
			# Ziel hinter dem Streifenwagen: rückwärts drehen lassen
			c.ai_gas = 0.0
			c.ai_brake = 1.0
		elif want_kmh <= 0.0:
			c.ai_gas = 0.0
			c.ai_brake = 1.0
		elif c.speed_kmh < want_kmh:
			c.ai_gas = 1.0
			c.ai_brake = 0.0
		else:
			c.ai_gas = 0.0
			c.ai_brake = 0.6
		c.ai_handbrake = false
		# Steckt fest: neu auf die Straße setzen
		if absf(c.speed_kmh) < 3.0 and d > 30.0:
			var st: float = c.get_meta("stuck", 0.0) + delta
			c.set_meta("stuck", st)
			if st > 4.0:
				c.set_meta("stuck", 0.0)
				var pose: Dictionary = main.nearest_road_pose(cp)
				c.place_at(pose.pos, pose.dir)
		else:
			c.set_meta("stuck", 0.0)


## Was der Hehler gerade für das geklaute Auto zahlen würde (wie sell_to_fence)
func fence_offer() -> int:
	if stolen_car == null:
		return 0
	var share := lerpf(0.4, 0.1, clampf(stolen_car.damage / 100.0, 0.0, 1.0))
	return mini(int(round(car_value(stolen_car.model_id) * share / 10.0) * 10), FENCE_MAX)
