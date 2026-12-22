class_name Phone
extends Control
## Handy oben links neben der Pause-Taste. Börsennachrichten landen hier statt als Einblendung.
## Ein roter Punkt zeigt ungelesene Nachrichten. Antippen öffnet das Handy, nochmal antippen schließt es.

const MAX_NEWS := 20

var news: Array = []          ## [{text, color, time}], neueste zuerst
var unread := 0
var _btn: Button
var _icon: Control
var _panel: PanelContainer
var _list: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn = Button.new()
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.size = Vector2(60, 60)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.14, 0.6)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(30)
	for st in ["normal", "hover", "pressed"]:
		_btn.add_theme_stylebox_override(st, sb)
	_btn.pressed.connect(toggle)
	add_child(_btn)
	_icon = Control.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size = Vector2(60, 60)
	_icon.draw.connect(_draw_icon)
	_btn.add_child(_icon)

	_panel = PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.05, 0.06, 0.09, 0.94)
	ps.border_color = Color(0.75, 0.78, 0.85)
	ps.set_border_width_all(4)
	ps.set_corner_radius_all(26)
	ps.content_margin_left = 18
	ps.content_margin_right = 18
	ps.content_margin_top = 16
	ps.content_margin_bottom = 22
	_panel.add_theme_stylebox_override("panel", ps)
	_panel.position = Vector2(0, 72)
	_panel.size = Vector2(320, 460)
	_panel.custom_minimum_size = Vector2(320, 460)
	_panel.visible = false
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Label.new()
	t.text = "Vegas Exchange"
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.5, 0.85, 1))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = " X "
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(toggle)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_refresh()


## Neue Nachricht aufs Handy
func add_news(text: String, col := Color(1, 1, 1)) -> void:
	news.push_front({"text": text, "color": col, "time": Time.get_time_string_from_system().substr(0, 5)})
	if news.size() > MAX_NEWS:
		news.resize(MAX_NEWS)
	if not _panel.visible:
		unread += 1
	_refresh()


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		unread = 0
	_refresh()


## Bereich, der Fingertipps abfängt (damit die Kamera sich dabei nicht dreht)
func touch_rect() -> Rect2:
	var r := _btn.get_global_rect()
	if _panel.visible:
		r = r.merge(_panel.get_global_rect())
	return r


func _refresh() -> void:
	_icon.queue_redraw()
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	if news.is_empty():
		var e := Label.new()
		e.text = "Noch keine Nachrichten."
		e.add_theme_font_size_override("font_size", 16)
		e.add_theme_color_override("font_color", Color(0.6, 0.62, 0.68))
		_list.add_child(e)
		return
	for n in news:
		var l := Label.new()
		l.text = "%s  %s" % [n.time, n.text]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(270, 0)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", n.color)
		_list.add_child(l)


func _draw_icon() -> void:
	# Kleines Handy: Gehäuse, Bildschirm, Knopf
	var c := Vector2(30, 30)
	_icon.draw_rect(Rect2(c + Vector2(-11, -17), Vector2(22, 34)), Color(0.92, 0.93, 0.96), true)
	_icon.draw_rect(Rect2(c + Vector2(-8, -13), Vector2(16, 23)), Color(0.2, 0.45, 0.8), true)
	_icon.draw_circle(c + Vector2(0, 13.5), 1.8, Color(0.4, 0.42, 0.48))
	if unread > 0:
		var p := Vector2(48, 12)
		_icon.draw_circle(p, 10.0, Color(0.95, 0.2, 0.2))
		var s := str(mini(unread, 9))
		_icon.draw_string(ThemeDB.fallback_font, p + Vector2(-4.5, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
