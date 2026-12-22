class_name CrackUI
extends CanvasLayer
## Minispiel "Schloss knacken": Ein Zeiger pendelt hin und her.
## Dreimal im grünen Bereich drücken. Daneben drücken kann den Alarm auslösen.

signal finished(success: bool, alarm: bool)

const NEEDED := 3
var hits := 0
var alarm := false
var car_name := ""
var backdrop: Texture2D       ## Standbild der Spielszene (die 3D-Welt ist angehalten)

var _bar: Control
var _pos := 0.0
var _dir := 1.0
var _speed := 0.9
var _zone := Vector2(0.4, 0.55)
var _info: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 5
	_rng.randomize()
	_new_zone()
	if backdrop:
		var bg := TextureRect.new()
		bg.texture = backdrop
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.modulate = Color(0.55, 0.55, 0.6)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.07, 0.94)
	sb.border_color = Color(1, 0.6, 0.2)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var t := Label.new()
	t.text = "Schloss knacken: " + car_name
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", Color(1, 0.6, 0.2))
	v.add_child(t)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 18)
	v.add_child(_info)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(560, 46)
	_bar.draw.connect(_draw_bar)
	v.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var now := Button.new()
	now.text = "JETZT!"
	now.custom_minimum_size = Vector2(360, 70)
	now.add_theme_font_size_override("font_size", 28)
	now.button_down.connect(_press)   # schon beim Antippen, nicht erst beim Loslassen
	row.add_child(now)
	var cancel := Button.new()
	cancel.text = "Abbrechen"
	cancel.custom_minimum_size = Vector2(180, 70)
	cancel.add_theme_font_size_override("font_size", 20)
	cancel.pressed.connect(func(): finished.emit(false, alarm))
	row.add_child(cancel)
	_update_info()


func _new_zone() -> void:
	var w := 0.16 - hits * 0.03
	var s := _rng.randf_range(0.1, 0.9 - w)
	_zone = Vector2(s, s + w)


func _update_info() -> void:
	_info.text = "Drücke im grünen Bereich (Enter oder Button).  Geschafft: %d/%d" % [hits, NEEDED]


func _process(delta: float) -> void:
	_pos += _dir * _speed * delta
	if _pos > 1.0:
		_pos = 1.0
		_dir = -1.0
	elif _pos < 0.0:
		_pos = 0.0
		_dir = 1.0
	_bar.queue_redraw()


func _input(ev: InputEvent) -> void:
	# Gleich beim Tastendruck prüfen (nicht erst im nächsten Bild)
	if ev.is_action_pressed("interact") and not ev.is_echo():
		get_viewport().set_input_as_handled()
		_press()


func _press() -> void:
	if _pos >= _zone.x and _pos <= _zone.y:
		hits += 1
		_speed += 0.25
		if hits >= NEEDED:
			finished.emit(true, alarm)
			return
		_new_zone()
	else:
		# Daneben: Die Alarmanlage kann anspringen
		if _rng.randf() < 0.35:
			alarm = true
			_info.text = "Daneben! Die Alarmanlage heult los..."
			return
	_update_info()


func _draw_bar() -> void:
	var s := _bar.size
	_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(0.15, 0.15, 0.18))
	_bar.draw_rect(Rect2(Vector2(_zone.x * s.x, 0), Vector2((_zone.y - _zone.x) * s.x, s.y)), Color(0.2, 0.85, 0.35))
	var x := _pos * s.x
	_bar.draw_rect(Rect2(Vector2(x - 3, -4), Vector2(6, s.y + 8)), Color(1, 1, 1))
	_bar.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.5), false, 2.0)
