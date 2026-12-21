class_name Boat
extends Node3D
## Motorboot. Fährt nur auf Wasser (an flachem Ufer prallt es ab).
## kind: "rental" (Leihboot für den Spieler), "civil" (fährt allein), "police" (Polizeiboot).

var kind := "rental"
var color := Color(0.9, 0.9, 0.95)
var is_player := false
var speed := 0.0              ## m/s entlang der Fahrtrichtung
var speed_kmh := 0.0
var linear_velocity := Vector3.ZERO
var reverse_mode := false
var gear := 0
var main: Node3D
## Steuerung für Boote ohne Spieler
var ai_gas := 0.0
var ai_steer := 0.0
var siren_on := false

var _vel := Vector3.ZERO
var _t := 0.0
var _hull: Node3D
var _light_r: MeshInstance3D
var _light_b: MeshInstance3D
var _person: Node3D

const GAS := 11.0
const BRAKE := 7.0
const LENGTH := 2.6          ## Abstand Mitte bis Bug
const SINK_MIN := 0.7        ## Wasser muss mindestens so tief sein


func _ready() -> void:
	_t = randf() * 10.0
	_hull = Node3D.new()
	add_child(_hull)
	_build()
	if kind == "police":
		siren_on = false


static func _prism(poly: Array, y0: float, y1: float, col: Color) -> MeshInstance3D:
	## Konvexes Vieleck (x, z) als Körper von y0 bis y1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(col)
	var n := poly.size()
	var top := PackedVector3Array()
	var bot := PackedVector3Array()
	for p in poly:
		top.append(Vector3(p.x, y1, p.y))
		bot.append(Vector3(p.x, y0, p.y))
	for i in range(1, n - 1):
		st.add_vertex(top[0])
		st.add_vertex(top[i + 1])
		st.add_vertex(top[i])
		st.add_vertex(bot[0])
		st.add_vertex(bot[i])
		st.add_vertex(bot[i + 1])
	for i in n:
		var j := (i + 1) % n
		st.add_vertex(bot[i])
		st.add_vertex(top[i])
		st.add_vertex(top[j])
		st.add_vertex(bot[i])
		st.add_vertex(top[j])
		st.add_vertex(bot[j])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.35
	m.metallic = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi


static func _box(size: Vector3, pos: Vector3, col: Color, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.4
	if emissive:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.5
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	return mi


func _build() -> void:
	var hull_col := color
	var white := Color(0.95, 0.95, 0.97)
	if kind == "police":
		hull_col = Color(0.92, 0.93, 0.96)
	var outline := [Vector2(-0.85, -2.5), Vector2(0.85, -2.5), Vector2(1.0, 0.7), Vector2(0.0, 3.0), Vector2(-1.0, 0.7)]
	_hull.add_child(_prism(outline, -0.35, 0.55, hull_col))
	var deck := [Vector2(-0.75, -2.4), Vector2(0.75, -2.4), Vector2(0.88, 0.7), Vector2(0.0, 2.8), Vector2(-0.88, 0.7)]
	_hull.add_child(_prism(deck, 0.55, 0.62, Color(0.78, 0.72, 0.62)))
	# Streifen am Rumpf
	var stripe := Color(0.1, 0.25, 0.6) if kind == "police" else white
	_hull.add_child(_box(Vector3(1.95, 0.12, 0.1), Vector3(0, 0.38, 0.6), stripe))
	# Konsole und Frontscheibe, dahinter sitzt der Fahrer
	_hull.add_child(_box(Vector3(1.3, 0.4, 0.6), Vector3(0, 0.82, 0.6), white if kind != "civil" else color.lightened(0.3)))
	_hull.add_child(_box(Vector3(1.2, 0.5, 0.06), Vector3(0, 1.2, 0.3), Color(0.55, 0.75, 0.9, 0.6)))
	_hull.add_child(_box(Vector3(0.7, 0.3, 0.5), Vector3(0, 0.78, -1.3), Color(0.25, 0.25, 0.3)))
	# Außenborder
	_hull.add_child(_box(Vector3(0.3, 0.7, 0.4), Vector3(0, 0.35, -2.65), Color(0.12, 0.12, 0.14)))
	if kind == "police":
		_hull.add_child(_box(Vector3(1.0, 0.1, 0.18), Vector3(0, 1.5, 0.3), Color(0.15, 0.15, 0.18)))
		_light_r = _box(Vector3(0.4, 0.14, 0.2), Vector3(-0.28, 1.6, 0.3), Color(1, 0.1, 0.1), true)
		_light_b = _box(Vector3(0.4, 0.14, 0.2), Vector3(0.28, 1.6, 0.3), Color(0.1, 0.3, 1), true)
		_hull.add_child(_light_r)
		_hull.add_child(_light_b)


## Spieler an Bord: sitzende Figur sichtbar machen
func set_player(on: bool) -> void:
	is_player = on
	if on and _person == null:
		_person = PersonModel.build(GameSettings.shirt_color(), Color(0.15, 0.15, 0.2))
		_person.position = Vector3(0.0, 0.42, -0.35)
		_hull.add_child(_person)
		PersonModel.animate(_person, 0.0, 0.0)
	if _person:
		_person.visible = on
	ai_gas = 0.0
	ai_steer = 0.0


func depth_at(p: Vector3) -> float:
	return Terrain.depth(p.x, p.z)


func _physics_process(delta: float) -> void:
	_t += delta
	var gas := ai_gas
	var steer := ai_steer
	var brake := 0.0
	if is_player:
		var blocked: bool = main != null and main.ui_blocked()
		gas = 0.0
		steer = 0.0
		if not blocked:
			gas = Input.get_action_strength("gas")
			brake = Input.get_action_strength("brake")
			steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
			if GameSettings.steer_mode == "wheel" and main != null and main.hud != null:
				steer = clampf(steer + main.hud.wheel.value, -1.0, 1.0)
	elif gas < 0.0:
		brake = -gas
		gas = 0.0
	var thrust := gas * GAS - brake * BRAKE
	var drag := 0.35 * speed + 0.012 * speed * absf(speed)
	speed += (thrust - drag) * delta
	reverse_mode = speed < -0.5
	var turn_f := clampf(speed / 5.0, -1.0, 1.0)
	var yaw_rate := steer * 1.15 * turn_f
	rotation.y += yaw_rate * delta
	var fwd := global_basis.z
	# Seitlich rutscht das Boot ein bisschen (Drift)
	var want := fwd * speed
	_vel = _vel.lerp(want, 1.0 - exp(-delta * 2.2))
	var next := global_position + _vel * delta
	var bow := next + fwd * LENGTH
	var side := global_basis.x * 0.9
	if depth_at(next) < SINK_MIN or depth_at(bow) < SINK_MIN or depth_at(next + side) < SINK_MIN or depth_at(next - side) < SINK_MIN:
		# Ufer: abprallen
		var hit := absf(speed)
		speed = -speed * 0.35
		_vel = -_vel * 0.3
		if is_player and hit > 6.0 and main != null and main.hud != null:
			main.hud.show_toast("Ufer! Das Boot ist aufgelaufen.", 1.5, Color(1, 0.75, 0.35))
	else:
		global_position.x = next.x
		global_position.z = next.z
	speed_kmh = speed * 3.6
	linear_velocity = _vel
	# Schwimmen: auf der Wasseroberfläche wippen, bei Tempo Bug hoch und Kurvenneigung
	var bob := sin(_t * 1.7) * 0.04 + sin(_t * 2.9 + 1.0) * 0.025
	global_position.y = Terrain.WATER_Y + 0.12 + bob
	var pitch := -clampf(absf(speed) / 18.0, 0.0, 1.0) * 0.09 + sin(_t * 1.3) * 0.012
	var roll := -yaw_rate * absf(speed) * 0.03 + sin(_t * 1.9) * 0.015
	_hull.rotation = Vector3(pitch, 0.0, roll)
	if _light_r:
		var on := siren_on and fmod(_t, 0.5) < 0.25
		_light_r.visible = on or not siren_on
		_light_b.visible = (not on) or not siren_on
