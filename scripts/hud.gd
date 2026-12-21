class_name Hud
extends CanvasLayer
## Anzeige (Tacho, Rundenzeiten) und Touch-Steuerung für Handy und Tablet.

var car: Car

var _speed: Label
var _unit: Label
var _door_prompt: Label
var _door_visible := false
var _gear: Label
var _lap: Label
var _toast: Label
var _offroad: Label
var _packs: Label
var wheel: SteeringWheel
var joystick: Joystick
var boat: Boat
var _on_foot := false
var _climb_visible := false
var _stamina_bar: Control
var stamina := 1.0
var _run_label: Label
var _pause_btn: Button
signal pause_pressed
var _money: Label
var _race: Label
var _prompt: Label
var _banner: PanelContainer
var _banner_name: Label
var _banner_sub: Label
var _banner_style: StyleBoxFlat
var _can_enter := false
var _limit_sign: Control
var _limit_label: Label
var _stvo_label: Label
var _wanted: Control
var _fuel_gauge: Control
var _fuel_frac := 1.0
const BANNER_W := 300.0
const BANNER_HIDDEN := 20.0
var _banner_img: TextureRect
var _banner_preview := ""
var _banner_shown := false
var laps_visible := true:
	set(v):
		laps_visible = v
		if _lap:
			_lap.visible = v and not _banner_shown
var _banner_tween: Tween
var _preview: PreviewCache
var _wanted_level := 0
var _bust := 0.0
var minimap: Minimap
var _root: Control
var _help: PanelContainer
var _touch_root: Node2D
var _touch_buttons := {}   # Name -> TouchScreenButton
var _toast_time := 0.0
var _show_touch := false


func _ready() -> void:
	_build_labels()
	_build_help()
	_build_touch()
	_show_touch = DisplayServer.is_touchscreen_available()
	_touch_root.visible = _show_touch
	get_viewport().size_changed.connect(_layout_touch)
	_layout_touch()


func _input(event: InputEvent) -> void:
	# Sobald jemand den Bildschirm berührt, Touch-Steuerung einblenden
	if event is InputEventScreenTouch and not _show_touch:
		_show_touch = true
		_touch_root.visible = true
		_layout_touch()


func _process(delta: float) -> void:
	if car and GameSettings.steer_mode == "wheel":
		car.touch_steer = wheel.value
	elif car:
		car.touch_steer = 0.0
	if Input.is_action_just_pressed("help"):
		_help.visible = not _help.visible
	if _help.visible and (Input.is_action_pressed("gas") or (car and car.touch_gas > 0.0)):
		_help.visible = false
	if car == null:
		return
	if boat != null:
		_speed.text = "%d" % roundi(absf(boat.speed_kmh))
		_gear.text = "R" if boat.reverse_mode else "B"
		_gear.modulate = Color(1, 0.55, 0.2) if boat.reverse_mode else Color(0.5, 0.85, 1)
	else:
		_speed.text = "%d" % roundi(absf(car.speed_kmh))
		_gear.text = "R" if car.reverse_mode else ("D%d" % car.gear)
		_gear.modulate = Color(1, 0.55, 0.2) if car.reverse_mode else Color(1, 1, 1)
	_offroad.visible = false
	_touch_buttons["interact"].visible = _can_enter and _banner_shown
	_touch_buttons["door"].visible = _door_visible
	_touch_buttons["climb"].visible = _climb_visible and _on_foot
	_door_prompt.visible = _door_visible and not _show_touch
	_prompt.visible = _can_enter and _banner_shown and not _show_touch
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)


func set_lap_text(text: String) -> void:
	_lap.text = text


func add_minimap(track: Track, city: City, player: Node3D, markers: Array, nav: Navigation, race: Race) -> void:
	minimap.track = track
	minimap.city = city
	minimap.player = player
	minimap.markers = markers
	minimap.nav = nav
	minimap.race = race
	_root.add_child(minimap)
	_layout_minimap()


func touch_active() -> bool:
	return _show_touch


## Liegt ein Touch-Punkt auf einem Button, Pedal oder der Minikarte?
func is_on_touch_control(pos: Vector2) -> bool:
	if minimap and minimap.get_global_rect().has_point(pos):
		return true
	if not _touch_root.visible:
		return false
	for b in _touch_buttons.values():
		if not b.visible or b.texture_normal == null:
			continue
		var r := Rect2(b.global_position, b.texture_normal.get_size() * b.global_scale)
		if r.grow(10.0).has_point(pos):
			return true
	return false


## StVO-Anzeige: Tempolimit-Schild (0 = keins) und Punktestand
func set_stvo(on: bool, limit: int, points: int, ban_left: float) -> void:
	var show_blink := (GameSettings.show_blinker or on) and not _on_foot
	for k in ["bl", "hz", "br", "lights"]:
		_touch_buttons[k].visible = show_blink
	_limit_sign.visible = on and limit > 0
	_limit_label.text = str(limit)
	if not on:
		_stvo_label.text = "StVO aus"
		_stvo_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	elif ban_left > 0.0:
		_stvo_label.text = "FAHRVERBOT Stadt %d s" % int(ban_left)
		_stvo_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	else:
		_stvo_label.text = "StVO an  ·  Punkte %d/8" % points
		_stvo_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if points > 0 else Color(0.6, 1, 0.6))


## Fahndungsstufe als Sterne (0 = ausblenden), bust: Fortschritt "Erwischt"
func set_wanted(level: int, bust: float) -> void:
	_wanted_level = level
	_bust = bust
	_wanted.visible = level > 0
	_wanted.queue_redraw()


func _draw_wanted() -> void:
	var font := ThemeDB.fallback_font
	_wanted.draw_string_outline(font, Vector2(0, 26), "FAHNDUNG", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0))
	_wanted.draw_string(font, Vector2(0, 26), "FAHNDUNG", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.35, 0.3))
	for k in 4:
		var c := Vector2(140 + k * 28, 18)
		var pts := PackedVector2Array()
		for q in 10:
			var r := 12.0 if q % 2 == 0 else 5.0
			var a := -PI / 2 + q * PI / 5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		_wanted.draw_colored_polygon(pts, Color(1, 0.85, 0.2) if k < _wanted_level else Color(0.3, 0.3, 0.3, 0.6))
	if _bust > 0.0:
		_wanted.draw_rect(Rect2(0, 38, 230, 10), Color(0.2, 0.2, 0.2, 0.8))
		_wanted.draw_rect(Rect2(0, 38, 230 * _bust, 10), Color(1, 0.2, 0.2))


func set_repair_packs(n: int) -> void:
	_packs.visible = n > 0
	_packs.text = "Reparaturpaket x%d" % n


func set_money(v: int) -> void:
	_money.text = SaveGame.fmt_money(v)


func set_race_text(text: String) -> void:
	_race.text = text
	_race.visible = text != ""


## Hinweis für eine Aktion an einem Ort (z. B. "Rennen starten"). Leer = ausblenden.
## Banner mit dem Namen eines Gebäudes oder Ortes in der Nähe. name leer = ausblenden.
## can_enter: Play-Button zum Betreten anzeigen.
func set_banner(name: String, subtitle := "", col := Color(1, 1, 1), can_enter := false, action := "Betreten", preview := "") -> void:
	_can_enter = can_enter
	_prompt.text = "[Enter] " + action
	var show := name != ""
	if show:
		if name != _banner_name.text or preview != _banner_preview:
			_banner_preview = preview
			_banner_img.texture = _preview.get_preview(preview)
			_banner_img.visible = preview != ""
		_banner_name.text = name
		_banner_name.add_theme_color_override("font_color", col.lightened(0.2))
		_banner_sub.text = subtitle
		_banner_sub.visible = subtitle != ""
		_banner_style.border_color = col
	if show == _banner_shown:
		return
	_banner_shown = show
	# Rundenzeiten usw. weichen dem Fenster
	_lap.visible = laps_visible and not show
	_stvo_label.visible = not show
	_money.visible = not show
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var target := -BANNER_W - 16.0 if show else BANNER_HIDDEN
	_banner_tween.tween_property(_banner, "offset_left", target, 0.3)
	_banner_tween.parallel().tween_property(_banner, "offset_right", target + BANNER_W, 0.3)
	if not show:
		_banner_name.text = ""


func show_toast(text: String, seconds := 2.5, col := Color(1, 0.85, 0.3)) -> void:
	_toast.add_theme_color_override("font_color", col)
	_toast.text = text
	_toast_time = seconds
	_toast.modulate.a = 1.0


# ---------------------------------------------------------------- Aufbau

func _label(size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", maxi(4, size / 8))
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_labels() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	# Rundenzeiten, Geld usw. rechts oben (links oben ist die Karte)
	_lap = _label(24)
	_lap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lap.offset_left = -380
	_lap.offset_right = -20
	_lap.offset_top = 76
	_lap.offset_bottom = 220
	_lap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_lap)

	_speed = _label(64, HORIZONTAL_ALIGNMENT_CENTER)
	_speed.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speed.offset_left = -120
	_speed.offset_right = 120
	_speed.offset_top = -120
	_speed.offset_bottom = -40
	root.add_child(_speed)

	var unit := _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_unit = unit
	unit.text = "km/h"
	unit.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	unit.offset_left = -60
	unit.offset_right = 60
	unit.offset_top = -44
	unit.offset_bottom = -16
	root.add_child(unit)

	_gear = _label(30, HORIZONTAL_ALIGNMENT_CENTER)
	_gear.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gear.offset_left = 70
	_gear.offset_right = 150
	_gear.offset_top = -100
	_gear.offset_bottom = -60
	root.add_child(_gear)

	_toast = _label(40, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = 90
	_toast.offset_bottom = 150
	_toast.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	root.add_child(_toast)

	_money = _label(28)
	_money.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_money.offset_left = -380
	_money.offset_right = -20
	_money.offset_top = 224
	_money.offset_bottom = 262
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money.add_theme_color_override("font_color", Color(0.5, 1, 0.55))
	root.add_child(_money)

	_packs = _label(20)
	_packs.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_packs.offset_left = -380
	_packs.offset_right = -20
	_packs.offset_top = 346
	_packs.offset_bottom = 376
	_packs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_packs.add_theme_color_override("font_color", Color(0.5, 1, 0.6))
	_packs.visible = false
	root.add_child(_packs)

	_race = _label(28, HORIZONTAL_ALIGNMENT_CENTER)
	_race.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_race.offset_left = -400
	_race.offset_right = 400
	_race.offset_top = 70
	_race.offset_bottom = 110
	_race.add_theme_color_override("font_color", Color(1, 0.5, 0.85))
	_race.visible = false
	root.add_child(_race)

	_door_prompt = _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_door_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_door_prompt.offset_left = -200
	_door_prompt.offset_right = 200
	_door_prompt.offset_top = -196
	_door_prompt.offset_bottom = -166
	_door_prompt.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_door_prompt.visible = false
	root.add_child(_door_prompt)

	_prompt = _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.text = "[Enter] Betreten"
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -200
	_prompt.offset_right = 200
	_prompt.offset_top = -168
	_prompt.offset_bottom = -138
	_prompt.add_theme_color_override("font_color", Color(0.4, 1, 1))
	_prompt.visible = false
	root.add_child(_prompt)

	# StVO: Punkte und Tempolimit-Schild neben dem Tacho
	_stvo_label = _label(20)
	_stvo_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_stvo_label.offset_left = -380
	_stvo_label.offset_right = -20
	_stvo_label.offset_top = 262
	_stvo_label.offset_bottom = 290
	_stvo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_stvo_label)
	_limit_sign = Control.new()
	_limit_sign.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_limit_sign.offset_left = -200
	_limit_sign.offset_right = -130
	_limit_sign.offset_top = -110
	_limit_sign.offset_bottom = -40
	_limit_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_limit_sign.draw.connect(func():
		var c := Vector2(35, 35)
		_limit_sign.draw_circle(c, 34.0, Color(0.85, 0.05, 0.05))
		_limit_sign.draw_circle(c, 26.0, Color(0.98, 0.98, 0.98)))
	root.add_child(_limit_sign)
	_limit_label = Label.new()
	_limit_label.add_theme_font_size_override("font_size", 26)
	_limit_label.add_theme_color_override("font_color", Color(0, 0, 0))
	_limit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_limit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_limit_label.size = Vector2(70, 70)
	_limit_sign.add_child(_limit_label)
	_limit_sign.visible = false

	# Tankanzeige rechts neben dem Tacho
	_fuel_gauge = Control.new()
	_fuel_gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_fuel_gauge.offset_left = 170
	_fuel_gauge.offset_right = 300
	_fuel_gauge.offset_top = -64
	_fuel_gauge.offset_bottom = -34
	_fuel_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_gauge.draw.connect(_draw_fuel)
	root.add_child(_fuel_gauge)

	_wanted = Control.new()
	_wanted.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_wanted.offset_left = -260
	_wanted.offset_right = -20
	_wanted.offset_top = 292
	_wanted.offset_bottom = 342
	_wanted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted.draw.connect(_draw_wanted)
	_wanted.visible = false
	root.add_child(_wanted)

	# Fenster mit Gebäudenamen und Vorschaubild: gleitet von rechts herein
	_preview = PreviewCache.new()
	add_child(_preview)
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_banner.offset_top = 76
	_banner.offset_left = BANNER_HIDDEN
	_banner.offset_right = BANNER_HIDDEN + BANNER_W
	_banner_style = StyleBoxFlat.new()
	_banner_style.bg_color = Color(0.03, 0.03, 0.07, 0.85)
	_banner_style.set_border_width_all(0)
	_banner_style.border_width_left = 5
	_banner_style.set_corner_radius_all(12)
	_banner_style.content_margin_left = 14
	_banner_style.content_margin_right = 14
	_banner_style.content_margin_top = 10
	_banner_style.content_margin_bottom = 12
	_banner.add_theme_stylebox_override("panel", _banner_style)
	var bv := VBoxContainer.new()
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_theme_constant_override("separation", 2)
	_banner.add_child(bv)
	_banner_img = TextureRect.new()
	_banner_img.custom_minimum_size = Vector2(BANNER_W - 30, 130)
	_banner_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_banner_img)
	_banner_name = _label(26)
	_banner_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_name.custom_minimum_size = Vector2(BANNER_W - 30, 0)
	bv.add_child(_banner_name)
	_banner_sub = _label(16)
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_sub.custom_minimum_size = Vector2(BANNER_W - 30, 0)
	_banner_sub.add_theme_color_override("font_color", Color(0.8, 0.82, 0.88))
	bv.add_child(_banner_sub)
	root.add_child(_banner)

	minimap = Minimap.new()

	_offroad = _label(26, HORIZONTAL_ALIGNMENT_CENTER)
	_offroad.text = "Sand! Zurück auf die Straße"
	_offroad.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_offroad.offset_left = -300
	_offroad.offset_right = 300
	_offroad.offset_top = 150
	_offroad.offset_bottom = 190
	_offroad.add_theme_color_override("font_color", Color(1, 0.75, 0.4))
	root.add_child(_offroad)


func _build_help() -> void:
	_help = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.08, 0.85)
	sb.border_color = Color(1, 0.25, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(22)
	_help.add_theme_stylebox_override("panel", sb)
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.visible = false
	var l := _label(19)
	l.text = """FAST AND LIFE  ·  Phase 3: Stadtleben

Gas:  W / Pfeil hoch  (Touch: rechtes, schmales Pedal)
Bremse:  S / Pfeil runter  (Touch: linkes, breites Pedal)
   Gedrückt halten: erst bremsen, im Stand fährt es rückwärts
Lenken:  A / D  oder Pfeile
Handbremse (Drift):  Leertaste  (Touch: (P)-Symbol)
Tür (aus-/einsteigen, Autos klauen):  G  (Touch: Tür-Symbol neben der Handbremse)
Zu Fuß: W/S laufen, A/D drehen, Leertaste = rennen
Blinker:  Q / E,  Warnblinker:  X
Licht:  L,  Kamera:  C (Wischen oder Maus ziehen dreht sie),  Reset:  R\nStVO-Modus an/aus:  V  (Tempolimits, Ampeln, Blinker, Punkte)
Betreten (Play-Symbol):  Enter,  Karte:  M oder Minikarte antippen
Diese Hilfe:  F1 oder Esc

Controller: Trigger = Gas/Bremse, Stick = Lenken, A = Handbremse

Tippe auf die Minikarte, wähle ein Ziel und folge der grünen Linie.
Orte mit Play-Button: Autohaus, Rennstrecke, Turbo Garage (Tuning),
Dein Autohaus (Sammlung), Vegas Exchange (Börse), Hehler (geklaute Autos).
Geparkte Autos kannst du im Stand knacken, aber Vorsicht vor der Polizei!"""
	_help.add_child(l)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_help)
	add_child(center)


# ---------------------------------------------------------------- Touch

func _make_tex(w: int, h: int, col: Color, radius: int) -> ImageTexture:
	# Abgerundetes Rechteck mit hellem Rand (schnell: nur die Ecken pixelweise)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var border := col.lightened(0.5)
	border.a = minf(1.0, col.a + 0.3)
	var bw := 3
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(radius, 0, w - 2 * radius, h), border)
	img.fill_rect(Rect2i(0, radius, w, h - 2 * radius), border)
	img.fill_rect(Rect2i(radius, bw, w - 2 * radius, h - 2 * bw), col)
	img.fill_rect(Rect2i(bw, radius, w - 2 * bw, h - 2 * radius), col)
	var centers := [Vector2(radius, radius), Vector2(w - 1 - radius, radius),
		Vector2(radius, h - 1 - radius), Vector2(w - 1 - radius, h - 1 - radius)]
	for c in centers:
		var x0 := 0 if c.x < w * 0.5 else w - radius - 1
		var y0 := 0 if c.y < h * 0.5 else h - radius - 1
		for y in range(y0, y0 + radius + 1):
			for x in range(x0, x0 + radius + 1):
				var d := Vector2(x, y).distance_to(c)
				if d > radius:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
				elif d > radius - bw:
					img.set_pixel(x, y, border)
				else:
					img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_pedal(w: int, h: int, pressed: bool) -> ImageTexture:
	# Pedal wie im echten Auto: graues Metall, Gummirillen, unten etwas schmaler
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a := 0.62 if pressed else 0.42
	var light := 0.78 if pressed else 0.62
	var r := 18.0
	for y in h:
		var t := float(y) / (h - 1)
		var hw := lerpf(w * 0.5 - 1.0, w * 0.40, t)
		var dy := minf(float(y), float(h - 1 - y))
		if dy < r:
			hw -= r - sqrt(maxf(r * r - (r - dy) * (r - dy), 0.0))
		var cx := w * 0.5
		var shade := light - t * 0.12
		for x in w:
			var dx := absf(x + 0.5 - cx)
			if dx > hw:
				continue
			var edge := minf(hw - dx, dy)
			var col := Color(shade, shade, shade + 0.03, a)
			if edge < 4.0:
				col = Color(0.9, 0.9, 0.92, a + 0.2)       # heller Rand
			elif edge > 12.0 and int(y - 14) % 18 < 7:
				col = Color(shade * 0.45, shade * 0.45, shade * 0.48, a + 0.1)  # Gummirille
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_play_icon(size: int, pressed: bool) -> ImageTexture:
	# Runder Play-Button: Kreis mit Dreieck
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(size, size) * 0.5
	var rad := size * 0.47
	var fill := Color(0.15, 0.75, 1.0, 0.75 if pressed else 0.55)
	var ring := Color(1, 1, 1, 0.9)
	var tri := PackedVector2Array([c + Vector2(-size * 0.13, -size * 0.2), c + Vector2(size * 0.22, 0), c + Vector2(-size * 0.13, size * 0.2)])
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			if d > rad:
				continue
			var col := fill
			if d > rad - 4.0:
				col = ring
			if Geometry2D.is_point_in_polygon(p, tri):
				col = Color(1, 1, 1, 0.95)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_handbrake_icon(size: int, pressed: bool) -> ImageTexture:
	# Symbol der Feststellbremse: Kreis mit Klammern, das "P" kommt als Text darauf
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a := 0.75 if pressed else 0.5
	var g := 0.85 if pressed else 0.7
	var c := Vector2(size, size) * 0.5
	var ring_r := size * 0.27
	var arc_r := size * 0.40
	for y in size:
		for x in size:
			var v := Vector2(x + 0.5, y + 0.5) - c
			var d := v.length()
			var col := Color(0, 0, 0, 0)
			if d < size * 0.48:
				col = Color(0.5, 0.5, 0.52, 0.12 if not pressed else 0.25)   # leichte Fläche zum Tippen
			if absf(d - ring_r) < size * 0.035:
				col = Color(g, g, g, a)
			var ang := absf(atan2(v.y, absf(v.x)))
			if absf(d - arc_r) < size * 0.03 and ang < deg_to_rad(48):
				col = Color(g, g, g, a)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _add_touch(name: String, action: String, size: Vector2i, text: String, col: Color) -> void:
	var b := TouchScreenButton.new()
	b.texture_normal = _make_tex(size.x, size.y, col, mini(24, size.x / 4))
	var pressed_col := col.lightened(0.35)
	pressed_col.a = minf(1.0, col.a + 0.25)
	b.texture_pressed = _make_tex(size.x, size.y, pressed_col, mini(24, size.x / 4))
	_add_touch_tex(name, action, b, size, text, 22 if size.x > 90 else 16)


func _add_touch_tex(name: String, action: String, b: TouchScreenButton, size: Vector2i, text: String, font: int, text_col := Color(1, 1, 1)) -> void:
	b.action = action
	b.passby_press = action.begins_with("steer") or action == "gas" or action == "brake"
	if text != "":
		var l := _label(font, HORIZONTAL_ALIGNMENT_CENTER)
		l.text = text
		l.size = Vector2(size)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", text_col)
		b.add_child(l)
	_touch_root.add_child(b)
	_touch_buttons[name] = b


func _build_touch() -> void:
	_touch_root = Node2D.new()
	add_child(_touch_root)
	wheel = SteeringWheel.new()
	wheel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	wheel.visible = false
	add_child(wheel)
	joystick = Joystick.new()
	joystick.visible = false
	add_child(joystick)
	var glass := Color(1, 1, 1, 0.16)
	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.add_theme_font_size_override("font_size", 26)
	_pause_btn.size = Vector2(60, 60)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.1, 0.14, 0.6)
	psb.border_color = Color(1, 1, 1, 0.5)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(30)
	_pause_btn.add_theme_stylebox_override("normal", psb)
	_pause_btn.add_theme_stylebox_override("hover", psb)
	_pause_btn.add_theme_stylebox_override("pressed", psb)
	_pause_btn.pressed.connect(func(): pause_pressed.emit())
	add_child(_pause_btn)
	for entry in [["left", "steer_left"], ["right", "steer_right"]]:
		var sb3 := TouchScreenButton.new()
		sb3.texture_normal = _make_icon(entry[0], 130, false)
		sb3.texture_pressed = _make_icon(entry[0], 130, true)
		_add_touch_tex(entry[0], entry[1], sb3, Vector2i(130, 130), "", 0)
	# Pedale: Bremse breiter, Gas schmal und hoch – wie im echten Auto
	var brake := TouchScreenButton.new()
	brake.texture_normal = _make_pedal(150, 170, false)
	brake.texture_pressed = _make_pedal(150, 170, true)
	_add_touch_tex("brake", "brake", brake, Vector2i(150, 170), "", 0)
	var gas := TouchScreenButton.new()
	gas.texture_normal = _make_pedal(105, 230, false)
	gas.texture_pressed = _make_pedal(105, 230, true)
	_add_touch_tex("gas", "gas", gas, Vector2i(105, 230), "", 0)
	var hb := TouchScreenButton.new()
	hb.texture_normal = _make_handbrake_icon(140, false)
	hb.texture_pressed = _make_handbrake_icon(140, true)
	_add_touch_tex("handbrake", "handbrake", hb, Vector2i(140, 140), "P", 40, Color(0.78, 0.78, 0.8, 0.75))
	for entry in [["bl", "blinker_left", "bleft"], ["hz", "hazard", "hazard"], ["br", "blinker_right", "bright"]]:
		var ib := TouchScreenButton.new()
		ib.texture_normal = _make_icon(entry[2], 84, false)
		ib.texture_pressed = _make_icon(entry[2], 84, true)
		_add_touch_tex(entry[0], entry[1], ib, Vector2i(84, 84), "", 0)
	var lb := TouchScreenButton.new()
	lb.texture_normal = _make_icon("light", 84, false)
	lb.texture_pressed = _make_icon("light", 84, true)
	_add_touch_tex("lights", "lights", lb, Vector2i(84, 84), "", 0)
	var camb := TouchScreenButton.new()
	camb.texture_normal = _make_icon("camera", 70, false)
	camb.texture_pressed = _make_icon("camera", 70, true)
	_add_touch_tex("cam", "camera", camb, Vector2i(70, 70), "", 0)
	_add_touch("help", "help", Vector2i(56, 56), "?", glass)
	_add_touch("climb", "climb", Vector2i(170, 70), "Klettern", Color(0.2, 0.55, 0.9, 0.55))
	_touch_buttons["climb"].visible = false
	_run_label = _touch_buttons["handbrake"].get_child(0)
	_stamina_bar = Control.new()
	_stamina_bar.size = Vector2(140, 12)
	_stamina_bar.visible = false
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.draw.connect(_draw_stamina)
	add_child(_stamina_bar)
	var door := TouchScreenButton.new()
	door.texture_normal = _make_door_icon(120, false)
	door.texture_pressed = _make_door_icon(120, true)
	_add_touch_tex("door", "door", door, Vector2i(120, 120), "", 0)
	_touch_buttons["door"].visible = false
	var play := TouchScreenButton.new()
	play.texture_normal = _make_play_icon(110, false)
	play.texture_pressed = _make_play_icon(110, true)
	_add_touch_tex("interact", "interact", play, Vector2i(110, 110), "", 0)
	_touch_buttons["interact"].visible = false


func _layout_touch() -> void:
	var s := get_viewport().get_visible_rect().size
	var m := 24.0
	wheel.position = Vector2(m, s.y - 230 - m)
	joystick.position = Vector2(m, s.y - 230 - m)
	apply_steer_mode()
	_touch_buttons["left"].position = Vector2(m, s.y - 130 - m)
	_touch_buttons["right"].position = Vector2(m + 150, s.y - 130 - m)
	_touch_buttons["gas"].position = Vector2(s.x - 105 - m, s.y - 230 - m)
	_touch_buttons["brake"].position = Vector2(s.x - 105 - 150 - m - 30, s.y - 170 - m)
	_touch_buttons["handbrake"].position = Vector2(s.x - 140 - m + 18, s.y - 230 - m - 155)
	# Blinker: über dem Lenkrad bzw. den Pfeiltasten
	var by := s.y - 230 - m - 192
	_touch_buttons["bl"].position = Vector2(m, by)
	_touch_buttons["hz"].position = Vector2(m + 98, by)
	_touch_buttons["br"].position = Vector2(m + 196, by)
	# Licht und Kamera in einer Reihe darunter
	_touch_buttons["lights"].position = Vector2(m, by + 96)
	_touch_buttons["cam"].position = Vector2(m + 98 + 7, by + 96 + 7)
	_touch_buttons["help"].position = Vector2(s.x - 56 - 12, 12)
	_touch_buttons["climb"].position = Vector2(s.x - 170 - m, s.y - 230 - m - 255)
	_stamina_bar.position = Vector2(s.x - 140 - m + 18, s.y - 230 - m - 155 + 150)
	_touch_buttons["interact"].position = Vector2(s.x * 0.5 - 55, s.y - 280)
	_touch_buttons["door"].position = Vector2(s.x - 140 - m + 18 - 140, s.y - 230 - m - 150)
	_layout_minimap()


## Lenkrad oder Pfeil-Tasten je nach Einstellung
func apply_steer_mode() -> void:
	var use_wheel := GameSettings.steer_mode == "wheel" and not _on_foot
	wheel.visible = use_wheel
	_touch_buttons["left"].visible = not use_wheel and not _on_foot
	_touch_buttons["right"].visible = not use_wheel and not _on_foot
	joystick.visible = _on_foot and _show_touch


func _layout_minimap() -> void:
	# Runde Karte oben links
	if minimap == null:
		return
	var d := 170.0 if _show_touch else 200.0
	_pause_btn.position = Vector2(16 + d + 10, 20)
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.offset_left = 16
	minimap.offset_right = 16 + d
	minimap.offset_top = 16
	minimap.offset_bottom = 16 + d


## Tankfüllung 0..1 (negativ = keine Anzeige)
func set_fuel(frac: float) -> void:
	if absf(frac - _fuel_frac) < 0.002:
		return
	_fuel_frac = frac
	_fuel_gauge.visible = frac >= 0.0
	_fuel_gauge.queue_redraw()


## Im Boot: Tacho und Pedale wie beim Auto (Joystick und Lauf-Knopf weg)
func set_boat(on: bool) -> void:
	set_on_foot(false)
	if on:
		_speed.visible = true
		_unit.visible = true
		_gear.visible = true
		_fuel_gauge.visible = false
		_stamina_bar.visible = false
		_touch_buttons["handbrake"].visible = false
		for k in ["bl", "hz", "br", "lights"]:
			_touch_buttons[k].visible = false
	else:
		_touch_buttons["handbrake"].visible = true


func set_climb(on: bool) -> void:
	_climb_visible = on


func set_stamina(v: float) -> void:
	stamina = v
	_stamina_bar.queue_redraw()


func _draw_stamina() -> void:
	var w := _stamina_bar.size.x
	_stamina_bar.draw_rect(Rect2(0, 0, w, 12), Color(0, 0, 0, 0.45))
	var col := Color(0.35, 0.9, 0.4) if stamina > 0.3 else Color(1, 0.45, 0.25)
	_stamina_bar.draw_rect(Rect2(2, 2, (w - 4) * clampf(stamina, 0.0, 1.0), 8), col)


func _draw_fuel() -> void:
	var font := ThemeDB.fallback_font
	var low := _fuel_frac < 0.15
	var blink := low and fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0
	_fuel_gauge.draw_string_outline(font, Vector2(0, 21), "TANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0))
	_fuel_gauge.draw_string(font, Vector2(0, 21), "TANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.4, 0.3) if blink else Color(1, 1, 1))
	var r := Rect2(46, 8, 80, 14)
	_fuel_gauge.draw_rect(r.grow(2), Color(0, 0, 0, 0.6))
	var col := Color(1, 0.3, 0.25) if low else Color(1, 0.75, 0.3)
	_fuel_gauge.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(_fuel_frac, 0, 1), r.size.y)), col)


## Tür-Symbol anzeigen (im Auto oder neben einem Auto). text: z. B. "Aussteigen"
func set_door(show: bool, text := "") -> void:
	_door_visible = show
	if show:
		_door_prompt.text = "[G] " + text


## Zu Fuß: Tacho, Gang und Tankanzeige ausblenden
func set_on_foot(on: bool) -> void:
	_on_foot = on
	for k in ["gas", "brake"]:
		_touch_buttons[k].visible = not on
	for k in ["bl", "hz", "br", "lights"]:
		_touch_buttons[k].visible = false if on else (GameSettings.show_blinker)
	_touch_buttons["handbrake"].visible = true
	_run_label.text = "LAUF" if on else "P"
	_run_label.add_theme_font_size_override("font_size", 26 if on else 40)
	_stamina_bar.visible = on
	if not on:
		_climb_visible = false
		_touch_buttons["climb"].visible = false
	apply_steer_mode()
	_speed.visible = not on
	_unit.visible = not on
	_gear.visible = not on
	if on:
		_fuel_gauge.visible = false


func _tri_inside(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))


## Runde Symbole: "left", "right" (Blinker), "hazard" (Warnblinker), "camera"
func _make_icon(kind: String, size: int, pressed: bool) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a := 0.75 if pressed else 0.5
	var f := float(size)
	var c := Vector2(f, f) * 0.5
	var rad := f * 0.47
	var glyph := Color(1, 0.72, 0.15, 0.95) if kind != "camera" else Color(0.92, 0.92, 0.96, 0.95)
	if kind == "light":
		glyph = Color(1, 0.95, 0.55, 0.95)
	if kind == "left" or kind == "right":
		glyph = Color(0.95, 0.95, 1.0, 0.9)
	if kind == "hazard":
		glyph = Color(1, 0.3, 0.25, 0.95)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			if d > rad:
				continue
			var col := Color(0.55, 0.55, 0.58, a)
			if d > rad - 2.5:
				col = Color(0.9, 0.9, 0.95, a + 0.25)
			var on := false
			match kind:
				"left", "right", "bleft", "bright":
					var q := p
					if kind == "right" or kind == "bright":
						q = Vector2(f - p.x, p.y)
					# Pfeil nach links: Spitze links, Schaft rechts
					on = _tri_inside(q, Vector2(f * 0.18, f * 0.5), Vector2(f * 0.5, f * 0.22), Vector2(f * 0.5, f * 0.78)) \
						or Rect2(f * 0.46, f * 0.4, f * 0.36, f * 0.2).has_point(q)
				"hazard":
					var outer := _tri_inside(p, Vector2(f * 0.5, f * 0.16), Vector2(f * 0.86, f * 0.78), Vector2(f * 0.14, f * 0.78))
					var inner := _tri_inside(p, Vector2(f * 0.5, f * 0.34), Vector2(f * 0.7, f * 0.7), Vector2(f * 0.3, f * 0.7))
					on = outer and not inner
				"light":
					var body2 := p.distance_to(Vector2(f * 0.36, f * 0.5)) < f * 0.17 and p.x < f * 0.4
					var rays := p.x > f * 0.5 and p.x < f * 0.82 and (absf(p.y - f * 0.36) < f * 0.03 or absf(p.y - f * 0.5) < f * 0.03 or absf(p.y - f * 0.64) < f * 0.03)
					var cap := Rect2(f * 0.36, f * 0.34, f * 0.1, f * 0.32).has_point(p)
					on = body2 or rays or cap
				"camera":
					var body := Rect2(f * 0.2, f * 0.34, f * 0.6, f * 0.4).has_point(p)
					var bump := Rect2(f * 0.38, f * 0.27, f * 0.24, f * 0.08).has_point(p)
					var lens := p.distance_to(Vector2(f * 0.5, f * 0.54)) < f * 0.12
					on = (body or bump) and not lens
			if on:
				col = glyph if not pressed else glyph.lightened(0.3)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _make_door_icon(size: int, pressed: bool) -> ImageTexture:
	# Autotür: Kreis, darin eine Tür mit Fenster und Griff
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a := 0.75 if pressed else 0.5
	var c := Vector2(size, size) * 0.5
	var rad := size * 0.47
	var door := Rect2(size * 0.3, size * 0.22, size * 0.4, size * 0.56)
	var window := Rect2(size * 0.35, size * 0.28, size * 0.3, size * 0.16)
	var handle := Rect2(size * 0.52, size * 0.56, size * 0.12, size * 0.04)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			if d > rad:
				continue
			var col := Color(0.55, 0.55, 0.58, a)
			if d > rad - 4.0:
				col = Color(0.85, 0.85, 0.88, a + 0.2)
			if door.has_point(p):
				col = Color(0.92, 0.92, 0.95, 0.85)
			if window.has_point(p):
				col = Color(0.35, 0.5, 0.65, 0.9)
			if handle.has_point(p):
				col = Color(0.3, 0.3, 0.33, 0.95)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
