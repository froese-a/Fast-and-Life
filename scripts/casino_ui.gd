class_name CasinoUI
extends CanvasLayer
## Golden Dune Casino: Blackjack, Spielautomat und Video-Poker. Alles mit erfundenem
## Spielgeld aus deinem Spielstand. Altersempfehlung ab 16.

signal changed
signal closed

const SUIT_COLORS := [Color(0.1, 0.1, 0.12), Color(0.85, 0.12, 0.15), Color(0.85, 0.12, 0.15), Color(0.1, 0.1, 0.12)]
const BETS := [10, 50, 100, 250, 500, 1000, 5000]

var save: SaveGame
var start_page := "bj"          ## Welche Seite zuerst: bj, slot oder poker
var _rng := RandomNumberGenerator.new()
var _money: Label
var _pages := {}
var _bet_idx := 1
var _bet_label: Label
var _message: Label

# Blackjack
var _bj_deck: Array[int] = []
var _bj_player: Array = []
var _bj_dealer: Array = []
var _bj_state := "idle"      # idle, playing, done
var _bj_bet := 0
var _bj_player_box: HBoxContainer
var _bj_dealer_box: HBoxContainer
var _bj_info: Label
var _bj_buttons := {}

# Spielautomat
var _slot_views: Array[Label] = []
var _slot_boxes: Array[PanelContainer] = []
var _slot_busy := false
var _slot_info: Label
var _slot_spin_btn: Button

# Poker
var _pk_deck: Array[int] = []
var _pk_hand: Array = []
var _pk_hold := [false, false, false, false, false]
var _pk_state := "idle"      # idle, holding
var _pk_bet := 0
var _pk_box: HBoxContainer
var _pk_info: Label
var _pk_button: Button


func _ready() -> void:
	layer = 5
	_rng.randomize()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.12, 0.07, 0.99)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	root.add_child(head)
	var t := Label.new()
	t.text = "GOLDEN DUNE CASINO"
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.25))
	head.add_child(t)
	for tab in [["Blackjack", "bj"], ["Spielautomat", "slot"], ["Poker", "poker"]]:
		var b := Button.new()
		b.text = "  %s  " % tab[0]
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 20)
		var key: String = tab[1]
		b.pressed.connect(func(): _show_page(key))
		head.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 24)
	_money.add_theme_color_override("font_color", Color(0.5, 1, 0.55))
	head.add_child(_money)
	var close := Button.new()
	close.text = "  X  "
	close.add_theme_font_size_override("font_size", 26)
	close.custom_minimum_size = Vector2(64, 50)
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pages)
	_pages["bj"] = _build_blackjack()
	_pages["slot"] = _build_slots()
	_pages["poker"] = _build_poker()
	for k in _pages:
		pages.add_child(_pages[k])

	# Einsatz
	var bet_row := HBoxContainer.new()
	bet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bet_row.add_theme_constant_override("separation", 12)
	root.add_child(bet_row)
	var minus := _small_button("  -  ", func(): _change_bet(-1))
	bet_row.add_child(minus)
	_bet_label = Label.new()
	_bet_label.add_theme_font_size_override("font_size", 26)
	_bet_label.custom_minimum_size = Vector2(240, 0)
	_bet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bet_row.add_child(_bet_label)
	bet_row.add_child(_small_button("  +  ", func(): _change_bet(1)))
	_message = Label.new()
	_message.add_theme_font_size_override("font_size", 16)
	_message.add_theme_color_override("font_color", Color(0.75, 0.85, 0.8))
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.text = "Nur Spielgeld. Spiele mit Köpfchen: Das Haus gewinnt auf lange Sicht. Ab 16."
	root.add_child(_message)
	_show_page(start_page)
	_refresh()


func _small_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(70, 52)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(cb)
	return b


func _action_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	return b


func _show_page(key: String) -> void:
	for k in _pages:
		_pages[k].visible = (k == key)


func _bet() -> int:
	return BETS[_bet_idx]


func _change_bet(d: int) -> void:
	if _bj_state == "playing" or _pk_state == "holding" or _slot_busy:
		return
	_bet_idx = clampi(_bet_idx + d, 0, BETS.size() - 1)
	_refresh()


func _refresh() -> void:
	_money.text = SaveGame.fmt_money(save.money)
	_bet_label.text = "Einsatz: %s" % SaveGame.fmt_money(_bet())
	changed.emit()


func _can_pay(amount: int) -> bool:
	if save.money < amount:
		_message.text = "Nicht genug Geld für diesen Einsatz."
		return false
	return true


# ---------------------------------------------------------------- Karten zeichnen

func _card_view(c: int, face_up := true, held := false) -> Control:
	var v := CardView.new()
	v.card = c
	v.face_up = face_up
	v.held = held
	v.custom_minimum_size = Vector2(92, 132)
	return v


class CardView extends Control:
	var card := 0
	var face_up := true
	var held := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(10)
		if face_up:
			sb.bg_color = Color(0.97, 0.97, 0.95)
			sb.border_color = Color(1, 0.8, 0.2) if held else Color(0.3, 0.3, 0.3)
			sb.set_border_width_all(5 if held else 2)
		else:
			sb.bg_color = Color(0.15, 0.2, 0.6)
			sb.border_color = Color(0.9, 0.9, 1)
			sb.set_border_width_all(3)
		draw_style_box(sb, r)
		if not face_up:
			for k in 5:
				draw_line(Vector2(14, 20 + k * 22), Vector2(size.x - 14, 20 + k * 22), Color(0.4, 0.5, 0.95), 2.0)
			return
		var col: Color = CasinoUI.SUIT_COLORS[CasinoLogic.suit(card)]
		var font := ThemeDB.fallback_font
		var txt: String = CasinoLogic.RANK_NAMES[CasinoLogic.rank(card)]
		draw_string(font, Vector2(10, 32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, col)
		draw_string(font, Vector2(size.x - 10 - font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x, size.y - 12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, col)
		_draw_suit(CasinoLogic.suit(card), size * 0.5 + Vector2(0, 2), 22.0, col)

	func _draw_suit(s: int, c: Vector2, r: float, col: Color) -> void:
		match s:
			1:   # Herz
				draw_circle(c + Vector2(-r * 0.5, -r * 0.3), r * 0.55, col)
				draw_circle(c + Vector2(r * 0.5, -r * 0.3), r * 0.55, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.02, -r * 0.1), c + Vector2(r * 1.02, -r * 0.1), c + Vector2(0, r * 1.05)]), col)
			2:   # Karo
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r * 0.8, 0), c + Vector2(0, r * 1.1), c + Vector2(-r * 0.8, 0)]), col)
			0:   # Pik
				draw_circle(c + Vector2(-r * 0.5, r * 0.2), r * 0.55, col)
				draw_circle(c + Vector2(r * 0.5, r * 0.2), r * 0.55, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.02, r * 0.1), c + Vector2(r * 1.02, r * 0.1), c + Vector2(0, -r * 1.1)]), col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0), c + Vector2(-r * 0.4, r * 1.1), c + Vector2(r * 0.4, r * 1.1)]), col)
			_:   # Kreuz
				draw_circle(c + Vector2(0, -r * 0.55), r * 0.5, col)
				draw_circle(c + Vector2(-r * 0.55, r * 0.2), r * 0.5, col)
				draw_circle(c + Vector2(r * 0.55, r * 0.2), r * 0.5, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0), c + Vector2(-r * 0.35, r * 1.1), c + Vector2(r * 0.35, r * 1.1)]), col)


func _fill_cards(box: HBoxContainer, cards: Array, hide_second := false, holds: Array = []) -> void:
	for c in box.get_children():
		c.queue_free()
	for i in cards.size():
		var held: bool = holds.size() > i and holds[i]
		var cv := _card_view(cards[i], not (hide_second and i == 1), held)
		box.add_child(cv)


# ---------------------------------------------------------------- Blackjack

func _build_blackjack() -> Control:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 8)
	var l1 := Label.new()
	l1.text = "Bank"
	l1.add_theme_font_size_override("font_size", 20)
	box.add_child(l1)
	_bj_dealer_box = HBoxContainer.new()
	_bj_dealer_box.custom_minimum_size = Vector2(0, 140)
	_bj_dealer_box.add_theme_constant_override("separation", 8)
	box.add_child(_bj_dealer_box)
	var l2 := Label.new()
	l2.text = "Du"
	l2.add_theme_font_size_override("font_size", 20)
	box.add_child(l2)
	_bj_player_box = HBoxContainer.new()
	_bj_player_box.custom_minimum_size = Vector2(0, 140)
	_bj_player_box.add_theme_constant_override("separation", 8)
	box.add_child(_bj_player_box)
	_bj_info = Label.new()
	_bj_info.add_theme_font_size_override("font_size", 22)
	_bj_info.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	_bj_info.text = "Wähle deinen Einsatz und tippe auf „Austeilen“. Blackjack zahlt 3 zu 2."
	_bj_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_bj_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for spec in [["deal", "Austeilen", bj_deal], ["hit", "Karte", bj_hit], ["stand", "Halten", bj_stand], ["double", "Verdoppeln", bj_double]]:
		var b := _action_button(spec[1], spec[2])
		row.add_child(b)
		_bj_buttons[spec[0]] = b
	_bj_update_buttons()
	return box


func _bj_update_buttons() -> void:
	var playing := _bj_state == "playing"
	_bj_buttons["deal"].disabled = playing
	_bj_buttons["hit"].disabled = not playing
	_bj_buttons["stand"].disabled = not playing
	_bj_buttons["double"].disabled = not (playing and _bj_player.size() == 2)


func bj_deal() -> void:
	if _bj_state == "playing":
		return
	if not _can_pay(_bet()):
		return
	_bj_bet = _bet()
	save.money -= _bj_bet
	_bj_deck = CasinoLogic.new_deck(_rng)
	_bj_player = [_bj_deck.pop_back(), _bj_deck.pop_back()]
	_bj_dealer = [_bj_deck.pop_back(), _bj_deck.pop_back()]
	_bj_state = "playing"
	_bj_info.text = "Deine Hand: %d. Karte, Halten oder Verdoppeln?" % CasinoLogic.bj_value(_bj_player)[0]
	if CasinoLogic.bj_is_blackjack(_bj_player) or CasinoLogic.bj_is_blackjack(_bj_dealer):
		_bj_finish()
		return
	_bj_redraw()


func bj_hit() -> void:
	if _bj_state != "playing":
		return
	_bj_player.append(_bj_deck.pop_back())
	if CasinoLogic.bj_value(_bj_player)[0] >= 21:
		_bj_finish()
		return
	_bj_info.text = "Deine Hand: %d" % CasinoLogic.bj_value(_bj_player)[0]
	_bj_redraw()


func bj_stand() -> void:
	if _bj_state != "playing":
		return
	_bj_finish()


func bj_double() -> void:
	if _bj_state != "playing" or _bj_player.size() != 2:
		return
	if not _can_pay(_bj_bet):
		return
	save.money -= _bj_bet
	_bj_bet *= 2
	_bj_player.append(_bj_deck.pop_back())
	_bj_finish()


func _bj_finish() -> void:
	# Bank zieht bis 17 (nur wenn der Spieler nicht schon verloren hat)
	var pv: int = CasinoLogic.bj_value(_bj_player)[0]
	if pv <= 21 and not CasinoLogic.bj_is_blackjack(_bj_player):
		while CasinoLogic.bj_value(_bj_dealer)[0] < 17:
			_bj_dealer.append(_bj_deck.pop_back())
	var mult := CasinoLogic.bj_payout(_bj_player, _bj_dealer)
	var win := int(round(_bj_bet * mult))
	save.money += win
	var dv: int = CasinoLogic.bj_value(_bj_dealer)[0]
	var text := ""
	if CasinoLogic.bj_is_blackjack(_bj_player) and mult > 2.0:
		text = "BLACKJACK! Du gewinnst %s." % SaveGame.fmt_money(win - _bj_bet)
	elif mult >= 2.0:
		text = "Gewonnen! (%d gegen %d) +%s" % [pv, dv, SaveGame.fmt_money(win - _bj_bet)]
	elif mult == 1.0:
		text = "Unentschieden, Einsatz zurück."
	elif pv > 21:
		text = "Über 21, verloren. -%s" % SaveGame.fmt_money(_bj_bet)
	else:
		text = "Verloren (%d gegen %d). -%s" % [pv, dv, SaveGame.fmt_money(_bj_bet)]
	_bj_info.text = text
	_bj_state = "done"
	_bj_redraw(true)
	save.save_game()
	_refresh()


func _bj_redraw(reveal := false) -> void:
	_fill_cards(_bj_player_box, _bj_player)
	_fill_cards(_bj_dealer_box, _bj_dealer, _bj_state == "playing" and not reveal)
	_bj_update_buttons()
	_refresh()


# ---------------------------------------------------------------- Spielautomat

func _build_slots() -> Control:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 10)
	var reels := HBoxContainer.new()
	reels.alignment = BoxContainer.ALIGNMENT_CENTER
	reels.add_theme_constant_override("separation", 14)
	reels.custom_minimum_size = Vector2(0, 190)
	box.add_child(reels)
	for i in 3:
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.96, 0.95, 0.9)
		sb.border_color = Color(1, 0.8, 0.2)
		sb.set_border_width_all(6)
		sb.set_corner_radius_all(14)
		pc.add_theme_stylebox_override("panel", sb)
		pc.custom_minimum_size = Vector2(170, 180)
		var l := Label.new()
		l.text = "7"
		l.add_theme_font_size_override("font_size", 96)
		l.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(l)
		reels.add_child(pc)
		_slot_views.append(l)
		_slot_boxes.append(pc)
	_slot_info = Label.new()
	_slot_info.add_theme_font_size_override("font_size", 22)
	_slot_info.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	_slot_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slot_info.text = "Drei gleiche Symbole gewinnen. Drei Siebener: 100-facher Einsatz!"
	box.add_child(_slot_info)
	_slot_spin_btn = _action_button("DREHEN", slot_spin)
	_slot_spin_btn.custom_minimum_size = Vector2(0, 74)
	box.add_child(_slot_spin_btn)
	var pay := Label.new()
	pay.add_theme_font_size_override("font_size", 15)
	pay.add_theme_color_override("font_color", Color(0.7, 0.8, 0.75))
	var lines := []
	for s in CasinoLogic.SLOT_SYMBOLS:
		lines.append("%s x3 = %dx" % [s.name, s.pay3])
	pay.text = "Gewinne: " + "   ".join(lines) + "   ·   zwei gleiche = klein"
	pay.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(pay)
	return box


func slot_spin() -> void:
	if _slot_busy:
		return
	if not _can_pay(_bet()):
		return
	var bet := _bet()
	save.money -= bet
	_slot_busy = true
	_slot_spin_btn.disabled = true
	_refresh()
	var result := CasinoLogic.slot_spin(_rng)
	_slot_animate(result, bet)


func _slot_show(l: Label, idx: int) -> void:
	var s: Dictionary = CasinoLogic.SLOT_SYMBOLS[idx]
	l.text = s.name
	l.add_theme_color_override("font_color", s.color.darkened(0.15))
	l.add_theme_font_size_override("font_size", 96 if s.name.length() == 1 else 64)


func _slot_animate(result: Array, bet: int) -> void:
	# Walzen drehen nacheinander ab (kurze, schnelle Symbolwechsel)
	for reel in 3:
		var steps := 8 + reel * 6
		for k in steps:
			_slot_show(_slot_views[reel], _rng.randi_range(0, CasinoLogic.SLOT_SYMBOLS.size() - 1))
			if not is_inside_tree():
				return
			await get_tree().create_timer(0.05).timeout
		_slot_show(_slot_views[reel], result[reel])
	var mult := CasinoLogic.slot_payout(result)
	var win := bet * mult
	save.money += win
	if mult >= 20:
		_slot_info.text = "JACKPOT! +%s" % SaveGame.fmt_money(win - bet)
	elif win > bet:
		_slot_info.text = "Gewonnen! +%s" % SaveGame.fmt_money(win - bet)
	elif win == bet:
		_slot_info.text = "Einsatz zurück."
	elif win > 0:
		_slot_info.text = "Kleiner Gewinn: %s (Einsatz %s)" % [SaveGame.fmt_money(win), SaveGame.fmt_money(bet)]
	else:
		_slot_info.text = "Leider nichts. -%s" % SaveGame.fmt_money(bet)
	save.save_game()
	_slot_busy = false
	_slot_spin_btn.disabled = false
	_refresh()


# ---------------------------------------------------------------- Video-Poker

func _build_poker() -> Control:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = "Video-Poker (Buben oder besser)"
	l.add_theme_font_size_override("font_size", 20)
	box.add_child(l)
	_pk_box = HBoxContainer.new()
	_pk_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pk_box.custom_minimum_size = Vector2(0, 150)
	_pk_box.add_theme_constant_override("separation", 10)
	box.add_child(_pk_box)
	_pk_info = Label.new()
	_pk_info.add_theme_font_size_override("font_size", 22)
	_pk_info.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	_pk_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pk_info.text = "Austeilen, dann Karten zum Behalten antippen, dann „Ziehen“."
	box.add_child(_pk_info)
	_pk_button = _action_button("Austeilen", poker_action)
	_pk_button.custom_minimum_size = Vector2(0, 70)
	box.add_child(_pk_button)
	var pay := Label.new()
	pay.add_theme_font_size_override("font_size", 15)
	pay.add_theme_color_override("font_color", Color(0.7, 0.8, 0.75))
	pay.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lines := []
	for i in range(9, 0, -1):
		lines.append("%s = %dx" % [CasinoLogic.POKER_NAMES[i], CasinoLogic.POKER_PAY[i]])
	pay.text = "  ·  ".join(lines)
	box.add_child(pay)
	return box


func poker_action() -> void:
	if _pk_state == "idle":
		if not _can_pay(_bet()):
			return
		_pk_bet = _bet()
		save.money -= _pk_bet
		_pk_deck = CasinoLogic.new_deck(_rng)
		_pk_hand = []
		for i in 5:
			_pk_hand.append(_pk_deck.pop_back())
		_pk_hold = [false, false, false, false, false]
		_pk_state = "holding"
		_pk_info.text = "Tippe die Karten an, die du behalten willst."
		_pk_button.text = "Ziehen"
		_pk_redraw()
		_refresh()
	else:
		for i in 5:
			if not _pk_hold[i]:
				_pk_hand[i] = _pk_deck.pop_back()
		var rk := CasinoLogic.poker_rank(_pk_hand)
		var win: int = _pk_bet * int(CasinoLogic.POKER_PAY[rk])
		save.money += win
		if win > 0:
			_pk_info.text = "%s! +%s" % [CasinoLogic.POKER_NAMES[rk], SaveGame.fmt_money(win - _pk_bet)] if win > _pk_bet else "%s, Einsatz zurück." % CasinoLogic.POKER_NAMES[rk]
		else:
			_pk_info.text = "Nichts. -%s" % SaveGame.fmt_money(_pk_bet)
		_pk_state = "idle"
		_pk_hold = [false, false, false, false, false]
		_pk_button.text = "Austeilen"
		_pk_redraw()
		save.save_game()
		_refresh()


func _pk_redraw() -> void:
	for c in _pk_box.get_children():
		c.queue_free()
	for i in _pk_hand.size():
		var holder := VBoxContainer.new()
		var cv := _card_view(_pk_hand[i], true, _pk_hold[i])
		holder.add_child(cv)
		var hb := Button.new()
		hb.text = "BEHALTEN" if _pk_hold[i] else ("antippen" if _pk_state == "holding" else "")
		hb.flat = true
		hb.disabled = _pk_state != "holding"
		hb.add_theme_font_size_override("font_size", 14)
		var idx := i
		hb.pressed.connect(func():
			_pk_hold[idx] = not _pk_hold[idx]
			_pk_redraw())
		cv.gui_input.connect(func(e: InputEvent):
			if _pk_state == "holding" and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_pk_hold[idx] = not _pk_hold[idx]
				_pk_redraw())
		holder.add_child(hb)
		_pk_box.add_child(holder)
