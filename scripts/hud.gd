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
var boat: Ride            ## Boot, Jetski oder Flugzeug, in dem man gerade sitzt
var _flying := false
var _passenger := false     ## Fahrgast im Taxi: nur Tacho und Tür, keine Fahrtasten
var _on_foot := false
var _climb_visible := false
var _stamina_bar: Control
var stamina := 1.0
var _pause_btn: Button
var phone: Phone      ## Handy mit Taxi-App
var online: OnlinePlay            ## nur auf den Online-Karten
var online_hud: OnlineHud         ## Sprechblase und Chat-Zeilen
signal pause_pressed
signal events_pressed         ## Aufklapp-Menü: Events der Woche
signal flashlight_pressed     ## Aufklapp-Menü: Taschenlampe an/aus (zu Fuß)
signal unstuck_pressed        ## Aufklapp-Menü: Auto wieder auf die Räder stellen
var _menu_btn: Button
var _menu_panel: PanelContainer
var _menu_light: Button
var _menu_unstuck: Button
var _menu_events: Button
var _money: Label
var _race: Label
var _action_icon: ActionIcon      # Symbol am Banner (Tippen = Betreten, Knacken ...)
var _banner_action: Label
var _run_icon: ActionIcon         # zu Fuß: Laufen
var _nitro_icon: ActionIcon       # im Auto: Nitro zünden
var _nitro_bar: Control           # Flaschen und Restzeit über dem Tacho
var _nitros := 0
var _nitro_frac := 0.0            # laufendes Nitro: 1 = gerade gezündet, 0 = aus
var _climb_icon: ActionIcon       # zu Fuß: Klettern (ersetzt Laufen)
var _dash: Control                # dunkle Fläche hinter Tacho und Gang
var _money_box: PanelContainer
var _banner: PanelContainer
var _banner_name: Label
var _banner_sub: Label
var _banner_style: StyleBoxFlat
var _can_enter := false
var _limit_sign: Control
var _limit_label: Label
var _stvo_label: Label
var _wanted: Control
var _thrust_gauge: Control
var thrust_lever: ThrottleLever  ## Schubhebel rechts, nur beim Fliegen
const BANNER_W := 340.0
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
var _attention := 0.0          ## Fortschritt zum nächsten Stern 0..1
var _bust := 0.0
var minimap: Minimap
var events: Events               ## null auf Karten ohne Stadt
var missions_badge: Control      ## Stern-Symbol für Tagesaufgaben und Missionen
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
	if visible and Input.is_action_just_pressed("help"):
		if (minimap and minimap.race and minimap.race.is_active()) or (events and events.active()):
			pause_pressed.emit()          # im Rennen: Pause statt Hilfe
		else:
			_help.visible = not _help.visible
	if _help.visible and (Input.is_action_pressed("gas") or (car and car.touch_gas > 0.0)):
		_help.visible = false
	if car == null:
		return
	if boat is Aircraft:
		_speed.text = "%d" % roundi(absf(boat.speed_kmh))
		_gear.text = "%d m" % roundi(boat.altitude)
		_gear.modulate = Color(0.6, 0.9, 1.0)
		_thrust_gauge.queue_redraw()
		# Angefasst gibt der Hebel den Schub vor, sonst zeigt er ihn (Tasten, Controller, Einsteigen)
		if thrust_lever.is_held():
			boat.lever = thrust_lever.value
		else:
			thrust_lever.value = boat.lever
		thrust_lever.min_mark = boat.min_lever()
	elif boat != null:
		_speed.text = "%d" % roundi(absf(boat.speed_kmh))
		_gear.text = "R" if boat.reverse_mode else "B"
		_gear.modulate = Color(1, 0.55, 0.2) if boat.reverse_mode else Color(0.5, 0.85, 1)
	else:
		_speed.text = "%d" % roundi(absf(car.speed_kmh))
		_gear.text = "R" if car.reverse_mode else ("D%d" % car.gear)
		_gear.modulate = Color(1, 0.55, 0.2) if car.reverse_mode else Color(1, 1, 1)
	_offroad.visible = false
	_dash.visible = _speed.visible
	_action_icon.visible = _can_enter and _banner_shown
	_action_icon.button.visible = _show_touch
	_banner_action.visible = _can_enter and _banner_shown
	# Symbol hängt links am Banner, mittig auf der Höhe
	_action_icon.position = Vector2(_banner.position.x - _action_icon.size.x * 0.62,
		_banner.position.y + (_banner.size.y - _action_icon.size.y) * 0.5)
	_touch_buttons["door"].visible = _door_visible
	_update_foot_buttons()
	_door_prompt.visible = _door_visible and not _show_touch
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


## Stern-Symbol der Aufträge unter die Pause-Taste setzen
func add_missions_badge(b: MissionsBadge) -> void:
	missions_badge = b
	b.money_target = _money_box
	_root.add_child(b)
	_layout_minimap()


## Online-Karte: Taxis gibt es dort nicht, an die Stelle des Handys kommt die Sprechblase
func add_online(o: OnlinePlay) -> void:
	online = o
	phone.visible = false
	online_hud = OnlineHud.new()
	online_hud.online = o
	add_child(online_hud)
	_layout_minimap()


func touch_active() -> bool:
	return _show_touch


## Liegt ein Touch-Punkt auf einem Button, Pedal oder der Minikarte?
func is_on_touch_control(pos: Vector2) -> bool:
	if minimap and minimap.get_global_rect().has_point(pos):
		return true
	if online_hud and online_hud.touch_rect().grow(6.0).has_point(pos):
		return true
	if phone and phone.visible and phone.touch_rect().grow(6.0).has_point(pos):
		return true
	if _action_icon.visible and _action_icon.get_global_rect().grow(10.0).has_point(pos):
		return true
	if not _touch_root.visible:
		return false
	for b in _touch_buttons.values():
		if not b.visible or b.texture_normal == null:
			continue
		var r := Rect2(b.global_position, b.texture_normal.get_size() * b.global_scale)
		if r.grow(10.0).has_point(pos):
			return true
	for ic in [_run_icon, _climb_icon, _nitro_icon]:
		if ic.is_visible_in_tree() and ic.get_global_rect().grow(10.0).has_point(pos):
			return true
	return false


## StVO-Anzeige: Tempolimit-Schild (0 = keins) und Punktestand
func set_stvo(on: bool, limit: int, points: int, ban_left: float) -> void:
	var show_blink := (GameSettings.show_blinker or on) and not _on_foot and boat == null
	for k in ["bl", "hz", "br", "lights"]:
		_touch_buttons[k].visible = show_blink
	_limit_sign.visible = on and limit > 0
	_limit_label.text = str(limit)
	_stvo_label.visible = Gfx.has_city or online != null
	if online:
		_stvo_label.text = online.status_text()
		_stvo_label.add_theme_color_override("font_color", Color(0.6, 1, 0.7) if online.state == "da" else Color(1, 0.75, 0.4))
	elif not on:
		_stvo_label.text = "StVO aus"
		_stvo_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	elif ban_left > 0.0:
		_stvo_label.text = "FAHRVERBOT Stadt %d s" % int(ban_left)
		_stvo_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	else:
		_stvo_label.text = "StVO an  ·  Punkte %d/8" % points
		_stvo_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if points > 0 else Color(0.6, 1, 0.6))


## Fahndungsstufe als Sterne, bust: Fortschritt "Erwischt", attention: der nächste Stern füllt sich.
## Ohne Fahndung und Aufmerksamkeit ausgeblendet.
func set_wanted(level: int, bust: float, attention := 0.0) -> void:
	_wanted_level = level
	_bust = bust
	_attention = attention
	_wanted.visible = level > 0 or attention > 0.01
	_wanted.queue_redraw()


func _draw_wanted() -> void:
	var font := ThemeDB.fallback_font
	var txt := "FAHNDUNG" if _wanted_level > 0 else "POLIZEI"
	_wanted.draw_string_outline(font, Vector2(0, 26), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0))
	_wanted.draw_string(font, Vector2(0, 26), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.35, 0.3) if _wanted_level > 0 else Color(0.85, 0.85, 0.85))
	for k in Crime.MAX_STARS:
		var c := Vector2(148 + k * 28, 18)
		var pts := PackedVector2Array()
		for q in 10:
			var r := 12.0 if q % 2 == 0 else 5.0
			var a := -PI / 2 + q * PI / 5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		_wanted.draw_colored_polygon(pts, Color(1, 0.85, 0.2) if k < _wanted_level else Color(0.08, 0.08, 0.1, 0.75))
		if k == _wanted_level and _attention > 0.01:
			# Der nächste Stern füllt sich von unten
			var top := c.y + 12.0 - 24.0 * clampf(_attention, 0.0, 1.0)
			var clip := PackedVector2Array([Vector2(c.x - 13, top), Vector2(c.x + 13, top), Vector2(c.x + 13, c.y + 13), Vector2(c.x - 13, c.y + 13)])
			for part in Geometry2D.intersect_polygons(pts, clip):
				if part.size() >= 3:
					_wanted.draw_colored_polygon(part, Color(1, 0.6, 0.15))
	if _bust > 0.0:
		_wanted.draw_rect(Rect2(0, 38, 230, 10), Color(0.2, 0.2, 0.2, 0.8))
		_wanted.draw_rect(Rect2(0, 38, 230 * _bust, 10), Color(1, 0.2, 0.2))


func set_repair_packs(n: int) -> void:
	_packs.visible = n > 0
	_packs.text = "Reparaturpaket x%d" % n


## Nitro: Flaschen im Vorrat und Rest des laufenden Schubs (0..1), nur im Auto sichtbar
func set_nitro(n: int, frac: float, driving: bool) -> void:
	var show := driving and (n > 0 or frac > 0.0)
	_nitro_bar.visible = show
	_nitro_icon.visible = driving and n > 0
	if n != _nitros or frac != _nitro_frac:
		_nitros = n
		_nitro_frac = frac
		_nitro_bar.queue_redraw()


func _draw_nitro() -> void:
	var w := _nitro_bar.size.x
	_nitro_bar.draw_style_box(_glass_style(Color(0.04, 0.05, 0.09, 0.62), Color(0.3, 0.7, 1.0, 0.5), 14), Rect2(Vector2.ZERO, _nitro_bar.size))
	var cap := "NITRO" if _show_touch else "NITRO [Leertaste]"
	_nitro_bar.draw_string(ThemeDB.fallback_font, Vector2(14, 22), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.75, 0.9, 1.0))
	for k in Nitros.MAX:
		var x := w - 20.0 - (Nitros.MAX - 1 - k) * 20.0
		var col := Color(0.25, 0.7, 1.0) if k < _nitros else Color(1, 1, 1, 0.16)
		_nitro_bar.draw_rect(Rect2(x - 5, 11, 10, 14), col)
		_nitro_bar.draw_rect(Rect2(x - 2, 6, 4, 4), col)
	if _nitro_frac > 0.0:
		_nitro_bar.draw_rect(Rect2(12, _nitro_bar.size.y - 5, (w - 24) * _nitro_frac, 3), Color(0.45, 0.85, 1.0))


func set_money(v: int) -> void:
	_money.text = SaveGame.fmt_money(v)


func set_race_text(text: String) -> void:
	_race.text = text
	_race.visible = text != ""


## Hinweis für eine Aktion an einem Ort (z. B. "Rennen starten"). Leer = ausblenden.
## Banner mit dem Namen eines Gebäudes oder Ortes in der Nähe. name leer = ausblenden.
## can_enter: Symbol zum Betreten/Starten am Banner anzeigen. icon: Art des Symbols
## (siehe ActionIcon, z. B. "race", "casino"). Leer = aus action ableiten.
func set_banner(name: String, subtitle := "", col := Color(1, 1, 1), can_enter := false, action := "Betreten", preview := "", icon := "") -> void:
	_can_enter = can_enter
	_banner_action.text = (action if _show_touch else "[Enter]  " + action).to_upper()
	_banner_action.add_theme_color_override("font_color", col.lightened(0.35))
	_action_icon.kind = icon if icon != "" else _icon_for_action(action)
	_action_icon.accent = col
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
	# Lange Hinweise kleiner und auf zwei Zeilen, damit sie nicht über den Rand laufen
	_toast.add_theme_font_size_override("font_size", 40 if text.length() < 36 else 28)
	_toast.text = text
	_toast_time = seconds
	_toast.modulate.a = 1.0


# ---------------------------------------------------------------- Aufbau

## Einheitlicher Look für Flächen im HUD: dunkles Glas, feiner heller Rand, weicher Schatten
func _glass_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	return sb


## Symbol passend zur Aktion, wenn der Aufrufer keins nennt
func _icon_for_action(action: String) -> String:
	match action:
		"Knacken": return "steal"
		"Starten": return "race"
		"Rausgehen": return "exit"
		"Losfahren": return "car"
		"Hinsetzen": return "poker"
		"Öffnen": return "manage"
		"Spielen": return "casino"
	return ""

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

	# Dunkle, abgerundete Fläche hinter Tacho und Gang: gut lesbar vor jedem Hintergrund
	_dash = Control.new()
	_dash.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dash.offset_left = -130
	_dash.offset_right = 230
	_dash.offset_top = -122
	_dash.offset_bottom = -12
	_dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash.draw.connect(func():
		var sb := _glass_style(Color(0.04, 0.05, 0.09, 0.62), Color(1, 1, 1, 0.14), 26)
		_dash.draw_style_box(sb, Rect2(Vector2.ZERO, _dash.size))
		# feine Trennlinie zwischen Tempo und Gang
		_dash.draw_line(Vector2(222, 20), Vector2(222, _dash.size.y - 20), Color(1, 1, 1, 0.15), 2.0))
	root.add_child(_dash)

	_nitro_bar = Control.new()
	_nitro_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_nitro_bar.offset_left = -100
	_nitro_bar.offset_right = 180
	_nitro_bar.offset_top = -162
	_nitro_bar.offset_bottom = -128
	_nitro_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nitro_bar.visible = false
	_nitro_bar.draw.connect(_draw_nitro)
	root.add_child(_nitro_bar)

	_speed = _label(64, HORIZONTAL_ALIGNMENT_CENTER)
	_speed.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speed.offset_left = -120
	_speed.offset_right = 100
	_speed.offset_top = -124
	_speed.offset_bottom = -44
	root.add_child(_speed)

	var unit := _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_unit = unit
	unit.text = "km/h"
	unit.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	unit.offset_left = -70
	unit.offset_right = 50
	unit.offset_top = -48
	unit.offset_bottom = -20
	unit.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	root.add_child(unit)

	_gear = _label(30, HORIZONTAL_ALIGNMENT_CENTER)
	_gear.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gear.offset_left = 100
	_gear.offset_right = 220
	_place_gear(false)
	root.add_child(_gear)

	_toast = _label(40, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.offset_top = 170
	_toast.offset_bottom = 230
	_toast.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	root.add_child(_toast)

	# Oben in der Mitte: Geld (immer sichtbar), darunter StVO, Rennen, Fahndung, Pakete
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -260
	top.offset_right = 260
	top.offset_top = 12
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	_money_box = PanelContainer.new()
	_money_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_money_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var msb := _glass_style(Color(0.04, 0.05, 0.09, 0.7), Color(0.45, 1, 0.55, 0.55), 22)
	msb.content_margin_left = 22
	msb.content_margin_right = 22
	msb.content_margin_top = 3
	msb.content_margin_bottom = 5
	_money_box.add_theme_stylebox_override("panel", msb)
	top.add_child(_money_box)
	_money = _label(30, HORIZONTAL_ALIGNMENT_CENTER)
	_money.add_theme_color_override("font_color", Color(0.55, 1, 0.6))
	_money_box.add_child(_money)

	_stvo_label = _label(18, HORIZONTAL_ALIGNMENT_CENTER)
	top.add_child(_stvo_label)

	_race = _label(28, HORIZONTAL_ALIGNMENT_CENTER)
	_race.add_theme_color_override("font_color", Color(1, 0.5, 0.85))
	_race.visible = false
	top.add_child(_race)

	_wanted = Control.new()
	_wanted.custom_minimum_size = Vector2(276, 50)
	_wanted.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wanted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted.draw.connect(_draw_wanted)
	_wanted.visible = false
	top.add_child(_wanted)

	_packs = _label(18, HORIZONTAL_ALIGNMENT_CENTER)
	_packs.add_theme_color_override("font_color", Color(0.5, 1, 0.6))
	_packs.visible = false
	top.add_child(_packs)

	_door_prompt = _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_door_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_door_prompt.offset_left = -200
	_door_prompt.offset_right = 200
	_door_prompt.offset_top = -196
	_door_prompt.offset_bottom = -166
	_door_prompt.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_door_prompt.visible = false
	root.add_child(_door_prompt)

	# StVO: Punkte und Tempolimit-Schild neben dem Tacho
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

	# Im Flugzeug: Schubanzeige rechts neben dem Tacho, unter der Höhe
	_thrust_gauge = Control.new()
	_thrust_gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_thrust_gauge.offset_left = 92
	_thrust_gauge.offset_right = 222
	_thrust_gauge.offset_top = -62
	_thrust_gauge.offset_bottom = -32
	_thrust_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thrust_gauge.draw.connect(_draw_thrust)
	_thrust_gauge.visible = false
	root.add_child(_thrust_gauge)

	# Fenster mit Gebäudenamen und Vorschaubild: gleitet von rechts herein
	_preview = PreviewCache.new()
	add_child(_preview)
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_banner.offset_top = 76
	_banner.offset_left = BANNER_HIDDEN
	_banner.offset_right = BANNER_HIDDEN + BANNER_W
	_banner_style = _glass_style(Color(0.035, 0.04, 0.08, 0.86), Color(1, 1, 1), 16)
	_banner_style.set_border_width_all(0)
	_banner_style.border_width_left = 6
	_banner_style.content_margin_left = 40     # Platz für das Symbol, das links überlappt
	_banner_style.content_margin_right = 16
	_banner_style.content_margin_top = 10
	_banner_style.content_margin_bottom = 12
	_banner.add_theme_stylebox_override("panel", _banner_style)
	var bv := VBoxContainer.new()
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_theme_constant_override("separation", 2)
	_banner.add_child(bv)
	_banner_img = TextureRect.new()
	_banner_img.custom_minimum_size = Vector2(BANNER_W - 56, 84)
	_banner_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_banner_img)
	_banner_name = _label(24)
	_banner_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_name.custom_minimum_size = Vector2(BANNER_W - 56, 0)
	bv.add_child(_banner_name)
	_banner_sub = _label(16)
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_sub.custom_minimum_size = Vector2(BANNER_W - 56, 0)
	_banner_sub.add_theme_color_override("font_color", Color(0.8, 0.82, 0.88))
	bv.add_child(_banner_sub)
	# Was beim Tippen auf das Symbol passiert, z. B. "BETRETEN"
	_banner_action = _label(17)
	_banner_action.add_theme_constant_override("outline_size", 0)
	_banner_action.visible = false
	bv.add_child(_banner_action)
	root.add_child(_banner)
	# Rundes Aktionssymbol links am Banner (ersetzt den alten Play-Button)
	_action_icon = ActionIcon.new("interact", 92)
	_action_icon.visible = false
	root.add_child(_action_icon)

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
Handbremse (Drift):  Shift  (Touch: (P)-Symbol)
Nitro zünden:  Leertaste  (Touch: blaues Flaschen-Symbol), Flaschen liegen in der Stadt und im Stuntpark
Tür (aus-/einsteigen, Autos klauen):  G  (Touch: Tür-Symbol neben der Handbremse)
Zu Fuß: W/S laufen, A/D drehen, Leertaste oder Shift = rennen
Flugzeug und Hubschrauber: Pfeil hoch/runter = Schub  (Touch: Schubhebel rechts),
   W = steigen, S = sinken, A/D = Kurve  (Touch: Joystick links)
Blinker:  Q / E,  Warnblinker:  X
Licht:  L,  Kamera:  C (Wischen oder Maus ziehen dreht sie),  Reset:  R\nStVO-Modus an/aus:  V  (Tempolimits, Ampeln, Blinker, Punkte)
Betreten usw. (Symbol am Ortsfenster):  Enter,  Karte:  M oder Minikarte antippen
Diese Hilfe:  F1 oder Esc  (im Rennen: Pause)

Controller: Trigger = Gas/Bremse, Stick = Lenken, A = Handbremse

Tippe auf die Minikarte, wähle ein Ziel und folge der grünen Linie.
Orte mit Symbol zum Antippen: Autohaus, Rennstrecke, Turbo Garage (Tuning),
Deine Garage (Sammlung), Vegas Bank (Sparkonto), Hehler (geklaute Autos),
Lackiererei (bei Polizeijagd einfahren: neuer Lack, die Polizei verliert dich).
Geparkte Autos kannst du im Stand knacken, aber Vorsicht vor der Polizei!"""
	if Gfx.online != "":
		l.text += "\n\nOnline: Mit T schreibst du im Chat. Andere Autos sind nicht fest, sie schieben dich nur weg."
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
	thrust_lever = ThrottleLever.new()
	thrust_lever.visible = false
	add_child(thrust_lever)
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
	_build_quick_menu(psb)
	phone = Phone.new()
	add_child(phone)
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
	# Zu Fuß sitzt an der Stelle der Handbremse das Laufen-Symbol. Kann man klettern,
	# ersetzt das Klettern-Symbol das Laufen.
	_run_icon = ActionIcon.new("run", 124)
	_run_icon.kind = "run"
	_run_icon.accent = Color(0.55, 0.6, 0.7)
	_run_icon.visible = false
	_touch_root.add_child(_run_icon)
	_climb_icon = ActionIcon.new("climb", 124)
	_climb_icon.kind = "climb"
	_climb_icon.accent = Color(0.25, 0.65, 1.0)
	_climb_icon.visible = false
	_touch_root.add_child(_climb_icon)
	_nitro_icon = ActionIcon.new("nitro", 116)
	_nitro_icon.kind = "nitro"
	_nitro_icon.accent = Nitros.COLOR
	_nitro_icon.visible = false
	_touch_root.add_child(_nitro_icon)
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


func _layout_touch() -> void:
	var s := get_viewport().get_visible_rect().size
	var m := 24.0
	wheel.position = Vector2(m, s.y - 230 - m)
	joystick.position = Vector2(m, s.y - 230 - m)
	thrust_lever.position = Vector2(s.x - thrust_lever.size.x - m, s.y - thrust_lever.size.y - m)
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
	var hb_pos := Vector2(s.x - 140 - m + 18, s.y - 230 - m - 155)
	_run_icon.position = hb_pos + Vector2(8, 8)
	_climb_icon.position = hb_pos + Vector2(8, 8)
	_stamina_bar.position = Vector2(s.x - 140 - m + 18, s.y - 230 - m - 155 + 150)
	_touch_buttons["door"].position = Vector2(s.x - 140 - m + 18 - 140, s.y - 230 - m - 150)
	# Nitro links neben der Tür, über der Bremse gut mit dem Daumen erreichbar
	_nitro_icon.position = _touch_buttons["door"].position + Vector2(-134, 34)
	_layout_minimap()


## Lenkrad oder Pfeil-Tasten je nach Einstellung
func apply_steer_mode() -> void:
	var use_wheel := GameSettings.steer_mode == "wheel" and not _on_foot
	wheel.visible = use_wheel
	_touch_buttons["left"].visible = not use_wheel and not _on_foot
	_touch_buttons["right"].visible = not use_wheel and not _on_foot
	if _flying:
		wheel.visible = false
		_touch_buttons["left"].visible = false
		_touch_buttons["right"].visible = false
	joystick.visible = (_on_foot or _flying) and _show_touch and not _passenger
	thrust_lever.visible = _flying and _show_touch


func _layout_minimap() -> void:
	# Runde Karte oben links
	if minimap == null:
		return
	var d := 170.0 if _show_touch else 200.0
	_pause_btn.position = Vector2(16 + d + 10, 20)
	phone.position = Vector2(16 + d + 10, 20 + 70)
	if online_hud:
		online_hud.place(phone.position, _show_touch)
	if missions_badge:
		missions_badge.position = phone.position + Vector2(0, 70)
	if _menu_btn:
		_menu_btn.position = _pause_btn.position + Vector2(70, 0)
		_menu_panel.position = _menu_btn.position + Vector2(0, 70)
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.offset_left = 16
	minimap.offset_right = 16 + d
	minimap.offset_top = 16
	minimap.offset_bottom = 16 + d


## Gang mittig in seinem Feld, im Flugzeug (Höhe) weiter oben über der Schubanzeige
func _place_gear(flying: bool) -> void:
	_gear.offset_top = -112 if flying else -87
	_gear.offset_bottom = -72 if flying else -47


## Im Flugzeug: links der Joystick, rechts der Schubhebel statt der Pedale.
## Unter dem Tempo steht die Höhe, daneben der Schub.
func set_flying(on: bool) -> void:
	_flying = on
	joystick.flight = on
	_place_gear(on)
	if on:
		set_boat(true)
		_gear.visible = true
		_thrust_gauge.visible = true
		_menu_unstuck.visible = false
		for k in ["gas", "brake"]:
			_touch_buttons[k].visible = false
	_layout_touch()


## Im Boot: Tacho und Pedale wie beim Auto (Joystick und Lauf-Knopf weg)
func set_boat(on: bool) -> void:
	set_on_foot(false)
	if on:
		_speed.visible = true
		_unit.visible = true
		_gear.visible = true
		_thrust_gauge.visible = false
		_stamina_bar.visible = false
		_touch_buttons["handbrake"].visible = false
		for k in ["bl", "hz", "br", "lights"]:
			_touch_buttons[k].visible = false
	else:
		_touch_buttons["handbrake"].visible = true


## Als Fahrgast im Taxi: alles zum Fahren und Laufen weg, der Tacho bleibt
func set_passenger(on: bool) -> void:
	_passenger = on
	set_on_foot(true)
	_stamina_bar.visible = not on
	_menu_btn.visible = not on
	if on:
		_menu_panel.visible = false
	_speed.visible = on
	_unit.visible = on


func set_climb(on: bool) -> void:
	_climb_visible = on


## Zu Fuß: Laufen oder Klettern an der Stelle der Handbremse
func _update_foot_buttons() -> void:
	var climb := _climb_visible and _on_foot and not _passenger
	# Nicht umschalten, solange gerade gelaufen wird (Finger liegt noch auf dem Knopf)
	if climb and _run_icon.visible and _run_icon.button.is_pressed():
		climb = false
	_climb_icon.visible = climb
	_run_icon.visible = _on_foot and not climb and not _passenger


func set_stamina(v: float) -> void:
	stamina = v
	_stamina_bar.queue_redraw()


func _draw_stamina() -> void:
	var w := _stamina_bar.size.x
	_stamina_bar.draw_rect(Rect2(0, 0, w, 12), Color(0, 0, 0, 0.45))
	var col := Color(0.35, 0.9, 0.4) if stamina > 0.3 else Color(1, 0.45, 0.25)
	_stamina_bar.draw_rect(Rect2(2, 2, (w - 4) * clampf(stamina, 0.0, 1.0), 8), col)


## Im Flugzeug: Schub als Balken neben dem Tacho
func _draw_thrust() -> void:
	if not boat is Aircraft:
		return
	var font := ThemeDB.fallback_font
	var cap := "SCHUB"
	_thrust_gauge.draw_string_outline(font, Vector2(-6, 21), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0))
	_thrust_gauge.draw_string(font, Vector2(-6, 21), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
	var bar := Rect2(50, 8, 76, 14)
	_thrust_gauge.draw_rect(bar.grow(2), Color(0, 0, 0, 0.6))
	_thrust_gauge.draw_rect(Rect2(bar.position, Vector2(bar.size.x * boat.throttle, bar.size.y)), Color(0.4, 0.85, 1.0))


## Tür-Symbol anzeigen (im Auto oder neben einem Auto). text: z. B. "Aussteigen"
func set_door(show: bool, text := "") -> void:
	_door_visible = show
	if show:
		_door_prompt.text = "[G] " + text


## Zu Fuß: Tacho und Gang ausblenden
func set_on_foot(on: bool) -> void:
	_on_foot = on
	_update_quick_menu()
	for k in ["gas", "brake"]:
		_touch_buttons[k].visible = not on
	for k in ["bl", "hz", "br", "lights"]:
		_touch_buttons[k].visible = false if on else (GameSettings.show_blinker)
	_touch_buttons["handbrake"].visible = not on
	_stamina_bar.visible = on
	if not on:
		_climb_visible = false
	_update_foot_buttons()
	apply_steer_mode()
	_speed.visible = not on
	_unit.visible = not on
	_gear.visible = not on
	_thrust_gauge.visible = false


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


# ---------------------------------------------------------------- Aufklapp-Menü

## Runder Knopf neben der Pause: klappt ein kleines Menü auf
## (zu Fuß: Taschenlampe, im Auto: Auto wieder auf die Räder stellen)
func _build_quick_menu(style: StyleBoxFlat) -> void:
	_menu_btn = Button.new()
	_menu_btn.text = "☰"
	_menu_btn.focus_mode = Control.FOCUS_NONE
	_menu_btn.add_theme_font_size_override("font_size", 28)
	_menu_btn.size = Vector2(60, 60)
	for st in ["normal", "hover", "pressed"]:
		_menu_btn.add_theme_stylebox_override(st, style)
	_menu_btn.pressed.connect(func():
		_menu_panel.visible = not _menu_panel.visible
		_update_quick_menu())
	add_child(_menu_btn)
	_menu_panel = PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.08, 0.12, 0.85)
	ps.border_color = Color(1, 1, 1, 0.35)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(10)
	_menu_panel.add_theme_stylebox_override("panel", ps)
	_menu_panel.visible = false
	add_child(_menu_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_menu_panel.add_child(v)
	_menu_light = _quick_button("Taschenlampe an", func():
		flashlight_pressed.emit())
	v.add_child(_menu_light)
	_menu_unstuck = _quick_button("Auto aufstellen", func():
		_menu_panel.visible = false
		unstuck_pressed.emit())
	v.add_child(_menu_unstuck)
	_menu_events = _quick_button("Events der Woche", func():
		_menu_panel.visible = false
		events_pressed.emit())
	v.add_child(_menu_events)
	_update_quick_menu()


func _quick_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(230, 54)
	b.add_theme_font_size_override("font_size", 20)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.1)
	st.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	var stp := st.duplicate() as StyleBoxFlat
	stp.bg_color = Color(1, 1, 1, 0.25)
	b.add_theme_stylebox_override("pressed", stp)
	b.pressed.connect(cb)
	return b


func _update_quick_menu() -> void:
	if _menu_light == null:
		return
	_menu_light.visible = _on_foot
	_menu_unstuck.visible = not _on_foot
	_menu_events.visible = events != null and not events.active()


## Text des Taschenlampen-Knopfs an den Zustand anpassen
func set_flashlight(on: bool) -> void:
	if _menu_light:
		_menu_light.text = "Taschenlampe aus" if on else "Taschenlampe an"
