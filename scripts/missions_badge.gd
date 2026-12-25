class_name MissionsBadge
extends Control
## Kleines rundes Symbol links oben (unter der Pause-Taste): Stern mit drei Bögen
## für die drei Tagesaufgaben. Während eines Auftrags: Restzeit darunter.
## Antippen öffnet die Liste. Bei einer Belohnung fliegen Münzen zum Geld.

signal pressed

const SIZE := 60.0

var missions: Missions
var money_target: Control         ## Geldanzeige: dorthin fliegen die Münzen
var _coins: Array = []            ## [{from, to, t, delay}]
var _fx: Control
var _timer: Label
var _popup: Label
var _popup_t := 0.0
var _trick := ""                  ## Salto oder Looping, steht über der Sprungweite
var _trick_ms := -10000
var _jump_text := ""
var _jump_ms := -10000
const TOGETHER_MS := 700          ## so nah beieinander gehören Salto und Sprungweite zusammen
var _flash := 0.0
var _flash_col := Color(1, 0.85, 0.3)


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_timer = Label.new()
	_timer.add_theme_font_size_override("font_size", 20)
	_timer.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_timer.add_theme_constant_override("outline_size", 5)
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.position = Vector2(-40, SIZE + 2)
	_timer.size = Vector2(SIZE + 80, 26)
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_timer)
	# Ebene für die fliegenden Münzen (über allem im HUD)
	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	get_parent().add_child.call_deferred(_fx)
	_popup = Label.new()
	_popup.add_theme_font_size_override("font_size", 24)
	_popup.add_theme_color_override("font_color", Color(1, 0.88, 0.35))
	_popup.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_popup.add_theme_constant_override("outline_size", 6)
	_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.visible = false
	_fx.add_child(_popup)
	missions.rewarded.connect(_on_reward)
	missions.failed.connect(func(): _flash = 1.0; _flash_col = Color(1, 0.3, 0.25))
	missions.changed.connect(queue_redraw)
	missions.jumped.connect(_on_jump)
	missions.trick.connect(_on_trick)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		pressed.emit()
		accept_event()


func _process(delta: float) -> void:
	var left := missions.time_left()
	_timer.visible = left >= 0.0
	if left >= 0.0:
		_timer.text = "%d:%02d" % [int(left) / 60, int(left) % 60]
		if missions.active.has("count"):
			_timer.text = "%d/%d  " % [int(missions.active.get("hits", 0)), int(missions.active.count)] + _timer.text
		_timer.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if left < 15.0 else Color(1, 1, 1))
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 1.2)
	if _popup_t > 0.0:
		_popup_t -= delta
		_popup.modulate.a = clampf(_popup_t, 0.0, 1.0)
		_popup.position.y -= delta * 10.0
		_popup.visible = _popup_t > 0.0
	for c in _coins:
		c.t += delta
	_coins = _coins.filter(func(c): return c.t < c.delay + 0.9)
	if not missions.active.is_empty() or _flash > 0.0:
		queue_redraw()
	if _fx:
		_fx.queue_redraw()


func _on_reward(r: Dictionary) -> void:
	_flash = 1.0
	_flash_col = Color(1, 0.85, 0.3)
	# Münzen fliegen vom Symbol zur Geldanzeige
	var from := global_position + size * 0.5
	var to := from + Vector2(400, 0)
	if money_target and money_target.is_visible_in_tree():
		to = money_target.global_position + money_target.size * 0.5
	var n := 4 if r.is_empty() else 12
	for k in n:
		_coins.append({"from": from + Vector2(randf_range(-20, 20), randf_range(-20, 20)), "to": to, "t": 0.0, "delay": k * 0.05})
	if r.is_empty():
		return
	_popup.text = "+" + Rewards.describe(r)
	_popup.reset_size()
	var anchor := to + Vector2(-_popup.size.x * 0.5, 30)
	if money_target == null:
		anchor = from + Vector2(SIZE, 0)
	_popup.position = anchor
	_popup.visible = true
	_popup.modulate.a = 1.0
	_popup_t = 2.6


## Sprungweite kurz neben dem Stern zeigen
func _on_jump(meters: float, pay := 0) -> void:
	_jump_text = "%d m" % int(round(meters)) + ("   +%s" % SaveGame.fmt_money(pay) if pay > 0 else "")
	_jump_ms = Time.get_ticks_msec()
	_show_stunt(_jump_text if _jump_ms - _trick_ms > TOGETHER_MS else _trick + "\n" + _jump_text, 2.0)


func _on_trick(text: String, pay: int) -> void:
	_trick = "%s!   +%s" % [text, SaveGame.fmt_money(pay)]
	_trick_ms = Time.get_ticks_msec()
	_show_stunt(_trick if _trick_ms - _jump_ms > TOGETHER_MS else _trick + "\n" + _jump_text, 2.6)


func _show_stunt(text: String, time: float) -> void:
	_popup.text = text
	_popup.reset_size()
	_popup.position = global_position + Vector2(SIZE + 12, SIZE * 0.5 - _popup.size.y * 0.5)
	_popup.visible = true
	_popup.modulate.a = 1.0
	_popup_t = time


func _draw_fx() -> void:
	for c in _coins:
		var k: float = clampf((c.t - c.delay) / 0.8, 0.0, 1.0)
		if c.t < c.delay:
			continue
		var e := k * k * (3.0 - 2.0 * k)
		var p: Vector2 = c.from.lerp(c.to, e) + Vector2(0, -sin(k * PI) * 60.0)
		var r := 9.0 * (1.0 - k * 0.4)
		_fx.draw_circle(p, r, Color(1, 0.8, 0.2, 1.0 - k * 0.3))
		_fx.draw_circle(p, r * 0.6, Color(1, 0.92, 0.5, 1.0 - k * 0.3))


func _draw() -> void:
	var c := size * 0.5
	var rad := SIZE * 0.5
	draw_circle(c, rad, Color(0.06, 0.07, 0.11, 0.72))
	if _flash > 0.0:
		draw_circle(c, rad + 6.0 * _flash, Color(_flash_col.r, _flash_col.g, _flash_col.b, 0.5 * _flash))
	# Drei Bögen: Fortschritt der Tagesaufgaben
	var ts := missions.tasks()
	for i in 3:
		var a0 := -PI / 2.0 + i * TAU / 3.0 + 0.12
		var a1 := a0 + TAU / 3.0 - 0.24
		draw_arc(c, rad - 4.0, a0, a1, 16, Color(1, 1, 1, 0.18), 5.0, true)
		if i < ts.size():
			var t: Dictionary = ts[i]
			var f := clampf(float(t.progress) / maxf(1.0, float(t.target)), 0.0, 1.0)
			if t.done:
				f = 1.0
			if f > 0.0:
				var col := Color(0.35, 1, 0.5) if t.done else Color(1, 0.82, 0.3)
				draw_arc(c, rad - 4.0, a0, a0 + (a1 - a0) * f, 16, col, 5.0, true)
	# Mitte: Stern (golden), während eines Auftrags pulsierend
	var pulse := 1.0
	if not missions.active.is_empty():
		pulse = 1.0 + 0.1 * sin(Time.get_ticks_msec() / 180.0)
	var all_done: bool = missions.daily().get("bonus", false)
	var star_col := Color(0.35, 1, 0.5) if all_done else Color(1, 0.8, 0.25)
	var pts := PackedVector2Array()
	for q in 10:
		var r := (15.0 if q % 2 == 0 else 6.5) * pulse
		var a := -PI / 2 + q * PI / 5
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, star_col)
	draw_arc(c, rad, 0, TAU, 40, Color(1, 1, 1, 0.45), 2.0, true)
