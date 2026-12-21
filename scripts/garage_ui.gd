class_name GarageUI
extends CanvasLayer
## Tuning-Garage "Turbo Garage": Teile einbauen, lackieren, reparieren.
## Jede Stufe macht das Auto stärker. Zu viel Tuning: nicht mehr straßenzugelassen (TÜV).

signal changed
signal closed

const PARTS := [
	["engine", "Motor", "Chip-Tuning, Turbo, Auspuff: mehr Leistung und Spitze", [3000, 7000, 15000]],
	["brakes", "Bremsen", "Sportbremse, Keramik: kürzerer Bremsweg", [1500, 3500, 7000]],
	["tires", "Reifen", "Sport, Semi-Slick, Rennreifen: mehr Grip", [1200, 3000, 6000]],
	["suspension", "Fahrwerk", "Federn, Dämpfer, Tieferlegung: stabiler in Kurven", [2000, 4500, 9000]],
	["weight", "Leichtbau", "Leichtbauteile, Rennsitze: weniger Gewicht", [4000, 10000]],
]
const COLORS := [Color(0.85, 0.06, 0.08), Color(0.95, 0.75, 0.15), Color(0.15, 0.35, 0.75), Color(0.1, 0.65, 0.3),
	Color(0.95, 0.95, 0.95), Color(0.08, 0.08, 0.1), Color(1.0, 0.3, 0.75), Color(0.95, 0.45, 0.1), Color(0.55, 0.2, 0.85)]
const PAINT_PRICE := 800
const TUV_LIMIT := 9      # mehr Stufen insgesamt: nicht straßenzugelassen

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


func _factor() -> float:
	return clampf(CarData.get_model(car_id).price / 48000.0, 0.4, 6.0)


func level_price(base: int) -> int:
	return int(round(base * _factor() / 50.0) * 50)


func repair_price() -> int:
	var d: float = save.damage.get(car_id, 0.0)
	if d <= 0.0:
		return 0
	return maxi(100, int(d * CarData.get_model(car_id).price * 0.002))


static func total_levels(tune: Dictionary) -> int:
	var n := 0
	for k in ["engine", "brakes", "tires", "suspension", "weight"]:
		n += int(tune.get(k, 0))
	return n


func refresh() -> void:
	_money.text = SaveGame.fmt_money(save.money) + "   "
	for c in _parts.get_children():
		c.queue_free()
	var tune := save.tune(car_id)
	for p in PARTS:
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
			var price := level_price(prices[lvl])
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
	_update_stats()
	_show.show_car(car_id, tune, save.damage.get(car_id, 0.0))


func _update_stats() -> void:
	var m := CarData.get_model(car_id)
	var tune := save.tune(car_id)
	var e: int = tune.get("engine", 0)
	var ps := int(m.ps * (1.0 + 0.12 * e))
	var top := int(m.top_kmh * (1.0 + 0.04 * e))
	var mass := int(m.mass * (1.0 - 0.05 * tune.get("weight", 0)))
	var d: float = save.damage.get(car_id, 0.0)
	var lv := total_levels(tune)
	var tuv := "TÜV: straßenzugelassen" if lv <= TUV_LIMIT else "TÜV: NICHT straßenzugelassen (im StVO-Modus drohen Kontrollen)"
	_stats.text = "Leistung %d PS  ·  Spitze %d km/h  ·  Gewicht %d kg  ·  Schaden %d %%\n%s" % [ps, top, mass, int(d), tuv]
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
	var tune := save.tune(car_id)
	tune[key] = int(tune.get(key, 0)) + 1
	save.save_game()
	changed.emit()
	refresh()


func _paint(col: Color) -> void:
	if save.money < PAINT_PRICE:
		return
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


## Was in ein Auto an Tuning investiert wurde (für den Wiederverkauf)
static func tuning_spent(id: String, tune: Dictionary) -> int:
	var factor := clampf(CarData.get_model(id).price / 48000.0, 0.4, 6.0)
	var sum := 0
	for p in PARTS:
		var lv := int(tune.get(p[0], 0))
		for i in mini(lv, p[3].size()):
			sum += int(round(p[3][i] * factor / 50.0) * 50)
	return sum
