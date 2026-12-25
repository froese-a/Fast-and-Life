class_name SlotMachineUI
extends CenterContainer
## Oberfläche des Spielautomaten: links die Gewinne, in der Mitte die Walzen, rechts Einsatz und
## Drehknopf (am Handy unter dem Daumen). Nur Anzeige: Einsatz, Zufall und Geld regelt CasinoUI.

signal spin_pressed
signal bet_step(d: int)

## Bilder in der Reihenfolge von CasinoLogic.SLOT_SYMBOLS
const SYMBOLS: Array[Texture2D] = [
	preload("res://assets/ui/casino/seven.svg"), preload("res://assets/ui/casino/bar.svg"),
	preload("res://assets/ui/casino/chip.svg"), preload("res://assets/ui/casino/diamond.svg"),
	preload("res://assets/ui/casino/crown.svg"), preload("res://assets/ui/casino/sun.svg"),
]
const SPIN := preload("res://assets/ui/casino/spin.svg")
const SPIN_DOWN := preload("res://assets/ui/casino/spin_down.svg")
const HINT := "Drei Gleiche in der Mitte gewinnen"
const CELL := 140.0              ## Höhe eines Symbols auf der Walze
const REEL_W := 184.0
const SPEED := 17.0              ## Symbole pro Sekunde
const FIRST_STOP := 0.85         ## so lange dreht die erste Walze (s)
const NEXT_STOP := 0.4           ## und jede weitere so viel länger

var reels: Array[Reel] = []
var _cabinet: Cabinet
var _result: Label
var _bet_label: Label
var _pay_title: Label
var _minus: Button
var _plus: Button
var _spin: TextureButton
var _rows: Array[PanelContainer] = []       ## Gewinntabelle: drei Gleiche je Symbol
var _amounts: Array[Label] = []
var _pair_rows: Array[PanelContainer] = []  ## zwei Gleiche: Siebener, Barren, übrige
var _pair_amounts: Array[Label] = []
var _bet := 0
var _busy := false
var _count: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	row.add_child(_build_table())
	row.add_child(_build_cabinet())
	row.add_child(_build_controls())


# ---------------------------------------------------------------- Aufbau

func _build_table() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size = Vector2(286, 0)
	var sb := CasinoStyle.box(Color(CasinoStyle.NIGHT, 0.82), 20)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	_pay_title = CasinoStyle.label("", 17, CasinoStyle.SAND)
	_pay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pay_title)
	for i in SYMBOLS.size():
		_rows.append(_pay_row(v, [SYMBOLS[i], SYMBOLS[i], SYMBOLS[i]], _amounts, 21))
	var line := HSeparator.new()
	var sl := StyleBoxLine.new()
	sl.color = Color(CasinoStyle.IVORY, 0.18)
	line.add_theme_stylebox_override("separator", sl)
	v.add_child(line)
	for t in [SYMBOLS[0], SYMBOLS[1], null]:
		_pair_rows.append(_pay_row(v, [t, t] if t else [], _pair_amounts, 19))
	return panel


func _pay_row(parent: Control, icons: Array, amounts: Array[Label], font: int) -> PanelContainer:
	var pc := PanelContainer.new()
	parent.add_child(pc)
	_mark_row(pc, false)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.custom_minimum_size = Vector2(0, 40)
	pc.add_child(h)
	for tex in icons:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(36, 36)
		h.add_child(r)
	if icons.is_empty():
		h.add_child(CasinoStyle.label("Anderes Paar", 17))
	var a := CasinoStyle.label("", font, CasinoStyle.GOLD)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(a)
	amounts.append(a)
	return pc


func _mark_row(pc: PanelContainer, on: bool) -> void:
	var sb := CasinoStyle.box(Color(CasinoStyle.GOLD, 0.28) if on else Color.TRANSPARENT, 10,
		CasinoStyle.GOLD if on else Color.TRANSPARENT, 2)
	sb.set_content_margin_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	pc.add_theme_stylebox_override("panel", sb)


func _build_cabinet() -> Control:
	_cabinet = Cabinet.new()
	_cabinet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for side in ["left", "right", "top", "bottom"]:
		_cabinet.add_theme_constant_override("margin_" + side, 32)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_cabinet.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for i in 3:
		var r := Reel.new()
		r.strip = [(i + 3) % 6, i, (i + 4) % 6]      # Anfang: Sieben, Barren, Chip
		h.add_child(r)
		reels.append(r)
	var win := PanelContainer.new()
	win.add_theme_stylebox_override("panel", CasinoStyle.box(Color("0e0619"), 12))
	win.custom_minimum_size = Vector2(0, 64)
	v.add_child(win)
	_result = CasinoStyle.label(HINT, 24)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	win.add_child(_result)
	return _cabinet


func _build_controls() -> Control:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(250, 0)
	v.add_theme_constant_override("separation", 8)
	var t := CasinoStyle.label("Einsatz", 20, CasinoStyle.IVORY)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var panel := PanelContainer.new()
	var sb := CasinoStyle.box(Color(CasinoStyle.NIGHT, 0.9), 34)
	sb.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", sb)
	v.add_child(panel)
	var h := HBoxContainer.new()
	panel.add_child(h)
	_minus = _step_button("–", -1)
	_plus = _step_button("+", 1)
	_bet_label = CasinoStyle.label("", 22, CasinoStyle.IVORY, true)
	_bet_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_minus)
	h.add_child(_bet_label)
	h.add_child(_plus)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	v.add_child(gap)
	_spin = TextureButton.new()
	_spin.texture_normal = SPIN
	_spin.texture_pressed = SPIN_DOWN
	_spin.ignore_texture_size = true
	_spin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_spin.custom_minimum_size = Vector2(236, 236)
	_spin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_spin.pressed.connect(func(): spin_pressed.emit())
	_spin.draw.connect(_draw_focus)
	v.add_child(_spin)
	var l := CasinoStyle.label("Drehen", 32, CasinoStyle.NIGHT, true)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spin.add_child(l)
	return v


func _step_button(text: String, d: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(58, 58)
	b.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var col := CasinoStyle.PLUM_LIGHT
		if st == "disabled":
			col = Color(CasinoStyle.PLUM, 0.5)
		elif st != "normal":
			col = col.lightened(0.12)
		var sb := CasinoStyle.box(col, 29)
		sb.set_content_margin_all(0)
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func(): bet_step.emit(d))
	return b


func _draw_focus() -> void:
	if _spin.has_focus(true):
		_spin.draw_arc(_spin.size * 0.5, _spin.size.x * 0.5, 0, TAU, 96, CasinoStyle.IVORY, 3.0, true)


# ---------------------------------------------------------------- Anzeige

func set_bet(bet: int, lowest: bool, highest: bool) -> void:
	_minus.disabled = _busy or lowest
	_plus.disabled = _busy or highest
	if bet == _bet:
		return
	if _bet > 0:
		# Der letzte Gewinn passt nicht mehr zu den neuen Beträgen
		_clear_win()
		_cabinet.set_mode(Cabinet.IDLE)
		show_text(HINT)
	_bet = bet
	_bet_label.text = SaveGame.fmt_money(bet)
	_pay_title.text = "Gewinn bei %s Einsatz" % SaveGame.fmt_money(bet)
	for i in _amounts.size():
		_amounts[i].text = SaveGame.fmt_money(bet * int(CasinoLogic.SLOT_SYMBOLS[i].pay3))
	_pair_amounts[0].text = SaveGame.fmt_money(bet * CasinoLogic.SLOT_TWO_SEVENS)
	for k in [1, 2]:
		_pair_amounts[k].text = SaveGame.fmt_money(bet * int(CasinoLogic.SLOT_PAIR_PAY[k]))


func show_text(text: String, col := CasinoStyle.IVORY) -> void:
	if _count:
		_count.kill()
	_result.remove_theme_font_override("font")
	_result.add_theme_font_size_override("font_size", 24)
	_result.add_theme_color_override("font_color", col)
	_result.text = text


## Walzen drehen, bis alle stehen. rng liefert nur die Symbole, die vorbeilaufen.
func spin(result: Array, rng: RandomNumberGenerator) -> void:
	_busy = true
	_spin.disabled = true
	_spin.modulate = Color(0.62, 0.55, 0.62)
	_minus.disabled = true
	_plus.disabled = true
	_clear_win()
	show_text("Viel Glück!", CasinoStyle.SAND)
	_cabinet.set_mode(Cabinet.SPIN)
	var last: Tween
	for i in 3:
		last = reels[i].spin_to(result[i], FIRST_STOP + NEXT_STOP * i, rng)
	await last.finished


## Ergebnis zeigen, win ist die ganze Auszahlung
func finish(result: Array, bet: int, win: int) -> void:
	_busy = false
	_spin.disabled = false
	_spin.modulate = Color.WHITE
	_cabinet.set_mode(Cabinet.IDLE)
	if win <= 0:
		show_text("Diesmal nichts", CasinoStyle.SAND)
		return
	# Welches Symbol hat gewonnen? (bei drei Walzen gibt es höchstens eins, das mehrfach vorkommt)
	var sym: int = result[0] if result.count(result[0]) > 1 else result[1]
	var triple := result.count(sym) == 3
	for i in 3:
		reels[i].set_state(Reel.WIN if result[i] == sym else Reel.DIM)
	_mark_row(_rows[sym] if triple else _pair_rows[mini(sym, 2)], true)
	if win == bet:
		show_text("Ein Paar, Einsatz zurück")
		return
	_cabinet.set_mode(Cabinet.WIN)
	show_text("", CasinoStyle.GOLD)
	_result.add_theme_font_override("font", CasinoStyle.DISPLAY)
	_result.add_theme_font_size_override("font_size", 30)
	var word := "Jackpot! " if win >= bet * 20 else "Gewonnen: "
	_count = create_tween()
	_count.tween_method(func(x: float): _result.text = word + SaveGame.fmt_money(int(round(x))),
		0.0, float(win), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _clear_win() -> void:
	for r in _rows + _pair_rows:
		_mark_row(r, false)
	for r in reels:
		r.set_state(Reel.PLAIN)


# ---------------------------------------------------------------- Eine Walze

class Reel extends Control:
	enum { PLAIN, WIN, DIM }

	var strip: Array = []        ## Symbole von unten nach oben
	var pos := 1.0               ## Stelle im Streifen, die gerade in der Mitte steht
	var _speed := 0.0
	var _state := PLAIN
	var _t := 0.0
	static var _glass: GradientTexture2D

	func _init() -> void:
		custom_minimum_size = Vector2(REEL_W, CELL * 3.0)
		clip_contents = true
		set_process(false)
		if _glass == null:
			# Walze wirkt rund: oben und unten dunkler, in der Mitte klar
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
			var dark := Color(0.04, 0.01, 0.08)
			g.colors = PackedColorArray([Color(dark, 0.92), Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.92)])
			_glass = GradientTexture2D.new()
			_glass.gradient = g
			_glass.width = 4
			_glass.height = 256
			_glass.fill_to = Vector2(0, 1)

	func set_state(s: int) -> void:
		_state = s
		_t = 0.0
		set_process(s == WIN)
		queue_redraw()

	func spin_to(symbol: int, time: float, rng: RandomNumberGenerator) -> Tween:
		var at := roundi(pos)
		var next: Array = [strip[at - 1], strip[at], strip[at + 1]]
		var steps := roundi(time * SPEED)
		while next.size() < steps:
			next.append(CasinoLogic.slot_pick(rng))
		next.append(symbol)
		var target := next.size() - 1
		for k in 2:
			next.append(CasinoLogic.slot_pick(rng))
		strip = next
		pos = 1.0
		var tw := create_tween()
		tw.tween_method(_roll, 1.0, target + 0.14, time)
		tw.tween_method(_roll, target + 0.14, float(target), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		return tw

	func _roll(p: float) -> void:
		_speed = absf(p - pos)
		pos = p
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a1640"))
		var mid := size * 0.5
		# Beim schnellen Drehen verwischen die Symbole nach unten
		var blur := clampf(_speed, 0.0, 0.5) if _speed > 0.1 else 0.0
		for i in range(maxi(floori(pos) - 2, 0), mini(ceili(pos) + 3, strip.size())):
			var off := pos - i
			var s := 124.0
			var a := lerpf(1.0, 0.5, clampf(absf(off), 0.0, 1.0)) if blur == 0.0 else 0.8
			if _state == WIN and absf(off) < 0.5:
				s *= 1.06 + 0.06 * sin(_t * 7.0)
			elif _state != PLAIN:
				a *= 0.45
			var at := mid + Vector2(-s * 0.5, off * CELL - s * 0.5)
			var n := 9 if blur > 0.0 else 1
			for k in n:
				var shift := (k - (n - 1) * 0.5) * blur * CELL * 0.12
				draw_texture_rect(SYMBOLS[strip[i]], Rect2(at + Vector2(0, shift), Vector2(s, s)), false,
					Color(1, 1, 1, a if n == 1 else a * 0.22))
		draw_texture_rect(_glass, Rect2(Vector2.ZERO, size), false)
		# Gewinnlinie
		for y in [mid.y - CELL * 0.5, mid.y + CELL * 0.5]:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(CasinoStyle.GOLD, 0.75), 2.0)


# ---------------------------------------------------------------- Gehäuse mit Lämpchen

class Cabinet extends MarginContainer:
	enum { IDLE, SPIN, WIN }

	const BULB := preload("res://assets/ui/casino/bulb.svg")
	const GAP := 34.0

	var _mode := IDLE
	var _t := 0.0
	var _step := 0

	func _init() -> void:
		set_process(false)

	func set_mode(m: int) -> void:
		_mode = m
		_t = 0.0
		set_process(m != IDLE)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if _mode == WIN and _t > 4.0:
			set_mode(IDLE)
			return
		var s := int(_t * (14.0 if _mode == SPIN else 5.0))
		if s != _step:
			_step = s
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(CasinoStyle.box(Color("4b1836"), 30, CasinoStyle.GOLD, 4), r)
		draw_style_box(CasinoStyle.box(CasinoStyle.NIGHT, 14, Color("8a4a1c"), 2), r.grow(-25))
		# Lämpchen gleichmäßig auf den vier Seiten, reihum gezählt
		var e := r.grow(-14.5)
		var corners := [e.position, Vector2(e.end.x, e.position.y), e.end, Vector2(e.position.x, e.end.y)]
		var n := 0
		for c in 4:
			var a: Vector2 = corners[c]
			var b: Vector2 = corners[(c + 1) % 4]
			var dir := (b - a).normalized()
			a += dir * 20.0
			b -= dir * 20.0
			var cnt := roundi(a.distance_to(b) / GAP)
			for k in cnt + 1:
				var p := a.lerp(b, float(k) / cnt)
				var lit := 0.75
				if _mode == SPIN:
					lit = 1.0 if posmod(n - _step, 4) == 0 else 0.3
				elif _mode == WIN:
					lit = 1.0 if (n + _step) % 2 == 0 else 0.35
				draw_texture_rect(BULB, Rect2(p - Vector2(13, 13), Vector2(26, 26)), false, Color(1, 1, 1, lit))
				n += 1
