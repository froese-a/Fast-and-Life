class_name StartMenu
extends CanvasLayer
## Startbildschirm: Stadtansicht mit deinem aktuellen Auto und deiner Figur.
## Von hier geht es los ("Spielen") oder zu den Einstellungen (Lenkung, Figur).

signal play
signal play_with_help
signal play_practice
signal choose_map
signal show_events

static var force := false     ## Tests: Menü trotzdem zeigen

var save: SaveGame
var orbit_cam: Camera3D
var orbit_center: Callable
var _orbit_t := 0.0

var profile_card: ProfileCard
var admin_button: Button
var logout_button: Button
var message_button: Button
var map_button: Button
var events_button: Button
var stats_button: Button
var stats_ui: StatsUI
var _admin_check_t := 0.0
var _main_box: VBoxContainer
var _settings_box: VBoxContainer
var _settings_scroll: ScrollContainer
var _back_btn: Button
var _cam_angle_label: Label
var _cam_dist_label: Label
var _headlight_label: Label
var _music_label: Label
var _fx_label: Label
var _on_headlight_changed: Callable
var _car_label: Label
var _sens_label: Label
var _range_label: Label
var _blink_button: Button
var _navline_button: Button
var _stvo_button: Button
var _mode_buttons := {}
var _on_shirt_changed: Callable
var _on_nav_line_changed: Callable


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS     # läuft auch, wenn das Spiel angehalten ist
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.08, 0.82)
	sb.border_color = Color(1, 0.25, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.offset_left = 28
	panel.offset_right = 428
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	profile_card = ProfileCard.new()
	profile_card.save = save
	add_child(profile_card)
	# Knöpfe rechts neben dem Profil
	var account_row := HBoxContainer.new()
	account_row.position = Vector2(28 + 400 + 12, 14 + (ProfileCard.PICTURE + 16 - 48) / 2)
	account_row.add_theme_constant_override("separation", 10)
	add_child(account_row)
	logout_button = Button.new()
	logout_button.text = "Abmelden"
	logout_button.custom_minimum_size = Vector2(150, 48)
	logout_button.add_theme_font_size_override("font_size", 20)
	logout_button.visible = false
	logout_button.pressed.connect(func(): SaveGame.konto().abmelden())
	account_row.add_child(logout_button)
	# Nur für den Admin: das Fenster dazu ist web/admin.js
	admin_button = Button.new()
	admin_button.text = "Admin"
	admin_button.custom_minimum_size = Vector2(130, 48)
	admin_button.add_theme_font_size_override("font_size", 20)
	admin_button.visible = false
	admin_button.pressed.connect(func(): SaveGame.konto().oeffneAdmin())
	account_row.add_child(admin_button)
	var holder := VBoxContainer.new()
	panel.add_child(holder)

	var title := Label.new()
	title.text = "FAST AND LIFE"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1, 0.35, 0.8))
	holder.add_child(title)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 12)
	holder.add_child(_main_box)
	_car_label = Label.new()
	_car_label.add_theme_font_size_override("font_size", 20)
	_car_label.add_theme_color_override("font_color", Color(0.85, 0.9, 1))
	_main_box.add_child(_car_label)
	# Tageszeit wählen: morgens, mittags oder nachts
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	_main_box.add_child(trow)
	var group := ButtonGroup.new()
	for i in Gfx.TIME_NAMES.size():
		var tb := _button(Gfx.TIME_NAMES[i], func():
			GameSettings.time_of_day = i
			Gfx.apply_time(i), 22)
		tb.toggle_mode = true
		tb.button_group = group
		var on := StyleBoxFlat.new()
		on.bg_color = Color(0.22, 0.3, 0.45)
		on.border_color = Color(1, 0.8, 0.3)
		on.set_border_width_all(3)
		on.set_corner_radius_all(8)
		tb.add_theme_stylebox_override("pressed", on)
		tb.add_theme_color_override("font_pressed_color", Color(1, 0.85, 0.35))
		tb.button_pressed = GameSettings.time_of_day == i
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trow.add_child(tb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_main_box.add_child(row)
	var pb := _button("Spielen", func(): play.emit(), 30)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pb)
	var sb2 := _button("StVO Practice", func(): play_practice.emit(), 22)
	sb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb2.visible = Gfx.has_city      # StVO gilt nur in der Stadt
	row.add_child(sb2)
	events_button = _button("Events der Woche", func(): show_events.emit(), 24)
	events_button.visible = Events.available()
	events_button.add_theme_color_override("font_color", Events.GOLD)
	_main_box.add_child(events_button)
	# Zurück zur Startseite (web/index.html), die gibt es nur im Browser
	map_button = _button("Karte wählen", func(): choose_map.emit(), 24)
	map_button.visible = SaveGame.konto() != null
	map_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row_map := HBoxContainer.new()
	row_map.add_theme_constant_override("separation", 10)
	_main_box.add_child(row_map)
	row_map.add_child(map_button)
	stats_button = _button("Statistik", _show_stats, 24)
	stats_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_map.add_child(stats_button)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	_main_box.add_child(row2)
	var settings_btn := _button("Einstellungen", _show_settings, 24)
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(settings_btn)
	# Schreibfenster in web/konto.js, die Nachrichten stehen im Admin-Bereich
	message_button = _button("Nachricht an den Admin", func(): SaveGame.konto().schreibeAdmin(), 22)
	message_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var k := SaveGame.konto()
	message_button.visible = k != null and bool(k.verfuegbar)
	row2.add_child(message_button)

	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 10)
	_settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll = ScrollContainer.new()
	DragScroll.attach(_settings_scroll)
	_settings_scroll.custom_minimum_size = Vector2(0, 470)
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.visible = false
	_settings_scroll.add_child(_settings_box)
	holder.add_child(_settings_scroll)
	_build_settings()
	refresh()


func refresh() -> void:
	var name := CarData.full_name(save.current)
	var hint := "Deine Figur:  Hemden und Fähigkeiten gibt es im Kleiderladen Neon Threads"
	if not Gfx.has_city:
		hint = "Rennen:  grüne Lichtsäule vor der Startlinie\nAuto wechseln und tunen:  Boxengasse"
	if Gfx.site == "stunt":
		hint = "Pfeile am Boden zeigen den Anlauf  ·  Motorrad in der Luft: Gas = Backflip, Bremse = Frontflip, rechtzeitig loslassen\nAuto wechseln und tunen:  Garagen am Rand des Platzes"
	match Gfx.online:
		"rennbahn":
			hint = "Online:  An der grünen Lichtsäule startest du ein Rennen für alle"
		"stunt":
			hint = "Online:  Pfeile am Boden zeigen den Anlauf zu jeder Rampe"
		"stadt":
			hint = "Online:  Autohaus, Garage und Läden stehen in der kleinen Stadt"
	if Gfx.online != "":
		hint += "\nChat:  Taste T oder die Sprechblase neben der Karte"
	_car_label.text = "Dein Auto:  %s\n%s" % [name, hint]


func _button(text: String, cb: Callable, font := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58 if font >= 22 else 46)
	b.add_theme_font_size_override("font_size", font)
	b.pressed.connect(cb)
	return b


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	return l


func _volume_slider(value: float, setter: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(0, 36)
	s.value_changed.connect(func(v: float):
		setter.call(v)
		GameAudio.apply_volume()
		_update_labels())
	return s


static func _volume_text(v: float) -> String:
	return "aus" if v <= 0.0 else "%d %%" % int(round(v * 100.0))


func _build_settings() -> void:
	var h := Label.new()
	h.text = "Einstellungen"
	h.add_theme_font_size_override("font_size", 28)
	_settings_box.add_child(h)

	_music_label = _heading("")
	_settings_box.add_child(_music_label)
	_settings_box.add_child(_volume_slider(GameSettings.music_volume, func(v: float): GameSettings.music_volume = v))
	_fx_label = _heading("")
	_settings_box.add_child(_fx_label)
	_settings_box.add_child(_volume_slider(GameSettings.fx_volume, func(v: float): GameSettings.fx_volume = v))

	_settings_box.add_child(_heading("Lenkung"))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	_settings_box.add_child(srow)
	for entry in [["buttons", "Pfeile / Tasten"], ["wheel", "Lenkrad drehen"]]:
		var mode: String = entry[0]
		var b := _button(entry[1], func(): _set_mode(mode), 18)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		srow.add_child(b)
		_mode_buttons[mode] = b

	_sens_label = _heading("")
	_settings_box.add_child(_sens_label)
	var sens := HSlider.new()
	sens.min_value = 0.5
	sens.max_value = 2.0
	sens.step = 0.05
	sens.value = GameSettings.steer_sens
	sens.custom_minimum_size = Vector2(0, 36)
	sens.value_changed.connect(func(v: float):
		GameSettings.steer_sens = v
		_update_labels())
	_settings_box.add_child(sens)

	_range_label = _heading("")
	_settings_box.add_child(_range_label)
	var rng := HSlider.new()
	rng.min_value = 180.0
	rng.max_value = 720.0
	rng.step = 30.0
	rng.value = GameSettings.wheel_range
	rng.custom_minimum_size = Vector2(0, 36)
	rng.value_changed.connect(func(v: float):
		GameSettings.wheel_range = v
		_update_labels())
	_settings_box.add_child(rng)

	_cam_angle_label = _heading("")
	_settings_box.add_child(_cam_angle_label)
	var ca := HSlider.new()
	ca.min_value = 0.0
	ca.max_value = 1.0
	ca.step = 0.05
	ca.value = GameSettings.cam_angle
	ca.custom_minimum_size = Vector2(0, 36)
	ca.value_changed.connect(func(v: float):
		GameSettings.cam_angle = v
		_update_labels())
	_settings_box.add_child(ca)
	_cam_dist_label = _heading("")
	_settings_box.add_child(_cam_dist_label)
	var cd := HSlider.new()
	cd.min_value = 0.7
	cd.max_value = 1.6
	cd.step = 0.05
	cd.value = GameSettings.cam_dist
	cd.custom_minimum_size = Vector2(0, 36)
	cd.value_changed.connect(func(v: float):
		GameSettings.cam_dist = v
		_update_labels())
	_settings_box.add_child(cd)

	_headlight_label = _heading("")
	_settings_box.add_child(_headlight_label)
	var hl := HSlider.new()
	hl.min_value = 0.25
	hl.max_value = 2.0
	hl.step = 0.05
	hl.value = GameSettings.headlight
	hl.custom_minimum_size = Vector2(0, 36)
	hl.value_changed.connect(func(v: float):
		GameSettings.headlight = v
		_update_labels()
		if _on_headlight_changed.is_valid():
			_on_headlight_changed.call())
	_settings_box.add_child(hl)

	var stvo_head := _heading("StVO-Modus (Tempolimits, Ampeln, Blinker)")
	stvo_head.visible = Gfx.has_city
	_settings_box.add_child(stvo_head)
	_stvo_button = _button("", func():
		save.stvo_on = not save.stvo_on
		save.save_game()
		_update_labels(), 18)
	_stvo_button.visible = Gfx.has_city
	_settings_box.add_child(_stvo_button)

	_settings_box.add_child(_heading("Blinker-Tasten auf dem Bildschirm"))
	_blink_button = _button("", func():
		GameSettings.show_blinker = not GameSettings.show_blinker
		_update_labels(), 18)
	_blink_button.toggle_mode = false
	_settings_box.add_child(_blink_button)

	_settings_box.add_child(_heading("Navi-Linie auf der Straße"))
	_navline_button = _button("", func():
		GameSettings.show_nav_line = not GameSettings.show_nav_line
		_update_labels()
		if _on_nav_line_changed.is_valid():
			_on_nav_line_changed.call(), 18)
	_settings_box.add_child(_navline_button)

	_settings_box.add_child(_button("Steuerung ansehen (Hilfe) und spielen", func(): play_with_help.emit(), 18))
	_back_btn = _button("Zurück", _hide_settings, 22)
	_back_btn.visible = false
	_settings_scroll.get_parent().add_child(_back_btn)
	_update_labels()


func set_headlight_callback(cb: Callable) -> void:
	_on_headlight_changed = cb


func set_nav_line_callback(cb: Callable) -> void:
	_on_nav_line_changed = cb


func set_shirt_callback(cb: Callable) -> void:
	_on_shirt_changed = cb


func _set_mode(mode: String) -> void:
	GameSettings.steer_mode = mode
	_update_labels()


func _update_labels() -> void:
	_music_label.text = "Musik:  " + _volume_text(GameSettings.music_volume)
	_fx_label.text = "Motoren und Geräusche:  " + _volume_text(GameSettings.fx_volume)
	_stvo_button.text = "StVO-Modus: AN" if save.stvo_on else "StVO-Modus: aus"
	var tilt := "flach" if GameSettings.cam_angle < 0.2 else ("mittel" if GameSettings.cam_angle < 0.6 else "von oben")
	_cam_angle_label.text = "Kamerawinkel:  %s  (%d %%)" % [tilt, int(round(GameSettings.cam_angle * 100.0))]
	_cam_dist_label.text = "Kameraabstand:  %d %%" % int(round(GameSettings.cam_dist * 100.0))
	_blink_button.text = "Angezeigt (im StVO-Modus immer)" if GameSettings.show_blinker else "Aus (im StVO-Modus automatisch da)"
	_headlight_label.text = "Helligkeit der Scheinwerfer:  %d %%" % int(round(GameSettings.headlight * 100.0))
	_navline_button.text = "An" if GameSettings.show_nav_line else "Aus (Route nur auf Minikarte und Karte)"
	for m in _mode_buttons:
		_mode_buttons[m].button_pressed = (m == GameSettings.steer_mode)
	_sens_label.text = "Empfindlichkeit:  %d %%" % int(round(GameSettings.steer_sens * 100.0))
	_range_label.text = "Lenkrad-Drehung (Vollausschlag):  %d°" % int(GameSettings.wheel_range)


func _show_stats() -> void:
	if stats_ui:
		return
	stats_ui = StatsUI.new()
	stats_ui.save = save
	stats_ui.closed.connect(_hide_stats)
	add_child(stats_ui)


func _hide_stats() -> void:
	if stats_ui:
		stats_ui.queue_free()
		stats_ui = null


func _show_settings() -> void:
	_main_box.visible = false
	profile_card.visible = false
	admin_button.visible = false
	logout_button.visible = false
	_settings_scroll.visible = true
	_back_btn.visible = true
	_update_labels()


func _hide_settings() -> void:
	GameSettings.save_settings()
	_settings_scroll.visible = false
	_back_btn.visible = false
	_main_box.visible = true
	profile_card.visible = true
	refresh()


func _process(delta: float) -> void:
	# Ob es der Admin ist, steht erst kurz nach dem Anmelden fest
	_admin_check_t -= delta
	if _admin_check_t <= 0.0:
		_admin_check_t = 1.0
		var k := SaveGame.konto()
		admin_button.visible = profile_card.visible and k != null and bool(k.istAdmin())
		logout_button.visible = profile_card.visible and k != null and str(k.angemeldet()) != ""
		if admin_button.visible:
			admin_button.text = str(k.adminText())
	if orbit_cam == null or not orbit_center.is_valid():
		return
	_orbit_t += delta
	var center: Vector3 = orbit_center.call()
	var a := _orbit_t * 0.25 + 0.6
	orbit_cam.global_position = center + Vector3(cos(a) * 7.0, 2.2, sin(a) * 7.0)
	orbit_cam.look_at(center, Vector3.UP)
