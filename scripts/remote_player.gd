class_name RemotePlayer
extends Node3D
## Ein anderer Spieler auf einer Online-Karte: sein Auto oder seine Figur mit Namen darüber.
## Er wird nicht simuliert, sondern folgt den Lagen, die sein Spiel schickt (siehe OnlinePlay).
## Gezeigt wird er eine Viertelsekunde verspätet: So liegt meist schon die nächste Lage vor und die
## Bewegung dazwischen ist glatt.

enum Mode { CAR, FOOT, HIDDEN }

const DELAY := 0.25           ## Sekunden Verspätung der Anzeige
const AHEAD := 0.3            ## so lange fährt er ohne neue Lage geradeaus weiter
const JUMP := 25.0            ## weiter als das in einem Schritt: umgesetzt, nicht gefahren
const KEEP := 24              ## so viele Lagen werden aufgehoben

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
var _lag := INF               ## kleinster Abstand zwischen seiner Uhr und unserer (s)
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
		car.set_driver(true, _shirt(), 0)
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
	car.model_id = id if CarData.ORDER.has(id) else String(CarData.ORDER[0])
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


## Neue Lage aus dem Netz
func push(text: String) -> void:
	var s := parse(text)
	if s.is_empty():
		return
	var late: float = _clock - s.t
	if _states.is_empty() or absf(late - _lag) > 5.0:
		_states.clear()          # erste Lage, oder seine Uhr läuft neu
		_lag = late
	elif s.t <= _states[-1].t:
		return
	_lag = minf(_lag, late)
	_states.append(s)
	if _states.size() > KEEP:
		_states.pop_front()


func _process(delta: float) -> void:
	_clock += delta
	_lag += delta * 0.002         # falls die Leitung dauerhaft langsamer wird
	if _states.is_empty():
		return
	var t := _clock - _lag - DELAY
	while _states.size() > 2 and _states[1].t <= t:
		_states.pop_front()
	var a := _states[0]
	var b: Dictionary = _states[1] if _states.size() > 1 else a
	var span: float = b.t - a.t
	var k := 1.0 if span <= 0.0 else clampf((t - a.t) / span, 0.0, 1.0)
	var pos: Vector3 = (a.pos as Vector3).lerp(b.pos, k)
	if a.mode != b.mode or (a.pos as Vector3).distance_to(b.pos) > JUMP:
		pos = b.pos if k >= 0.5 else a.pos
	var rot: Quaternion = (a.rot as Quaternion).slerp(b.rot, k)
	speed = lerpf(a.v, b.v, k)
	var now: Dictionary = b if k >= 0.5 else a
	if t > b.t:
		pos += rot * Vector3.BACK * speed * minf(t - b.t, AHEAD)
	if t > b.t + 1.5:
		speed = 0.0
	_show(now, pos, rot, lerpf(a.steer, b.steer, k), lerpf(a.wheel, b.wheel, k), delta)


func _show(s: Dictionary, pos: Vector3, rot: Quaternion, steer: float, wheel_y: float, delta: float) -> void:
	var fresh: bool = mode != s.mode or not car.visible
	mode = s.mode
	global_position = pos
	_label.visible = mode != Mode.HIDDEN
	_label.position.y = 2.35 if mode == Mode.FOOT else car._height + 1.15
	car.visible = mode != Mode.HIDDEN
	match mode:
		Mode.CAR:
			if car.driver == null:
				car.set_driver(true, _shirt(), 0)
			_move_car(Transform3D(Basis(rot), pos), speed, steer, wheel_y, delta if not fresh else 0.0)
			_set_flags(s.flags)
		Mode.FOOT:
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
	if f == _flags:
		return
	_flags = f
	var on := f & LIGHTS != 0
	if car.lights_on != on:
		car.set_lights(on)
	car.show_brake_light(f & BRAKE != 0)
	car.blinker = 2 if f & LEFT and f & RIGHT else (-1 if f & LEFT else (1 if f & RIGHT else 0))
	var nitro := f & NITRO != 0
	if nitro and car._nitro_fx.is_empty():
		car._build_nitro_fx()
	for p in car._nitro_fx:
		p.emitting = nitro
