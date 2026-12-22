class_name ClothesUI
extends CanvasLayer
## Laden "Neon Threads" für deine Figur: Hemden (Figur dreht sich) und Fähigkeiten
## (Gesundheit, Ausdauer, Polizeiaufmerksamkeit) kaufen.

signal changed          ## Geld hat sich geändert
signal shirt_changed    ## anderes Hemd angezogen
signal closed

var save: SaveGame
var _money: Label
var _grid: GridContainer
var _info: Label
var _buy: Button
var _selected := 0
var _person: Node3D
var _pivot: Node3D
var _shirt_scroll: ScrollContainer
var _skill_scroll: ScrollContainer
var _skill_list: VBoxContainer
var _tabs := {}
var _tab := "shirts"

const ACCENT := Color(1.0, 0.45, 0.8)


func _ready() -> void:
	layer = 5
	_selected = GameSettings.shirt
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.05, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	root.add_child(head)
	var t := Label.new()
	t.text = "NEON THREADS"
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", ACCENT)
	head.add_child(t)
	for td in [["shirts", "Hemden"], ["skills", "Fähigkeiten"]]:
		var key: String = td[0]
		var tb := Button.new()
		tb.text = "  %s  " % td[1]
		tb.toggle_mode = true
		tb.custom_minimum_size = Vector2(0, 50)
		tb.add_theme_font_size_override("font_size", 22)
		tb.add_theme_color_override("font_pressed_color", ACCENT)
		tb.pressed.connect(func(): show_tab(key))
		head.add_child(tb)
		_tabs[key] = tb
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 24)
	_money.add_theme_color_override("font_color", Color(0.5, 1, 0.55))
	head.add_child(_money)
	var close := Button.new()
	close.text = "  X  "
	close.add_theme_font_size_override("font_size", 26)
	close.custom_minimum_size = Vector2(64, 50)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)
	# Links: Figur in 3D mit dem gewählten Hemd
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	body.add_child(left)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(260, 260)
	left.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.15, 3.1)
	cam.fov = 40
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(deg_to_rad(-35), deg_to_rad(30), 0)
	light.light_energy = 1.3
	vp.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.7, 0.8)
	env.environment.ambient_light_energy = 0.8
	vp.add_child(env)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 22)
	left.add_child(_info)
	_buy = Button.new()
	_buy.custom_minimum_size = Vector2(0, 58)
	_buy.add_theme_font_size_override("font_size", 24)
	_buy.pressed.connect(_on_buy)
	left.add_child(_buy)
	# Rechts: alle Hemden
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_shirt_scroll = scroll
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	_skill_scroll = ScrollContainer.new()
	DragScroll.attach(_skill_scroll)
	_skill_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_scroll.size_flags_stretch_ratio = 1.4
	_skill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_skill_scroll)
	_skill_list = VBoxContainer.new()
	_skill_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_list.add_theme_constant_override("separation", 12)
	_skill_scroll.add_child(_skill_list)
	show_tab(_tab)


## "shirts" oder "skills"
func show_tab(key: String) -> void:
	_tab = key
	for k in _tabs:
		(_tabs[k] as Button).set_pressed_no_signal(k == key)
	var shirts := key == "shirts"
	_shirt_scroll.visible = shirts
	_info.visible = shirts
	_buy.visible = shirts
	_skill_scroll.visible = not shirts
	if shirts:
		_refresh()
	else:
		_selected = GameSettings.shirt      # Figur zeigt wieder, was sie trägt
		_refresh()
		_refresh_skills()


func _refresh_skills() -> void:
	_money.text = SaveGame.fmt_money(save.money)
	for c in _skill_list.get_children():
		c.queue_free()
	for d in Skills.DEFS:
		var key: String = d[0]
		var lv := Skills.level(save, key)
		var steps: int = d[3].size()
		var price := Skills.next_price(save, key)
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.1, 0.14)
		sb.border_color = ACCENT
		sb.border_width_left = 6
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", sb)
		_skill_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var name_l := Label.new()
		name_l.text = d[1]
		name_l.add_theme_font_size_override("font_size", 24)
		col.add_child(name_l)
		var info := Label.new()
		info.text = d[2]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 17)
		info.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
		col.add_child(info)
		# Stufen als Balken
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 6)
		col.add_child(bar)
		for i in steps:
			var seg := ColorRect.new()
			seg.custom_minimum_size = Vector2(38, 10)
			seg.color = ACCENT if i < lv else Color(0.28, 0.28, 0.34)
			bar.add_child(seg)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 64)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 22)
		b.text = "Maximum" if price < 0 else SaveGame.fmt_money(price)
		b.disabled = price < 0 or save.money < price
		b.pressed.connect(func():
			if Skills.buy(save, key):
				changed.emit()
				_refresh_skills())
		row.add_child(b)


func _process(delta: float) -> void:
	if _pivot:
		_pivot.rotation.y += delta * 0.8


func _refresh() -> void:
	_money.text = SaveGame.fmt_money(save.money)
	for c in _grid.get_children():
		c.queue_free()
	for i in GameSettings.SHIRTS.size():
		var idx := i
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := StyleBoxFlat.new()
		st.bg_color = GameSettings.SHIRTS[i]
		st.set_corner_radius_all(10)
		st.set_border_width_all(5 if i == _selected else 0)
		st.border_color = Color(1, 1, 1)
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, st)
		var tag := ""
		if i == GameSettings.shirt:
			tag = "trägst du"
		elif save.shirts.has(i):
			tag = "gekauft"
		else:
			tag = SaveGame.fmt_money(GameSettings.SHIRT_PRICES[i])
		b.text = "%s\n%s" % [GameSettings.SHIRT_NAMES[i], tag]
		b.add_theme_font_size_override("font_size", 17)
		var light_col: bool = GameSettings.SHIRTS[i].get_luminance() > 0.55
		var fc := Color(0.05, 0.05, 0.08) if light_col else Color(1, 1, 1)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, fc)
		b.pressed.connect(func():
			_selected = idx
			_refresh())
		_grid.add_child(b)
	# Figur mit dem gewählten Hemd
	if _person:
		_person.queue_free()
	_person = PersonModel.build(GameSettings.SHIRTS[_selected], Color(0.15, 0.15, 0.2))
	_pivot.add_child(_person)
	var price: int = GameSettings.SHIRT_PRICES[_selected]
	_info.text = "%s  ·  %s" % [GameSettings.SHIRT_NAMES[_selected], "schon in deinem Schrank" if save.shirts.has(_selected) else SaveGame.fmt_money(price)]
	if _selected == GameSettings.shirt:
		_buy.text = "Trägst du gerade"
		_buy.disabled = true
	elif save.shirts.has(_selected):
		_buy.text = "Anziehen"
		_buy.disabled = false
	else:
		_buy.text = "Kaufen und anziehen (%s)" % SaveGame.fmt_money(price)
		_buy.disabled = save.money < price


func _on_buy() -> void:
	if not save.shirts.has(_selected):
		var price: int = GameSettings.SHIRT_PRICES[_selected]
		if save.money < price:
			return
		save.money -= price
		save.shirts.append(_selected)
		changed.emit()
	GameSettings.shirt = _selected
	GameSettings.save_settings()
	save.save_game()
	shirt_changed.emit()
	_refresh()
