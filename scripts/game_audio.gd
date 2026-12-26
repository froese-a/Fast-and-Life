class_name GameAudio
extends Node
## Alle Geräusche und die Musik. Schaut jedes Bild nach, was der Spieler gerade fährt, und stellt
## die passenden Klänge ein. Das übrige Spiel muss davon nichts wissen (Ausnahme: explosion()).
##
## - Eigener Motor: Aufnahmen unter Gas und im Schub, nach Drehzahl überblendet (siehe EngineSound).
## - Auspuff: einzelne Knaller mit zufälligem Abstand, siehe _exhaust().
## - Andere Fahrzeuge: die nächsten paar bekommen eine Stimme im Raum, dazu Sirenen.
## - Musik: ruhige Stücke im Wechsel, bei Rennen und Fahndung ein schnelles.

const FX := "res://assets/audio/fx/%s.wav"
const MUSIC := "res://assets/audio/music/%s.mp3"
const CALM: Array[String] = ["sunset_strip", "goldregen", "nachtschicht"]
const ACTION := "driftnacht"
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
var _on: Array[AudioStreamPlayer] = []       ## unter Gas
var _off: Array[AudioStreamPlayer] = []      ## im Schub
var _engine_gain := 0.0
var _load := 0.0
var _car: Car
var _gear := 1
var pop_count := 0               ## so oft hat es schon geknallt (für den Test)
var _heat := 0.0                 ## unverbrannter Sprit im heißen Auspuff 0..1: füllt sich unter Gas
var _was_gas := false
var _cut := 0.0                  ## Zugkraftpause beim Hochschalten (s)
var _pop_gap := 0.0
var _pops: Array[AudioStreamPlayer] = []
var _next_pop := 0
var _ride: AudioStreamPlayer
var _ride_sound := ""
var _loops := {}                 ## Name -> AudioStreamPlayer (Reifen, Wind, Schotter, Hupe)
var _turbo: AudioStreamPlayer
var _hit: AudioStreamPlayer
var _boom: AudioStreamPlayer3D
var _hit_pause := 0.0

# Andere Fahrzeuge: [{"player", "node", "sound"}]
var _voices: Array = []
var _sirens: Array = []
var _pick_t := 0.0

# Musik
var song := ""
var _music: AudioStreamPlayer
var _web: WebMusic               ## im Browser statt _music
var _music_gain := 0.0
var _next_calm := 0
var _calm_t := 0.0
var _chime: AudioStreamPlayer    ## Tor oder Münze bei einem Event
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
	for k in EngineSound.ON.size():
		_on.append(_player(_world, BUS_FX))
	for k in EngineSound.OFF.size():
		_off.append(_player(_world, BUS_FX))
	for k in 5:
		_pops.append(_player(_world, BUS_FX))
	_ride = _player(_world, BUS_FX)
	_turbo = _player(_world, BUS_FX)
	_turbo.stream = load(FX % "blowoff")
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
	_boom = _player3d(500.0, 40.0)
	_boom.stream = load(FX % "explosion")
	_chime = _player(_world, BUS_FX)
	_chime.stream = _make_chime()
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


## Heller Ton beim Durchfahren eines Tors, wird zum Ziel hin höher (progress 0..1)
func gate(progress: float) -> void:
	_chime.volume_db = -8.0
	_chime.pitch_scale = 1.0 + 0.5 * progress
	_chime.play()


static func _make_chime() -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	var n := int(rate * 0.45)
	data.resize(n * 2)
	for i in n:
		var s := float(i) / rate
		var tone := sin(TAU * 880.0 * s) + 0.5 * sin(TAU * 1320.0 * s) + 0.25 * sin(TAU * 2640.0 * s)
		data.encode_s16(i * 2, int(tone * 0.5 * exp(-s * 9.0) * minf(s * 400.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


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
	var on: bool = car != null and not main.on_foot and main.riding == null and car.visible
	_engine_gain = move_toward(_engine_gain, 1.0 if on else 0.0, delta * 4.0)
	if _engine_gain <= 0.0:
		_heat = 0.0
		_was_gas = false
		for p in _on + _off:
			_set_loop(p, SILENT)
		return
	if car == null:
		return
	var kind := EngineSound.kind_for(car.model_id)
	if kind != engine_kind:
		engine_kind = kind
		engine_rpm = EngineSound.PROFILES[kind].idle
		_gear = car.gear
		_heat = 0.0
		for k in _on.size():
			_on[k].stop()
			_on[k].stream = EngineSound.stream(kind, "on%d" % (k + 1))
		for k in _off.size():
			_off[k].stop()
			_off[k].stream = EngineSound.stream(kind, "off%d" % (k + 1))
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
	_load = lerpf(_load, 0.0 if _cut > 0.0 else gas, 1.0 - exp(-delta * (30.0 if _cut > 0.0 else 14.0)))
	# Kleine Unruhe, damit der Leerlauf nicht wie eine Schleife klingt
	var t := Time.get_ticks_msec() / 1000.0
	var rpm := engine_rpm * (1.0 + 0.006 * sin(t * 7.3) + 0.005 * sin(t * 11.9))
	var span := clampf((rpm - prof.idle) / (prof.red - prof.idle), 0.0, 1.0)
	var db: float = prof.db - 6.0 + 4.0 * span + linear_to_db(_engine_gain)
	if main.ui_blocked():
		db -= 8.0
	# Im Leerlauf klingen Gas und Schub gleich, darüber entscheidet das Pedal
	var pull := maxf(_load, 1.0 - span * 8.0)
	_blend(_on, EngineSound.ON, kind, rpm, db - 4.0 * (1.0 - _load), sin(pull * PI * 0.5))
	_blend(_off, EngineSound.OFF, kind, rpm, db - 6.0, cos(pull * PI * 0.5))


func _blend(players: Array[AudioStreamPlayer], at: Array[float], kind: String, rpm: float, db: float, share: float) -> void:
	var w := EngineSound.weights(kind, at, rpm)
	for k in players.size():
		var g := w[k] * share
		_set_loop(players[k], db + linear_to_db(g) if g > 0.02 else SILENT, rpm / EngineSound.anchor(kind, at[k]))


## Knallen im Auspuff. Unter Gas sammelt sich unverbrannter Sprit (_heat), der zündet
## - beim Gaswegnehmen: erst dicht hintereinander, dann seltener,
## - im Schub, solange die Drehzahl hoch ist, und beim Runterschalten,
## - beim Anfahren mit Vollgas und kurz vor dem Begrenzer,
## - beim Hochschalten (ein harter Schlag, kurze Zugkraftpause).
func _exhaust(prof: Dictionary, car: Car, gas: float, delta: float) -> void:
	var span: float = clampf((engine_rpm - prof.idle) / (prof.red - prof.idle), 0.0, 1.0)
	var pops: float = prof.pops
	_cut = maxf(_cut - delta, 0.0)
	_pop_gap = maxf(_pop_gap - delta, 0.0)
	var up: bool = car.gear > _gear and _gear >= 1
	var down: bool = car.gear < _gear and car.gear >= 1
	_gear = car.gear
	if gas > 0.6:
		_heat = minf(_heat + delta * (0.35 + 0.9 * span), 1.0)
		if up:
			_cut = 0.11
			if pops >= 0.5:
				_pop(prof.db - 3.0, 0.9)
	var lifted := _was_gas and gas < 0.2
	if gas > 0.6:
		_was_gas = true
	elif gas < 0.2:
		_was_gas = false
	if lifted and prof.get("turbo", false) and span > 0.35:
		_turbo.volume_db = prof.db - 3.0
		_turbo.pitch_scale = randf_range(0.93, 1.07)
		_turbo.play()
	if pops <= 0.0:
		return
	var rate := 0.0               # Knaller pro Sekunde
	var power := 0.35
	if gas < 0.2:
		if down and span > 0.3:
			_heat = maxf(_heat, 0.45)
		if span > 0.12:
			rate = pops * (_heat * 17.0 + (2.2 * span if span > 0.35 else 0.0))
			power = 0.2 + 0.6 * _heat
		if lifted and _heat * pops > 0.15:
			_pop(prof.db - 3.0, 0.5 + 0.5 * _heat * pops)
		_heat = maxf(_heat - delta * 0.75, 0.0)
	elif gas > 0.9 and pops >= 0.5:
		if car.gear == 1 and absf(car.speed_kmh) < 35.0:
			rate = pops * 5.0
		elif span > 0.93:
			rate = pops * 3.5
	if rate > 0.0 and _pop_gap <= 0.0 and randf() < 1.0 - exp(-rate * delta):
		_pop(prof.db - 5.0, power)


## Ein einzelner Knaller. power 0..1: leises Blubbern bis harter Schlag
func _pop(db: float, power: float) -> void:
	pop_count += 1
	_pop_gap = randf_range(0.03, 0.07)
	var p := _pops[_next_pop]
	_next_pop = (_next_pop + 1) % _pops.size()
	if randf() < power:
		p.stream = load(FX % "bang_%d" % randi_range(1, 4))
		p.volume_db = db + randf_range(-5.0, 1.0)
	else:
		p.stream = load(FX % "pop_%d" % randi_range(1, 6))
		p.volume_db = db + randf_range(-9.0, -1.0)
	p.pitch_scale = randf_range(0.82, 1.2)
	p.play()


func _on_damaged(amount: float) -> void:
	if _hit_pause > 0.0 or amount < 0.5 or main.on_foot:
		return
	_hit_pause = 0.25
	_hit.stream = load(FX % ("crash_big" if amount > 6.0 else "crash_small"))
	_hit.volume_db = clampf(-10.0 + amount * 1.2, -10.0, 2.0)
	_hit.pitch_scale = randf_range(0.9, 1.1)
	_hit.play()


## Zusammenstoß zweier Boote mit kmh, an dem der Spieler beteiligt ist
func boat_crash(kmh: float) -> void:
	if _hit_pause > 0.0:
		return
	_hit_pause = 0.25
	_hit.stream = load(FX % ("crash_big" if kmh > 35.0 else "crash_small"))
	_hit.volume_db = clampf(-14.0 + kmh * 0.35, -12.0, 1.0)
	_hit.pitch_scale = randf_range(0.75, 0.9)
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
		sound = EngineSound.PATH % ["bike4", EngineSound.CRUISE]
		pitch = 0.4 + minf(v / 110.0, 0.9)
	elif r is TaxiCab:
		sound = EngineSound.PATH % ["small", EngineSound.CRUISE]
		pitch = _cruise_rpm("small", v) / EngineSound.anchor("small", EngineSound.ON[2])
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
	if main.online:
		for r: RemotePlayer in main.online.remotes.values():
			if r.mode == RemotePlayer.Mode.CAR and r.car.visible:
				_note(near, r.car, ear, HEAR)
	for c in main.crime.cops:
		if is_instance_valid(c):
			_note(near, c, ear, HEAR)
			if c.siren_on:
				_note(loud, c, ear, SIREN_HEAR)
	for b in (main.boats.list if main.boats else []):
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
			p.stream = EngineSound.stream(v.sound, EngineSound.CRUISE)
		var kmh: float = absf(n.speed_kmh) if n is Car else n.speed * 3.6
		v.rpm = lerpf(v.rpm, _cruise_rpm(v.sound, kmh), 1.0 - exp(-delta * 6.0))
		p.global_position = n.global_position + Vector3.UP * 0.5
		_set_loop(p, EngineSound.PROFILES[v.sound].db + 1.0, v.rpm / EngineSound.anchor(v.sound, EngineSound.ON[2]))
	for v in _sirens:
		if v.node == null:
			continue
		if not is_instance_valid(v.node) or not v.node.siren_on:
			v.node = null
			v.player.stop()
			continue
		v.player.global_position = v.node.global_position + Vector3.UP * 1.5
		_set_loop(v.player, -5.0)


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
	var hot: bool = main.race.is_active() or main.in_event() or main.crime.wanted > 0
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
