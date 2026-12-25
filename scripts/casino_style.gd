class_name CasinoStyle
extends RefCounted
## Gemeinsames Aussehen der Kasino-Menüs: Farben, Schrift und Tasten.

const NIGHT := Color("1b0d2e")
const PLUM := Color("2f1845")
const PLUM_LIGHT := Color("4a2a66")
const GOLD := Color("f5bf4f")
const IVORY := Color("fff1d6")
const SAND := Color("d9bfae")
const MINT := Color("86ebb4")

const DISPLAY := preload("res://assets/ui/casino/unbounded_600.ttf")
const DUNES := preload("res://assets/ui/casino/dunes.svg")


static func box(col: Color, radius := 14, border := Color.TRANSPARENT, border_w := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func theme() -> Theme:
	var t := Theme.new()
	t.set_stylebox("normal", "Button", box(PLUM, 14, PLUM_LIGHT, 2))
	t.set_stylebox("hover", "Button", box(PLUM.lightened(0.08), 14, GOLD.darkened(0.2), 2))
	t.set_stylebox("pressed", "Button", box(NIGHT, 14, GOLD, 2))
	t.set_stylebox("disabled", "Button", box(Color(PLUM, 0.5), 14))
	var focus := box(Color.TRANSPARENT, 16, IVORY, 2)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", IVORY)
	t.set_color("font_hover_color", "Button", IVORY)
	t.set_color("font_focus_color", "Button", IVORY)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(IVORY, 0.35))
	t.set_color("font_color", "Label", IVORY)
	return t


## Reiter oben: der aktive ist golden gefüllt
static func style_tab(b: Button, active: bool) -> void:
	for st in ["normal", "hover", "pressed"]:
		var sb := box(GOLD, 20) if active else box(Color(1, 1, 1, 0.08 if st != "normal" else 0.0), 20)
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, NIGHT if active else IVORY)


static func label(text: String, size: int, col := IVORY, display := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if display:
		l.add_theme_font_override("font", DISPLAY)
	return l
