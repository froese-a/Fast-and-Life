class_name PokerTable
extends Node3D
## Realistischer Pokertisch: grüner Filz, gepolsterte Lederbande, Holzkante, Stühle,
## Mitspieler, Dealer, echte Chip-Stapel und Spielkarten. Zeigt den Zustand eines
## Holdem-Spiels an (die Regeln stecken in Holdem, die Knöpfe in PokerUI).
## Tisch-Koordinaten: lange Achse X, Spieler sitzt bei +Z, Dealer bei -Z, Tischplatte auf 0,74 m.

const L := 0.62              ## halbe Länge des geraden Stücks
const R := 0.62              ## Radius der Rundungen (bis zur Innenkante der Bande)
const TOP := 0.74            ## Höhe der Filzoberfläche
const RAIL_W := 0.15
const SEAT_R := R + 0.5      ## Abstand der Stühle von der Mittellinie
const CHIP_R := 0.0195
const CHIP_H := 0.0034
const CARD_W := 0.063
const CARD_H := 0.088
## Chipwerte und Farben (wie in echten Kasinos üblich)
const CHIP_VALUES := [1000, 500, 100, 25, 5]
const CHIP_COLORS := [Color(0.95, 0.72, 0.12), Color(0.45, 0.18, 0.6), Color(0.08, 0.08, 0.09), Color(0.1, 0.55, 0.25), Color(0.78, 0.08, 0.1)]

const FELT_SHADER := preload("res://scripts/poker_felt.gdshader")
const CHIP_SHADER := preload("res://scripts/poker_chip.gdshader")
const CARD_SHADER := preload("res://scripts/poker_card.gdshader")

var seats: Array[Transform3D] = []     ## Position und Blickrichtung (zur Tischmitte) je Sitz
var bots: Array[Node3D] = []           ## Figuren auf den Sitzen 1..4 (Index = Sitz)
var dealer: Node3D
var camera: Camera3D
var _chips: MultiMeshInstance3D
var _cards: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _button_disc: MeshInstance3D
var _atlas: SubViewport
var _card_mats := {}
var _chip_mesh: CylinderMesh


func _ready() -> void:
	_build_seats()
	_build_table()
	_build_chairs()
	_build_atlas()
	_chip_mesh = CylinderMesh.new()
	_chip_mesh.top_radius = CHIP_R
	_chip_mesh.bottom_radius = CHIP_R
	_chip_mesh.height = CHIP_H
	_chip_mesh.radial_segments = 20
	_chip_mesh.rings = 1
	var cm := ShaderMaterial.new()
	cm.shader = CHIP_SHADER
	cm.set_shader_parameter("radius", CHIP_R)
	_chip_mesh.material = cm
	_chips = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _chip_mesh
	_chips.multimesh = mm
	_chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chips)
	_button_disc = MeshInstance3D.new()
	var bd := CylinderMesh.new()
	bd.top_radius = 0.032
	bd.bottom_radius = 0.032
	bd.height = 0.012
	_button_disc.mesh = bd
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.96, 0.96, 0.93)
	bm.roughness = 0.4
	bd.material = bm
	add_child(_button_disc)
	var bl := Label3D.new()
	bl.text = "D"
	bl.font_size = 40
	bl.pixel_size = 0.0008
	bl.modulate = Color(0.1, 0.1, 0.1)
	bl.rotation.x = -PI * 0.5
	bl.position.y = 0.0065
	bl.double_sided = false
	_button_disc.add_child(bl)
	_button_disc.visible = false
	for i in seats.size():
		var lb := Label3D.new()
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.font_size = 44
		lb.outline_size = 10
		lb.pixel_size = 0.0011
		lb.fixed_size = true
		lb.no_depth_test = true
		lb.position = seats[i].origin + Vector3(0, 1.45, 0)
		if i == 1 or i == 4:
			# Seitliche Plätze sieht man vom eigenen Stuhl kaum: Name auf dem Tisch
			lb.position = _on_table(i, 0.12, 0.0) + Vector3(0, 0.12, 0)
		add_child(lb)
		_labels.append(lb)
	camera = Camera3D.new()
	camera.fov = 60.0
	add_child(camera)
	# Augenhöhe auf deinem Stuhl, Blick auf den Tisch
	var eye := Vector3(0, 1.5, SEAT_R + 0.2)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, TOP + 0.05, -0.35) - eye, Vector3.UP), eye)


# ---------------------------------------------------------------- Aufbau

func _build_seats() -> void:
	# Sitz 0 = du (Mitte der langen Seite), 1..4 an den Rundungen, Dealer gegenüber
	var a := deg_to_rad(38)
	var pts := [Vector3(0, 0, SEAT_R),
		Vector3(-L - SEAT_R * cos(a), 0, SEAT_R * sin(a)), Vector3(-L - SEAT_R * cos(a), 0, -SEAT_R * sin(a)),
		Vector3(L + SEAT_R * cos(a), 0, -SEAT_R * sin(a)), Vector3(L + SEAT_R * cos(a), 0, SEAT_R * sin(a))]
	for p in pts:
		var c := Vector3(clampf(p.x, -L, L), 0, 0)
		var f: Vector3 = (c - p).normalized()
		seats.append(Transform3D(Basis.looking_at(-f, Vector3.UP), p))


## Punkt auf dem Tisch vor einem Sitz: inset = Abstand von der Bande nach innen, side = seitlich
func _on_table(seat: int, inset: float, side := 0.0) -> Vector3:
	var p := seats[seat].origin
	var c := Vector3(clampf(p.x, -L, L), 0, 0)
	var f: Vector3 = (c - p).normalized()
	var edge := c - f * R
	var right := f.cross(Vector3.UP)
	return edge + f * inset + right * side + Vector3(0, TOP, 0)


## Stadionform (Rechteck mit Halbkreisen) mit Abstand d nach außen: n Punkte
func _outline(d: float, n := 64) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var half := n / 2
	for k in half:
		var t := PI * 0.5 - PI * float(k) / float(half - 1)
		pts.append(Vector2(L + (R + d) * cos(t), (R + d) * sin(t)))
	for k in half:
		var t := -PI * 0.5 - PI * float(k) / float(half - 1)
		pts.append(Vector2(-L + (R + d) * cos(t), (R + d) * sin(t)))
	return pts


## Ring-Fläche entlang der Stadionform aus einem Profil [(Abstand, Höhe), ...]
func _sweep(profile: Array, mat: Material, n := 96) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for pr in profile:
		rings.append(_outline(pr.x, n))
	var vlen := 0.0
	for j in profile.size() - 1:
		var v0 := vlen
		vlen += (profile[j + 1] as Vector2).distance_to(profile[j])
		for k in n:
			var k2 := (k + 1) % n
			var a: Vector2 = rings[j][k]
			var b: Vector2 = rings[j][k2]
			var c: Vector2 = rings[j + 1][k2]
			var d: Vector2 = rings[j + 1][k]
			var y0: float = profile[j].y
			var y1: float = profile[j + 1].y
			var u0 := float(k) / n * 12.0
			var u1 := float(k + 1) / n * 12.0
			var quad := [[Vector3(a.x, y0, a.y), Vector2(u0, v0)], [Vector3(b.x, y0, b.y), Vector2(u1, v0)],
				[Vector3(c.x, y1, c.y), Vector2(u1, vlen)], [Vector3(d.x, y1, d.y), Vector2(u0, vlen)]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_uv(quad[idx][1])
				st.add_vertex(quad[idx][0])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	return mi


func _build_table() -> void:
	# Filz: Fächer über die Stadionform
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := _outline(0.0, 96)
	for k in ring.size():
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		for p in [Vector2.ZERO, b, a]:
			st.set_normal(Vector3.UP)
			st.set_uv(p)
			st.add_vertex(Vector3(p.x, TOP, p.y))
	var felt := MeshInstance3D.new()
	felt.mesh = st.commit()
	var fm := ShaderMaterial.new()
	fm.shader = FELT_SHADER
	fm.set_shader_parameter("half_len", L)
	fm.set_shader_parameter("radius", R)
	fm.set_shader_parameter("noise_tex", Gfx.noise_textures()[0])
	felt.material_override = fm
	add_child(felt)
	# Gepolsterte Lederbande: runder Querschnitt
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.07, 0.045, 0.035)
	leather.roughness = 0.42
	leather.specular = 0.6
	leather.normal_enabled = true
	leather.normal_texture = Gfx.noise_textures()[1]
	leather.normal_scale = 0.25
	leather.uv1_scale = Vector3(3, 3, 3)
	var prof := []
	var rr := RAIL_W * 0.5
	for k in 15:
		var t := PI - PI * float(k) / 14.0
		prof.append(Vector2(rr + rr * cos(t) * 1.05, TOP + 0.035 + rr * 0.75 * sin(t)))
	prof.append(Vector2(RAIL_W + 0.005, TOP - 0.02))
	_sweep(prof, leather)
	# Innenkante (kleiner Wulst zwischen Filz und Bande)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.16, 0.07)
	wood.roughness = 0.3
	wood.specular = 0.7
	wood.normal_enabled = true
	wood.normal_texture = Gfx.noise_textures()[1]
	wood.normal_scale = 0.15
	_sweep([Vector2(-0.002, TOP), Vector2(0.004, TOP + 0.012), Vector2(0.012, TOP + 0.03)], wood)
	# Holzzarge unter der Bande und Unterseite
	_sweep([Vector2(RAIL_W + 0.005, TOP - 0.02), Vector2(RAIL_W + 0.02, TOP - 0.05), Vector2(RAIL_W + 0.015, TOP - 0.13),
		Vector2(RAIL_W - 0.01, TOP - 0.15), Vector2(-0.1, TOP - 0.15)], wood)
	# Unterseite (dunkel) und Säulenfüße
	var under := MeshInstance3D.new()
	var ub := BoxMesh.new()
	ub.size = Vector3((L + R) * 2.0 - 0.1, 0.02, R * 2.0 - 0.1)
	under.mesh = ub
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.04, 0.035)
	ub.material = dark
	under.position = Vector3(0, TOP - 0.14, 0)
	add_child(under)
	for x in [-L * 0.8, L * 0.8]:
		var col := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.09
		cy.bottom_radius = 0.12
		cy.height = TOP - 0.14
		cy.material = wood
		col.mesh = cy
		col.position = Vector3(x, (TOP - 0.14) * 0.5, 0)
		add_child(col)
		var foot := MeshInstance3D.new()
		var fb := CylinderMesh.new()
		fb.top_radius = 0.16
		fb.bottom_radius = 0.34
		fb.height = 0.06
		fb.material = dark
		foot.mesh = fb
		foot.position = Vector3(x, 0.03, 0)
		add_child(foot)
	# Kollision: man kann nicht durch den Tisch laufen
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3((L + R + RAIL_W) * 2.0, TOP + 0.05, (R + RAIL_W) * 2.0)
	cs.shape = bx
	cs.position = Vector3(0, (TOP + 0.05) * 0.5, 0)
	body.add_child(cs)
	add_child(body)


func _build_chairs() -> void:
	var fabric := StandardMaterial3D.new()
	fabric.albedo_color = Color(0.42, 0.06, 0.08)
	fabric.roughness = 0.85
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.75, 0.6, 0.3)
	metal.metallic = 0.9
	metal.roughness = 0.3
	for i in seats.size():
		var chair := Node3D.new()
		chair.transform = seats[i]
		chair.position += seats[i].basis.z * -0.08
		add_child(chair)
		var seat := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.48, 0.09, 0.46)
		sm.material = fabric
		seat.mesh = sm
		seat.position = Vector3(0, 0.47, 0)
		chair.add_child(seat)
		var back := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.46, 0.55, 0.08)
		bm.material = fabric
		back.mesh = bm
		back.position = Vector3(0, 0.8, -0.24)
		back.rotation.x = deg_to_rad(-8)
		chair.add_child(back)
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.03
		lm.bottom_radius = 0.03
		lm.height = 0.43
		lm.material = metal
		leg.mesh = lm
		leg.position = Vector3(0, 0.215, 0)
		chair.add_child(leg)
		var base := MeshInstance3D.new()
		var bs := CylinderMesh.new()
		bs.top_radius = 0.05
		bs.bottom_radius = 0.24
		bs.height = 0.03
		bs.material = metal
		base.mesh = bs
		base.position = Vector3(0, 0.015, 0)
		chair.add_child(base)


## Figuren an den Tisch setzen (Sitz 1..4) und den Dealer hinstellen
func seat_people(names: Array) -> void:
	for b in bots:
		if is_instance_valid(b):
			b.queue_free()
	bots.clear()
	bots.append(null)
	var shirts := [Color(0.15, 0.2, 0.35), Color(0.6, 0.12, 0.12), Color(0.85, 0.85, 0.82), Color(0.2, 0.35, 0.2), Color(0.35, 0.3, 0.25)]
	for i in range(1, seats.size()):
		if i >= names.size() or names[i] == "":
			bots.append(null)
			continue
		var p := PersonModel.build(shirts[i % shirts.size()], Color(0.12, 0.12, 0.15), Color(), hash(names[i]) % 3)
		add_child(p)
		p.transform = seats[i]
		p.position.y -= 0.43
		p.position += seats[i].basis.z * -0.06
		var sp := SitPose.attach(p)
		sp.arms_forward = 0.75
		sp.upper_arm_dir = Vector3(0, -0.75, 0.66)
		sp.lower_arm_dir = Vector3(0, -0.15, 1.0)
		bots.append(p)
	if dealer == null:
		dealer = PersonModel.build(Color(0.92, 0.92, 0.9), Color(0.06, 0.06, 0.08), Color(), 2)
		add_child(dealer)
		dealer.position = Vector3(0, 0, -(R + RAIL_W + 0.32))
		var sp2 := SitPose.attach(dealer)
		sp2.thigh_dir = Vector3(0, -1, 0.02)
		sp2.shin_dir = Vector3(0, -1, 0.0)
		sp2.arms_forward = 0.6
		sp2.upper_arm_dir = Vector3(0, -0.85, 0.5)
		sp2.lower_arm_dir = Vector3(0, -0.2, 1.0)


# ---------------------------------------------------------------- Karten

## Karten-Bilder: alle 52 Karten und die Rückseite auf einer Textur (13 x 5 Felder)
func _build_atlas() -> void:
	_atlas = SubViewport.new()
	_atlas.size = Vector2i(13 * 128, 5 * 180)
	_atlas.transparent_bg = false
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_atlas)
	var bg := ColorRect.new()
	bg.color = Color(0.97, 0.97, 0.95)
	bg.size = Vector2(_atlas.size)
	_atlas.add_child(bg)
	for c in 53:
		var v := CasinoUI.CardView.new()
		v.card = c if c < 52 else 0
		v.face_up = c < 52
		v.position = Vector2((c % 13) * 128 + 2, (c / 13) * 180 + 2)
		v.size = Vector2(124, 176)
		_atlas.add_child(v)


func _card_material(c: int) -> ShaderMaterial:
	if not _card_mats.has(c):
		var m := ShaderMaterial.new()
		m.shader = CARD_SHADER
		m.set_shader_parameter("atlas", _atlas.get_texture())
		m.set_shader_parameter("cell", Vector2(c % 13, c / 13))
		m.set_shader_parameter("back_cell", Vector2(0, 4))
		_card_mats[c] = m
	return _card_mats[c]


func _card(i: int) -> MeshInstance3D:
	while _cards.size() <= i:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(CARD_W, CARD_H)
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_cards.append(mi)
	return _cards[i]


## Legt eine Karte flach auf den Tisch. face_up: Bild nach oben
func _place_card(i: int, c: int, pos: Vector3, yaw: float, face_up: bool) -> void:
	var mi := _card(i)
	mi.visible = true
	mi.material_override = _card_material(c)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5 if face_up else PI * 0.5)
	mi.transform = Transform3D(b, pos + Vector3(0, 0.0015 + i * 0.00005, 0))


# ---------------------------------------------------------------- Chips

## Betrag in Chips zerlegen: [[Farbindex, Anzahl], ...]
static func chips_for(amount: int) -> Array:
	var out := []
	var rest := amount
	for k in CHIP_VALUES.size():
		var n: int = rest / CHIP_VALUES[k]
		if n > 0:
			out.append([k, n])
			rest -= n * CHIP_VALUES[k]
	if rest > 0:
		# Reste unter 5 als ein kleiner Chip (Anzeige), Wert bleibt im Text korrekt
		out.append([CHIP_VALUES.size() - 1, 1])
	return out


## Fügt Chip-Stapel für einen Betrag an einer Stelle hinzu (mehrere Stapel nebeneinander)
func _stack(list: Array, amount: int, center: Vector3, right: Vector3, max_piles := 5) -> void:
	if amount <= 0:
		return
	var piles := []
	for e in chips_for(amount):
		var n: int = e[1]
		while n > 0 and piles.size() < max_piles * 2:
			var take := mini(n, 20)
			piles.append([e[0], take])
			n -= take
	var fwd := right.cross(Vector3.UP)
	for p in piles.size():
		var row := p / max_piles
		var col := p % max_piles
		var cols := mini(piles.size() - row * max_piles, max_piles)
		var off := right * ((col - (cols - 1) * 0.5) * CHIP_R * 2.15) + fwd * (row * CHIP_R * 2.2)
		var base := center + off
		var seed := float(hash(Vector2(p, amount))) * 0.001
		for k in int(piles[p][1]):
			var jitter := Vector3(sin(seed + k * 1.7), 0, cos(seed + k * 2.3)) * 0.0012
			var t := Transform3D(Basis(Vector3.UP, seed + k * 0.9), base + jitter + Vector3(0, CHIP_H * (k + 0.5), 0))
			list.append([t, CHIP_COLORS[piles[p][0]]])


# ---------------------------------------------------------------- Anzeige

## Zeigt den Spielstand. reveal: alle Karten der noch Beteiligten aufdecken (Showdown)
func show_game(g: Holdem, reveal: bool, labels: Array) -> void:
	var list := []
	var ci := 0
	for i in g.players.size():
		var p: Dictionary = g.players[i]
		var right := seats[i].basis.x
		var yaw := atan2(seats[i].basis.z.x, seats[i].basis.z.z)
		# Chips vor dem Spieler
		_stack(list, int(p.chips), _on_table(i, 0.1, 0.1 if i > 0 else 0.24), right, 4)
		# Einsatz dieser Runde: weiter in der Mitte
		if int(p.bet) > 0:
			_stack(list, int(p.bet), _on_table(i, 0.3, 0.0), right, 3)
		# Karten
		if p.hole.size() == 2 and not p.folded:
			var show_face: bool = i == 0 or reveal
			for k in 2:
				var pos := _on_table(i, 0.2 if i == 0 else 0.14, (k - 0.5) * (CARD_W + 0.006) - (0.12 if i == 0 else 0.0))
				_place_card(ci, p.hole[k], pos, yaw + (k - 0.5) * 0.08, show_face)
				ci += 1
		if i < _labels.size():
			_labels[i].text = labels[i] if i < labels.size() else ""
			_labels[i].visible = not p.out and i > 0
	# Gemeinschaftskarten
	for k in g.board.size():
		var pos := Vector3((k - 2) * (CARD_W + 0.012), TOP, -0.12)
		_place_card(ci, g.board[k], pos, 0.0, true)
		ci += 1
	for k in range(ci, _cards.size()):
		_cards[k].visible = false
	# Topf aus früheren Runden (Einsätze dieser Runde liegen noch vor den Spielern)
	var in_pot := 0
	for p in g.players:
		in_pot += int(p.total) - int(p.bet)
	_stack(list, in_pot, Vector3(0, TOP, 0.07), Vector3.RIGHT, 6)
	# Dealer-Button
	if g.button >= 0:
		_button_disc.visible = true
		_button_disc.position = _on_table(g.button, 0.24, 0.16) + Vector3(0, 0.006, 0)
	var mm := _chips.multimesh
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k][0])
		mm.set_instance_color(k, list[k][1])


func clear_cards() -> void:
	for c in _cards:
		c.visible = false


## Tisch ohne laufendes Spiel: die Mitspieler haben ihre Chips vor sich liegen
func show_empty() -> void:
	clear_cards()
	var list := []
	for i in range(1, seats.size()):
		if i < bots.size() and bots[i] != null:
			_stack(list, 1000 + i * 235, _on_table(i, 0.1, 0.1), seats[i].basis.x, 4)
	for lb in _labels:
		lb.visible = false
	_button_disc.visible = false
	var mm := _chips.multimesh
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k][0])
		mm.set_instance_color(k, list[k][1])
