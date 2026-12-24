class_name StatsUI
extends CanvasLayer
## Statistik-Fenster im Startmenü: alle Werte aus Stats in Gruppen nebeneinander.

signal closed

const COLUMNS := 3

var save: SaveGame


func _ready() -> void:
	layer = 7                                     # über dem Startmenü
	process_mode = Node.PROCESS_MODE_ALWAYS       # im Startmenü ist das Spiel angehalten
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.06, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	root.add_child(head)
	head.add_child(_label("STATISTIK", 32, Color(1, 0.35, 0.8)))
	var since := _label(Stats.since_text(save), 18, Color(0.75, 0.72, 0.85))
	since.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	since.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(since)
	var close := Button.new()
	close.text = "Zurück"
	close.add_theme_font_size_override("font_size", 24)
	close.custom_minimum_size = Vector2(150, 56)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(body)
	var columns: Array[VBoxContainer] = []
	for i in COLUMNS:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = 1.0
		col.add_theme_constant_override("separation", 16)
		body.add_child(col)
		columns.append(col)
	var values := Stats.sync(save)
	var groups := {}
	for row in Stats.LIST:
		if not groups.has(row[0]):
			groups[row[0]] = _group(columns[groups.size() % COLUMNS], row[0])
		var line := HBoxContainer.new()
		var name_label := _label(row[2], 19, Color(0.8, 0.82, 0.92))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(_label(Stats.text(float(values.get(row[1], 0.0)), row[3]), 20, Color.WHITE))
		groups[row[0]].add_child(line)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _group(column: VBoxContainer, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.17)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	column.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_label(title, 22, Color(1, 0.85, 0.4)))
	return box


func _label(text: String, font: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	return l
