class_name Race
extends Node
## Rundstrecken-Rennen gegen Bots: 3 Runden, 5 Gegner, Preisgeld nach Platz.
## Vor dem Start wählt man 1 bis 5 Sterne (siehe LEVELS): mehr Sterne = schnellere Bots,
## mehr Startgeld und mehr Preisgeld.
## Die Bots fahren verschiedene Automodelle, deren Seltenheit zu den Sternen passt:
## 1 gewöhnlich, 2 ungewöhnlich, 3 selten, 4 episch, 5 legendär.

signal finished(place: int, prize: int)

const LAPS := 3
const BOTS := 5
## Schwierigkeit nach Sternen (LEVELS[0] = 1 Stern).
## skill: wie schnell die Bots durch Kurven fahren, speed: Anteil der Höchstgeschwindigkeit,
## top: höchstens so schnell (km/h), damit man 2 Sterne auch mit gewöhnlichen Autos leicht gewinnt,
## tune: Tuning der Bots (wie in der Turbo Garage), prizes: Preisgeld für Platz 1 bis 6
const LEVELS := [
	{"name": "Anfänger", "info": "Gewöhnliche Autos", "fee": 50,
		"prizes": [1500, 750, 350, 150, 80, 40],
		"skill": [0.56, 0.64], "speed": [0.66, 0.73], "tune": {}},
	{"name": "Hobby", "info": "Ungewöhnliche Autos", "fee": 100,
		"prizes": [3000, 1500, 700, 300, 150, 80],
		"skill": [0.68, 0.74], "speed": [0.76, 0.83], "top": 148.0, "tune": {}},
	{"name": "Profi", "info": "Seltene Autos", "fee": 200,
		"prizes": [5000, 2500, 1200, 600, 300, 150],
		"skill": [0.86, 0.98], "speed": [0.9, 1.0], "tune": {}},
	{"name": "Elite", "info": "Epische Autos, getunt", "fee": 500,
		"prizes": [10000, 5000, 2400, 1200, 600, 300],
		"skill": [0.94, 1.0], "speed": [0.97, 1.0], "tune": {"power": 2, "speed": 1, "tires": "grip"}},
	{"name": "Legende", "info": "Legendäre Autos, getunt", "fee": 1000,
		"prizes": [20000, 10000, 5000, 2500, 1200, 600],
		"skill": [0.98, 1.04], "speed": [0.98, 1.0], "tune": {"power": 4, "speed": 3, "tires": "grip"}},
]
const DEFAULT_STARS := 3
const BOT_NAMES := ["Rico", "Mara", "Jax", "Lena", "Tyson"]
const BOT_COLORS := [Color(0.1, 0.4, 0.9), Color(0.1, 0.7, 0.3), Color(0.95, 0.45, 0.1), Color(0.6, 0.2, 0.8), Color(0.9, 0.9, 0.92)]

enum State { IDLE, COUNTDOWN, RUNNING, DONE }

var state := State.IDLE
var stars := DEFAULT_STARS   ## Schwierigkeit des laufenden oder letzten Rennens (1 bis 5)
var track: Track
## Nach einem Totalschaden bekommt der Spieler ein neues Auto: Es übernimmt mitten im Rennen
## Runde und Platz des alten.
var player: Car:
	set(car):
		player = car
		for r in racers:
			if r.bot == null:
				r.car = car
		if car and state == State.COUNTDOWN:
			car.controls_enabled = false
var hud: Hud
var world: Node3D
var gates: RaceGates         ## Checkpoints, gelten hier und im Online-Rennen (nur auf Karten mit Rennstrecke)

var racers: Array = []      # [{car, name, lap, offset, last_offset, done, finish_t, bot}]
var _t := 0.0
var _countdown_shown := 4
var _finish_order: Array = []


func _ready() -> void:
	if Gfx.has_track:
		gates = RaceGates.create(track)
		add_child(gates)


func is_active() -> bool:
	return state != State.IDLE


static func level(star_count: int) -> Dictionary:
	return LEVELS[clampi(star_count, 1, LEVELS.size()) - 1]


static func stars_text(star_count: int) -> String:
	return "%d %s" % [star_count, "Stern" if star_count == 1 else "Sterne"]


## Automodelle der Bots: alle Autos aus dem Autohaus mit der passenden Seltenheit, gemischt.
## Ohne Motorräder, ohne Monstertruck, ohne Rennwagen (nur im Autohaus) und ohne das Modell des Spielers. Gibt es weniger Modelle als Bots,
## kommt eins doppelt vor.
static func bot_models(star_count: int, player_model: String) -> Array:
	var pool := []
	for id in CarData.ORDER:
		if CarData.get_model(id).rarity == star_count - 1 and not CarData.is_bike(id) \
				and not CarData.is_monster(id) and not CarData.get_model(id).get("dealer_only", false) and id != player_model:
			pool.append(id)
	pool.shuffle()
	var out := []
	for k in BOTS:
		out.append(pool[k % pool.size()])
	return out


## Startet ein Rennen mit 1 bis 5 Sternen. Spieler steht auf Startplatz 4.
func start(star_count := DEFAULT_STARS) -> void:
	stars = clampi(star_count, 1, LEVELS.size())
	var lv := level(stars)
	racers.clear()
	_finish_order.clear()
	var player_slot := 3
	var bot_k := 0
	var models := bot_models(stars, player.model_id)
	for k in BOTS + 1:
		var s := grid_pose(track, k)
		var pos: Vector3 = s.pos
		var car: Car
		var name := "Du"
		var bot: RaceBot = null
		if k == player_slot:
			car = player
		else:
			car = Car.new()
			car.is_player = false
			car.model_id = models[bot_k]
			car.top_speed_scale = randf_range(lv.speed[0], lv.speed[1])
			if lv.has("top"):
				car.top_speed_scale = minf(car.top_speed_scale, lv.top / CarData.get_model(car.model_id).top_kmh)
			car.tune = lv.tune.duplicate()
			car.paint_override = BOT_COLORS[bot_k]
			car.roads = player.roads
			world.add_child(car)
			car.set_driver(true, BOT_COLORS[bot_k])
			bot = RaceBot.new()
			bot.car = car
			bot.track = track
			bot.skill = randf_range(lv.skill[0], lv.skill[1])
			bot.side_offset = s.side * 0.3
			name = BOT_NAMES[bot_k]
			bot_k += 1
		car.place_at(pos, s.dir)
		var off := track.offset_of(pos)
		racers.append({"car": car, "name": name, "lap": 0, "offset": off, "last": off,
			"done": false, "bot": bot, "progress": off - track.length})
		racers[-1].lap = 0
		if bot == null:
			gates.begin(racers[-1])
			gates.open(racers[-1])
	player.controls_enabled = false
	state = State.COUNTDOWN
	_t = 0.0
	_countdown_shown = 4


## Nach dem Zieleinlauf: Rennen ohne Wartezeit schließen
func close() -> void:
	_cleanup()


func abort() -> void:
	_cleanup()
	hud.show_toast("Rennen abgebrochen", 2.0)


func _cleanup() -> void:
	for r in racers:
		if r.car != player and is_instance_valid(r.car):
			r.car.queue_free()
	racers.clear()
	gates.close()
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
				# Auch nach dem Ziel weiterfahren, sonst stehen sie langsameren Fahrern im Weg
				if r.bot:
					r.bot.drive(racers, delta)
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
	# Der Spieler muss über jeden Checkpoint, die Bots bleiben ohnehin auf der Strecke
	var home: bool = count_laps(r, track, r.car.global_position) if r.bot else gates.advance(r, r.car.global_position)
	if not home:
		return
	r.done = true
	_finish_order.append(r)
	if r.car == player:
		_player_finished()


## Runden eines Fahrers mitzählen: r braucht lap, last und progress. true = im Ziel
static func count_laps(r: Dictionary, on: Track, pos: Vector3) -> bool:
	var off := on.offset_of(pos)
	var L := on.length
	if r.last > L * 0.85 and off < L * 0.15:
		r.lap += 1
	elif r.last < L * 0.15 and off > L * 0.85:
		r.lap -= 1
	r.last = off
	r.progress = r.lap * L + off
	# Ziel: nach LAPS Überquerungen der Ziellinie (die erste ist der Start)
	return r.lap >= LAPS + 1


## Startplatz k (0 = vorne) hinter der Linie: abwechselnd links und rechts
static func grid_pose(on: Track, k: int) -> Dictionary:
	var s := on.sample(on.length - 14.0 - k * 9.0)
	var right: Vector3 = s.dir.cross(Vector3.UP).normalized()
	var side := -3.5 if k % 2 == 0 else 3.5
	return {"pos": s.pos + right * side, "dir": s.dir, "side": side}


func _player_finished() -> void:
	var place := _finish_order.size()
	var prize: int = level(stars).prizes[place - 1]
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
	hud.set_race_text("RENNEN  ·  " + status_text())


## Sterne, Runde und Platz des Spielers
func status_text() -> String:
	var list := _sorted()
	var me := -1
	for k in list.size():
		if list[k].car == player:
			me = k
	var pl: Dictionary = list[me]
	var lap := clampi(pl.lap, 1, LAPS)
	return "%s  ·  Runde %d/%d  ·  Platz %d/%d\n%s" % [stars_text(stars), lap, LAPS, me + 1, list.size(), gates.status_text(pl)]


## Steuert ein Bot-Auto um die Strecke (Rennlinie = Straßenmitte mit Versatz).
class RaceBot extends RefCounted:
	const CORNER_STEP := 16.0      ## Abstand der Messpunkte voraus (m)
	const CORNER_ACC := 20.0       ## so viel Seitenkraft halten die Autos in Kurven aus (m/s²)
	const BRAKE_ACC := 9.0         ## so stark rechnen die Bots mit ihrer Bremse (m/s²)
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
			# Je schneller er aufholt, desto früher weicht er aus (Überrunden)
			var closing := maxf((car.linear_velocity - o.linear_velocity).dot(fwd), 0.0)
			if ahead > 0.0 and ahead < 14.0 + closing * 1.2:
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
		var target_kmh := clampf(minf((top - curv * 260.0) * skill, _corner_limit(off) * skill), 50.0, top)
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


	## Höchstes Tempo (km/h), mit dem die nächsten Kurven noch zu schaffen sind. Schaut so weit
	## voraus, dass auch sehr schnelle Autos rechtzeitig bremsen
	func _corner_limit(off: float) -> float:
		var best := INF
		var d := 0.0
		while d < 160.0:
			var bend := absf(track.sample(off + d).dir.signed_angle_to(track.sample(off + d + CORNER_STEP).dir, Vector3.UP))
			if bend > 0.01:
				var v2 := CORNER_ACC * CORNER_STEP / bend + 2.0 * BRAKE_ACC * d
				best = minf(best, v2)
			d += CORNER_STEP
		return sqrt(best) * 3.6
