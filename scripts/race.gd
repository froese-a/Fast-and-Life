class_name Race
extends Node
## Rundstrecken-Rennen gegen Bots: 3 Runden, 5 Gegner, Preisgeld nach Platz.
## Die Bots fahren dasselbe Automodell wie der Spieler, damit es fair bleibt.

signal finished(place: int, prize: int)

const LAPS := 3
const BOTS := 5
const ENTRY_FEE := 200
const PRIZES := [5000, 2500, 1200, 600, 300, 150]
const BOT_NAMES := ["Rico", "Mara", "Jax", "Lena", "Tyson"]
const BOT_COLORS := [Color(0.1, 0.4, 0.9), Color(0.1, 0.7, 0.3), Color(0.95, 0.45, 0.1), Color(0.6, 0.2, 0.8), Color(0.9, 0.9, 0.92)]

enum State { IDLE, COUNTDOWN, RUNNING, DONE }

var state := State.IDLE
var track: Track
var player: Car
var hud: Hud
var world: Node3D

var racers: Array = []      # [{car, name, lap, offset, last_offset, done, finish_t, bot}]
var _t := 0.0
var _countdown_shown := 4
var _finish_order: Array = []


func is_active() -> bool:
	return state != State.IDLE


## Startet ein Rennen. Spieler steht auf Startplatz 4.
func start() -> void:
	racers.clear()
	_finish_order.clear()
	var slots := []
	for k in BOTS + 1:
		var back := 14.0 + k * 9.0
		var side := -3.5 if k % 2 == 0 else 3.5
		slots.append([back, side])
	var player_slot := 3
	var bot_k := 0
	for k in slots.size():
		var s := track.sample(track.length - slots[k][0])
		var right: Vector3 = s.dir.cross(Vector3.UP).normalized()
		var pos: Vector3 = s.pos + right * slots[k][1]
		var car: Car
		var name := "Du"
		var bot: RaceBot = null
		if k == player_slot:
			car = player
		else:
			car = Car.new()
			car.is_player = false
			car.model_id = player.model_id
			car.top_speed_scale = randf_range(0.9, 1.0)
			car.paint_override = BOT_COLORS[bot_k]
			car.roads = player.roads
			world.add_child(car)
			car.set_driver(true, BOT_COLORS[bot_k])
			bot = RaceBot.new()
			bot.car = car
			bot.track = track
			bot.skill = randf_range(0.86, 0.98)
			bot.side_offset = slots[k][1] * 0.3
			name = BOT_NAMES[bot_k]
			bot_k += 1
		car.place_at(pos, s.dir)
		var off := track.offset_of(pos)
		racers.append({"car": car, "name": name, "lap": 0, "offset": off, "last": off,
			"done": false, "bot": bot, "progress": off - track.length})
		racers[-1].lap = 0
	player.controls_enabled = false
	state = State.COUNTDOWN
	_t = 0.0
	_countdown_shown = 4


func abort() -> void:
	_cleanup()
	hud.show_toast("Rennen abgebrochen", 2.0)


func _cleanup() -> void:
	for r in racers:
		if r.car != player and is_instance_valid(r.car):
			r.car.queue_free()
	racers.clear()
	player.controls_enabled = true
	state = State.IDLE
	hud.set_race_text("")


func _physics_process(delta: float) -> void:
	if state == State.IDLE:
		return
	_t += delta
	match state:
		State.COUNTDOWN:
			var left := 3 - int(_t)
			if left != _countdown_shown:
				_countdown_shown = left
				hud.show_toast(str(left) if left > 0 else "LOS!", 1.0)
			for r in racers:
				if r.bot:
					r.car.ai_brake = 1.0
					r.car.ai_gas = 0.0
			if _t >= 3.0:
				state = State.RUNNING
				player.controls_enabled = true
				_t = 0.0
		State.RUNNING, State.DONE:
			for r in racers:
				if r.bot and not r.done:
					r.bot.drive(racers, delta)
				elif r.bot and r.done:
					r.car.ai_gas = 0.0
					r.car.ai_brake = 0.4
					r.car.ai_steer = 0.0
				_track_progress(r)
			_update_hud()
			if state == State.DONE and _t > 5.0:
				_cleanup()
			# Spieler weit weg von der Strecke: Rennen abbrechen
			if state == State.RUNNING and track.distance_to_center(player.global_position) > 80.0:
				abort()


func _track_progress(r: Dictionary) -> void:
	if r.done:
		return
	var off := track.offset_of(r.car.global_position)
	var L := track.length
	if r.last > L * 0.85 and off < L * 0.15:
		r.lap += 1
	elif r.last < L * 0.15 and off > L * 0.85:
		r.lap -= 1
	r.last = off
	r.progress = r.lap * L + off
	# Ziel: nach LAPS Überquerungen der Ziellinie (die erste ist der Start)
	if r.lap >= LAPS + 1:
		r.done = true
		_finish_order.append(r)
		if r.car == player:
			_player_finished()


func _player_finished() -> void:
	var place := _finish_order.size()
	var prize: int = PRIZES[place - 1]
	state = State.DONE
	_t = 0.0
	hud.show_toast("Platz %d!  +%s" % [place, SaveGame.fmt_money(prize)], 4.0)
	finished.emit(place, prize)


func _sorted() -> Array:
	var list := racers.duplicate()
	list.sort_custom(func(a, b):
		if a.done != b.done:
			return a.done
		if a.done and b.done:
			return _finish_order.find(a) < _finish_order.find(b)
		return a.progress > b.progress)
	return list


func _update_hud() -> void:
	var list := _sorted()
	var me := -1
	for k in list.size():
		if list[k].car == player:
			me = k
	var pl: Dictionary = list[me]
	var lap := clampi(pl.lap, 1, LAPS)
	var t := "RENNEN  ·  Runde %d/%d  ·  Platz %d/%d" % [lap, LAPS, me + 1, list.size()]
	hud.set_race_text(t)


## Steuert ein Bot-Auto um die Strecke (Rennlinie = Straßenmitte mit Versatz).
class RaceBot extends RefCounted:
	var car: Car
	var track: Track
	var skill := 0.92          # 1.0 = sehr schnell
	var side_offset := 0.0
	var _wobble := 0.0

	func drive(all: Array, delta: float) -> void:
		var off := track.offset_of(car.global_position)
		var v := car.speed_kmh
		var look := 10.0 + absf(v) * 0.12
		var s := track.sample(off + look)
		var right: Vector3 = s.dir.cross(Vector3.UP).normalized()
		_wobble += delta
		var lateral := side_offset + sin(_wobble * 0.4) * 1.2
		# Anderen Autos direkt voraus seitlich ausweichen
		var fwd := car.global_basis.z
		for r in all:
			var o: Car = r.car
			if o == car:
				continue
			var rel := o.global_position - car.global_position
			var ahead := rel.dot(fwd)
			if ahead > 0.0 and ahead < 14.0:
				var side := rel.dot(right)
				if absf(side) < 2.5:
					lateral += -2.5 if side > 0.0 else 2.5
		var target: Vector3 = s.pos + right * clampf(lateral, -4.5, 4.5)
		var to := car.to_local(target)
		var angle := atan2(to.x, to.z)
		car.ai_steer = clampf(angle * 2.5, -1.0, 1.0)
		var a: Vector3 = track.sample(off + 10.0).dir
		var b: Vector3 = track.sample(off + 45.0).dir
		var curv := absf(a.signed_angle_to(b, Vector3.UP))
		var top := car.top_speed_kmh
		var target_kmh := clampf((top - curv * 260.0) * skill, 50.0, top)
		car.ai_handbrake = false
		if v < target_kmh:
			car.ai_gas = 1.0
			car.ai_brake = 0.0
		elif v > target_kmh + 8.0:
			car.ai_gas = 0.0
			car.ai_brake = 1.0
		else:
			car.ai_gas = 0.3
			car.ai_brake = 0.0
		# Steckt fest (z. B. nach einem Unfall): zurück auf die Strecke
		if absf(v) < 3.0:
			_stuck += delta
			if _stuck > 4.0:
				_stuck = 0.0
				var p := track.sample(off)
				car.place_at(p.pos, p.dir)
		else:
			_stuck = 0.0

	var _stuck := 0.0
