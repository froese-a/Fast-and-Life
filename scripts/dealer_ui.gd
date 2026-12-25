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
var _tabs: Array[Button] = []
var bikes := false          ## Liste zeigt Motorräder statt Autos
var _money: Label
var _title: Label
var _rarity: Label
var _info: Label
var _stats: GridContainer
var _action: Button
var _show: Showroom
var _previews: PreviewCache


func _ready() -> void:
	layer = 5
	_previews = PreviewCache.new()
	add_child(_previews)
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
	DragScroll.attach(scroll)
	scroll.custom_minimum_size = Vector2(330, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	# Umschalter: Autos oder Motorräder
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	left.add_child(tabs)
	for tab in [["Autos", false], ["Motorräder", true]]:
		var tb := Button.new()
		tb.text = tab[0]
		tb.toggle_mode = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(0, 52)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 20)
		tb.pressed.connect(func(): show_bikes(tab[1]))
		tabs.add_child(tb)
		_tabs.append(tb)
	bikes = CarData.is_bike(selected)
	left.add_child(scroll)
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

	_show = Showroom.new()
	_show.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_show.custom_minimum_size = Vector2(0, 220)
	right.add_child(_show)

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


func refresh() -> void:
	if _list == null:
		return
	_money.text = SaveGame.fmt_money(save.money) + "   "
	for c in _list.get_children():
		c.queue_free()
	_tabs[0].button_pressed = not bikes
	_tabs[1].button_pressed = bikes
	for id in (CarData.BIKES if bikes else CarData.ORDER):
		var m := CarData.get_model(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 78)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var owned := save.owned.has(id)
		b.text = "%s\n%s  ·  %s" % [CarData.full_name(id), CarData.rarity_name(id),
			("Gekauft" if owned else SaveGame.fmt_money(Rewards.dealer_price(save, id)))]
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
		sb.content_margin_left = 128.0
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.pressed.connect(func(): _select(id))
		var thumb := TextureRect.new()
		thumb.texture = _previews.get_preview(CarModel.car_path(m.mesh, false), 2.1, m.color, m.get("pickup", {}),
			float(m.monster.tire) if m.has("monster") else 1.0, m.has("racer"))
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		thumb.offset_left = 12
		thumb.offset_right = 122
		thumb.offset_top = 4
		thumb.offset_bottom = -4
		b.add_child(thumb)
		_list.add_child(b)
	_update_details()


## Liste umschalten: true = Motorräder, false = Autos
func show_bikes(on: bool) -> void:
	if bikes != on:
		bikes = on
		selected = CarData.BIKES[0] if on else CarData.ORDER[0]
	refresh()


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
		["Preis", SaveGame.fmt_money(Rewards.dealer_price(save, id)) + ("  (Gutschein -%d %%)" % Rewards.coupon_pct(save, "dealer") if Rewards.coupon_pct(save, "dealer") > 0 else "")],
		["Leistung", "%d PS" % m.ps],
		["Gewicht", "%d kg" % m.mass],
		["Spitze", "%d km/h" % m.top_kmh],
		["0–100 km/h", "%.1f s" % CarData.zero_to_100(id)],
		["Klasse", m["class"]],
		["Antrieb", m.drive],
		["Gelände", CarData.offroad_label(id)],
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
		_action.text = "Dein Motorrad" if bikes else "Dein Auto"
		_action.disabled = true
	elif save.owned.has(id):
		_action.text = "Fahren"
		_action.disabled = false
	elif save.owned.size() >= save.garage_slots:
		_action.text = "Garage voll"
		_action.disabled = true
	elif save.money < Rewards.dealer_price(save, id):
		_action.text = "Zu teuer"
		_action.disabled = true
	else:
		_action.text = "Kaufen"
		_action.disabled = false
	_show.show_car(id, save.tuning.get(id, {}), save.damage.get(id, 0.0))


func _on_action() -> void:
	if save.owned.has(selected):
		select_requested.emit(selected)
	else:
		buy_requested.emit(selected)
