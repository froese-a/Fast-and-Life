class_name GarageUI
extends CanvasLayer
## Tuning-Garage "Turbo Garage": Leistung, Höchstgeschwindigkeit, Lack, Reifen und Federung.
## Zu viel Leistung und Tempo: nicht mehr straßenzugelassen (TÜV).

signal changed
signal closed

const COLORS := [Color(0.85, 0.06, 0.08), Color(0.95, 0.75, 0.15), Color(0.15, 0.35, 0.75), Color(0.1, 0.65, 0.3),
	Color(0.95, 0.95, 0.95), Color(0.08, 0.08, 0.1), Color(1.0, 0.3, 0.75), Color(0.95, 0.45, 0.1), Color(0.55, 0.2, 0.85)]
const PAINT_PRICE := 1600
const TUV_LIMIT := Tuning.TUV_LIMIT

var save: SaveGame
var car_id := ""

var _show: Showroom
var _money: Label
var _parts: VBoxContainer
var _stats: Label
var _repair: Button


func _ready() -> void:
	layer = 5
	car_id = save.current
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.02, 0.97)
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
	t.text = "TURBO GARAGE  ·  " + CarData.full_name(car_id)
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color(1, 0.55, 0.2))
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
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.custom_minimum_size = Vector2(560, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_parts = VBoxContainer.new()
	_parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parts.add_theme_constant_override("separation", 8)
	scroll.add_child(_parts)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_show = Showroom.new()
	_show.ring_color = Color(1, 0.55, 0.2)
	_show.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_show)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 18)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_stats)
	_repair = Button.new()
	_repair.custom_minimum_size = Vector2(0, 56)
	_repair.add_theme_font_size_override("font_size", 20)
	_repair.pressed.connect(_on_repair)
	right.add_child(_repair)
	refresh()


func level_price(base: int) -> int:
	return Tuning.price(car_id, base)


func repair_price() -> int:
	var d: float = save.damage.get(car_id, 0.0)
	if d <= 0.0:
		return 0
	return maxi(100, int(d * CarData.get_model(car_id).price * 0.002))


static func total_levels(tune: Dictionary) -> int:
	return Tuning.total_levels(tune)


func refresh() -> void:
	_money.text = SaveGame.fmt_money(save.money) + "   "
	var pct := Rewards.coupon_pct(save, "garage")
	if pct > 0:
		_money.text = "Gutschein -%d %%   " % pct + _money.text
	for c in _parts.get_children():
		c.queue_free()
	var tune := save.tune(car_id)
	for p in Tuning.PARTS:
		var key: String = p[0]
		var prices: Array = p[3]
		var lvl: int = tune.get(key, 0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := Label.new()
		info.text = "%s   Stufe %d/%d\n%s" % [p[1], lvl, prices.size(), p[2]]
		info.add_theme_font_size_override("font_size", 17)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 60)
		b.add_theme_font_size_override("font_size", 18)
		if lvl >= prices.size():
			b.text = "Maximal"
			b.disabled = true
		else:
			var price := Rewards.garage_price(save, level_price(prices[lvl]))
			b.text = "Stufe %d\n%s" % [lvl + 1, SaveGame.fmt_money(price)]
			b.disabled = save.money < price
			b.pressed.connect(func(): _buy(key, price))
		row.add_child(b)
		_parts.add_child(row)
	# Lack
	var paint_row := HBoxContainer.new()
	paint_row.add_theme_constant_override("separation", 6)
	var pl := Label.new()
	pl.text = "Lack (%s)" % SaveGame.fmt_money(PAINT_PRICE)
	pl.add_theme_font_size_override("font_size", 17)
	pl.custom_minimum_size = Vector2(130, 0)
	paint_row.add_child(pl)
	for col in COLORS:
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(42, 42)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(21)
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 1, 1, 0.6)
		cb.add_theme_stylebox_override("normal", sb)
		cb.add_theme_stylebox_override("hover", sb)
		cb.add_theme_stylebox_override("pressed", sb)
		cb.disabled = save.money < PAINT_PRICE
		cb.pressed.connect(func(): _paint(col))
		paint_row.add_child(cb)
	_parts.add_child(paint_row)
	_reward_rows()
	# Reifen und Federung: kaufen und dann auswählen, was eingebaut ist
	if not CarData.is_hover(car_id):
		_choice_section("Reifen", Tuning.TIRES, Tuning.tires_on(tune), Tuning.tires_owned(tune), "tires")
	_choice_section("Federung", Tuning.SUSPENSIONS, Tuning.susp_on(tune), Tuning.susp_owned(tune), "susp")
	_update_stats()
	_show.show_car(car_id, tune, save.damage.get(car_id, 0.0))


## Liste zum Kaufen und Umbauen (Reifen, Federung). key: "tires" oder "susp"
func _choice_section(title: String, list: Array, on: String, owned: Array, key: String) -> void:
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 20)
	_parts.add_child(tl)
	for t in list:
		var tid: String = t[0]
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		var info2 := Label.new()
		info2.text = "%s%s\n%s" % [t[1], "  (eingebaut)" if tid == on else "", t[2]]
		info2.add_theme_font_size_override("font_size", 17)
		info2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if tid == on:
			info2.add_theme_color_override("font_color", Color(0.5, 1, 0.55))
		row2.add_child(info2)
		var b2 := Button.new()
		b2.custom_minimum_size = Vector2(170, 60)
		b2.add_theme_font_size_override("font_size", 18)
		if tid == on:
			b2.text = "Eingebaut"
			b2.disabled = true
		elif owned.has(tid):
			b2.text = "Einbauen" if key == "susp" else "Aufziehen"
			b2.pressed.connect(func(): _mount(key, tid))
		else:
			var tp := Rewards.garage_price(save, level_price(t[3]))
			b2.text = "Kaufen\n%s" % SaveGame.fmt_money(tp)
			b2.disabled = save.money < tp
			b2.pressed.connect(func(): _buy_choice(key, tid, tp))
		row2.add_child(b2)
		_parts.add_child(row2)


## Sonderlacke und Unterbodenbeleuchtung (Belohnungen aus Missionen und Tagesaufgaben)
func _reward_rows() -> void:
	var q := Rewards.data(save)
	if not q.paints.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var l := Label.new()
		l.text = "Sonderlack"
		l.add_theme_font_size_override("font_size", 17)
		l.custom_minimum_size = Vector2(130, 0)
		row.add_child(l)
		for p in Rewards.PAINTS:
			if q.paints.has(p[0]):
				var col: Color = p[2]
				row.add_child(_swatch(col, func(): _paint(col, true), p[1]))
		_parts.add_child(row)
	if not q.glows.is_empty():
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 6)
		var l2 := Label.new()
		l2.text = "Unterboden"
		l2.add_theme_font_size_override("font_size", 17)
		l2.custom_minimum_size = Vector2(130, 0)
		row2.add_child(l2)
		var on := String(save.tune(car_id).get("glow", ""))
		row2.add_child(_swatch(Color(0.12, 0.12, 0.14), func(): _set_glow(""), "Aus", on == ""))
		for g in Rewards.GLOWS:
			if q.glows.has(g[0]):
				var gid: String = g[0]
				var gc: Color = g[2] if gid != "rainbow" else Color(1, 0.4, 0.8)
				row2.add_child(_swatch(gc, func(): _set_glow(gid), g[1], on == gid))
		_parts.add_child(row2)


func _swatch(col: Color, cb: Callable, tip: String, selected := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(42, 42)
	b.tooltip_text = tip
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(21)
	sb.set_border_width_all(4 if selected else 2)
	sb.border_color = Color(0.5, 1, 0.55) if selected else Color(1, 1, 1, 0.6)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(cb)
	return b


func _set_glow(gid: String) -> void:
	var tune := save.tune(car_id)
	if gid == "":
		tune.erase("glow")
	else:
		tune["glow"] = gid
	save.save_game()
	changed.emit()
	refresh()


func _update_stats() -> void:
	var m := CarData.get_model(car_id)
	var tune := save.tune(car_id)
	var ps := int(m.ps * (1.0 + 0.12 * int(tune.get("power", 0))))
	var top := int(m.top_kmh * (1.0 + 0.05 * int(tune.get("speed", 0))))
	var hp := int(round((1.0 / Tuning.damage_factor(tune) - 1.0) * 100.0))
	var d: float = save.damage.get(car_id, 0.0)
	var lv := total_levels(tune)
	var tuv := "TÜV: straßenzugelassen" if lv <= TUV_LIMIT else "TÜV: NICHT straßenzugelassen (im StVO-Modus drohen Kontrollen)"
	var tire_name := ""
	for t in Tuning.TIRES:
		if t[0] == Tuning.tires_on(tune):
			tire_name = t[1]
	if CarData.is_hover(car_id):
		tire_name = "ohne Reifen"
	var susp_name := ""
	for t in Tuning.SUSPENSIONS:
		if t[0] == Tuning.susp_on(tune):
			susp_name = t[1]
	var off := int(round(Tuning.offroad(car_id, tune) * 100.0))
	_stats.text = "Leistung %d PS  ·  Spitze %d km/h  ·  Haltbarkeit +%d %%  ·  %s  ·  %s  ·  Gelände %d %%  ·  Schaden %d %%\n%s" % [ps, top, hp, tire_name, susp_name, off, int(d), tuv]
	var rp := repair_price()
	if rp == 0:
		_repair.text = "Kein Schaden"
		_repair.disabled = true
	else:
		_repair.text = "Reparieren für %s" % SaveGame.fmt_money(rp)
		_repair.disabled = save.money < rp


func _buy(key: String, price: int) -> void:
	if save.money < price:
		return
	save.money -= price
	Rewards.use_coupon(save, "garage")
	var tune := save.tune(car_id)
	tune[key] = int(tune.get(key, 0)) + 1
	save.save_game()
	changed.emit()
	refresh()


func _paint(col: Color, free := false) -> void:
	if save.money < PAINT_PRICE and not free:
		return
	if not free:
		save.money -= PAINT_PRICE
	save.tune(car_id)["color"] = col
	save.save_game()
	changed.emit()
	refresh()


func _on_repair() -> void:
	var rp := repair_price()
	if rp == 0 or save.money < rp:
		return
	save.money -= rp
	save.damage[car_id] = 0.0
	save.save_game()
	changed.emit()
	refresh()


func _buy_choice(key: String, tid: String, price: int) -> void:
	if save.money < price:
		return
	save.money -= price
	Rewards.use_coupon(save, "garage")
	var tune := save.tune(car_id)
	var owned: Array = tune.get(key + "_owned", ["standard"]).duplicate()
	owned.append(tid)
	tune[key + "_owned"] = owned
	tune[key] = tid
	save.save_game()
	changed.emit()
	refresh()


func _mount(key: String, tid: String) -> void:
	save.tune(car_id)[key] = tid
	save.save_game()
	changed.emit()
	refresh()
