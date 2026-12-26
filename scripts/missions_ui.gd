class_name MissionsUI
extends CanvasLayer
## Liste der Tagesaufgaben und Missionen (öffnet sich über das Stern-Symbol oder Taste J).

signal closed

var missions: Missions
var nav: Navigation

var _body: HBoxContainer


func _ready() -> void:
	layer = 5
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.06, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := Label.new()
	t.text = "AUFTRÄGE"
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Missions.STORY_COLOR)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "  X  "
	close.add_theme_font_size_override("font_size", 26)
	close.custom_minimum_size = Vector2(64, 52)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	var scroll := ScrollContainer.new()
	DragScroll.attach(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = HBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 24)
	scroll.add_child(_body)
	missions.changed.connect(refresh)
	refresh()


var _age := 0


func _process(_d: float) -> void:
	_age += 1
	if _age > 2 and Input.is_action_just_pressed("missions") or Input.is_action_just_pressed("help"):
		closed.emit()


func refresh() -> void:
	if _body == null:
		return
	for c in _body.get_children():
		c.queue_free()
	var left := _column()
	var right := _column()
	# ---- Tagesaufgaben
	_title(left, "Tagesaufgaben", "daily")
	for task in missions.tasks():
		left.add_child(_task_row(task))
	var d := missions.daily()
	var s := missions.streak()
	var bonus_r: Dictionary = d.get("bonus_reward", missions.bonus_reward(s + (0 if d.get("bonus", false) else 1)))
	var brow := _row("gift", Color(0.35, 1, 0.5) if d.get("bonus", false) else Color(0.7, 0.7, 0.8),
		"Alle 3 geschafft: Tagesbonus" + ("  (erhalten)" if d.get("bonus", false) else ""),
		Rewards.describe(bonus_r) + ("   ·   Serie: %d %s" % [s, "Tag" if s == 1 else "Tage"] if s > 0 else ""))
	left.add_child(brow)
	var best := float(Rewards.data(missions.save).get("best_jump", 0.0))
	var hint_text := "Neue Aufgaben gibt es jeden Tag um Mitternacht."
	if best > 0.0:
		hint_text += "   Weitester Sprung: %d m" % int(round(best))
	var hint := _small(hint_text, Color(0.6, 0.62, 0.7))
	left.add_child(hint)
	# ---- Belohnungen
	_title(left, "Deine Belohnungen", "gift")
	left.add_child(_rewards_box())
	# ---- Missionen
	_title(right, "Mission %d/%d" % [mini(missions.story_done() + 1, Missions.story().size()), Missions.story().size()], "mission")
	if not missions.active.is_empty():
		var a := missions.active
		right.add_child(_row(String(a.icon), Missions.TARGET_COLOR, "Läuft: " + String(a.title), String(a.desc)))
		var cancel := Button.new()
		cancel.text = "Auftrag abbrechen"
		cancel.add_theme_font_size_override("font_size", 18)
		cancel.custom_minimum_size = Vector2(0, 50)
		cancel.pressed.connect(func():
			missions.cancel()
			closed.emit())
		right.add_child(cancel)
	var ns := missions.next_story()
	if ns.is_empty():
		right.add_child(_small("Alle Missionen geschafft! Kurier- und Taxifahrten gibt es weiter.", Color(0.5, 1, 0.55)))
	elif not Missions.playable(ns):
		right.add_child(_small("Die nächste Mission startet in der Stadt. Wähle dafür auf der Startseite eine Karte mit Stadt.", Color(0.8, 0.82, 0.9)))
	for g in missions.givers:
		var def: Dictionary = g.def
		if def.id == missions.active.get("id", ""):
			continue
		var story := String(def.id).begins_with("s_")
		var col := Missions.STORY_COLOR if story else Missions.JOB_COLOR
		var reward_text: String = Rewards.describe(def.reward) if def.has("reward") else "Geld je nach Strecke"
		right.add_child(_row(String(def.icon), col, String(def.title) + "  ·  " + String(def.giver),
			String(def.desc) + "\n" + reward_text))
		var go := Button.new()
		go.text = "Route zum Auftraggeber"
		go.add_theme_font_size_override("font_size", 17)
		go.custom_minimum_size = Vector2(0, 46)
		var gp: Vector3 = g.pos
		var gname := String(def.giver)
		go.pressed.connect(func():
			nav.set_target(gp, gname, Missions.GIVER_RADIUS)
			closed.emit())
		go.disabled = not missions.active.is_empty()
		right.add_child(go)


func _column() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.0
	v.add_theme_constant_override("separation", 10)
	_body.add_child(v)
	return v


func _title(parent: Control, text: String, _icon: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	parent.add_child(l)


func _small(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(icon: String, col: Color, title: String, sub: String) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.1, 0.15)
	sb.border_color = col
	sb.border_width_left = 5
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)
	var ic := ActionIcon.new("", 52)
	ic.button.visible = false
	ic.kind = icon
	ic.accent = col
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 18)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tl)
	if sub != "":
		v.add_child(_small(sub, Color(0.75, 0.78, 0.85)))
	return pc


func _task_row(task: Dictionary) -> PanelContainer:
	var done: bool = task.done
	var col := Color(0.35, 1, 0.5) if done else Color(1, 0.82, 0.3)
	var pc := _row(Missions.task_icon(task), col, Missions.task_text(task), Rewards.describe(task.reward))
	var v: VBoxContainer = pc.get_child(0).get_child(1)
	var bar := ProgressBar.new()
	bar.max_value = float(task.target)
	bar.value = float(task.progress)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(6)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.1)
	back.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	v.add_child(bar)
	var prog := _small(("Geschafft!" if done else "%s / %s" % [_num(task.progress, task.id), _num(task.target, task.id)]), col)
	v.add_child(prog)
	if not done and missions.swaps_left() > 0:
		# Abbrechen: es kommt eine neue Aufgabe (ein paar Mal am Tag)
		var h: HBoxContainer = pc.get_child(0)
		var b := Button.new()
		b.text = "Abbrechen"
		b.tooltip_text = "Neue Aufgabe statt dieser (noch %d heute)" % missions.swaps_left()
		b.custom_minimum_size = Vector2(120, 46)
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var idx := missions.tasks().find(task)
		b.pressed.connect(func(): missions.cancel_task(idx))
		h.add_child(b)
	return pc


func _num(v: float, id: String) -> String:
	if Missions.KM_TASKS.has(id):
		return "%.1f" % v
	if v >= 1000.0:
		return SaveGame.fmt_money(int(v)).trim_suffix(" $")
	return str(int(v))


func _rewards_box() -> Control:
	var q := Rewards.data(missions.save)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	if q.paints.is_empty() and q.glows.is_empty() and q.coupons.is_empty():
		v.add_child(_small("Noch nichts. Missionen und Tagesaufgaben schalten Sonderlacke, Unterbodenbeleuchtung und Rabatte frei.", Color(0.6, 0.62, 0.7)))
		return v
	if not q.coupons.is_empty():
		var parts := []
		for c in q.coupons:
			parts.append("-%d %% %s" % [int(c.pct), "Autohaus" if c.kind == "dealer" else "Turbo Garage"])
		v.add_child(_small("Gutscheine: " + ",  ".join(parts), Color(0.5, 1, 0.55)))
	for kind in ["paints", "glows"]:
		var list: Array = q[kind]
		if list.is_empty():
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var l := _small("Sonderlack" if kind == "paints" else "Unterboden", Color(0.8, 0.82, 0.9))
		l.custom_minimum_size = Vector2(110, 0)
		h.add_child(l)
		for id in list:
			var e := Rewards.paint(id) if kind == "paints" else Rewards.glow(id)
			if e.is_empty():
				continue
			var sw := Panel.new()
			sw.custom_minimum_size = Vector2(30, 30)
			sw.tooltip_text = e[1]
			var sb := StyleBoxFlat.new()
			sb.bg_color = e[2] if id != "rainbow" else Rewards.RAINBOW_SWATCH
			sb.set_corner_radius_all(15)
			sb.set_border_width_all(2)
			sb.border_color = Color(1, 1, 1, 0.6)
			sw.add_theme_stylebox_override("panel", sb)
			h.add_child(sw)
		v.add_child(h)
	v.add_child(_small("Einbauen in der Turbo Garage. Jede Unterbodenfarbe ist für ein Fahrzeug gratis.", Color(0.6, 0.62, 0.7)))
	return v
