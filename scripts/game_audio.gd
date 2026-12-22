class_name GameAudio
extends Node
## Alle Geräusche und die Musik. Schaut jedes Bild nach, was der Spieler gerade fährt, und stellt
## die passenden Klänge ein. Das übrige Spiel muss davon nichts wissen (Ausnahme: explosion()).
##
## - Eigener Motor: drei Aufnahmen je Motor werden nach Drehzahl überblendet (siehe EngineSound).
## - Andere Fahrzeuge: die nächsten paar bekommen eine Stimme im Raum, dazu Sirenen und der Polizei-Heli.
## - Musik: ruhige Stücke im Wechsel, bei Rennen und Fahndung ein schnelles.

const FX := "res://assets/audio/fx/%s.wav"
const MUSIC := "res://assets/audio/music/%s.mp3"
const CALM: Array[String] = ["neon_boulevard", "jackpot", "wuestenmond"]
const ACTION := "vollgas"
const BUS_MUSIC := &"Musik"
const BUS_FX := &"Effekte"
const SILENT := -80.0
const MUSIC_DB := -5.5           ## Musik liegt unter den Motoren
const FADE := 1.2                ## Sekunden zum Ausblenden der Musik
const CALM_DELAY := 5.0          ## so lange nach Rennen oder Flucht läuft die schnelle Musik weiter
const VOICES := 5                ## so viele andere Fahrzeuge hört man gleichzeitig
const HEAR := 65.0               ## bis zu dieser Entfernung (m)
const SIRENS := 2
const SIREN_HEAR := 220.0

var main: Node3D
var _world: Node                 ## hält an, wenn das Spiel angehalten ist (die Musik nicht)

# Eigenes Fahrzeug
var engine_kind := ""
var engine_rpm := 0.0
var _engine: Array[AudioStreamPlayer] = []
var _engine_gain := 0.0
var _load := 0.0
var _car: Car
var _gear := 1
var _pop_ready := false
var _ride: AudioStreamPlayer
var _ride_sound := ""
var _loops := {}                 ## Name -> AudioStreamPlayer (Reifen, Wind, Schotter, Hupe)
var _shot: AudioStreamPlayer     ## Auspuff: Fehlzündung, Knall, Turbo
var _hit: AudioStreamPlayer
var _boom: AudioStreamPlayer3D
var _hit_pause := 0.0

# Andere Fahrzeuge: [{"player", "node", "sound"}]
var _voices: Array = []
var _sirens: Array = []
var _heli: AudioStreamPlayer3D
var _pick_t := 0.0

# Musik
var song := ""
var _music: AudioStreamPlayer
var _web: WebMusic               ## im Browser statt _music
var _music_gain := 0.0
var _next_calm := 0
var _calm_t := 0.0
var _action := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in [BUS_MUSIC, BUS_FX]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	apply_volume()
	_world = Node.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	for k in 3:
		_engine.append(_player(_world, BUS_FX))
	_ride = _player(_world, BUS_FX)
	_shot = _player(_world, BUS_FX)
	_hit = _player(_world, BUS_FX)
	for n in ["skid", "wind", "gravel", "horn"]:
		var p := _player(_world, BUS_FX)
		p.stream = load(FX % n)
		_loops[n] = p
	for k in VOICES:
		_voices.append({"player": _player3d(HEAR, 7.0), "node": null, "sound": ""})
	for k in SIRENS:
		var s := _player3d(SIREN_HEAR, 16.0)
		s.stream = load(FX % "siren")
		_sirens.append({"player": s, "node": null})
	_heli = _player3d(300.0, 22.0)
	_heli.stream = load(FX % "heli")
	_boom = _player3d(500.0, 40.0)
	_boom.stream = load(FX % "explosion")
	_music = _player(self, BUS_MUSIC)
	if OS.has_feature("web"):
		_web = WebMusic.new()


func _player(parent: Node, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = SILENT
	parent.add_child(p)
	return p


func _player3d(hear: float, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = BUS_FX
	p.max_distance = hear
	p.unit_size = unit
	p.attenuation_filter_db = 0.0
	_world.add_child(p)
	return p


## Lautstärken aus den Einstellungen übernehmen
static func apply_volume() -> void:
	for e in [[BUS_MUSIC, GameSettings.music_volume], [BUS_FX, GameSettings.fx_volume]]:
		var i := AudioServer.get_bus_index(e[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(e[1] * e[1], 0.0001)))
			AudioServer.set_bus_mute(i, e[1] <= 0.0)


func explosion(pos: Vector3) -> void:
	_boom.global_position = pos
	_boom.volume_db = 4.0
	_boom.play()


func _process(delta: float) -> void:
	_update_music(delta)
	if get_tree().paused:
		return
	_update_own_engine(delta)
	_update_ride()
	_update_road(delta)
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = 0.3
		_pick_voices()
	_update_voices(delta)


## Schleife an- oder ausschalten und Lautstärke setzen (db unter -50 heißt aus)
static func _set_loop(p: Node, db: float, pitch := 1.0) -> void:
	if db < -50.0:
		if p.playing:
			p.stop()
		return
	p.volume_db = db
	p.pitch_scale = clampf(pitch, 0.2, 3.0)
	if not p.playing:
		p.play()


# ---------------------------------------------------------------- Eigenes Auto

func _update_own_engine(delta: float) -> void:
	var car: Car = main.car
	if car != _car:
		_car = car
		engine_kind = ""
		if car and not car.damaged.is_connected(_on_damaged):
			car.damaged.connect(_on_damaged)
	var on: bool = car != null and not main.on_foot and main.riding == null and car.visible \
		and not (car.fuel_enabled and car.fuel <= 0.0)
	_engine_gain = move_toward(_engine_gain, 1.0 if on else 0.0, delta * 4.0)
	if _engine_gain <= 0.0:
		for p in _engine:
			_set_loop(p, SILENT)
		return
	if car == null:
		return
	var kind := EngineSound.kind_for(car.model_id)
	if kind != engine_kind:
		engine_kind = kind
		engine_rpm = EngineSound.PROFILES[kind].idle
		_gear = car.gear
		for k in 3:
			_engine[k].stop()
			_engine[k].stream = EngineSound.stream(kind, EngineSound.TAGS[k])
	var prof := EngineSound.profile(kind)
	var gas := car.engine_load
	# Drehzahl: beim Anfahren schleift die Kupplung, durchdrehende Räder drehen höher
	var frac := clampf((car.rpm - 900.0) / 6100.0, 0.0, 1.0)
	if car.gear <= 1:
		frac = maxf(frac, 0.32 * gas)
	frac = minf(frac + 0.18 * gas * car.skid_level(), 1.0)
	var goal := EngineSound.to_rpm(kind, frac)
	engine_rpm = lerpf(engine_rpm, goal, 1.0 - exp(-delta * (9.0 if goal > engine_rpm else 6.0)))
	_exhaust(prof, car, gas, delta)
	_load = lerpf(_load, gas, 1.0 - exp(-delta * 10.0))
	# Kleine Unruhe, damit der Leerlauf nicht wie eine Schleife klingt
	var t := Time.get_ticks_msec() / 1000.0
	var rpm := engine_rpm * (1.0 + 0.006 * sin(t * 7.3) + 0.005 * sin(t * 11.9))
	var span := clampf((rpm - prof.idle) / (prof.red - prof.idle), 0.0, 1.0)
	var db: float = prof.db - 7.0 + 5.5 * _load + 4.0 * span + linear_to_db(_engine_gain)
	if main.ui_blocked():
		db -= 8.0
	var w := EngineSound.weights(kind, rpm)
	for k in 3:
		_set_loop(_engine[k], db + linear_to_db(maxf(w[k], 0.0001)) if w[k] > 0.02 else SILENT, rpm / prof.anchors[k])


## Auspuff-Geräusche der starken Autos: Knall beim Hochschalten, Fehlzündungen und Turbo beim Gaswegnehmen
func _exhaust(prof: Dictionary, car: Car, gas: float, _delta: float) -> void:
	var high: bool = engine_rpm > lerpf(prof.idle, prof.red, 0.5)
	if car.gear > _gear and _gear >= 1 and gas > 0.6 and prof.get("snap", false):
		_play_shot("shift", prof.db - 6.0)
	_gear = car.gear
	if gas > 0.7 and high:
		_pop_ready = true
	elif gas < 0.2 and _pop_ready:
		_pop_ready = false
		if prof.get("pops", false):
			_play_shot("crackle_%d" % randi_range(1, 3), prof.db - 1.0)
		elif prof.get("turbo", false):
			_play_shot("blowoff", prof.db - 2.0)


func _play_shot(sound: String, db: float) -> void:
	_shot.stream = load(FX % sound)
	_shot.volume_db = db
	_shot.pitch_scale = randf_range(0.93, 1.07)
	_shot.play()


func _on_damaged(amount: float) -> void:
	if _hit_pause > 0.0 or amount < 0.5 or main.on_foot:
		return
	_hit_pause = 0.25
	_hit.stream = load(FX % ("crash_big" if amount > 6.0 else "crash_small"))
	_hit.volume_db = clampf(-10.0 + amount * 1.2, -10.0, 2.0)
	_hit.pitch_scale = randf_range(0.9, 1.1)
	_hit.play()


# ---------------------------------------------------------------- Boot, Jetski, Flugzeug, Taxi

func _update_ride() -> void:
	var r: Ride = main.riding
	if r == null:
		_set_loop(_ride, SILENT)
		_ride_sound = ""
		return
	var v := absf(r.speed_kmh)
	var sound := FX % "boat"
	var db := -10.0 + minf(v / 12.0, 7.0)
	var pitch := 0.55 + minf(v / 110.0, 0.75)
	if r is Aircraft:
		var power: float = r.throttle
		if r.is_heli():
			sound = FX % "heli"
			pitch = 0.35 + 0.65 * r._spin + 0.08 * power
			db = lerpf(-24.0, -3.0, r._spin)
		elif r.kind == "seaplane":
			sound = FX % "prop"
			pitch = 0.45 + 0.7 * power
			db = -10.0 + 7.0 * power
		else:
			sound = FX % "jet"
			pitch = 0.6 + 0.55 * power
			db = -14.0 + (14.0 if r.kind == "jet" else 9.0) * power
		if r.crashed:
			db = SILENT
	elif r is Jetski:
		sound = EngineSound.PATH % ["bike4", "mid"]
		pitch = 0.4 + minf(v / 110.0, 0.9)
	elif r is TaxiCab:
		sound = EngineSound.PATH % ["small", "mid"]
		pitch = _cruise_rpm("small", v) / EngineSound.PROFILES.small.anchors[1]
		db = -17.0
	elif r is Boat and r.kind == "yacht":
		pitch *= 0.7
	if sound != _ride_sound:
		_ride_sound = sound
		_ride.stop()
		_ride.stream = load(sound)
	_set_loop(_ride, db, pitch)


# ---------------------------------------------------------------- Reifen, Wind, Hupe

func _update_road(delta: float) -> void:
	_hit_pause = maxf(_hit_pause - delta, 0.0)
	var car: Car = main.car
	var driving: bool = car != null and not main.on_foot and main.riding == null and car.visible
	var v := 0.0
	if driving:
		v = car.linear_velocity.length() * 3.6
	elif main.riding:
		v = absf(main.riding.speed_kmh) * (1.0 if main.riding is Aircraft else 0.6)
	elif main.on_foot and main.walker and main.walker.parachute:
		v = 90.0
	_glide("wind", 0.0 if v < 35.0 else clampf((v - 35.0) / 200.0, 0.0, 1.0) * 0.55, delta, 0.75 + v / 500.0)
	var skid := car.skid_level() if driving else 0.0
	var sand := driving and car.off_road
	_glide("skid", 0.0 if sand else skid * 0.5, delta, 0.88 + minf(v / 600.0, 0.25))
	var ground: bool = driving and car.rear_wheels.size() > 0 and car.rear_wheels[0].is_in_contact()
	_glide("gravel", clampf(v / 70.0, 0.0, 1.0) * 0.5 if sand and ground else 0.0, delta, 0.75 + minf(v / 250.0, 0.6))
	_glide("horn", 0.6 if driving and car.horn else 0.0, delta * 3.0)


var _levels := {}

## Lautstärke weich auf level (0..1) ziehen
func _glide(sound: String, level: float, delta: float, pitch := 1.0) -> void:
	var now: float = move_toward(_levels.get(sound, 0.0), level, delta * 4.0)
	_levels[sound] = now
	_set_loop(_loops[sound], linear_to_db(now) if now > 0.004 else SILENT, pitch)


# ---------------------------------------------------------------- Andere Fahrzeuge

## Die nächsten fahrenden Autos und Sirenen aussuchen
func _pick_voices() -> void:
	var ear: Vector3 = main.avatar.global_position
	var near: Array = []
	var loud: Array = []
	if main.traffic:
		for c in main.traffic.cars:
			if is_instance_valid(c) and c.active:
				_note(near, c, ear, HEAR)
	for r in main.race.racers:
		if r.car != main.car and is_instance_valid(r.car):
			_note(near, r.car, ear, HEAR)
	for c in main.crime.cops:
		if is_instance_valid(c):
			_note(near, c, ear, HEAR)
			if c.siren_on:
				_note(loud, c, ear, SIREN_HEAR)
	for b in main.boats.list:
		if is_instance_valid(b) and b.siren_on:
			_note(loud, b, ear, SIREN_HEAR)
	_assign(_voices, near)
	_assign(_sirens, loud)


static func _note(list: Array, n: Node3D, ear: Vector3, limit: float) -> void:
	var d := n.global_position.distance_to(ear)
	if d < limit:
		list.append([d, n])


## Nächste Fahrzeuge auf die Stimmen verteilen. Wer schon eine hat, behält sie (sonst ruckelt der Klang).
static func _assign(voices: Array, found: Array) -> void:
	found.sort_custom(func(a, b): return a[0] < b[0])
	var want: Array = found.slice(0, voices.size()).map(func(e): return e[1])
	for v in voices:
		if v.node != null and is_instance_valid(v.node) and want.has(v.node):
			want.erase(v.node)
		else:
			v.node = null
			v.player.stop()
	for v in voices:
		if v.node == null and not want.is_empty():
			v.node = want.pop_front()
			v.sound = ""


func _update_voices(delta: float) -> void:
	for v in _voices:
		if v.node == null:
			continue
		if not is_instance_valid(v.node):
			v.node = null
			v.player.stop()
			continue
		var n: Node3D = v.node
		var p: AudioStreamPlayer3D = v.player
		if v.sound == "":
			v.sound = EngineSound.kind_for(n.model_id)
			v.rpm = EngineSound.PROFILES[v.sound].idle
			p.stream = EngineSound.stream(v.sound, "mid")
		var kmh: float = absf(n.speed_kmh) if n is Car else n.speed * 3.6
		v.rpm = lerpf(v.rpm, _cruise_rpm(v.sound, kmh), 1.0 - exp(-delta * 6.0))
		p.global_position = n.global_position + Vector3.UP * 0.5
		_set_loop(p, EngineSound.PROFILES[v.sound].db + 1.0, v.rpm / EngineSound.PROFILES[v.sound].anchors[1])
	for v in _sirens:
		if v.node == null:
			continue
		if not is_instance_valid(v.node) or not v.node.siren_on:
			v.node = null
			v.player.stop()
			continue
		v.player.global_position = v.node.global_position + Vector3.UP * 1.5
		_set_loop(v.player, -5.0)
	var heli: PoliceHeli = main.crime.heli
	if heli and heli.active:
		_heli.global_position = heli.global_position
		_set_loop(_heli, -1.0)
	else:
		_set_loop(_heli, SILENT)


## Drehzahl eines fremden Autos aus dem Tempo: in jedem Gang steigt sie an
static func _cruise_rpm(kind: String, kmh: float) -> float:
	var top := 22.0
	var low := 0.0
	while kmh > top and top < 400.0:
		low = top
		top *= 1.55
	var f := (kmh - low) / (top - low)
	return EngineSound.to_rpm(kind, f * 0.6 if low == 0.0 else 0.32 + 0.4 * f)


# ---------------------------------------------------------------- Musik

func _update_music(delta: float) -> void:
	if GameSettings.music_volume <= 0.0:
		if song != "":
			_stop_song()
		return
	var hot: bool = main.race.is_active() or main.crime.wanted > 0
	if hot:
		_action = true
		_calm_t = CALM_DELAY
	elif _action and not get_tree().paused:
		_calm_t -= delta
		if _calm_t <= 0.0:
			_action = false
	var fits := (song == ACTION) == _action
	if song != "" and not fits:
		_music_gain = move_toward(_music_gain, 0.0, delta / FADE)
		if _music_gain <= 0.0:
			_stop_song()
	elif song == "" or not music_playing():
		_start_song(ACTION if _action else _pop_calm())
	else:
		_music_gain = move_toward(_music_gain, 1.0, delta / FADE)
	_music.volume_db = MUSIC_DB + linear_to_db(maxf(_music_gain, 0.0001))
	if _web:
		_web.set_volume(db_to_linear(MUSIC_DB) * _music_gain * GameSettings.music_volume * GameSettings.music_volume)


func music_playing() -> bool:
	return _web.is_playing() if _web else _music.playing


func _stop_song() -> void:
	song = ""
	if _web:
		_web.stop()
	else:
		_music.stop()


func _pop_calm() -> String:
	var s := CALM[_next_calm]
	_next_calm = (_next_calm + 1) % CALM.size()
	return s


func _start_song(name: String) -> void:
	song = name
	_music_gain = 0.0
	if _web:
		_web.play(name, load(MUSIC % name))
		return
	_music.stream = load(MUSIC % name)
	_music.play()
