class_name RaceUI
extends CanvasLayer
## Auswahl vor dem Rennen: 1 bis 5 Sterne mit Gegnern, Startgeld und Preisgeld.
## Karte antippen (oder Pfeile, A/D, Tasten 1 bis 5), dann "Rennen starten".

signal start_requested(stars: int)
signal closed

const ACCENT := Color(0.3, 1, 0.4)
const GOLD := Color(1, 0.8, 0.25)
const GREY := Color(0.68, 0.7, 0.78)

var save: SaveGame
var _selected := Race.DEFAULT_STARS
var _cards: Array[Button] = []
var _start: Button


func _ready() -> void:
	layer = 5
	_selected = save.race_stars
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.06, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	root.add_child(head)
	var title := _label("RENNEN WÄHLEN", 28, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_label(SaveGame.fmt_money(save.money), 24, Color(0.5, 1, 0.55)))
	var close := Button.new()
	close.text = "  X  "
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 26)
	close.custom_minimum_size = Vector2(64, 52)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	root.add_child(_label("%d Runden gegen %d Gegner. Mehr Sterne: schwerer, aber mehr Preisgeld." % [Race.LAPS, Race.BOTS], 19, GREY))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	root.add_child(row)
	for n in range(1, Race.LEVELS.size() + 1):
		var card := _card(n)
		row.add_child(card)
		_cards.append(card)

	_start = Button.new()
	_start.custom_minimum_size = Vector2(0, 68)
	_start.add_theme_font_size_override("font_size", 26)
	_start.pressed.connect(func(): start_requested.emit(_selected))
	root.add_child(_start)
	select(_selected)


func select(stars: int) -> void:
	_selected = clampi(stars, 1, Race.LEVELS.size())
	for i in _cards.size():
		_style_card(_cards[i], i + 1 == _selected)
	var fee: int = Race.level(_selected).fee
	var can_pay := save.money >= fee
	_start.disabled = not can_pay
	if can_pay:
		_start.text = "Rennen starten:  %s, Startgeld %s" % [Race.stars_text(_selected), SaveGame.fmt_money(fee)]
		_start.grab_focus()
	else:
		_start.text = "Zu wenig Geld für das Startgeld (%s)" % SaveGame.fmt_money(fee)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.physical_keycode - KEY_0
		if n >= 1 and n <= Race.LEVELS.size():
			_choose(n)
			return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("steer_left"):
		_choose(_selected - 1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("steer_right"):
		_choose(_selected + 1)


func _choose(stars: int) -> void:
	get_viewport().set_input_as_handled()
	select(stars)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("help"):
		closed.emit()


func _card(stars: int) -> Button:
	var lv := Race.level(stars)
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(func(): select(stars))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	box.add_child(StarRow.new(stars))
	_centered(box, lv.name, 28, Color.WHITE)
	_centered(box, lv.info, 17, CarData.RARITY_COLORS[stars - 1])
	_gap(box)
	_centered(box, "Sieg", 17, GREY)
	_centered(box, SaveGame.fmt_money(lv.prizes[0]), 32, GOLD)
	_centered(box, "2. Platz  %s" % SaveGame.fmt_money(lv.prizes[1]), 18, Color.WHITE)
	_centered(box, "3. Platz  %s" % SaveGame.fmt_money(lv.prizes[2]), 18, Color.WHITE)
	_gap(box)
	_centered(box, "Startgeld  %s" % SaveGame.fmt_money(lv.fee), 18,
		Color.WHITE if save.money >= lv.fee else Color(1, 0.45, 0.4))
	return card


func _style_card(card: Button, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.2, 0.14) if selected else Color(0.09, 0.09, 0.14)
	sb.border_color = ACCENT if selected else Color(0.25, 0.26, 0.34)
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(14)
	for s in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(s, sb)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _centered(box: VBoxContainer, text: String, size: int, col: Color) -> void:
	var l := _label(text, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)


func _gap(box: VBoxContainer) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 14)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(c)


## Fünf gezeichnete Sterne, davon count golden (die Schrift hat kein Sternzeichen)
class StarRow extends Control:
	var count := 1

	func _init(n: int) -> void:
		count = n
		custom_minimum_size = Vector2(0, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var step := minf(size.x / 5.0, 38.0)
		var x0 := size.x * 0.5 - step * 2.0
		for i in 5:
			var pts := PackedVector2Array()
			for k in 10:
				var r := step * (0.46 if k % 2 == 0 else 0.2)
				var a := -PI / 2.0 + k * PI / 5.0
				pts.append(Vector2(x0 + i * step, size.y * 0.5) + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, GOLD if i < count else Color(0.27, 0.28, 0.35))
