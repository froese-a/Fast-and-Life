class_name TaxiService
extends Node3D
## Taxizentrale „Lucky Cab": Taxi per Handy rufen, einsteigen, ans Ziel fahren lassen.
## Der Preis hängt an den gefahrenen Metern. Bezahlt wird beim Aussteigen.

const NAME := "Lucky Cab"
const COLOR := Color(1.0, 0.8, 0.15)
const BASE_FARE := 20
const PER_100M := 10
const MIN_TRIP := 60.0         ## kürzere Fahrten lohnen sich nicht
const MAX_WALK := 120.0        ## so nah muss eine Straße sein, damit ein Taxi kommt
const APPROACH_LEN := 130.0    ## so weit weg taucht das Taxi auf
const WAIT_TIME := 90.0
const LEAVE_TIME := 25.0

var main: Node3D
var cab: TaxiCab               ## das bestellte Taxi oder null
var dest := {}                 ## {name, pos}
var _wait := 0.0
var _snaps := {}               ## Ort -> Punkt im Straßennetz (Orte bewegen sich nicht)


static func fare(meters: float) -> int:
	return BASE_FARE + int(ceil(maxf(meters, 0.0) / 100.0)) * PER_100M


func _pos() -> Vector3:
	return main.avatar.global_position


func riding() -> bool:
	return cab != null and cab.state == TaxiCab.RIDE


## Warum gerade kein Taxi kommen kann (leer = es geht)
func refusal() -> String:
	if not Gfx.has_city:
		return "Auf dieser Karte fährt kein Taxi."
	if main.race.is_active() or main.in_event():
		return "Im Rennen kommt kein Taxi."
	if main.crime.wanted > 0:
		return "Die Polizei sucht dich. Da kommt kein Taxi."
	if main.interior != null:
		return "Geh erst nach draußen, dann kommt ein Taxi."
	if main.riding != null and not (main.riding is TaxiCab):
		return "Steig erst aus, dann kannst du ein Taxi rufen."
	var sn: Dictionary = main.nav._snap(_pos())
	if sqrt(sn.d) > MAX_WALK:
		return "Hier kommt kein Taxi hin. Geh näher an eine Straße."
	return ""


## Mögliche Ziele mit Entfernung und Preis: Navi-Ziel und eigenes Auto zuerst, dann nach Nähe
func destinations() -> Array:
	var nav: Navigation = main.nav
	var first: Array = []
	if nav.has_target:
		first.append({"name": "Navi-Ziel: " + (nav.target_name if nav.target_name != "" else "Punkt auf der Karte"), "pos": nav.target})
	if main.on_foot and main.car:
		first.append({"name": "Zu deinem Auto", "pos": main.car.global_position})
	var places: Array = []
	for m in main.markers:
		if m.get("kind", "") != "mission":
			places.append({"name": m.name, "pos": m.pos})
	for e in first:
		e["snap"] = nav._snap(e.pos)
	for e in places:
		if not _snaps.has(e.pos):
			_snaps[e.pos] = nav._snap(e.pos)
		e["snap"] = _snaps[e.pos]
	var all := first + places
	var dists := nav.road_distances(_pos(), all.map(func(e): return e.snap))
	for i in all.size():
		all[i]["dist"] = dists[i]
		all[i]["fare"] = fare(dists[i])
	var ok := func(e): return e.dist < INF and e.dist >= MIN_TRIP
	first = first.filter(ok)
	places = places.filter(ok)
	places.sort_custom(func(a, b): return a.dist < b.dist)
	# Von gleichnamigen Orten nur den nächsten zeigen
	var seen := {}
	for e in places:
		if not seen.has(e.name):
			seen[e.name] = true
			first.append(e)
	return first


## Straßenweg ohne das letzte Stück querfeldein zum Ziel
func _road_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var path: PackedVector3Array = main.nav.find_path(from, to)
	if path.size() > 2:
		path.remove_at(path.size() - 1)
	return path


static func _path_len(path: PackedVector3Array) -> float:
	var d := 0.0
	for k in range(1, path.size()):
		d += path[k].distance_to(path[k - 1])
	return d


## Taxi bestellen. Gibt true zurück, wenn eins kommt.
func call_taxi(d: Dictionary) -> bool:
	if cab != null and cab.state != TaxiCab.LEAVE:
		return false
	var no := refusal()
	if no == "" and main.save.money < int(d.fare):
		no = "Dafür reicht dein Geld nicht."
	var path := PackedVector3Array()
	if no == "":
		path = _approach_path()
		if path.size() < 2:
			no = "Hier kommt kein Taxi hin. Geh näher an eine Straße."
	if no != "":
		main.hud.show_toast(no, 3.0, Color(1, 0.45, 0.35))
		return false
	if cab != null:
		_remove_cab()
	dest = {"name": String(d.name).trim_prefix("Navi-Ziel: ").replace("Zu deinem Auto", "Dein Auto"), "pos": d.pos}
	cab = TaxiCab.new()
	cab.main = main
	cab.traffic = main.traffic
	cab.nav = main.nav
	add_child(cab)
	cab.arrived.connect(_on_arrived.bind(cab))
	cab.follow(path, false, true)
	_wait = 0.0
	main.hud.show_toast("Taxi bestellt. Es ist gleich bei dir.", 3.0, COLOR)
	return true


## Anfahrt: die letzten Meter eines Wegs aus der Umgebung. Am liebsten außerhalb des Bildes
## und so, dass das Taxi auf der Straßenseite des Spielers hält.
func _approach_path() -> PackedVector3Array:
	var nav: Navigation = main.nav
	var p := _pos()
	var sn := nav._snap(p)
	var stop := nav._point(sn.e, sn.s)
	var cam := get_viewport().get_camera_3d()
	var best := PackedVector3Array()
	var best_score := -INF
	var order := range(nav._nodes.size())
	order.sort_custom(func(a, b): return absf(nav._nodes[a].distance_to(stop) - 220.0) < absf(nav._nodes[b].distance_to(stop) - 220.0))
	for i in order.slice(0, 8):
		var path := _tail(_road_path(nav._nodes[i], stop), APPROACH_LEN)
		var n := path.size()
		if n < 2:
			continue
		var score := minf(_path_len(path), APPROACH_LEN) / APPROACH_LEN
		if cam == null or not cam.is_position_in_frustum(path[0] + Vector3.UP):
			score += 1.0
		var right := (path[n - 1] - path[n - 2]).cross(Vector3.UP)
		if right.dot(p - stop) > 0.0:
			score += 0.6
		if score > best_score:
			best_score = score
			best = path
	return best


static func _tail(path: PackedVector3Array, max_len: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rest := max_len
	for k in range(path.size() - 1, -1, -1):
		if out.is_empty():
			out.append(path[k])
			continue
		var last := out[out.size() - 1]
		var d := last.distance_to(path[k])
		if d < 0.01:
			continue
		if d >= rest:
			out.append(last.lerp(path[k], rest / d))
			break
		out.append(path[k])
		rest -= d
	out.reverse()
	return out


## Abbestellen (kostet nichts, solange man nicht eingestiegen ist)
func cancel() -> void:
	if cab == null or riding() or cab.state == TaxiCab.LEAVE:
		return
	main.hud.show_toast("Taxi abbestellt.", 2.0, COLOR)
	_send_away()


## Der Spieler ist eingestiegen: losfahren
func start_ride() -> void:
	var path := _road_path(cab.global_position, dest.pos)
	cab.set_state(TaxiCab.RIDE)
	cab.follow(path, true, true)
	main.hud.show_toast("Es geht los: %s" % dest.name, 2.5, COLOR)


## Knopf „Aussteigen" während der Fahrt: erst anhalten, dann wird bezahlt
func request_stop() -> void:
	if riding():
		cab.stopping = true


## Banner während der Fahrt: Ziel, Reststrecke und Taxameter
func update_banner(hud: Hud) -> void:
	var left_m := cab.left()
	var dist := "%d m" % (int(left_m / 10.0) * 10) if left_m < 1000.0 else ("%.1f km" % (left_m / 1000.0)).replace(".", ",")
	hud.set_banner("Taxi: " + String(dest.name), "Noch %s  ·  Taxameter %s  ·  bis zum Ziel %s" % [dist, SaveGame.fmt_money(fare(cab.s)), SaveGame.fmt_money(fare(cab.length))],
		COLOR, not cab.stopping and left_m > 40.0, "Sofort ankommen", "", "taxi")


func skip() -> void:
	if riding() and not cab.stopping and cab.left() > 40.0:
		cab.skip()
		main.cam.snap()


func _on_arrived(c: TaxiCab) -> void:
	if c != cab:
		return
	match cab.state:
		TaxiCab.APPROACH:
			_start_waiting()
		TaxiCab.RIDE:
			var early := cab.stopping
			var price := fare(cab.s)
			main.save.money -= price
			main.save.save_game()
			main.hud.set_money(main.save.money)
			main.hud.set_banner("")
			main.force_exit_boat()
			main.hud.show_toast(("Ausgestiegen. Taxi: -%s" if early else "Angekommen! Taxi: -%s") % SaveGame.fmt_money(price), 3.5, COLOR)
			_send_away()
		TaxiCab.LEAVE:
			_remove_cab()


func _start_waiting() -> void:
	cab.set_state(TaxiCab.WAIT)
	_wait = 0.0
	main.hud.show_toast("Dein Taxi ist da. Steig ein!", 3.5, COLOR)


## Leer weiterfahren und außer Sicht verschwinden
func _send_away() -> void:
	cab.set_state(TaxiCab.LEAVE)
	_wait = 0.0
	var nav: Navigation = main.nav
	var fwd := cab.global_basis.z
	var best := -1
	var best_score := -INF
	for i in nav._nodes.size():
		var v := nav._nodes[i] - cab.global_position
		v.y = 0.0
		if v.length() < 150.0 or v.length() > 400.0:
			continue
		var score := v.normalized().dot(fwd)
		if score > best_score:
			best_score = score
			best = i
	var path := _road_path(cab.global_position, nav._nodes[best]) if best >= 0 else PackedVector3Array()
	if path.size() < 2:
		_remove_cab()
		return
	cab.follow(path, true, false)


func _remove_cab() -> void:
	if cab:
		cab.queue_free()
	cab = null


func _process(delta: float) -> void:
	if cab == null:
		return
	var d := cab.global_position.distance_to(_pos())
	if main.crime.wanted > 0 and cab.state in [TaxiCab.APPROACH, TaxiCab.WAIT]:
		main.hud.show_toast("Die Polizei sucht dich. Das Taxi fährt weg.", 3.0, Color(1, 0.6, 0.35))
		_send_away()
		return
	match cab.state:
		TaxiCab.APPROACH:
			# Steht der Spieler im Weg, hält das Taxi einfach vor ihm
			if cab.speed < 0.3 and cab.s > 5.0 and d < 12.0:
				_start_waiting()
		TaxiCab.WAIT:
			_wait += delta
			if _wait > WAIT_TIME:
				main.hud.show_toast("Das Taxi hat zu lange gewartet und ist weg.", 3.0, Color(1, 0.6, 0.35))
				_send_away()
		TaxiCab.RIDE:
			# Der Spieler wurde anders aus dem Taxi geholt (z. B. neues Auto): leer weiterfahren
			if main.riding != cab:
				_send_away()
		TaxiCab.LEAVE:
			_wait += delta
			if d > 160.0 or _wait > LEAVE_TIME:
				_remove_cab()


## Das wartende Taxi, wenn man daneben steht
func near(p: Vector3) -> TaxiCab:
	if cab != null and cab.state == TaxiCab.WAIT and cab.global_position.distance_to(p) < cab.enter_radius:
		return cab
	return null


## Text für die Handy-App, solange ein Taxi bestellt ist
func status() -> String:
	if cab == null or cab.state == TaxiCab.LEAVE:
		return ""
	match cab.state:
		TaxiCab.APPROACH:
			return "Dein Taxi kommt.\nNoch %d m bis zu dir." % (int(cab.left() / 10.0) * 10)
		TaxiCab.WAIT:
			return "Dein Taxi ist da und wartet %d m von dir.\nGeh hin und steig ein." % int(cab.global_position.distance_to(_pos()))
	return "Du bist unterwegs.\nTaxameter: %s" % SaveGame.fmt_money(fare(cab.s))
