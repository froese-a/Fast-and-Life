class_name HangarUI
extends CanvasLayer
## Menü im eigenen Hangar: geklautes Boot behalten oder verkaufen, eigene Boote ins Wasser
## lassen, eigene Fluggeräte nehmen, mehr Plätze bauen.

signal launch_requested(index: int)
signal craft_requested(kind: String)
signal keep_requested
signal sell_hot_requested
signal changed
signal closed

var save: SaveGame
var hangar: Hangar
var hot: Boat                  ## Boot, mit dem man gerade am Anleger liegt (oder null)
var selected := ""             ## "hot", "b0".."b5", "heli", "seaplane"

var _list: VBoxContainer
var _money: Label
var _title: Label
var _info: Label
var _go: Button
var _sell: Button
var _slots: Button
var _show: Showroom


func _ready() -> void:
	layer = 5
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.04, 0.97)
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
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := _label(30, Hangar.COLOR)
	t.text = "MEIN HANGAR"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_money = _label(26, Color(0.5, 1, 0.55))
	head.add_child(_money)
	var close := _button(26, Vector2(64, 52), func(): closed.emit())
	close.text = "  X  "
	head.add_child(close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_slots = _button(18, Vector2(0, 56), _buy_slot)
	left.add_child(_slots)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	_title = _label(30, Color.WHITE)
	right.add_child(_title)
	_show = Showroom.new()
	_show.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_show.custom_minimum_size = Vector2(0, 220)
	right.add_child(_show)
	_info = _label(18, Color(0.85, 0.87, 0.92))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	right.add_child(row)
	_go = _button(24, Vector2(0, 64), _on_go)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_go)
	_sell = _button(24, Vector2(0, 64), _on_sell)
	_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_sell)
	refresh()


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(size: int, min_size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	return b


## Alle Einträge: [Schlüssel, Art, Farbe, Name, Zusatz]
func _entries() -> Array:
	var out := []
	if hot != null:
		out.append(["hot", hot.kind, hot.color, Hangar.boat_name(hot.kind), "gerade geklaut"])
	for k in save.hangar.boats.size():
		var e: Dictionary = save.hangar.boats[k]
		var out_now: bool = hangar.boat_out != null and hangar.out_index == k
		out.append(["b%d" % k, e.kind, Color.html(e.color), Hangar.boat_name(e.kind), "im Wasser" if out_now else "im Hangar"])
	for kind: String in save.hangar.craft:
		out.append([kind, kind, Color.html(save.hangar.craft[kind]), Aircraft.KINDS[kind].name, "steht bereit"])
	return out


func refresh() -> void:
	if _list == null:
		return
	_money.text = SaveGame.fmt_money(save.money) + "   "
	for c in _list.get_children():
		c.queue_free()
	var all := _entries()
	if not all.any(func(e): return e[0] == selected):
		selected = all[0][0] if not all.is_empty() else ""
	for e in all:
		var col: Color = Color(1, 0.5, 0.35) if e[0] == "hot" else Hangar.COLOR
		var key: String = e[0]
		var b := _button(19, Vector2(0, 66), func():
			selected = key
			refresh())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "  %s\n  %s" % [e[3], e[4]]
		b.add_theme_color_override("font_color", col.lightened(0.2))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.24, 0.2, 0.12) if key == selected else Color(0.1, 0.1, 0.14)
		sb.border_color = col
		sb.set_border_width_all(2 if key == selected else 0)
		sb.border_width_left = 6
		sb.set_corner_radius_all(8)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		_list.add_child(b)
		if key == selected:
			_details(e)
	for i in int(save.hangar.slots) - save.hangar.boats.size():
		var free := _label(18, Color(0.45, 0.45, 0.5))
		free.text = "    freier Bootsplatz"
		free.custom_minimum_size = Vector2(0, 40)
		_list.add_child(free)
	for kind: String in Hangar.CRAFT_SPOTS:
		if not save.hangar.craft.has(kind):
			var free := _label(18, Color(0.45, 0.45, 0.5))
			free.text = "    Platz für: %s" % Aircraft.KINDS[kind].name
			free.custom_minimum_size = Vector2(0, 40)
			_list.add_child(free)
	if int(save.hangar.slots) >= Hangar.MAX_SLOTS:
		_slots.text = "Alle %d Bootsplätze ausgebaut" % Hangar.MAX_SLOTS
		_slots.disabled = true
	else:
		var sp := Hangar.slot_price(save.hangar.slots)
		_slots.text = "Bootsplatz %d dazubauen: %s" % [int(save.hangar.slots) + 1, SaveGame.fmt_money(sp)]
		_slots.disabled = save.money < sp
	if all.is_empty():
		_title.text = "Noch leer"
		_info.text = "Klau ein Boot: Am Hafen und auf den Seen liegen Jetskis, Sportboote und Yachten mit Schloss. Bring es hierher ans Wasser, dann kannst du es behalten oder verkaufen. Hubschrauber und Wasserflugzeug landest du in der Nähe und stellst sie ab."
		_show.visible = false
	else:
		_show.visible = true
	_go.visible = not all.is_empty()
	_sell.visible = not all.is_empty()


func _details(e: Array) -> void:
	_title.text = e[3]
	_show.show_model(Hangar.show_model(e[1], e[2]))
	_go.disabled = false
	if e[0] == "hot":
		_info.text = "Bootsplätze %d/%d belegt. Behalten kostet nichts, das Boot steht dann immer hier." % [save.hangar.boats.size(), int(save.hangar.slots)]
		_go.text = "Hangar ist voll" if hangar.full() else "Behalten"
		_go.disabled = hangar.full()
		_sell.text = "Verkaufen für %s" % SaveGame.fmt_money(Hangar.sell_price(e[1]))
	elif e[1] in ["heli", "seaplane"]:
		_info.text = "Steht immer an deinem Hangar, auch nach einem Absturz."
		_go.text = "Einsteigen"
		_sell.text = "Weggeben"
	else:
		_info.text = "Bootsplätze %d/%d belegt. Lässt du das Boot irgendwo liegen, kommt es von selbst zurück." % [save.hangar.boats.size(), int(save.hangar.slots)]
		_go.text = "Losfahren"
		_sell.text = "Verkaufen für %s" % SaveGame.fmt_money(Hangar.sell_price(e[1]))


func _on_go() -> void:
	if selected == "hot":
		keep_requested.emit()
	elif selected.begins_with("b"):
		launch_requested.emit(int(selected.substr(1)))
	else:
		craft_requested.emit(selected)


func _on_sell() -> void:
	if selected == "hot":
		sell_hot_requested.emit()
		return
	if selected.begins_with("b"):
		var i := int(selected.substr(1))
		save.money += Hangar.sell_price(save.hangar.boats[i].kind)
		hangar.remove_boat(i)
	else:
		hangar.remove_craft(selected)
	save.save_game()
	changed.emit()
	refresh()


func _buy_slot() -> void:
	var sp := Hangar.slot_price(save.hangar.slots)
	if save.money < sp or int(save.hangar.slots) >= Hangar.MAX_SLOTS:
		return
	save.money -= sp
	save.hangar.slots = int(save.hangar.slots) + 1
	save.save_game()
	changed.emit()
	refresh()
