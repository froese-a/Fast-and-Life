class_name DealerUI
extends CanvasLayer
## Autohaus "Sunset Motors": alle Autos in 3D auf der Drehscheibe ansehen,
## Werte vergleichen (Preis, Leistung, Gewicht, Seltenheit), kaufen oder auswählen.

signal buy_requested(model_id: String)
signal select_requested(model_id: String)
signal closed

var save: SaveGame
var selected := ""

var _list: VBoxContainer
var _money: Label
var _title: Label
var _rarity: Label
var _info: Label
var _stats: GridContainer
var _action: Button
var _turntable: Node3D
var _preview_car: Car
var _viewport: SubViewport


func _ready() -> void:
	layer = 5
	if selected == "":
		selected = save.current
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# Kopfzeile
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := Label.new()
	t.text = "SUNSET MOTORS"
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 26)
	_money.add_theme_color_override("font_color", Color(0.5, 1, 0.55))
	head.add_child(_money)
	var close := Button.new()
	close.text = "  X  "
	close.add_theme_font_size_override("font_size", 26)
	close.custom_minimum_size = Vector2(64, 52)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# Links: Liste aller Autos
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	# Rechts: 3D-Vorschau und Werte
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)

	var title_row := HBoxContainer.new()
	right.add_child(title_row)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title)
	_rarity = Label.new()
	_rarity.add_theme_font_size_override("font_size", 24)
	title_row.add_child(_rarity)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(0, 220)
	right.add_child(svc)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	svc.add_child(_viewport)
	_build_showroom()

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 18)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_info)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	right.add_child(bottom)
	_stats = GridContainer.new()
	_stats.columns = 4
	_stats.add_theme_constant_override("h_separation", 18)
	_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_stats)
	_action = Button.new()
	_action.custom_minimum_size = Vector2(220, 64)
	_action.add_theme_font_size_override("font_size", 24)
	_action.pressed.connect(_on_action)
	bottom.add_child(_action)
	refresh()


func _build_showroom() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.08, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
	key.light_energy = 1.3
	_viewport.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-4, 3, -4)
	rim.light_color = Color(1, 0.3, 0.8)
	rim.light_energy = 3.0
	rim.omni_range = 12.0
	_viewport.add_child(rim)
	var rim2 := OmniLight3D.new()
	rim2.position = Vector3(4, 2.5, -3)
	rim2.light_color = Color(0.3, 0.8, 1)
	rim2.light_energy = 3.0
	rim2.omni_range = 12.0
	_viewport.add_child(rim2)
	# Drehscheibe
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.6
	cm.bottom_radius = 3.6
	cm.height = 0.2
	cm.radial_segments = 48
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.15, 0.15, 0.18)
	dm.metallic = 0.6
	dm.roughness = 0.3
	disc.material_override = dm
	disc.position = Vector3(0, -0.1, 0)
	_viewport.add_child(disc)
	var glow := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.55
	tm.outer_radius = 3.7
	tm.rings = 48
	glow.mesh = tm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.9, 1.0)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.material_override = gm
	_viewport.add_child(glow)
	_turntable = Node3D.new()
	_viewport.add_child(_turntable)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.4, 7.4)
	cam.fov = 45
	_viewport.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0))
	cam.current = true


func _process(delta: float) -> void:
	if _turntable:
		_turntable.rotation.y += delta * 0.5


func _show_car(id: String) -> void:
	if _preview_car:
		_preview_car.queue_free()
	_preview_car = Car.new()
	_preview_car.model_id = id
	_preview_car.is_player = false
	_preview_car.freeze = true
	_turntable.add_child(_preview_car)
	_preview_car.position = Vector3(0, 0.02, 0)


func refresh() -> void:
	if _list == null:
		return
	_money.text = SaveGame.fmt_money(save.money) + "   "
	for c in _list.get_children():
		c.queue_free()
	for id in CarData.ORDER:
		var m := CarData.get_model(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 66)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var owned := save.owned.has(id)
		b.text = "  %s\n  %s  ·  %s" % [CarData.full_name(id), CarData.rarity_name(id),
			("Gekauft" if owned else SaveGame.fmt_money(m.price))]
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", CarData.rarity_color(id))
		b.add_theme_color_override("font_hover_color", CarData.rarity_color(id).lightened(0.3))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.1, 0.14) if id != selected else Color(0.16, 0.2, 0.28)
		sb.border_color = CarData.rarity_color(id)
		sb.border_width_left = 6
		sb.set_border_width_all(2 if id == selected else 0)
		sb.border_width_left = 6
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.pressed.connect(func(): _select(id))
		_list.add_child(b)
	_update_details()


func _select(id: String) -> void:
	selected = id
	refresh()


func _update_details() -> void:
	var id := selected
	var m := CarData.get_model(id)
	_title.text = CarData.full_name(id)
	_rarity.text = CarData.rarity_name(id).to_upper()
	_rarity.add_theme_color_override("font_color", CarData.rarity_color(id))
	_info.text = "%s  ·  %s" % [m.kind, m.info]
	for c in _stats.get_children():
		c.queue_free()
	var rows := [
		["Preis", SaveGame.fmt_money(m.price)],
		["Leistung", "%d PS" % m.ps],
		["Gewicht", "%d kg" % m.mass],
		["Spitze", "%d km/h" % m.top_kmh],
		["0–100 km/h", "%.1f s" % CarData.zero_to_100(id)],
		["Klasse", m["class"]],
		["Antrieb", m.drive],
		["Sitze", str(m.seats)],
	]
	for r in rows:
		var k := Label.new()
		k.text = r[0]
		k.add_theme_font_size_override("font_size", 16)
		k.add_theme_color_override("font_color", Color(0.65, 0.68, 0.75))
		_stats.add_child(k)
		var v := Label.new()
		v.text = r[1]
		v.add_theme_font_size_override("font_size", 20)
		_stats.add_child(v)
	if save.current == id:
		_action.text = "Dein Auto"
		_action.disabled = true
	elif save.owned.has(id):
		_action.text = "Fahren"
		_action.disabled = false
	elif save.money < m.price:
		_action.text = "Zu teuer"
		_action.disabled = true
	else:
		_action.text = "Kaufen"
		_action.disabled = false
	_show_car(id)


func _on_action() -> void:
	if save.owned.has(selected):
		select_requested.emit(selected)
	else:
		buy_requested.emit(selected)
