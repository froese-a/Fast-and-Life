class_name ExchangeUI
extends CanvasLayer
## Vegas Exchange: Aktien kaufen und verkaufen, Kursdiagramm, Sparkonto.

signal changed
signal closed

var market: Market
var save: SaveGame
var selected := Market.INDEX

var _money: Label
var _list: VBoxContainer
var _chart: Control
var _title: Label
var _detail: Label
var _news: Label
var _tip: Label
var _stock_page: Control
var _bank_page: Control
var _bank_info: Label
var _trade_buttons := {}


func _ready() -> void:
	layer = 5
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	root.add_child(head)
	var t := Label.new()
	t.text = "VEGAS EXCHANGE"
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color(0.3, 0.75, 1.0))
	head.add_child(t)
	for tab in [["Aktien", true], ["Sparkonto", false]]:
		var b := Button.new()
		b.text = "  %s  " % tab[0]
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 20)
		var stocks: bool = tab[1]
		b.pressed.connect(func(): _show_page(stocks))
		head.add_child(b)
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

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pages)
	_stock_page = _build_stock_page()
	pages.add_child(_stock_page)
	_bank_page = _build_bank_page()
	pages.add_child(_bank_page)

	_news = Label.new()
	_news.add_theme_font_size_override("font_size", 17)
	_news.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	root.add_child(_news)
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 16)
	_tip.add_theme_color_override("font_color", Color(0.65, 0.75, 0.9))
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.text = market.next_tip()
	root.add_child(_tip)

	market.ticked.connect(refresh)
	_show_page(true)


func _build_stock_page() -> Control:
	var body := HBoxContainer.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("separation", 14)
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.custom_minimum_size = Vector2(330, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	right.add_child(_title)
	_chart = Control.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.custom_minimum_size = Vector2(0, 160)
	_chart.draw.connect(_draw_chart)
	right.add_child(_chart)
	_detail = Label.new()
	_detail.add_theme_font_size_override("font_size", 18)
	right.add_child(_detail)
	var trade := HBoxContainer.new()
	trade.add_theme_constant_override("separation", 8)
	right.add_child(trade)
	for spec in [["buy1", "Kaufe 1"], ["buy10", "Kaufe 10"], ["buymax", "Kaufe max"],
			["sell1", "Verkaufe 1"], ["sellall", "Alle verkaufen"]]:
		var b := Button.new()
		b.text = spec[1]
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		var key: String = spec[0]
		b.pressed.connect(func(): _trade(key))
		trade.add_child(b)
		_trade_buttons[key] = b
	return body


func _build_bank_page() -> Control:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 14)
	var t := Label.new()
	t.text = "Sparkonto bei der Vegas Exchange Bank"
	t.add_theme_font_size_override("font_size", 26)
	box.add_child(t)
	_bank_info = Label.new()
	_bank_info.add_theme_font_size_override("font_size", 20)
	_bank_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_bank_info)
	for row in [[["Einzahlen 1.000 $", 1000], ["Einzahlen 10.000 $", 10000], ["Alles einzahlen", -1]],
			[["Abheben 1.000 $", -1000], ["Abheben 10.000 $", -10000], ["Alles abheben", -2]]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		box.add_child(h)
		for spec in row:
			var b := Button.new()
			b.text = spec[0]
			b.custom_minimum_size = Vector2(0, 60)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 20)
			var v: int = spec[1]
			b.pressed.connect(func(): _bank(v))
			h.add_child(b)
	return box


func _show_page(stocks: bool) -> void:
	_stock_page.visible = stocks
	_bank_page.visible = not stocks
	refresh()


func refresh() -> void:
	if _list == null:
		return
	_money.text = "Bargeld %s   " % SaveGame.fmt_money(save.money)
	for c in _list.get_children():
		c.queue_free()
	for sym in Market.symbols():
		var inf := Market.info(sym)
		var ch := market.change(sym)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 60)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var own := market.owned(sym)
		b.text = ("  %s  %s\n  %s $   %s%s %%%s" % [sym, inf[1], _d(market.price(sym)),
			"+" if ch >= 0 else "", _d(ch, 1), ("   ·  %d Stück" % own) if own > 0 else ""])
		b.add_theme_font_size_override("font_size", 17)
		var col := Color(0.45, 1, 0.55) if ch >= 0 else Color(1, 0.45, 0.4)
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", col.lightened(0.3))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.12, 0.16) if sym != selected else Color(0.14, 0.2, 0.3)
		sb.set_corner_radius_all(8)
		sb.border_color = Color(0.3, 0.75, 1.0)
		sb.set_border_width_all(2 if sym == selected else 0)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.pressed.connect(_pick.bind(sym))
		_list.add_child(b)
	var inf2 := Market.info(selected)
	var p := market.price(selected)
	_title.text = "%s  ·  %s  ·  %s $" % [inf2[1], inf2[2], _d(p)]
	var own2 := market.owned(selected)
	var div := ("Dividende %s %%" % _d(inf2[6] * 100.0, 1)) if inf2[6] > 0.0 else "keine Dividende"
	if own2 > 0:
		var now := int(own2 * p)
		var diff := now - market.cost(selected)
		_detail.text = "Du hast %d Stück, wert %s  ·  %s %s  ·  %s" % [own2, SaveGame.fmt_money(now),
			"Gewinn" if diff >= 0 else "Verlust", SaveGame.fmt_money(absi(diff)), div]
	else:
		_detail.text = "Du hast keine Aktien davon  ·  %s  ·  Gebühr %d $ pro Order" % [div, Market.FEE]
	var mb := market.max_buy(selected)
	_trade_buttons["buy1"].disabled = mb < 1
	_trade_buttons["buy10"].disabled = mb < 10
	_trade_buttons["buymax"].disabled = mb < 1
	_trade_buttons["sell1"].disabled = own2 < 1
	_trade_buttons["sellall"].disabled = own2 < 1
	_chart.queue_redraw()
	var rate := (pow(1.0 + Market.INTEREST, 60.0) - 1.0) * 100.0
	_bank_info.text = "Guthaben: %s\nZins: %s %% pro Minute Spielzeit, mit Zinseszins (ca. %.0f %% pro Stunde).\nAktien im Depot: %s\nGesamtvermögen: %s" % [
		SaveGame.fmt_money(int(save.savings)), _d(Market.INTEREST * 100.0), rate,
		SaveGame.fmt_money(market.portfolio_value()),
		SaveGame.fmt_money(save.money + int(save.savings) + market.portfolio_value())]
	_news.text = ("Nachricht: " + market.last_news) if market.last_news != "" else "Keine neuen Nachrichten."


func _trade(key: String) -> void:
	var ok := false
	match key:
		"buy1": ok = market.buy(selected, 1)
		"buy10": ok = market.buy(selected, 10)
		"buymax": ok = market.buy(selected, market.max_buy(selected))
		"sell1": ok = market.sell(selected, 1)
		"sellall": ok = market.sell(selected, market.owned(selected))
	if ok:
		_tip.text = market.next_tip()
		changed.emit()
	refresh()


func _bank(v: int) -> void:
	match v:
		-1: market.deposit(save.money)
		-2: market.withdraw(int(save.savings))
		_:
			if v > 0:
				market.deposit(v)
			else:
				market.withdraw(-v)
	changed.emit()
	refresh()


func _draw_chart() -> void:
	var h := market.history(selected)
	var r := Rect2(Vector2.ZERO, _chart.size)
	_chart.draw_rect(r, Color(0.06, 0.08, 0.11))
	if h.size() < 2:
		return
	var lo: float = h.min()
	var hi: float = h.max()
	if hi - lo < 0.01:
		hi = lo + 1.0
	var pad := 10.0
	var pts := PackedVector2Array()
	for i in h.size():
		var x: float = pad + (r.size.x - 2 * pad) * i / (h.size() - 1)
		var y: float = pad + (r.size.y - 2 * pad) * (1.0 - (h[i] - lo) / (hi - lo))
		pts.append(Vector2(x, y))
	# Linie, die zeigt, zu welchem Durchschnittspreis du gekauft hast
	var own := market.owned(selected)
	if own > 0:
		var avg := float(market.cost(selected)) / own
		if avg >= lo and avg <= hi:
			var y2: float = pad + (r.size.y - 2 * pad) * (1.0 - (avg - lo) / (hi - lo))
			_chart.draw_dashed_line(Vector2(pad, y2), Vector2(r.size.x - pad, y2), Color(1, 0.85, 0.3, 0.7), 2.0, 8.0)
	var up: bool = h[-1] >= h[0]
	_chart.draw_polyline(pts, Color(0.4, 1, 0.55) if up else Color(1, 0.45, 0.4), 3.0, true)
	var font := ThemeDB.fallback_font
	_chart.draw_string(font, Vector2(pad + 4, pad + 16), _d(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.7, 0.75))
	_chart.draw_string(font, Vector2(pad + 4, r.size.y - pad - 4), _d(lo), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.7, 0.75))


func _pick(sym: String) -> void:
	selected = sym
	refresh()


## Kommazahl auf Deutsch: 12.5 -> "12,50"
static func _d(v: float, digits := 2) -> String:
	return (("%." + str(digits) + "f") % v).replace(".", ",")
