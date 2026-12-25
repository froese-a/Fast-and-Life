class_name EventsUI
extends CanvasLayer
## Fenster "Events der Woche": Liste mit Sternzeiten und Geld, nach einem Event das Ergebnis.

signal closed
signal start_requested(id: String)

const BG := Color(0.03, 0.03, 0.06, 0.95)
const GREY := Color(0.72, 0.75, 0.83)
const GREEN := Color(0.45, 1, 0.55)

var events: Events
var result := {}          ## Ergebnis aus Events.finished, leer = Liste zeigen

var _root: VBoxContainer
var _left: Label
var _age := 0
var _start_buttons := {}


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS     # auch über dem Startmenü, wenn das Spiel angehalten ist
	var bg := ColorRect.new()
	bg.color = BG if result.is_empty() else Color(0.03, 0.03, 0.06, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	if result.is_empty():
		_root = VBoxContainer.new()
		_root.add_theme_constant_override("separation", 10)
		margin.add_child(_root)
		_build_list()
	else:
		var center := CenterContainer.new()
		margin.add_child(center)
		_build_result(center)


func _process(_delta: float) -> void:
	_age += 1
	if _age > 2 and Input.is_action_just_pressed("help"):
		closed.emit()
	if _left and _age % 60 == 0:
		_left.text = Events.left_text()


# ---------------------------------------------------------------- Liste

func _build_list() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	_root.add_child(head)
	head.add_child(_label("EVENTS DER WOCHE", 28, Events.GOLD))
	_left = _label(Events.left_text(), 20, GREEN)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_left)
	var close := _button("  X  ", 26)
	close.custom_minimum_size = Vector2(64, 52)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	var why := events.refusal()
	_root.add_child(_label("Je schneller, desto mehr Sterne und Geld. Die Straßen sind dabei für dich gesperrt."
		if why == "" else "Gerade kannst du kein Event starten: " + why, 17, GREY if why == "" else Color(1, 0.55, 0.4)))
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	for id: String in events.current():
		grid.add_child(_card(id, why == ""))
	var next: Array = Events.of_week(Events.week() + 1).map(func(k): return Events.DEFS[k].title)
	_root.add_child(_label("Nächste Woche mit neuen Strecken:  " + ",  ".join(next), 16, GREY))


func _card(id: String, can_start: bool) -> PanelContainer:
	var d: Dictionary = Events.DEFS[id]
	var course := events.course_of(id)
	var best := events.best(id)
	var pc := _panel(Events.GOLD if not best.is_empty() else Color(0.3, 0.32, 0.42), Color(0.09, 0.1, 0.15))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var ic := ActionIcon.new("", 58)
	ic.button.visible = false
	ic.kind = d.icon
	ic.accent = Events.GOLD
	h.add_child(ic)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	tv.add_child(_label(d.title, 23, Color.WHITE))
	tv.add_child(_wrapped(d.desc, 16, GREY))
	# Zeiten und Geld für 1 bis 5 Sterne
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for s in range(1, 6):
		row.add_child(_star_box(s, course.times[s - 1], int(best.get("stars", 0)) >= s))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	var info := "Noch nicht geschafft" if best.is_empty() else "Deine Bestzeit:  %s  (%s)" % [Events.fmt(best.time), Race.stars_text(best.stars)]
	var il := _wrapped("Fahrzeug:  %s\n%s" % [_vehicle(id), info], 16, GREY if best.is_empty() else GREEN)
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(il)
	var go := _gold_button("Starten", 22)
	go.custom_minimum_size = Vector2(150, 56)
	go.disabled = not can_start
	go.pressed.connect(func(): start_requested.emit(id))
	foot.add_child(go)
	_start_buttons[id] = go
	return pc


func _vehicle(id: String) -> String:
	var d: Dictionary = Events.DEFS[id]
	return d.vehicle if d.has("craft") or d.has("loan") else CarData.full_name(events.save.current)


func _star_box(stars: int, time: float, reached: bool) -> PanelContainer:
	var pc := _panel(Color(0, 0, 0, 0), Color(0.2, 0.17, 0.06) if reached else Color(0.06, 0.065, 0.1))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	v.add_child(Stars.new(stars, stars, 15.0))
	v.add_child(_centered("bis %d:%02d" % [int(time) / 60, int(time) % 60], 16, Color.WHITE))
	v.add_child(_centered(SaveGame.fmt_money(Events.PRIZES[stars - 1]), 15, GREEN))
	return pc


# ---------------------------------------------------------------- Ergebnis

func _build_result(parent: Control) -> void:
	var id: String = result.id
	var d: Dictionary = Events.DEFS[id]
	var stars: int = result.stars
	var won := stars > 0
	var pc := _panel(Events.GOLD if won else Color(1, 0.4, 0.3), Color(0.05, 0.05, 0.09, 0.96))
	pc.custom_minimum_size = Vector2(620, 0)
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	v.add_child(_centered(d.title, 26, Color.WHITE))
	v.add_child(Stars.new(stars, 5, 76.0))
	if won:
		v.add_child(_centered("+" + SaveGame.fmt_money(result.prize), 44, GREEN))
		v.add_child(_centered("Deine Zeit:  %s%s" % [Events.fmt(result.time), "   Neue Bestzeit!" if result.record else ""], 22, Color.WHITE))
	else:
		v.add_child(_centered(result.reason, 34, Color(1, 0.5, 0.4)))
	if stars < 5:
		var course := events.course_of(id)
		v.add_child(_centered("Für %s:  %s, das gibt %s" % [Race.stars_text(stars + 1), Events.fmt(course.times[stars]),
			SaveGame.fmt_money(Events.PRIZES[stars])], 18, GREY))
	else:
		v.add_child(_centered("Perfekt! Mehr Sterne gibt es nicht.", 18, Events.GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var again := _gold_button("Nochmal", 24)
	again.disabled = events.refusal() != ""
	again.pressed.connect(func(): start_requested.emit(id))
	var done := _button("Weiter", 24)
	done.pressed.connect(func(): closed.emit())
	for b: Button in [again, done]:
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_start_buttons[id] = again


# ---------------------------------------------------------------- Bausteine

func _panel(border: Color, bg: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2 if border.a > 0.0 else 0)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14 if border.a > 0.0 else 5)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _wrapped(text: String, size: int, col: Color) -> Label:
	var l := _label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _centered(text: String, size: int, col: Color) -> Label:
	var l := _label(text, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	return b


## Goldener Knopf für das Starten eines Events
func _gold_button(text: String, size: int) -> Button:
	var b := _button(text, size)
	var fills := {"normal": Events.GOLD, "hover": Events.GOLD.lightened(0.3), "pressed": Events.GOLD.darkened(0.25), "disabled": Color(0.2, 0.2, 0.25)}
	for st in fills:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fills[st]
		sb.set_corner_radius_all(10)
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color(0.08, 0.07, 0.03))
	return b


## Gezeichnete Sterne, davon count golden (die Schrift hat kein Sternzeichen)
class Stars extends Control:
	var count := 1
	var total := 5
	var step := 40.0

	func _init(n: int, of: int, px: float) -> void:
		count = n
		total = of
		step = px
		custom_minimum_size = Vector2(px * of, px * 1.1)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x0 := size.x * 0.5 - step * (total - 1) * 0.5
		for i in total:
			var pts := PackedVector2Array()
			for k in 10:
				var r := step * (0.48 if k % 2 == 0 else 0.2)
				var a := -PI / 2.0 + k * PI / 5.0
				pts.append(Vector2(x0 + i * step, size.y * 0.5) + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, Events.GOLD if i < count else Color(0.27, 0.28, 0.35))
