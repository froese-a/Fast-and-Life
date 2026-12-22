class_name HomeUI
extends CanvasLayer
## "Dein Autohaus": deine Sammlung. Autos ansehen, fahren, verkaufen,
## mehr Stellplätze kaufen.

signal select_requested(model_id: String)
signal changed
signal closed

const SELL_SHARE := 0.6        ## Verkauf: 60 % vom Neupreis
const TUNING_SHARE := 0.5      ## plus die Hälfte vom Tuning
const MAX_SLOTS := 10

var save: SaveGame
var selected := ""

var _list: VBoxContainer
var _money: Label
var _title: Label
var _rarity: Label
var _info: Label
var _drive: Button
var _sell: Button
var _slots: Button
var _show: Showroom


static func sell_price(save: SaveGame, id: String) -> int:
	var m := CarData.get_model(id)
	var dmg: float = save.damage.get(id, 0.0)
	var v: float = m.price * SELL_SHARE + Tuning.spent(id, save.tuning.get(id, {})) * TUNING_SHARE
	v *= 1.0 - clampf(dmg / 100.0, 0.0, 1.0) * 0.5
	return int(round(v / 50.0) * 50)


static func slot_price(slots: int) -> int:
	return 15000 * (slots - 3)


func _ready() -> void:
	layer = 5
	if selected == "" or not save.owned.has(selected):
		selected = save.current
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.05, 0.97)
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
	var t := Label.new()
	t.text = "DEIN AUTOHAUS"
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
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
	_slots = Button.new()
	_slots.custom_minimum_size = Vector2(0, 56)
	_slots.add_theme_font_size_override("font_size", 18)
	_slots.pressed.connect(_buy_slot)
	left.add_child(_slots)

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
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	right.add_child(buttons)
	_drive = Button.new()
	_drive.custom_minimum_size = Vector2(0, 64)
	_drive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drive.add_theme_font_size_override("font_size", 24)
	_drive.pressed.connect(func(): select_requested.emit(selected))
	buttons.add_child(_drive)
	_sell = Button.new()
	_sell.custom_minimum_size = Vector2(0, 64)
	_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell.add_theme_font_size_override("font_size", 24)
	_sell.pressed.connect(_on_sell)
	buttons.add_child(_sell)
	refresh()


func refresh() -> void:
	if _list == null:
		return
	if not save.owned.has(selected):
		selected = save.current
	_money.text = SaveGame.fmt_money(save.money) + "   "
	for c in _list.get_children():
		c.queue_free()
	var total := 0
	for id in save.owned:
		total += sell_price(save, id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 66)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var lv := Tuning.total_levels(save.tuning.get(id, {}))
		var extra := ("  ·  Tuning %d" % lv) if lv > 0 else ""
		if id == save.current:
			extra += "  ·  fährst du"
		b.text = "  %s\n  %s%s" % [CarData.full_name(id), CarData.rarity_name(id), extra]
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", CarData.rarity_color(id))
		b.add_theme_color_override("font_hover_color", CarData.rarity_color(id).lightened(0.3))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.1, 0.14) if id != selected else Color(0.24, 0.2, 0.12)
		sb.border_color = CarData.rarity_color(id)
		sb.set_border_width_all(2 if id == selected else 0)
		sb.border_width_left = 6
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.pressed.connect(func(): _select(id))
		_list.add_child(b)
	# Freie Stellplätze anzeigen
	for i in save.garage_slots - save.owned.size():
		var free := Label.new()
		free.text = "    freier Stellplatz"
		free.custom_minimum_size = Vector2(0, 40)
		free.add_theme_color_override("font_color", Color(0.45, 0.45, 0.5))
		_list.add_child(free)
	if save.garage_slots >= MAX_SLOTS:
		_slots.text = "Alle %d Stellplätze ausgebaut" % MAX_SLOTS
		_slots.disabled = true
	else:
		var sp := slot_price(save.garage_slots)
		_slots.text = "Stellplatz %d dazubauen: %s" % [save.garage_slots + 1, SaveGame.fmt_money(sp)]
		_slots.disabled = save.money < sp
	_update_details(total)


func _select(id: String) -> void:
	selected = id
	refresh()


func _update_details(total: int) -> void:
	var id := selected
	_title.text = CarData.full_name(id)
	_rarity.text = CarData.rarity_name(id).to_upper()
	_rarity.add_theme_color_override("font_color", CarData.rarity_color(id))
	var dmg: float = save.damage.get(id, 0.0)
	_info.text = "Stellplätze %d/%d  ·  Wert deiner Sammlung %s\nTuning-Stufen %d  ·  Schaden %d %%  ·  Neupreis %s" % [
		save.owned.size(), save.garage_slots, SaveGame.fmt_money(total),
		Tuning.total_levels(save.tuning.get(id, {})), int(dmg), SaveGame.fmt_money(CarData.get_model(id).price)]
	_drive.text = "Fährst du gerade" if id == save.current else "Fahren"
	_drive.disabled = id == save.current
	_sell.text = "Verkaufen für %s" % SaveGame.fmt_money(sell_price(save, id))
	# Das Auto, das du fährst, kannst du nicht verkaufen
	_sell.disabled = id == save.current or save.owned.size() <= 1
	_show.show_car(id, save.tuning.get(id, {}), dmg)


func _on_sell() -> void:
	var id := selected
	if id == save.current or not save.owned.has(id):
		return
	save.money += sell_price(save, id)
	save.owned.erase(id)
	save.tuning.erase(id)
	save.damage.erase(id)
	save.save_game()
	selected = save.current
	changed.emit()
	refresh()


func _buy_slot() -> void:
	var sp := slot_price(save.garage_slots)
	if save.money < sp or save.garage_slots >= MAX_SLOTS:
		return
	save.money -= sp
	save.garage_slots += 1
	save.save_game()
	changed.emit()
	refresh()
