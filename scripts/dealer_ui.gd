class_name DealerUI
extends CanvasLayer
## Menü des Autohändlers "Sunset Motors": Autos ansehen, kaufen und auswählen.

signal buy_requested(model_id: String)
signal select_requested(model_id: String)
signal closed

var save: SaveGame
var _panel: PanelContainer
var _list: VBoxContainer
var _money: Label


func _ready() -> void:
	layer = 5
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.93)
	sb.border_color = Color(0.3, 0.9, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "SUNSET MOTORS  ·  Neuwagen"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 24)
	head.add_child(_money)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	v.add_child(_list)
	var close := Button.new()
	close.text = "Zurück auf die Straße"
	close.custom_minimum_size = Vector2(0, 56)
	close.add_theme_font_size_override("font_size", 22)
	close.pressed.connect(func(): closed.emit())
	v.add_child(close)
	refresh()


func refresh() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	_money.text = "Kontostand: " + SaveGame.fmt_money(save.money)
	for id in CarData.ORDER:
		var m := CarData.get_model(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var swatch := ColorRect.new()
		swatch.color = m.color
		swatch.custom_minimum_size = Vector2(16, 56)
		row.add_child(swatch)
		var info := Label.new()
		info.text = "%s  (%s, Klasse %s)\nSpitze %d km/h  ·  %d kg" % [CarData.full_name(id), m.kind, m["class"], int(m.top_kmh), int(m.mass)]
		info.add_theme_font_size_override("font_size", 19)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var price := Label.new()
		price.text = SaveGame.fmt_money(m.price)
		price.add_theme_font_size_override("font_size", 20)
		price.custom_minimum_size = Vector2(130, 0)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(170, 56)
		btn.add_theme_font_size_override("font_size", 20)
		if save.current == id:
			btn.text = "Dein Auto"
			btn.disabled = true
		elif save.owned.has(id):
			btn.text = "Fahren"
			btn.pressed.connect(func(): select_requested.emit(id))
		else:
			btn.text = "Kaufen"
			btn.disabled = save.money < m.price
			if btn.disabled:
				btn.text = "Zu teuer"
			btn.pressed.connect(func(): buy_requested.emit(id))
		row.add_child(btn)
		_list.add_child(row)
