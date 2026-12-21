class_name StVO
extends Node3D
## Regelfahren nach deutscher StVO (an- und ausschaltbar).
## Prüft Tempolimits (Blitzer), rote Ampeln und das Blinken beim Abbiegen.
## Verstöße kosten Bußgeld und Punkte, sauberes Fahren bringt einen Bonus.
## Bußgelder angelehnt an den deutschen Bußgeldkatalog (innerorts, Pkw).

signal fined(text: String, amount: int, points: int)
signal license_revoked

const LIMIT_CITY := 50
const LIMIT_CONNECTOR := 70
const LIMIT_OUTSIDE := 100
const TOLERANCE := 3          # km/h Messtoleranz
const MAX_POINTS := 8
const BAN_SECONDS := 180.0
const CLEAN_BONUS_PER_KM := 25
const POINT_DECAY_SECONDS := 300.0   # ein Punkt verfällt nach 5 Minuten ohne Verstoß

var city: City
var track: Track
var car: Car
var save: SaveGame

var ban_time := 0.0                   # verbleibendes Fahrverbot in der Stadt
var not_road_legal := false           # zu viel Tuning (TÜV)
var _control_cooldown := 60.0
var _cameras: Array = []              # Blitzer: {pos, limit, cooldown}
var _last_pos := Vector3.ZERO
var _in_box := -1                     # Kreuzung, in der das Auto gerade ist
var _entry_dir := Vector3.ZERO
var _entry_blinker := 0
var _clean_m := 0.0
var _since_violation := 0.0


func _ready() -> void:
	_build_signs()
	_build_cameras()


## Tempolimit an einer Stelle (0 = keins, z. B. auf der Rennstrecke)
func limit_at(p: Vector3) -> int:
	if track.is_on_road(p) and not city.is_on_road(p):
		return 0
	if city.bounds().grow(15.0).has_point(Vector2(p.x, p.z)):
		return LIMIT_CITY
	if city.road_kind_at(p) == "connector":
		return LIMIT_CONNECTOR
	return LIMIT_OUTSIDE


## Bußgeld und Punkte für eine Überschreitung (innerorts)
static func speeding_fine(over: int) -> Array:
	if over <= 10:
		return [30, 0]
	if over <= 15:
		return [50, 0]
	if over <= 20:
		return [70, 0]
	if over <= 25:
		return [115, 1]
	if over <= 30:
		return [180, 1]
	if over <= 40:
		return [260, 2]
	if over <= 50:
		return [400, 2]
	if over <= 60:
		return [560, 2]
	if over <= 70:
		return [700, 2]
	return [800, 2]


func _physics_process(delta: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	var p := car.global_position
	if ban_time > 0.0:
		ban_time -= delta
		if ban_time <= 0.0:
			save.points = 0
			save.save_game()
			fined.emit("Fahrverbot vorbei. Punkte zurück auf 0.", 0, 0)
	if not save.stvo_on:
		_last_pos = p
		_in_box = -1
		return
	_since_violation += delta
	if _since_violation > POINT_DECAY_SECONDS and save.points > 0:
		save.points -= 1
		_since_violation = 0.0
	_check_cameras(p, delta)
	# Polizeikontrolle bei Autos ohne Straßenzulassung (zu viel Tuning)
	_control_cooldown -= delta
	if not_road_legal and city.is_on_road(p) and _control_cooldown <= 0.0:
		_control_cooldown = 120.0
		_violation("Polizeikontrolle: Auto nicht straßenzugelassen", 90, 1)
	_check_intersections(p)
	# Bonus für sauberes Fahren in der Stadt
	if city.is_on_road(p):
		_clean_m += p.distance_to(_last_pos)
		if _clean_m >= 1000.0:
			_clean_m = 0.0
			fined.emit("Sauber gefahren: +%s" % SaveGame.fmt_money(CLEAN_BONUS_PER_KM), -CLEAN_BONUS_PER_KM, 0)
	_last_pos = p


func _violation(text: String, amount: int, pts: int) -> void:
	_since_violation = 0.0
	_clean_m = 0.0
	save.points += pts
	save.fines_total += amount
	fined.emit(text, amount, pts)
	if save.points >= MAX_POINTS and ban_time <= 0.0:
		ban_time = BAN_SECONDS
		license_revoked.emit()


# ---------------------------------------------------------------- Blitzer

func _check_cameras(p: Vector3, delta: float) -> void:
	var kmh := absf(car.speed_kmh)
	for c in _cameras:
		c.cooldown = maxf(c.cooldown - delta, 0.0)
		if c.cooldown > 0.0:
			continue
		if Vector2(p.x, p.z).distance_to(Vector2(c.pos.x, c.pos.z)) < 14.0:
			var over: int = int(kmh) - int(c.limit) - TOLERANCE
			if over > 0:
				c.cooldown = 6.0
				var f := speeding_fine(over)
				_flash(c)
				_violation("Geblitzt! %d km/h statt %d (%d zu schnell)" % [int(kmh), c.limit, over + TOLERANCE], f[0], f[1])


func _flash(c: Dictionary) -> void:
	var light: OmniLight3D = c.light
	light.visible = true
	get_tree().create_timer(0.15).timeout.connect(func(): light.visible = false)


func _build_cameras() -> void:
	# Blitzer an Hauptstraßen und am Zubringer
	var spots := []
	if city.connector_edge >= 0:
		var s_in := _connector_city_end()
		for off in [60.0, 200.0]:
			var ps: Dictionary = city.pose_at(city.connector_edge, s_in + off)
			spots.append([ps.pos, ps.dir, LIMIT_CONNECTOR])
	# Vier Blitzer an langen Straßen nahe der Innenstadt, nicht zu dicht beieinander
	var cands := []
	for ei in city.edges.size():
		var e: Dictionary = city.edges[ei]
		if e.kind == "street" and e.len > 80.0 and e.bridge.x < 0.0:
			var mid: Dictionary = city.pose_at(ei, e.len * 0.5)
			cands.append([Vector2(mid.pos.x, mid.pos.z).distance_to(City.DOWNTOWN), ei])
	cands.sort()
	var chosen := []
	for cd in cands:
		if chosen.size() >= 4:
			break
		var ps: Dictionary = city.pose_at(cd[1], city.edges[cd[1]].len * 0.5)
		var far := true
		for o in chosen:
			if o.distance_to(ps.pos) < 220.0:
				far = false
		if far and not city.ramp_near(ps.pos, 40.0):
			chosen.append(ps.pos)
			spots.append([ps.pos, ps.dir if chosen.size() % 2 == 0 else -ps.dir, LIMIT_CITY])
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.9, 0.9, 0.85)
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.05, 0.05, 0.05)
	for sp in spots:
		var pos: Vector3 = sp[0]
		var dir: Vector3 = sp[1]
		var side: Vector3 = dir.cross(Vector3.UP).normalized() * (City.ROAD_W * 0.5 + 1.5)
		var root := Node3D.new()
		root.position = pos + side
		add_child(root)
		var pole := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, 2.6, 0.6)
		pole.mesh = bm
		pole.material_override = body_mat
		pole.position = Vector3(0, 1.3, 0)
		root.add_child(pole)
		var lens := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.5, 0.5, 0.65)
		lens.mesh = lm
		lens.material_override = lens_mat
		lens.position = Vector3(0, 2.2, 0)
		root.add_child(lens)
		var light := OmniLight3D.new()
		light.light_color = Color(1, 0.95, 0.9)
		light.light_energy = 12.0
		light.omni_range = 30.0
		light.position = Vector3(0, 2.4, 0)
		light.visible = false
		root.add_child(light)
		_add_sign(root.position + dir * -25.0, -dir, str(sp[2]))
		_cameras.append({"pos": pos, "limit": sp[2], "cooldown": 0.0, "light": light})


# ---------------------------------------------------------------- Ampeln und Blinker

func _check_intersections(p: Vector3) -> void:
	var box := city.intersection_at(p)
	if box != _in_box:
		var fwd := car.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		if box >= 0 and _in_box < 0:
			# Einfahrt in die Kreuzung: Ampel prüfen
			_entry_dir = fwd
			_entry_blinker = car.blinker
			var axis := City.light_axis(fwd)
			var red := not city.is_green(axis) and not _is_yellow(axis)
			if red and absf(car.speed_kmh) > 5.0 and car.speed_kmh > 0.0:
				_violation("Rote Ampel überfahren!", 90, 1)
		elif box < 0 and _in_box >= 0:
			# Ausfahrt: abgebogen? Dann hätte geblinkt werden müssen
			var turn := _entry_dir.signed_angle_to(fwd, Vector3.UP)
			if absf(turn) > deg_to_rad(55.0):
				var want := -1 if turn > 0.0 else 1   # positiv = links
				var blinked := _entry_blinker == want or car.blinker == want
				if not blinked:
					_violation("Beim Abbiegen nicht geblinkt", 10, 0)
				# Blinker geht nach dem Abbiegen von selbst aus
				if car.blinker == want:
					car.blinker = 0
		_in_box = box


func _is_yellow(axis: String) -> bool:
	return (axis == "ns" and city.light_phase == 1) or (axis == "ew" and city.light_phase == 3)


# ---------------------------------------------------------------- Schilder

func _build_signs() -> void:
	# Tempo 50 an der Einfahrt in die Stadt, 70 am Zubringer
	if city.connector_edge < 0:
		return
	var w := City.ROAD_W * 0.5 + 1.5
	var p50: Dictionary = city.pose_at(city.connector_edge, _connector_city_end() + 30.0)
	_add_sign(p50.pos - p50.right * w, p50.dir, "50")
	var p70: Dictionary = city.pose_at(city.connector_edge, _connector_city_end() + 22.0)
	_add_sign(p70.pos + p70.right * w, -p70.dir, "70")


## Bogenlänge auf dem Zubringer, an der er die Stadt verlässt
func _connector_city_end() -> float:
	var e: Dictionary = city.edges[city.connector_edge]
	var s := 0.0
	while s < e.len:
		var ps: Dictionary = city.pose_at(city.connector_edge, s)
		if not city.bounds().grow(15.0).has_point(Vector2(ps.pos.x, ps.pos.z)):
			return s
		s += 4.0
	return 0.0


## Verkehrszeichen 274 (Zulässige Höchstgeschwindigkeit): weißer Kreis, roter Rand, Zahl
func _add_sign(pos: Vector3, facing: Vector3, text: String) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	root.look_at(pos + facing, Vector3.UP)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.05
	cm.height = 2.4
	cm.radial_segments = 6
	pole.mesh = cm
	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color(0.6, 0.6, 0.62)
	pole.material_override = gray
	pole.position = Vector3(0, 1.2, 0)
	root.add_child(pole)
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.45
	rm.bottom_radius = 0.45
	rm.height = 0.04
	rm.radial_segments = 24
	ring.mesh = rm
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.05, 0.05)
	ring.material_override = red
	ring.rotation.x = PI / 2
	ring.position = Vector3(0, 2.6, 0)
	root.add_child(ring)
	var inner := MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = 0.36
	im.bottom_radius = 0.36
	im.height = 0.05
	im.radial_segments = 24
	inner.mesh = im
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.97, 0.97, 0.97)
	inner.material_override = white
	inner.rotation.x = PI / 2
	inner.position = Vector3(0, 2.6, -0.01)
	root.add_child(inner)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 64
	lbl.pixel_size = 0.0065
	lbl.modulate = Color(0, 0, 0)
	lbl.outline_size = 0
	lbl.position = Vector3(0, 2.6, -0.05)
	lbl.rotation.y = PI
	root.add_child(lbl)
