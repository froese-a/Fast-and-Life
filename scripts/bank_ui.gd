class_name BankUI
extends CanvasLayer
## Vegas Bank: Geld aufs Sparkonto einzahlen und abheben.

const TIP := "Wusstest du? Zinseszins: Du bekommst auch Zinsen auf deine alten Zinsen. Je länger, desto stärker wächst das Geld."

signal changed
signal closed

var bank: Bank
var save: SaveGame

var _money: Label
var _bank_info: Label
var _refresh_t := 0.0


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
	t.text = "VEGAS BANK"
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color(0.3, 0.75, 1.0))
	head.add_child(t)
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

	var page := _build_bank_page()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(page)

	var tip := Label.new()
	tip.add_theme_font_size_override("font_size", 16)
	tip.add_theme_color_override("font_color", Color(0.65, 0.75, 0.9))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.text = TIP
	root.add_child(tip)
	refresh()


func _process(delta: float) -> void:
	_refresh_t += delta
	if _refresh_t >= 1.0:
		_refresh_t = 0.0
		refresh()


func _build_bank_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	var t := Label.new()
	t.text = "Dein Sparkonto"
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


func refresh() -> void:
	_money.text = "Bargeld %s   " % SaveGame.fmt_money(save.money)
	var rate := (pow(1.0 + Bank.INTEREST, 60.0) - 1.0) * 100.0
	_bank_info.text = "Guthaben: %s\nZins: %s %% pro Minute Spielzeit, mit Zinseszins (ca. %.0f %% pro Stunde).\nGesamtvermögen: %s" % [
		SaveGame.fmt_money(int(save.savings)), SaveGame.fmt_decimal(Bank.INTEREST * 100.0), rate,
		SaveGame.fmt_money(save.money + int(save.savings))]


func _bank(v: int) -> void:
	match v:
		-1: bank.deposit(save.money)
		-2: bank.withdraw(int(save.savings))
		_:
			if v > 0:
				bank.deposit(v)
			else:
				bank.withdraw(-v)
	changed.emit()
	refresh()
