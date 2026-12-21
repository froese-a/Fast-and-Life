class_name PauseQuestion
extends CanvasLayer
## Fenster beim Pausieren, wenn ein Auftrag läuft oder Tagesaufgaben angefangen sind:
## "Pausieren" (alles bleibt, nach "Spielen" geht es weiter) oder "Abbrechen".
## Das Spiel ist dabei angehalten, die Zeit des Auftrags steht still.

signal done

var missions: Missions
var _box: VBoxContainer


## Gibt es etwas, das man abbrechen könnte?
static func needed(m: Missions) -> bool:
	if not m.active.is_empty():
		return true
	return m.tasks().any(func(t): return not t.done and float(t.progress) > 0.0)


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.96)
	sb.border_color = Missions.STORY_COLOR
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	panel.add_child(_box)
	_build()


func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
	var t := Label.new()
	t.text = "Pause"
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Missions.STORY_COLOR)
	_box.add_child(t)
	var a := missions.active
	if not a.is_empty():
		_box.add_child(_row(String(a.icon), "Auftrag: " + String(a.title), "Abbrechen", func():
			missions.cancel()
			_build()))
	var ts := missions.tasks()
	for i in ts.size():
		var task: Dictionary = ts[i]
		if task.done or float(task.progress) <= 0.0:
			continue
		var idx := i
		var can := missions.swaps_left() > 0
		_box.add_child(_row(Missions.task_icon(task), Missions.task_text(task), "Abbrechen" if can else "", func():
			missions.cancel_task(idx)
			_build()))
	if missions.active.is_empty() and not needed(missions):
		_box.add_child(_label("Nichts läuft mehr.", Color(0.6, 0.62, 0.7)))
	var hint := _label("Pausieren: alles bleibt, wie es ist. Mit „Spielen“ geht es weiter.", Color(0.65, 0.68, 0.75))
	_box.add_child(hint)
	var pause := Button.new()
	pause.text = "Pausieren"
	pause.custom_minimum_size = Vector2(0, 60)
	pause.add_theme_font_size_override("font_size", 26)
	pause.pressed.connect(func(): done.emit())
	_box.add_child(pause)


func _label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(icon: String, text: String, button: String, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var ic := ActionIcon.new("", 48)
	ic.button.visible = false
	ic.kind = icon
	ic.accent = Missions.STORY_COLOR
	h.add_child(ic)
	var l := _label(text, Color(1, 1, 1))
	l.add_theme_font_size_override("font_size", 19)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if button != "":
		var b := Button.new()
		b.text = button
		b.custom_minimum_size = Vector2(150, 52)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(cb)
		h.add_child(b)
	return h
