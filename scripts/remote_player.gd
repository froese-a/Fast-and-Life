class_name RemotePlayer
extends Node3D
## Ein anderer Spieler auf einer Online-Karte: sein Auto oder seine Figur mit Namen darüber.
## Er wird nicht simuliert, sondern folgt den Lagen, die sein Spiel schickt (siehe OnlinePlay).
## Gezeigt wird er etwas verspätet: So liegt meist schon die nächste Lage vor und die Bewegung
## dazwischen ist glatt. Wie viel, richtet sich danach, wie ungleichmäßig die Lagen gerade ankommen.

enum Mode { CAR, FOOT, HIDDEN }

const SEND := 0.1             ## s zwischen zwei Lagen in Bewegung (OnlinePlay)
const SPARE := 0.04           ## s Reserve über die langsamste Lage hinaus
const WINDOW := 5.0           ## s, in denen die langsamste Lage zählt
const MAX_WAIT := 0.7         ## s, länger wird auf Nachzügler nie gewartet
const AHEAD := 0.3            ## so lange fährt er ohne neue Lage geradeaus weiter
const JUMP := 25.0            ## weiter als das in einem Schritt: umgesetzt, nicht gefahren
const KEEP := 40              ## so viele Lagen werden aufgehoben

const LIGHTS := 1
const BRAKE := 2
const LEFT := 4
const RIGHT := 8
const NITRO := 16

var slot := 0
var info := {}                ## {n Name, a Auto, f Lack, h Hemd, g Unterboden}
var car: Car
var figure: Node3D
var mode := Mode.HIDDEN
var color := Color.WHITE      ## Farbe seines Punkts auf den Karten
var speed := 0.0              ## m/s, vorwärts positiv
var _label: Label3D
var _states: Array[Dictionary] = []
var _late: Array[Vector2] = []   ## je Lage: wann sie ankam, Abstand zwischen unserer und seiner Uhr
var _play := 0.0              ## Stelle auf seiner Uhr, die gerade zu sehen ist
var _err := Vector3.ZERO      ## Rest eines Sprungs, der noch weich ausläuft
var _simple := false          ## weit weg: nur das einfache Modell
var _clock := 0.0
var _flags := -1
var _steer := 0.0
var _spin := 0.0


## Eigene Lage als Text, der über das Netz geht (siehe parse)
static func pack(m: Mode, xf: Transform3D, v: float, steer: float, wheel_y: float, flags: int, t: float, parked := Transform3D()) -> String:
	var o := xf.origin
	var r := xf.basis.get_euler()
	var s := "%d,%.2f,%.2f,%.2f,%.3f,%.3f,%.3f,%.1f,%.2f,%.2f,%d,%.3f" % [m, o.x, o.y, o.z, r.y, r.x, r.z, v, steer, wheel_y, flags, t]
	if m == Mode.FOOT:
		var p := parked.origin
		s += ",%.1f,%.2f,%.1f,%.2f" % [p.x, p.y, p.z, parked.basis.get_euler().y]
	return s


## Lage aus dem Text. Leer, wenn er nicht stimmt: Er kommt von einem fremden Spiel.
static func parse(text: String) -> Dictionary:
	var f := text.split(",")
	if f.size() != 12 and f.size() != 16:
		return {}
	var v := PackedFloat64Array()
	for s in f:
		if not s.is_valid_float() or not is_finite(s.to_float()) or absf(s.to_float()) > 1e6:
			return {}
		v.append(s.to_float())
	var m := int(v[0])
	if m < Mode.CAR or m > Mode.HIDDEN or (m == Mode.FOOT) != (f.size() == 16):
		return {}
	var out := {"mode": m, "pos": Vector3(v[1], v[2], v[3]), "rot": Quaternion.from_euler(Vector3(v[5], v[4], v[6])),
		"v": clampf(v[7], -150.0, 150.0), "steer": clampf(v[8], -1.0, 1.0), "wheel": clampf(v[9], -3.0, 3.0), "flags": int(v[10]), "t": v[11]}
	if m == Mode.FOOT:
		out["parked"] = Transform3D(Basis(Vector3.UP, v[15]), Vector3(v[12], v[13], v[14]))
	return out


func _ready() -> void:
	color = Color.from_hsv(slot / 8.0 + 0.02, 0.65, 1.0)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 64
	_label.outline_size = 18
	_label.pixel_size = 0.0075
	_label.modulate = color.lightened(0.45)
	_label.visibility_range_end = 160.0
	_label.visible = false
	add_child(_label)
	set_info(info)


## Name und Aussehen, auch nach einem Autowechsel
func set_info(i: Dictionary) -> void:
	var old := info
	info = i
	_label.text = str(i.get("n", "Fahrer"))
	if car == null or old.get("a") != i.get("a") or old.get("f") != i.get("f") or old.get("g") != i.get("g"):
		_build_car()
	elif old.get("h") != i.get("h") and car.driver != null:
		car.set_driver(false)        # setzt sich gleich mit dem neuen Hemd wieder hinein
	if old.get("h") != i.get("h") and figure:
		figure.queue_free()
		figure = null


func _shirt() -> Color:
	return GameSettings.SHIRTS[clampi(int(info.get("h", 0)), 0, GameSettings.SHIRTS.size() - 1)]


func _build_car() -> void:
	if car:
		car.queue_free()
	car = Car.new()
	var id := str(info.get("a", ""))
	car.model_id = id if CarData.ORDER.has(id) or CarData.BIKES.has(id) else String(CarData.ORDER[0])
	car.is_player = false
	car.freeze = true
	var paint := str(info.get("f", ""))
	if paint.is_valid_html_color():
		car.tune["color"] = Color.html(paint)
	car.tune["glow"] = str(info.get("g", ""))
	add_child(car)
	car.top_level = true
	# Niemand kann an ihm hängen bleiben: Das Netz ist zu langsam für echte Zusammenstöße.
	# Überlappen sich zwei Autos, schiebt OnlinePlay das eigene sanft weg.
	car.collision_layer = 0
	car.collision_mask = 0
	car.set_physics_process(false)
	car.visible = false
	_flags = -1
	_simple = false
	_no_shadow(car)
	var shadow := MeshInstance3D.new()
	shadow.mesh = load(CarLod.path(CarData.get_model(car.model_id).mesh))
	shadow.transform = car._model.transform
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	(car._lean if car.is_bike else car as Node3D).add_child(shadow)


## Ein Auto hat rund 45 Teile, und jedes wird für den Schatten noch einmal gezeichnet. Bei sieben
## Mitspielern bremst das: Den Schatten wirft deshalb nur das einfache Modell aus einem Teil.
static func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


## In der Ferne reicht das einfache Modell. Etwas Spielraum, damit es an der Grenze nicht flackert.
func _update_detail() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position.distance_to(global_position)
	var from := CarLod.distance(14.0, 25.0, 45.0) + (0.0 if _simple else 4.0)
	if (d > from) == _simple:
		return
	_simple = d > from
	if _simple:
		_set_flags(0)
	car.set_simple(_simple)
	car.set_process(not _simple)
	_flags = -1


## Neue Lage aus dem Netz
func push(text: String) -> void:
	var s := parse(text)
	if s.is_empty():
		return
	if not _states.is_empty() and absf(s.t - _states[-1].t) > 5.0:
		_states.clear()          # seine Uhr läuft neu
	if _states.is_empty():
		_late.clear()
		_err = Vector3.ZERO
	elif s.t <= _states[-1].t:
		return
	_late.append(Vector2(_clock, _clock - s.t))
	while _late[0].x < _clock - WINDOW:
		_late.pop_front()
	if _states.is_empty():
		_states.append(s)
		_play = _wanted()
		return
	# Kam die Lage zu spät, war er schon geradeaus weitergefahren: den Unterschied weich ausgleichen
	var before: Vector3 = _at(_play).pos
	_states.append(s)
	if _states.size() > KEEP:
		_states.pop_front()
	_err += before - (_at(_play).pos as Vector3)
	if _err.length() > 8.0:
		_err = Vector3.ZERO


## Wo die Anzeige auf seiner Uhr sein sollte: so weit zurück, dass auch die langsamen Lagen da sind
func _wanted() -> float:
	var best := INF
	var worst := -INF
	for l in _late:
		best = minf(best, l.y)
		worst = maxf(worst, l.y)
	return _clock - best - minf(worst - best + SEND + SPARE, MAX_WAIT)


## Lage zur Zeit t auf seiner Uhr
func _at(t: float) -> Dictionary:
	var k := _states.size() - 1
	while k > 0 and _states[k - 1].t > t:
		k -= 1
	var b := _states[k]
	var a := _states[maxi(k - 1, 0)]
	var span: float = b.t - a.t
	var f := 1.0 if span <= 0.0 else clampf((t - a.t) / span, 0.0, 1.0)
	var pos: Vector3 = (a.pos as Vector3).lerp(b.pos, f)
	if a.mode != b.mode or (a.pos as Vector3).distance_to(b.pos) > JUMP:
		pos = b.pos if f >= 0.5 else a.pos
	var rot: Quaternion = (a.rot as Quaternion).slerp(b.rot, f)
	var v := lerpf(a.v, b.v, f)
	if t > b.t:
		pos += rot * Vector3.BACK * v * minf(t - b.t, AHEAD)
	return {"now": b if f >= 0.5 else a, "pos": pos, "rot": rot, "v": 0.0 if t > b.t + 1.5 else v,
		"steer": lerpf(a.steer, b.steer, f), "wheel": lerpf(a.wheel, b.wheel, f)}


func _process(delta: float) -> void:
	_clock += delta
	if _states.is_empty():
		return
	# Die Anzeige läuft höchstens ein Zehntel schneller oder langsamer, damit man es nicht sieht
	var gap := _wanted() - _play
	_play = _wanted() if absf(gap) > 1.5 else _play + delta * (1.0 + clampf(gap, -0.1, 0.1))
	while _states.size() > 2 and _states[1].t <= _play:
		_states.pop_front()
	var s := _at(_play)
	_err *= exp(-delta * 7.0)
	speed = s.v
	_show(s.now, s.pos + _err, s.rot, s.steer, s.wheel, delta)


func _show(s: Dictionary, pos: Vector3, rot: Quaternion, steer: float, wheel_y: float, delta: float) -> void:
	var fresh: bool = mode != s.mode or not car.visible
	mode = s.mode
	global_position = pos
	_label.visible = mode != Mode.HIDDEN
	_label.position.y = 2.35 if mode == Mode.FOOT else car._height + 1.15
	car.visible = mode != Mode.HIDDEN
	match mode:
		Mode.CAR:
			_update_detail()
			if car.driver == null and not _simple:
				car.set_driver(true, _shirt(), 0)
				_no_shadow(car.driver)
			_move_car(Transform3D(Basis(rot), pos), speed, steer, wheel_y, delta if not fresh else 0.0)
			_set_flags(s.flags)
		Mode.FOOT:
			_update_detail()
			if car.driver != null:
				car.set_driver(false)
			_move_car(s.parked, 0.0, 0.0, wheel_y, 0.0)
			_set_flags(0)
	if mode == Mode.FOOT:
		if figure == null:
			figure = PersonModel.build(_shirt(), Color(0.15, 0.15, 0.2))
			add_child(figure)
		figure.global_transform = Transform3D(Basis(Vector3.UP, rot.get_euler().y), pos)
		PersonModel.animate_speed(figure, absf(speed))
	if figure:
		figure.visible = mode == Mode.FOOT


## Auto hinstellen und alles drehen, was sonst die Fahrphysik bewegt
func _move_car(xf: Transform3D, v: float, steer: float, wheel_y: float, delta: float) -> void:
	var turn := 0.0
	if delta > 0.0:
		turn = wrapf(xf.basis.get_euler().y - car.global_basis.get_euler().y, -PI, PI) / delta
	car.global_transform = xf
	car.linear_velocity = xf.basis.z * v
	car.angular_velocity = Vector3(0, lerpf(car.angular_velocity.y, turn, 0.2), 0)
	car.speed_kmh = v * 3.6
	if _simple:
		return
	_steer = lerpf(_steer, steer, 1.0 - exp(-delta * 12.0))
	car._steer = _steer
	for w: VehicleWheel3D in car.front_wheels + car.rear_wheels:
		var front: bool = w.use_as_steering
		_spin = fposmod(_spin + v * delta / maxf(w.wheel_radius, 0.1) / 4.0, TAU)
		w.steering = _steer if front else 0.0
		w.position.y = wheel_y + w.wheel_radius
		w.basis = Basis(Vector3.UP, w.steering) * Basis(Vector3.RIGHT, _spin)
	if car.is_bike:
		car._lean.position.y = wheel_y


func _set_flags(f: int) -> void:
	if f == _flags or _simple:
		return
	_flags = f
	var on := f & LIGHTS != 0
	if car.lights_on != on:
		car.set_lights(on)
		# Echte Lichtkegel für jeden Mitspieler sind auf dem Handy zu teuer, die Lampen leuchten trotzdem
		if Gfx.low or Gfx.is_mobile():
			for l in car._head_lights:
				l.visible = false
	car.show_brake_light(f & BRAKE != 0)
	car.blinker = 2 if f & LEFT and f & RIGHT else (-1 if f & LEFT else (1 if f & RIGHT else 0))
	var nitro := f & NITRO != 0
	if nitro and car._nitro_fx.is_empty():
		car._build_nitro_fx()
	for p in car._nitro_fx:
		p.emitting = nitro
