class_name OnlineHud
extends Control
## Chat im Bild: Sprechblase zum Schreiben und die letzten Zeilen. Geschrieben wird in einem
## Fenster der Webseite (web/online.js), dort klappt die Bildschirmtastatur.

const COLOR := Color(0.45, 0.8, 1.0)
const LINE_W := 400.0

var online: OnlinePlay
var _btn: Button
var _lines: VBoxContainer
var _drawn := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn = Button.new()
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.size = Vector2(60, 60)
	_btn.tooltip_text = "Chat (T)"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.14, 0.6)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(30)
	for st in ["normal", "hover", "pressed"]:
		_btn.add_theme_stylebox_override(st, sb)
	_btn.pressed.connect(func(): online.open_chat())
	add_child(_btn)
	var icon := Control.new()
	icon.size = _btn.size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func():
		var box := StyleBoxFlat.new()
		box.bg_color = COLOR
		box.set_corner_radius_all(7)
		icon.draw_style_box(box, Rect2(14, 17, 32, 22))
		icon.draw_colored_polygon(PackedVector2Array([Vector2(20, 37), Vector2(31, 37), Vector2(20, 46)]), COLOR)
		for x in [22, 30, 38]:
			icon.draw_circle(Vector2(x, 28), 2.4, Color(0.05, 0.08, 0.14)))
	_btn.add_child(icon)
	_lines = VBoxContainer.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", 2)
	add_child(_lines)


## Knopf an die Stelle des Handys. Zeilen: unter der Karte, mit Touch-Tasten dort rechts daneben
func place(at: Vector2, touch: bool) -> void:
	_btn.position = at
	_lines.position = Vector2(at.x + 122.0, 232.0) if touch else Vector2(20.0, 296.0)


func touch_rect() -> Rect2:
	return _btn.get_global_rect()


func _process(_delta: float) -> void:
	_btn.visible = online.state == "da"
	var key := ""
	for c in online.chat:
		key += "%s|%s|%f\n" % [c.name, c.text, c.t]
	if key == _drawn:
		return
	_drawn = key
	for l in _lines.get_children():
		_lines.remove_child(l)
		l.queue_free()
	for c in online.chat:
		var l := Label.new()
		l.text = "%s:  %s" % [c.name, c.text]
		l.custom_minimum_size.x = LINE_W
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", c.color)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 7)
		_lines.add_child(l)
