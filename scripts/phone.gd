class_name Phone
extends Control
## Handy oben links neben der Pause-Taste, zum Taxi rufen (Ziel antippen,
## der Preis hängt an der Entfernung). Antippen öffnet das Handy, nochmal antippen schließt es.

signal map_requested          ## Taxi-App: Ziel auf der großen Karte aussuchen

var taxi: TaxiService

var _btn: Button
var _icon: Control
var _panel: PanelContainer
var _list: VBoxContainer
var _status: Label            ## Taxi-App: Stand der Bestellung
var _status_t := 0.0
var _taxi_state := ""         ## wofür die Taxi-Seite gebaut ist (Liste oder Bestellung)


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
	t.text = TaxiService.NAME
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", TaxiService.COLOR)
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


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	_panel.visible = not _panel.visible
	_refresh()


func _process(delta: float) -> void:
	if not _panel.visible or taxi == null:
		return
	_status_t -= delta
	if _status_t > 0.0:
		return
	_status_t = 0.4
	if _taxi_page() != _taxi_state:
		_refresh()
	elif _status and is_instance_valid(_status):
		_status.text = taxi.status()


## Bereich, der Fingertipps abfängt (damit die Kamera sich dabei nicht dreht)
func touch_rect() -> Rect2:
	var r := _btn.get_global_rect()
	if _panel.visible:
		r = r.merge(_panel.get_global_rect())
	return r


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	_status = null
	if _panel.visible and taxi:
		_build_taxi()


## Welche Seite die Taxi-App zeigen muss: Zielliste, Bestellung oder laufende Fahrt
func _taxi_page() -> String:
	if taxi.riding():
		return "ride"
	return "order" if taxi.status() != "" else "list"


func _build_taxi() -> void:
	_taxi_state = _taxi_page()
	if _taxi_state != "list":
		_status = _text(taxi.status(), 19, Color(1, 1, 1))
		_list.add_child(_status)
		if _taxi_state == "order":
			_list.add_child(_text("Ziel: " + String(taxi.dest.name), 18, TaxiService.COLOR))
			_list.add_child(_button("Taxi abbestellen", func():
				taxi.cancel()
				_refresh()))
		return
	var no := taxi.refusal()
	if no != "":
		_list.add_child(_text(no, 18, Color(1, 0.6, 0.4)))
		return
	_list.add_child(_text("Wohin? %s Grundpreis plus %s je 100 m." % [SaveGame.fmt_money(TaxiService.BASE_FARE), SaveGame.fmt_money(TaxiService.PER_100M)], 16, Color(0.75, 0.77, 0.83)))
	_list.add_child(_button("Ziel auf der Karte wählen", func():
		toggle()
		map_requested.emit()))
	for d in taxi.destinations():
		var b := _button("", func():
			if taxi.call_taxi(d):
				toggle())
		b.custom_minimum_size.y = 66
		var too_much: bool = d.fare > taxi.main.save.money
		var dist := "%d m" % (int(d.dist / 10.0) * 10) if d.dist < 1000.0 else ("%.1f km" % (d.dist / 1000.0)).replace(".", ",")
		var nl := _row_label(String(d.name), 17, Color(0.55, 0.57, 0.63) if too_much else Color(1, 1, 1))
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.offset_top = 8
		nl.offset_bottom = 34
		b.add_child(nl)
		var sl := _row_label("%s  ·  %s" % [dist, SaveGame.fmt_money(d.fare)] + ("  ·  zu teuer" if too_much else ""), 16, Color(1, 0.5, 0.4) if too_much else TaxiService.COLOR)
		sl.offset_top = 34
		sl.offset_bottom = 60
		b.add_child(sl)
		_list.add_child(b)


## Zeile auf einem Knopf, über die ganze Breite
func _row_label(text: String, font: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.offset_left = 12
	l.offset_right = -12
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", col)
	return l


func _text(text: String, font: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(270, 0)
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 52)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 18)
	for st in [["normal", 0.09], ["hover", 0.09], ["pressed", 0.24]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, st[1])
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		b.add_theme_stylebox_override(st[0], sb)
	b.pressed.connect(cb)
	return b


func _draw_icon() -> void:
	# Kleines Handy: Gehäuse, Bildschirm, Knopf
	var c := Vector2(30, 30)
	_icon.draw_rect(Rect2(c + Vector2(-11, -17), Vector2(22, 34)), Color(0.92, 0.93, 0.96), true)
	_icon.draw_rect(Rect2(c + Vector2(-8, -13), Vector2(16, 23)), Color(0.2, 0.45, 0.8), true)
	_icon.draw_circle(c + Vector2(0, 13.5), 1.8, Color(0.4, 0.42, 0.48))
