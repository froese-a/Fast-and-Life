class_name OnlinePlay
extends Node
## Online spielen: verbindet das Spiel mit den anderen Spielern auf derselben Online-Karte.
## Die Leitung selbst steckt in web/online.js (Firebase Realtime Database, window.Online). Von dort
## holt sich dieser Knoten jedes Bild die Neuigkeiten ab und schickt die eigene Lage hin.
## Läuft auch weiter, wenn das Spiel für ein Menü angehalten ist, sonst würden die anderen stehen.

const SEND_IDLE := 1.0           ## s im Stand, sonst weiß niemand, ob man noch da ist
const PUSH := 26.0               ## m/s² je Meter, den zwei Autos ineinander stehen
const CHAT_TIME := 12.0          ## so lange steht eine Zeile im Bild
const CHAT_LINES := 4
const MIN_SCALE := 0.5           ## gröber wird das 3D-Bild nie

var main: Node3D
## Gegenstelle mit hole(), sende(), ich(), rennen(), mitfahren(), ziel(), chat(). Im Browser
## window.Online, in den Tests ein Ersatz.
var link: Object
var state := ""                  ## "" = verbindet, "da", "weg" (Leitung unterbrochen), "fehler"
var my_slot := -1
var remotes := {}                ## Platz -> RemotePlayer
var chat: Array[Dictionary] = [] ## [{name, text, color, t}] neueste zuletzt
var race: OnlineRace
var _clock_gap := 0.0            ## Uhr des Servers minus unsere (ms)
var _sent := ""
var _sent_xf := Transform3D()
var _since := 0.0
var _look := ""
var _look_t := 0.0
var _start_pos := Vector3.INF    ## wo das Auto beim Laden stand
var _now := 0.0
## Uhr der eigenen Lagen: läuft mit der Fahrphysik. Mit der echten Uhr passten Zeit und Ort bei
## ungleichmäßiger Bildrate nicht zusammen, und das Auto ruckelte bei den anderen.
var _drive_time := 0.0
var _slow_t := 0.0
var _frames := 0
var _fps_before := 0.0           ## Bildrate vor dem letzten Vergröbern, 0 = keins offen
var _scale_before := 1.0
var _scale_done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if link == null and OS.has_feature("web"):
		link = JavaScriptBridge.get_interface("Online")
	if link == null:
		state = "fehler"
	if main.car:
		_start_pos = main.car.global_position
	race = OnlineRace.new()
	race.online = self
	race.main = main
	add_child(race)
	_send_look()


## Uhr des Servers in Millisekunden, bei allen Spielern gleich
func now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + _clock_gap


func player_name(slot: int) -> String:
	return "Du" if slot == my_slot else (str(remotes[slot].info.get("n", "Fahrer")) if remotes.has(slot) else "Fahrer")


func status_text() -> String:
	match state:
		"da":
			var n := remotes.size() + 1
			return "Online  ·  %s" % ("noch niemand sonst da" if n == 1 else "%d Spieler" % n)
		"weg":
			return "Verbindung unterbrochen ..."
		"fehler":
			return "Offline: Online spielen ist gerade nicht erreichbar"
	return "Verbinde ..."


func open_chat() -> void:
	if link == null:
		return
	# Das Eingabefeld bekommt ab jetzt die Tasten: gedrückte hier loslassen
	for a in InputMap.get_actions():
		if Input.is_action_pressed(a):
			Input.action_release(a)
	link.chat()


func _process(delta: float) -> void:
	_now += delta
	_fetch()
	_keep_smooth(delta)
	_look_t += delta
	if _look_t > 0.5:
		_look_t = 0.0
		_send_look()
	_since += delta
	_send_pose()
	chat = chat.filter(func(c): return _now - c.t < CHAT_TIME)


## Schafft das Gerät keine 40 Bilder pro Sekunde, wird das 3D-Bild gröber (die Anzeigen bleiben scharf).
## Hilft das nichts, liegt es nicht am Zeichnen (z. B. Stromsparmodus mit 30 Bildern): dann zurück.
func _keep_smooth(delta: float) -> void:
	if get_tree().paused or main.ui_blocked() or delta > 0.5:
		_slow_t = 0.0
		_frames = 0
		return
	_slow_t += delta
	_frames += 1
	if _slow_t < 3.0:
		return
	adapt_scale(_frames / _slow_t)
	_slow_t = 0.0
	_frames = 0


func adapt_scale(fps: float) -> void:
	var vp := get_viewport()
	if _fps_before > 0.0 and fps < _fps_before * 1.08:
		vp.scaling_3d_scale = _scale_before
		_scale_done = true
	_fps_before = 0.0
	if _scale_done or fps >= 40.0 or vp.scaling_3d_scale <= MIN_SCALE:
		return
	_fps_before = fps
	_scale_before = vp.scaling_3d_scale
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = maxf(vp.scaling_3d_scale - 0.15, MIN_SCALE)


func _physics_process(delta: float) -> void:
	_drive_time += delta
	if not get_tree().paused:
		_push_apart()


# ---------------------------------------------------------------- Empfangen

func _fetch() -> void:
	if link == null:
		return
	var text := str(link.hole())
	if text == "":
		return
	var list: Variant = JSON.parse_string(text)
	if not list is Array:
		return
	for e in list:
		if e is Array and not e.is_empty():
			_on_event(e)


func _on_event(e: Array) -> void:
	match str(e[0]):
		"status":
			state = str(e[1])
			if state == "fehler":
				_drop_all()
				if e.size() > 2:
					main.hud.show_toast(str(e[2]), 8.0, Color(1, 0.6, 0.4))
		"uhr":
			_clock_gap = float(e[1]) - Time.get_unix_time_from_system() * 1000.0
		"ich":
			_drop_all()
			my_slot = int(e[1])
			state = "da"
			_sent = ""
			_look = ""
			race.on_connected()
			_to_own_spot()
		"da":
			_add_remote(int(e[1]), e[2])
		"weg":
			_remove_remote(int(e[1]))
		"pos":
			var r: RemotePlayer = remotes.get(int(e[1]))
			if r:
				r.push(str(e[2]))
		"chat":
			var slot := int(e[1])
			var col := Color(1, 1, 1) if slot == my_slot else (remotes[slot].color as Color).lightened(0.35) if remotes.has(slot) else Color(0.8, 0.8, 0.85)
			chat.append({"name": str(e[2]).left(16), "text": str(e[3]).left(120), "color": col, "t": _now})
			if chat.size() > CHAT_LINES:
				chat.pop_front()
		"rennen":
			race.on_start(float(e[1]), int(e[2]))
		"fahrer":
			race.on_driver(int(e[1]), float(e[2]), float(e[3]))


func _add_remote(slot: int, info: Variant) -> void:
	if not info is Dictionary or slot == my_slot or slot < 0 or slot > 7:
		return
	if remotes.has(slot):
		remotes[slot].set_info(info)
		return
	var r := RemotePlayer.new()
	r.name = "Spieler%d" % slot
	r.slot = slot
	r.info = info
	remotes[slot] = r
	main.add_child(r)
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	if main.start_menu == null:
		main.hud.show_toast("%s ist jetzt auch hier" % str(info.get("n", "Fahrer")), 2.5, r.color.lightened(0.3))


func _remove_remote(slot: int) -> void:
	if remotes.has(slot):
		remotes[slot].queue_free()
		remotes.erase(slot)
	race.on_left(slot)


func _drop_all() -> void:
	for slot in remotes.keys():
		_remove_remote(slot)


## Jeder Platz hat seinen eigenen Startpunkt. Wer schon losgefahren ist, bleibt, wo er ist.
func _to_own_spot() -> void:
	var car: Car = main.car
	if my_slot <= 0 or main.on_foot or car == null or not _start_pos.is_finite():
		return
	if Vector2(car.global_position.x - _start_pos.x, car.global_position.z - _start_pos.z).length() > 2.0:
		return
	var pose: Dictionary = main.city.spawn_pose(my_slot)
	car.place_at(pose.pos, pose.dir)
	_start_pos = pose.pos
	main.cam.snap_behind()
	if main.start_menu:
		# Das Auto fällt noch auf die Räder, erst danach steht das Spiel still
		main._menu_settle_t = 0.0
		main._menu_pause_pending = true
		get_tree().paused = false


# ---------------------------------------------------------------- Senden

func _send_look() -> void:
	if link == null or main.car == null:
		return
	var car: Car = main.car
	var paint := car.disguise if car.disguise.a > 0.0 else car.paint_override
	var look := JSON.stringify({"n": str(main.save.profile.get("name", "")), "a": car.model_id,
		"f": paint.to_html(false) if paint.a > 0.0 else "", "h": GameSettings.shirt, "g": str(car.tune.get("glow", ""))})
	if look != _look:
		_look = look
		link.ich(look)


func _send_pose() -> void:
	if link == null or state != "da" or my_slot < 0 or main.car == null:
		return
	var a: Node3D = main.avatar
	if a == null or not a.global_position.is_finite() or _since < RemotePlayer.SEND:
		return
	var xf := a.global_transform
	var moved := xf.origin.distance_to(_sent_xf.origin) > 0.03 or absf(xf.basis.get_rotation_quaternion().angle_to(_sent_xf.basis.get_rotation_quaternion())) > 0.015
	if _since < SEND_IDLE and (not moved or remotes.is_empty()):
		return
	_since = 0.0
	_sent_xf = xf
	link.sende(pose_text())


func pose_text() -> String:
	var car: Car = main.car
	var paused := get_tree().paused
	var t := fmod(_drive_time, 900000.0)
	if main.interior != null or not car.visible or main.riding != null:
		return RemotePlayer.pack(RemotePlayer.Mode.HIDDEN, car.global_transform, 0.0, 0.0, 0.0, 0, t)
	var wheel := 0.0
	var wheels := car.front_wheels + car.rear_wheels
	for w in wheels:
		wheel += (w.position.y - w.wheel_radius) / wheels.size()
	if main.on_foot:
		var v: float = 0.0 if paused else Vector2(main.walker.velocity.x, main.walker.velocity.z).length()
		return RemotePlayer.pack(RemotePlayer.Mode.FOOT, main.walker.global_transform, v, 0.0, wheel, 0, t, car.global_transform)
	var f := 0
	if car.lights_on:
		f |= RemotePlayer.LIGHTS
	if car.brake_lit:
		f |= RemotePlayer.BRAKE
	if car.blinker == -1 or car.blinker == 2:
		f |= RemotePlayer.LEFT
	if car.blinker == 1 or car.blinker == 2:
		f |= RemotePlayer.RIGHT
	if car.nitro_left > 0.0:
		f |= RemotePlayer.NITRO
	return RemotePlayer.pack(RemotePlayer.Mode.CAR, car.global_transform, 0.0 if paused else car.speed_kmh / 3.6, car._steer, wheel, f, t)


# ---------------------------------------------------------------- Zusammenstöße

## Autos anderer Spieler sind nicht fest: Steht man in einem, schiebt es einen sanft zur Seite.
## Beide Spiele machen das für ihr eigenes Auto, zusammen fühlt es sich wie Rempeln an.
func _push_apart() -> void:
	var car: Car = main.car
	if car == null or main.on_foot or car.freeze or race.is_grid():
		return
	for r: RemotePlayer in remotes.values():
		if r.mode != RemotePlayer.Mode.CAR or r.car == null or not r.car.visible:
			continue
		var rel := car.global_transform.affine_inverse() * r.car.global_position
		var dx := car._hw + r.car._hw - absf(rel.x)
		var dz := car._hl + r.car._hl - absf(rel.z)
		if dx <= 0.0 or dz <= 0.0 or absf(rel.y) > 1.6:
			continue
		# Über die kürzere Seite hinaus, nie nach oben
		var away := -car.global_basis.x * signf(rel.x) if dx < dz else -car.global_basis.z * signf(rel.z)
		away.y = 0.0
		var closing := maxf((r.car.linear_velocity - car.linear_velocity).dot(away), 0.0)
		car.apply_central_force(away * car.mass * minf(PUSH * minf(dx, dz) + closing * 3.0, 40.0))
