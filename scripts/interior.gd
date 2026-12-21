class_name Interior
extends Node3D
## Begehbare Innenräume: das Golden Dune Casino und "Dein Autohaus" (deine Sammlung).
## Der Raum schwebt hoch über seinem Gebäude (so bleibt die Karte richtig), Wände und
## Decke schließen ihn ab. Stellen zum Interagieren (spots) zeigen ein Banner wie draußen.

const CARPET_SHADER := preload("res://scripts/casino_carpet.gdshader")
const HEIGHT_ABOVE := 400.0

var kind := ""
var room := AABB()            ## Innenraum in lokalen Koordinaten
var entry := Transform3D()    ## Wo man nach dem Betreten steht (lokal)
var spots: Array = []         ## {pos, r, kind, title, sub, color, action, id}
var poker_table: PokerTable
var _rng := RandomNumberGenerator.new()


## Nächste Stelle in Reichweite (globale Position) oder {}
func spot_near(p: Vector3) -> Dictionary:
	var lp := to_local(p)
	var best := {}
	var bd := 1e9
	for s in spots:
		var d := Vector2(lp.x - s.pos.x, lp.z - s.pos.z).length()
		if d < float(s.r) and d < bd:
			bd = d
			best = s
	return best


func global_room() -> AABB:
	return AABB(to_global(room.position), room.size)


# ---------------------------------------------------------------- Bausteine

func _box(size: Vector3, pos: Vector3, mat: Material, collide := true, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if collide:
		_solid(size, pos)
	return mi


func _solid(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.position = pos
	body.add_child(cs)
	add_child(body)


## Hindernis, auf das man nicht klettern kann (z. B. Spieltische): hohe unsichtbare Kiste
func _block(size: Vector3, pos: Vector3) -> void:
	_solid(Vector3(size.x, 2.4, size.z), Vector3(pos.x, 1.2, pos.z))


func _mat(col: Color, rough := 0.8, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


func _light(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	add_child(l)


## Raum mit Boden, vier Wänden (Tür in der Südwand) und Decke
func _shell(w: float, d: float, h: float, floor_mat: Material, wall_mat: Material, ceil_mat: Material, trim_mat: Material) -> void:
	room = AABB(Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w, h, d))
	_box(Vector3(w + 1, 0.4, d + 1), Vector3(0, -0.2, 0), floor_mat)
	_box(Vector3(w + 1, 0.3, d + 1), Vector3(0, h + 0.15, 0), ceil_mat, true, true)
	_box(Vector3(w + 1, h, 0.4), Vector3(0, h * 0.5, -d * 0.5 - 0.2), wall_mat)
	_box(Vector3(w + 1, h, 0.4), Vector3(0, h * 0.5, d * 0.5 + 0.2), wall_mat)
	_box(Vector3(0.4, h, d + 1), Vector3(-w * 0.5 - 0.2, h * 0.5, 0), wall_mat)
	_box(Vector3(0.4, h, d + 1), Vector3(w * 0.5 + 0.2, h * 0.5, 0), wall_mat)
	# Sockelleiste
	for z in [-d * 0.5 + 0.03, d * 0.5 - 0.03]:
		_box(Vector3(w, 0.14, 0.06), Vector3(0, 0.07, z), trim_mat, false, false)
	for x in [-w * 0.5 + 0.03, w * 0.5 - 0.03]:
		_box(Vector3(0.06, 0.14, d), Vector3(x, 0.07, 0), trim_mat, false, false)
	# Ausgangstür in der Südwand mit leuchtendem Schild
	var door_mat := _mat(Color(0.12, 0.08, 0.05), 0.35)
	_box(Vector3(2.4, 2.7, 0.12), Vector3(0, 1.35, d * 0.5 - 0.08), door_mat, false)
	_box(Vector3(0.06, 2.6, 0.14), Vector3(0, 1.3, d * 0.5 - 0.1), _mat(Color(0.8, 0.65, 0.3), 0.3, 0.9), false, false)
	var sign := Label3D.new()
	sign.text = "AUSGANG"
	sign.font_size = 64
	sign.pixel_size = 0.006
	sign.modulate = Color(0.3, 1, 0.45)
	sign.outline_size = 0
	sign.position = Vector3(0, 3.0, d * 0.5 - 0.15)
	sign.rotation.y = PI
	add_child(sign)
	entry = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.1, d * 0.5 - 1.6))
	spots.append({"pos": Vector3(0, 0, d * 0.5 - 1.0), "r": 1.4, "kind": "exit", "title": "Ausgang",
		"sub": "Zurück auf die Straße", "color": Color(0.3, 1, 0.45), "action": "Rausgehen"})


func _person(pos: Vector3, yaw: float, shirt: Color, variant := -1) -> Node3D:
	var p := PersonModel.build(shirt, Color(0.12, 0.12, 0.15), Color(), variant)
	add_child(p)
	p.position = pos
	p.rotation.y = yaw
	return p


# ---------------------------------------------------------------- Kasino

static func build_casino() -> Interior:
	var it := Interior.new()
	it.kind = "casino"
	it.name = "CasinoInterior"
	it._rng.seed = 7
	it.ready.connect(it._build_casino)
	return it


func _build_casino() -> void:
	var w := 26.0
	var d := 20.0
	var h := 5.5
	var carpet := ShaderMaterial.new()
	carpet.shader = CARPET_SHADER
	carpet.set_shader_parameter("noise_tex", Gfx.noise_textures()[0])
	var wall := _mat(Color(0.28, 0.06, 0.07), 0.9)
	var ceil := _mat(Color(0.08, 0.06, 0.05), 0.9)
	var gold := _mat(Color(0.85, 0.66, 0.3), 0.3, 0.9)
	var wood := _mat(Color(0.22, 0.11, 0.05), 0.35)
	_shell(w, d, h, carpet, wall, ceil, gold)
	# Holzvertäfelung unten an den Wänden und goldene Leiste
	for z in [-d * 0.5 + 0.06, d * 0.5 - 0.06]:
		_box(Vector3(w, 1.2, 0.08), Vector3(0, 0.6, z), wood, false, false)
		_box(Vector3(w, 0.06, 0.1), Vector3(0, 1.22, z), gold, false, false)
	for x in [-w * 0.5 + 0.06, w * 0.5 - 0.06]:
		_box(Vector3(0.08, 1.2, d), Vector3(x, 0.6, 0), wood, false, false)
		_box(Vector3(0.1, 0.06, d), Vector3(x, 1.22, 0), gold, false, false)
	# Kronleuchter und Licht
	var crystal := _mat(Color(1.0, 0.88, 0.62), 0.1, 0.0, 1.6)
	for cx in [-7.0, 0.0, 7.0]:
		for cz in [-5.0, 3.5]:
			var ch := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.45
			sm.height = 0.6
			ch.mesh = sm
			ch.material_override = crystal
			ch.position = Vector3(cx, h - 0.8, cz)
			ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ch)
			_box(Vector3(0.04, 0.5, 0.04), Vector3(cx, h - 0.3, cz), gold, false, false)
			_light(Vector3(cx, h - 1.3, cz), Color(1.0, 0.84, 0.62), 2.2, 10.0)
	# Wandleuchten
	for x in range(-10, 11, 5):
		for z in [-d * 0.5 + 0.15, d * 0.5 - 0.15]:
			if absf(x) < 2 and z > 0:
				continue
			_box(Vector3(0.25, 0.35, 0.12), Vector3(x, 2.4, z), crystal, false, false)
	# Kasino-Schriftzug an der Nordwand
	var title := Label3D.new()
	title.text = "GOLDEN DUNE CASINO"
	title.font_size = 96
	title.pixel_size = 0.009
	title.modulate = Color(1, 0.78, 0.3)
	title.outline_size = 0
	title.position = Vector3(0, 3.6, -d * 0.5 + 0.12)
	add_child(title)
	var tl := OmniLight3D.new()
	tl.position = Vector3(0, 3.6, -d * 0.5 + 1.0)
	tl.light_color = Color(1, 0.75, 0.35)
	tl.light_energy = 1.2
	tl.omni_range = 6
	add_child(tl)

	# Pokertisch (Texas Hold'em) links
	poker_table = PokerTable.new()
	poker_table.position = Vector3(-6.0, 0, -2.5)
	add_child(poker_table)
	_block(Vector3(2.9, 1, 1.6), poker_table.position)
	poker_table.seat_people(["", "Rosa", "Viktor", "Mia", "Carlos"])
	poker_table.show_empty()
	_table_lamp(poker_table.position, h, gold)
	spots.append({"pos": poker_table.position + Vector3(0, 0, PokerTable.SEAT_R + 0.4), "r": 1.6, "kind": "poker",
		"title": "Pokertisch: Texas Hold'em", "sub": "No Limit  ·  4 Mitspieler  ·  Buy-in ab 1.000 $",
		"color": Color(0.35, 1, 0.5), "action": "Hinsetzen"})

	# Blackjack-Tisch rechts (halbrund, Dealer hinten)
	var bj := Node3D.new()
	bj.position = Vector3(6.0, 0, -2.5)
	add_child(bj)
	_blackjack_table(bj)
	_table_lamp(bj.position, h, gold)
	_block(Vector3(2.6, 1, 1.5), bj.position + Vector3(0, 0, -0.3))
	spots.append({"pos": bj.position + Vector3(0, 0, 1.6), "r": 1.6, "kind": "bj",
		"title": "Blackjack", "sub": "Gegen den Dealer bis 21  ·  Blackjack zahlt 3:2",
		"color": Color(0.35, 1, 0.5), "action": "Spielen"})

	# Spielautomaten an der Westwand, Video-Poker an der Ostwand
	for k in 6:
		var z := -6.0 + k * 2.0
		_slot_machine(Vector3(-w * 0.5 + 0.7, 0, z), PI * 0.5, k, false)
		_slot_machine(Vector3(w * 0.5 - 0.7, 0, z), -PI * 0.5, k, true)
	spots.append({"pos": Vector3(-w * 0.5 + 2.0, 0, -1.0), "r": 2.4, "kind": "slot",
		"title": "Spielautomaten", "sub": "Drei Walzen  ·  drei Siebener zahlen 100-fach",
		"color": Color(1, 0.8, 0.25), "action": "Spielen"})
	spots.append({"pos": Vector3(w * 0.5 - 2.0, 0, -1.0), "r": 2.4, "kind": "videopoker",
		"title": "Video-Poker", "sub": "Buben oder besser  ·  Royal Flush zahlt 800-fach",
		"color": Color(0.4, 0.8, 1), "action": "Spielen"})

	# Kasse an der Nordwand
	_box(Vector3(5.0, 1.1, 0.8), Vector3(0, 0.55, -d * 0.5 + 1.2), wood)
	_box(Vector3(5.1, 0.06, 0.9), Vector3(0, 1.13, -d * 0.5 + 1.2), gold, false, false)
	_person(Vector3(-1.0, 0, -d * 0.5 + 0.6), 0.0, Color(0.9, 0.9, 0.88), 2)
	_person(Vector3(1.2, 0, -d * 0.5 + 0.6), 0.0, Color(0.9, 0.9, 0.88), 0)

	# Gäste
	var shirts := [Color(0.2, 0.25, 0.5), Color(0.55, 0.15, 0.2), Color(0.85, 0.75, 0.4), Color(0.15, 0.4, 0.3)]
	var guests := [[Vector3(-11.2, 0, -4.0), PI * 0.5], [Vector3(-11.2, 0, 2.0), PI * 0.5], [Vector3(11.2, 0, 0.0), -PI * 0.5],
		[Vector3(2.5, 0, 4.5), 2.3], [Vector3(-2.0, 0, 6.0), -0.6]]
	for k in guests.size():
		_person(guests[k][0], guests[k][1], shirts[k % shirts.size()])
	# Samtkordel am Eingang
	for x in [-2.2, 2.2]:
		for z in [d * 0.5 - 3.0, d * 0.5 - 5.0]:
			_box(Vector3(0.12, 1.0, 0.12), Vector3(x, 0.5, z), gold, false)
		_box(Vector3(0.05, 0.05, 2.0), Vector3(x, 0.85, d * 0.5 - 4.0), _mat(Color(0.5, 0.02, 0.06), 0.9), false, false)


## Hängelampe über einem Spieltisch
func _table_lamp(pos: Vector3, h: float, metal: Material) -> void:
	var shade := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.7
	cm.height = 0.3
	shade.mesh = cm
	shade.material_override = _mat(Color(0.08, 0.2, 0.12), 0.4, 0.3)
	shade.position = pos + Vector3(0, 2.2, 0)
	add_child(shade)
	_box(Vector3(0.03, h - 2.35, 0.03), pos + Vector3(0, (h + 2.35) * 0.5, 0), metal, false, false)
	var bulb := _box(Vector3(1.0, 0.02, 1.0), pos + Vector3(0, 2.05, 0), _mat(Color(1, 0.92, 0.75), 0.5, 0.0, 2.5), false, false)
	bulb.scale = Vector3(1.0, 1.0, 0.6)
	var sl := SpotLight3D.new()
	sl.position = pos + Vector3(0, 2.1, 0)
	sl.rotation.x = -PI * 0.5
	sl.spot_range = 3.5
	sl.spot_angle = 55.0
	sl.light_energy = 3.0
	sl.light_color = Color(1, 0.93, 0.8)
	add_child(sl)


func _blackjack_table(parent: Node3D) -> void:
	var felt := StandardMaterial3D.new()
	felt.albedo_color = Color(0.05, 0.3, 0.17)
	felt.roughness = 0.95
	felt.normal_enabled = true
	felt.normal_texture = Gfx.noise_textures()[1]
	felt.normal_scale = 0.2
	felt.uv1_scale = Vector3(4, 4, 4)
	var leather := _mat(Color(0.07, 0.045, 0.035), 0.42)
	var wood := _mat(Color(0.3, 0.15, 0.07), 0.3)
	var top := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.25
	cm.bottom_radius = 1.25
	cm.height = 0.05
	cm.radial_segments = 48
	top.mesh = cm
	top.material_override = felt
	top.position = Vector3(0, 0.74, 0)
	parent.add_child(top)
	# Halbrund: hintere Hälfte durch gerade Dealer-Kante abgeschnitten
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.8, 0.12, 1.3)
	back.mesh = bm
	back.material_override = wood
	back.position = Vector3(0, 0.72, -0.85)
	parent.add_child(back)
	var rail := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.38
	tm.rings = 48
	rail.mesh = tm
	rail.material_override = leather
	rail.position = Vector3(0, 0.78, 0)
	parent.add_child(rail)
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.18
	pm.bottom_radius = 0.3
	pm.height = 0.72
	ped.mesh = pm
	ped.material_override = wood
	ped.position = Vector3(0, 0.36, 0)
	parent.add_child(ped)
	var dealer := PersonModel.build(Color(0.92, 0.92, 0.9), Color(0.06, 0.06, 0.08), Color(), 0)
	parent.add_child(dealer)
	dealer.position = Vector3(0, 0, -1.75)
	var sp := SitPose.attach(dealer)
	sp.thigh_dir = Vector3(0, -1, 0.02)
	sp.shin_dir = Vector3(0, -1, 0)
	sp.arms_forward = 0.6
	sp.upper_arm_dir = Vector3(0, -0.85, 0.5)
	sp.lower_arm_dir = Vector3(0, -0.2, 1.0)
	# Hocker vorne
	for k in 3:
		var a := deg_to_rad(-40 + k * 40)
		var p := Vector3(sin(a) * 1.75, 0, cos(a) * 1.75)
		var stool := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.22
		sc.bottom_radius = 0.22
		sc.height = 0.1
		stool.mesh = sc
		stool.material_override = _mat(Color(0.42, 0.06, 0.08), 0.85)
		stool.position = p + Vector3(0, 0.7, 0)
		parent.add_child(stool)
		var leg := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.03
		lc.bottom_radius = 0.18
		lc.height = 0.66
		leg.mesh = lc
		leg.material_override = _mat(Color(0.8, 0.62, 0.3), 0.3, 0.9)
		leg.position = p + Vector3(0, 0.33, 0)
		parent.add_child(leg)
	var lab := Label3D.new()
	lab.text = "BLACKJACK PAYS 3 TO 2"
	lab.font_size = 40
	lab.pixel_size = 0.004
	lab.modulate = Color(0.85, 0.75, 0.4)
	lab.rotation.x = -PI * 0.5
	lab.position = Vector3(0, 0.771, 0.35)
	parent.add_child(lab)


func _slot_machine(pos: Vector3, yaw: float, k: int, poker: bool) -> void:
	var m := Node3D.new()
	m.position = pos
	m.rotation.y = yaw
	add_child(m)
	var body_col := Color(0.12, 0.12, 0.16) if poker else Color(0.45, 0.06, 0.08)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 1.75, 0.7)
	body.mesh = bm
	body.material_override = _mat(body_col, 0.35, 0.3)
	body.position = Vector3(0, 0.875, 0)
	m.add_child(body)
	var trim := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.8, 0.06, 0.74)
	trim.mesh = tm
	trim.material_override = _mat(Color(0.85, 0.66, 0.3), 0.25, 0.95)
	trim.position = Vector3(0, 1.0, 0)
	m.add_child(trim)
	# Bildschirm mit Walzen oder Karten
	var screen := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.56, 0.42)
	screen.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://scripts/slot_screen.gdshader")
	sm.set_shader_parameter("seed", float(k) * 1.37 + (3.0 if poker else 0.0))
	sm.set_shader_parameter("poker", poker)
	screen.material_override = sm
	screen.position = Vector3(0, 1.35, 0.352)
	m.add_child(screen)
	var topsign := MeshInstance3D.new()
	var ts := BoxMesh.new()
	ts.size = Vector3(0.72, 0.22, 0.1)
	topsign.mesh = ts
	var col := Color(0.3, 0.7, 1.0) if poker else Color(1.0, 0.75, 0.2)
	topsign.material_override = _mat(col, 0.3, 0.0, 2.2)
	topsign.position = Vector3(0, 1.88, 0.25)
	m.add_child(topsign)
	var lab := Label3D.new()
	lab.text = "VIDEO POKER" if poker else ["LUCKY 7", "JACKPOT", "GOLD RUSH", "BAR BAR", "DIAMOND", "CHERRY"][k % 6]
	lab.font_size = 32
	lab.pixel_size = 0.0035
	lab.modulate = Color(0.1, 0.05, 0.02)
	lab.outline_size = 0
	lab.position = Vector3(0, 1.88, 0.31)
	m.add_child(lab)
	# Hocker davor
	var stool := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.2
	sc.bottom_radius = 0.2
	sc.height = 0.09
	stool.mesh = sc
	stool.material_override = _mat(Color(0.25, 0.05, 0.06), 0.85)
	stool.position = Vector3(0, 0.66, 0.75)
	m.add_child(stool)
	var leg := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = 0.03
	lc.bottom_radius = 0.16
	lc.height = 0.62
	leg.mesh = lc
	leg.material_override = _mat(Color(0.8, 0.62, 0.3), 0.3, 0.9)
	leg.position = Vector3(0, 0.31, 0.75)
	m.add_child(leg)
	_solid(Vector3(0.8, 2.4, 0.75), m.position + Vector3(0, 1.2, 0))


# ---------------------------------------------------------------- Dein Autohaus

static func build_home(save: SaveGame) -> Interior:
	var it := Interior.new()
	it.kind = "home"
	it.name = "HomeInterior"
	it.ready.connect(it._build_home.bind(save))
	return it


func _build_home(save: SaveGame) -> void:
	var w := 34.0
	var d := 22.0
	var h := 7.0
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.32, 0.33, 0.35)
	floor_mat.roughness = 0.16
	floor_mat.metallic = 0.0
	floor_mat.specular = 0.7
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = Gfx.noise_textures()[1]
	floor_mat.normal_scale = 0.08
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_scale = Vector3(0.3, 0.3, 0.3)
	var wall := _mat(Color(0.86, 0.86, 0.84), 0.85)
	var ceil := _mat(Color(0.2, 0.2, 0.22), 0.9)
	var trim := _mat(Color(0.15, 0.15, 0.17), 0.4, 0.6)
	_shell(w, d, h, floor_mat, wall, ceil, trim)
	# Lichtbänder an der Decke
	var strip := _mat(Color(0.95, 0.97, 1.0), 0.5, 0.0, 3.0)
	for x in [-10.0, 0.0, 10.0]:
		_box(Vector3(0.4, 0.06, d - 3.0), Vector3(x, h - 0.05, 0), strip, false, false)
	for x in [-11.0, 0.0, 11.0]:
		for z in [-4.5, 4.5]:
			_light(Vector3(x, h - 1.2, z), Color(1, 0.98, 0.94), 1.4, 12.0)
	# Schriftzug und Glaswand-Optik an der Nordwand
	var title := Label3D.new()
	title.text = "DEIN AUTOHAUS"
	title.font_size = 96
	title.pixel_size = 0.01
	title.modulate = Color(0.2, 0.6, 1.0)
	title.outline_size = 0
	title.position = Vector3(0, 5.2, -d * 0.5 + 0.12)
	add_child(title)
	# Empfangstresen: Sammlung verwalten (verkaufen, Stellplätze)
	_box(Vector3(3.2, 1.05, 0.9), Vector3(-w * 0.5 + 4.0, 0.525, d * 0.5 - 3.5), _mat(Color(0.95, 0.95, 0.96), 0.3))
	_box(Vector3(3.3, 0.05, 1.0), Vector3(-w * 0.5 + 4.0, 1.07, d * 0.5 - 3.5), _mat(Color(0.1, 0.1, 0.12), 0.2, 0.3), false, false)
	_person(Vector3(-w * 0.5 + 4.0, 0, d * 0.5 - 4.4), 0.0, Color(0.15, 0.3, 0.6), 1)
	spots.append({"pos": Vector3(-w * 0.5 + 4.0, 0, d * 0.5 - 2.4), "r": 1.6, "kind": "manage",
		"title": "Empfang", "sub": "Sammlung verwalten: verkaufen, Stellplätze kaufen",
		"color": Color(0.3, 0.8, 1), "action": "Öffnen"})
	# Stellplätze: zwei Reihen mit runden Podesten, deine Autos darauf
	var plat_mat := _mat(Color(0.12, 0.12, 0.14), 0.25, 0.5)
	var ring_mat := _mat(Color(0.3, 0.75, 1.0), 0.3, 0.0, 2.0)
	var slots := maxi(save.garage_slots, save.owned.size())
	var ids: Array = save.owned.duplicate()
	for k in mini(slots, 10):
		var row := k / 5
		var col := k % 5
		var pos := Vector3(-12.0 + col * 6.0, 0, -5.0 + row * 8.0)
		var plat := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6
		cm.bottom_radius = 2.7
		cm.height = 0.12
		cm.radial_segments = 48
		plat.mesh = cm
		plat.material_override = plat_mat
		plat.position = pos + Vector3(0, 0.06, 0)
		add_child(plat)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.62
		tm.outer_radius = 2.7
		ring.mesh = tm
		ring.material_override = ring_mat
		ring.position = pos + Vector3(0, 0.12, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		if k < ids.size():
			var id: String = ids[k]
			var car := Car.new()
			car.model_id = id
			car.is_player = false
			car.tune = save.tuning.get(id, {})
			car.damage = save.damage.get(id, 0.0)
			car.freeze = true
			add_child(car)
			car.position = pos + Vector3(0, 0.14, 0)
			car.rotation.y = deg_to_rad(-30 if row == 0 else 150)
			var cur: bool = save.current == id
			spots.append({"pos": pos + Vector3(0, 0, 3.0 if row == 0 else -3.0), "r": 2.2, "kind": "car", "id": id,
				"title": CarData.full_name(id) + ("  (fährst du gerade)" if cur else ""),
				"sub": "%s  ·  %d PS  ·  Spitze %d km/h" % [CarData.rarity_name(id), CarData.get_model(id).ps, int(CarData.get_model(id).top_kmh)],
				"color": CarData.rarity_color(id), "action": "Losfahren"})
		else:
			var lab := Label3D.new()
			lab.text = "Freier Stellplatz"
			lab.font_size = 40
			lab.pixel_size = 0.008
			lab.modulate = Color(0.6, 0.7, 0.8)
			lab.rotation.x = -PI * 0.5
			lab.position = pos + Vector3(0, 0.13, 0)
			add_child(lab)
