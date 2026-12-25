class_name RacePause
extends CanvasLayer
## Pause im Rennen oder Event: weiterfahren oder abbrechen. Das Spiel ist dabei angehalten.

signal resumed
signal aborted

const ACCENT := Color(0.3, 1, 0.4)

var race: Race
var events: Events          ## gesetzt: Pause in einem Event statt im Rennen
var _resume: Button
var _abort: Button
var _age := 0


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.96)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(_label("Event pausiert" if events else "Rennen pausiert", 32, ACCENT))
	box.add_child(_label(events.status_text() if events else race.status_text(), 20, Color.WHITE))
	_resume = _button("Weiter" if events else "Weiterfahren")
	_resume.pressed.connect(func(): resumed.emit())
	box.add_child(_resume)
	_abort = _button("Event abbrechen" if events else "Rennen abbrechen")
	_abort.pressed.connect(func(): aborted.emit())
	box.add_child(_abort)
	if events == null:
		box.add_child(_label("Beim Abbrechen ist das Startgeld (%s) weg." % SaveGame.fmt_money(Race.level(race.stars).fee), 17, Color(0.68, 0.7, 0.78)))
	_resume.grab_focus()


## Dieselbe Taste (Esc, F1 oder Start) öffnet und schließt die Pause
func _process(_delta: float) -> void:
	_age += 1
	if _age > 2 and Input.is_action_just_pressed("help"):
		resumed.emit()


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 26)
	return b
