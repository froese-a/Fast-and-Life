class_name OnlineRace
extends Node
## Rennen gegen andere Spieler auf der Online-Rennbahn. Wer an der Startlinie auf "Mitfahren" geht,
## setzt für alle eine Startzeit. Wer bis kurz davor zusagt, steht dann in der Startaufstellung.
## Jeder zählt die Runden aller Fahrer selbst mit; ins Ziel kommt man nach der eigenen Uhr, und die
## gemeldete Zielzeit entscheidet über den Platz.

enum State { IDLE, GRID, RUNNING, DONE }

const WAIT := 25.0               ## s vom ersten Fahrer bis zum Start
const GRID := 5.0                ## s vor dem Start stehen alle in der Aufstellung
const PRIZES := [2500, 1250, 600, 300, 200, 150, 100, 100]
const AFTER_FIRST := 90.0        ## s nach dem Sieger ist Schluss
const LONGEST := 600.0
const LOST := 80.0               ## m neben der Strecke: aufgegeben

var online: OnlinePlay
var main: Node3D
var state := State.IDLE
var start_ms := 0.0              ## Startzeit nach der Uhr des Servers, 0 = keins
var starter := -1
var drivers := {}                ## Platz -> {r: Startzeit, z: 0 = fährt, -1 = raus, sonst Zielzeit}
var _runs := {}                  ## Platz -> {lap, last, progress} der Fahrer in diesem Rennen
var _shown := 99
var _done_t := 0.0
var _place := 0


func is_racing() -> bool:
	return state != State.IDLE


func is_grid() -> bool:
	return state == State.GRID


func on_start(s: float, slot: int) -> void:
	start_ms = s
	starter = slot
	if s > online.now_ms() and slot != online.my_slot and main.start_menu == null:
		main.hud.show_toast("%s startet gleich ein Rennen" % online.player_name(slot), 3.0, Color(0.5, 1, 0.55))


func on_driver(slot: int, r: float, z: float) -> void:
	drivers[slot] = {"r": r, "z": z}


## Neu verbunden: Was hier läuft, meldet die Leitung gleich danach
func on_connected() -> void:
	start_ms = 0.0
	drivers.clear()


func on_left(slot: int) -> void:
	drivers.erase(slot)
	_runs.erase(slot)


func seconds_left() -> float:
	return (start_ms - online.now_ms()) / 1000.0


func in_race(slot: int) -> bool:
	return start_ms > 0.0 and drivers.has(slot) and drivers[slot].r == start_ms


func joined() -> bool:
	return in_race(online.my_slot)


func field() -> Array:
	var list := drivers.keys().filter(in_race)
	list.sort()
	return list


## Kann man gerade zusagen?
func is_open() -> bool:
	return online.state == "da" and seconds_left() > GRID + 0.5


## Fährt gerade ein Feld ohne einen selbst?
func is_busy() -> bool:
	return online.state == "da" and seconds_left() <= GRID + 0.5 and seconds_left() > -LONGEST \
		and field().any(func(s): return s != online.my_slot and drivers[s].z == 0.0)


# ---------------------------------------------------------------- Zusagen

## Banner an der Startlinie, und bei angesagtem Rennen auf der ganzen Bahn
func banner(at_line: bool) -> Dictionary:
	if not Gfx.has_track or online.state != "da" or is_racing():
		return {}
	if is_open():
		var n := field().size()
		return {"title": "Rennen in %d s" % ceili(seconds_left()), "sub": "%s  ·  3 Runden" % ("1 Fahrer" if n == 1 else "%d Fahrer" % n),
			"action": "" if joined() else "Mitfahren"}
	if not at_line:
		return {}
	if is_busy():
		return {"title": "Rennen läuft", "sub": "Warte, bis alle im Ziel sind", "action": ""}
	return {"title": "Rennen gegen andere Spieler", "sub": "3 Runden  ·  Start %d Sekunden nach dem ersten Fahrer" % int(WAIT), "action": "Mitfahren"}


func press() -> void:
	if is_racing() or joined() and is_open() or is_busy() or online.state != "da":
		return
	var s := start_ms
	if not is_open():
		s = floorf(online.now_ms() + WAIT * 1000.0)
		online.link.rennen(s)
	online.link.mitfahren(s)


func give_up(text := "Rennen aufgegeben") -> void:
	if joined() and drivers[online.my_slot].z == 0.0:
		drivers[online.my_slot].z = -1.0
		online.link.ziel(-1)
	_reset()
	main.hud.show_toast(text, 2.5)


# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	if state != State.IDLE and not joined():
		give_up("Verbindung verloren, das Rennen ist für dich vorbei")
	if online.my_slot < 0 or start_ms <= 0.0:
		return
	var left := seconds_left()
	match state:
		State.IDLE:
			if left <= GRID and left > 0.0 and joined() and drivers[online.my_slot].z == 0.0:
				_line_up()
		State.GRID:
			main.car.controls_enabled = false
			var n := ceili(left)
			if n != _shown and n <= 3:
				_shown = n
				main.hud.show_toast(str(n) if n > 0 else "LOS!", 1.0)
			main.hud.set_race_text("RENNEN  ·  %d Fahrer" % field().size())
			if left <= 0.0:
				state = State.RUNNING
				main.car.controls_enabled = not main.ui_blocked()
				for s in field():
					_runs[s] = _new_run(s)
				main.race.gates.begin(_runs[online.my_slot])
				main.race.gates.open(_runs[online.my_slot])
		State.RUNNING, State.DONE:
			_run(delta, -left)


func _new_run(slot: int) -> Dictionary:
	var off: float = main.track.offset_of(_pos(slot))
	return {"lap": 0, "last": off, "progress": off - main.track.length}


func _pos(slot: int) -> Vector3:
	if slot == online.my_slot:
		return main.car.global_position
	return online.remotes[slot].global_position if online.remotes.has(slot) else Vector3.ZERO


func _line_up() -> void:
	if main.ui_blocked() or main.interior != null:
		give_up("Rennen verpasst: Du warst noch in einem Menü")
		return
	if main.on_foot:
		main._enter_own_car()
	state = State.GRID
	_shown = 99
	_place = 0
	_runs.clear()
	var pose := Race.grid_pose(main.track, field().find(online.my_slot))
	main.car.place_at(pose.pos, pose.dir)
	main.car.controls_enabled = false
	main.cam.snap_behind()
	main.hud.set_banner("")


func _run(delta: float, t: float) -> void:
	for s in _runs.keys():
		if not in_race(s) or drivers[s].z != 0.0:
			continue
		if s != online.my_slot:
			Race.count_laps(_runs[s], main.track, _pos(s))
		elif main.race.gates.advance(_runs[s], _pos(s)) and state == State.RUNNING:
			drivers[s].z = floorf(online.now_ms())
			online.link.ziel(drivers[s].z)
			state = State.DONE
			_done_t = 0.0
	if state == State.RUNNING:
		main.hud.set_race_text("RENNEN  ·  " + status_text())
		var first := field().map(func(s): return drivers[s].z).filter(func(z): return z > 0.0)
		var late: bool = not first.is_empty() and online.now_ms() - first.min() > AFTER_FIRST * 1000.0
		if late or t > LONGEST:
			give_up("Die Zeit ist um, das Rennen ist vorbei")
		elif main.track.distance_to_center(main.car.global_position) > LOST:
			give_up("Zu weit weg von der Strecke, Rennen aufgegeben")
		return
	# Im Ziel: kurz warten, falls jemand knapp vorher da war und die Meldung noch unterwegs ist
	_done_t += delta
	if _place == 0 and _done_t > 1.5:
		_place = place_of(online.my_slot)
		var n := _runs.size()
		var prize: int = PRIZES[_place - 1] if n > 1 else 0
		main.hud.show_toast("Platz %d von %d!  +%s" % [_place, n, SaveGame.fmt_money(prize)] if n > 1 else "Im Ziel! Preisgeld gibt es ab zwei Fahrern", 5.0)
		if prize > 0:
			main._on_race_finished(_place, prize)
	main.hud.set_race_text("Im Ziel" + ("  ·  Platz %d" % _place if _place > 0 else ""))
	if _done_t > 7.0:
		_reset()


func _reset() -> void:
	state = State.IDLE
	main.race.gates.close()
	_runs.clear()
	main.hud.set_race_text("")
	if not main.ui_blocked():
		main.car.controls_enabled = true


## Platz im laufenden Rennen: erst die im Ziel nach Zeit, dann nach Strecke
func place_of(slot: int) -> int:
	var mine := _rank(slot)
	var place := 1
	for s in _runs:
		if s != slot and in_race(s) and _rank(s) > mine:
			place += 1
	return place


func _rank(slot: int) -> float:
	var z: float = drivers[slot].z if drivers.has(slot) else -1.0
	if z > 0.0:
		return 1e9 - (z - start_ms)
	return -1e9 if z < 0.0 else float(_runs[slot].progress)


func status_text() -> String:
	var me := online.my_slot
	if not _runs.has(me):
		return ""
	return "Runde %d/%d  ·  Platz %d/%d\n%s" % [clampi(_runs[me].lap, 1, Race.LAPS), Race.LAPS, place_of(me), _runs.size(), main.race.gates.status_text(_runs[me])]
