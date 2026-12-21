class_name PokerUI
extends CanvasLayer
## Texas Hold'em am echten Pokertisch im Kasino. Du sitzt unten in der Mitte,
## vier Mitspieler und ein Dealer. Chips kaufst du beim Hinsetzen (Buy-in),
## beim Aufstehen werden sie wieder in Geld getauscht. Nur Spielgeld, ab 16.

signal changed
signal closed

const STAKES := [[5, 10, 1000], [25, 50, 5000], [100, 200, 20000]]   ## Small Blind, Big Blind, Buy-in
const NAMES := ["Rosa", "Viktor", "Mia", "Carlos", "Jun", "Leonie", "Dmitri", "Ayla", "Tom", "Greta", "Omar", "Ines"]
const BOT_DELAY := 0.95
const ACTION_NAMES := {"fold": "Aussteigen", "check": "Schieben", "call": "Mitgehen", "raise": "Erhöhen", "allin": "All-in"}

var save: SaveGame
var table: PokerTable
var game: Holdem
var stake := 0
var _styles := [1, 1, 1, 1, 1]
var _last := ["", "", "", "", ""]
var _state := "choose"          # choose, play, result, broke
var _timer := 0.0
var _rng := RandomNumberGenerator.new()
var _name_pool: Array = []

var _top: Label
var _info: Label
var _hand: Label
var _actions: HBoxContainer
var _fold: Button
var _call: Button
var _raise: Button
var _allin: Button
var _slider: HSlider
var _choose: VBoxContainer
var _leave: Button
var _broke: VBoxContainer
var _prev_cam: Camera3D


func _ready() -> void:
	layer = 5
	_rng.randomize()
	_name_pool = NAMES.duplicate()
	_name_pool.shuffle()
	_prev_cam = get_viewport().get_camera_3d()
	if table:
		table.camera.make_current()
	_build_ui()
	_show_choose()


func _exit_tree() -> void:
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.make_current()


func _panel(col := Color(0, 0, 0, 0.55)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _btn(text: String, cb: Callable, col := Color(0.16, 0.2, 0.26), font := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 64)
	b.add_theme_font_size_override("font_size", font)
	for st in ["normal", "hover", "pressed"]:
		var sb := _panel(col if st != "pressed" else col.lightened(0.2))
		sb.border_color = col.lightened(0.35)
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override(st, sb)
	var dis := _panel(Color(0.12, 0.12, 0.12, 0.6))
	b.add_theme_stylebox_override("disabled", dis)
	b.pressed.connect(cb)
	return b


func _build_ui() -> void:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _panel())
	top.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top.position = Vector2(14, 12)
	add_child(top)
	var tv := VBoxContainer.new()
	top.add_child(tv)
	_top = Label.new()
	_top.add_theme_font_size_override("font_size", 22)
	_top.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	tv.add_child(_top)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 17)
	_info.add_theme_color_override("font_color", Color(0.9, 0.95, 0.92))
	_info.custom_minimum_size = Vector2(420, 0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(_info)

	_leave = _btn("Aufstehen", _on_leave, Color(0.35, 0.12, 0.12), 20)
	_leave.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_leave.position = Vector2(-14 - 170, 12)
	_leave.custom_minimum_size = Vector2(170, 56)
	add_child(_leave)

	_hand = Label.new()
	_hand.add_theme_font_size_override("font_size", 24)
	_hand.add_theme_color_override("font_color", Color(1, 1, 1))
	_hand.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hand.add_theme_constant_override("outline_size", 8)
	tv.add_child(_hand)

	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.5)))
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -104
	bottom.offset_left = 10
	bottom.offset_right = -10
	bottom.offset_bottom = -10
	add_child(bottom)
	_actions = HBoxContainer.new()
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions.add_theme_constant_override("separation", 12)
	bottom.add_child(_actions)
	_fold = _btn("Aussteigen", func(): _human("fold"), Color(0.4, 0.12, 0.12))
	_call = _btn("Mitgehen", func(): _human("call"), Color(0.12, 0.3, 0.45))
	_actions.add_child(_fold)
	_actions.add_child(_call)
	var rbox := VBoxContainer.new()
	rbox.custom_minimum_size = Vector2(260, 0)
	_slider = HSlider.new()
	_slider.custom_minimum_size = Vector2(240, 30)
	_slider.value_changed.connect(func(_v): _update_raise_text())
	rbox.add_child(_slider)
	_raise = _btn("Erhöhen", func(): _human("raise"), Color(0.15, 0.4, 0.2), 20)
	_raise.custom_minimum_size = Vector2(240, 44)
	rbox.add_child(_raise)
	_actions.add_child(rbox)
	_allin = _btn("All-in", func(): _human("allin"), Color(0.5, 0.35, 0.05))
	_actions.add_child(_allin)

	_choose = VBoxContainer.new()
	_choose.set_anchors_preset(Control.PRESET_CENTER)
	_choose.add_theme_constant_override("separation", 12)
	_choose.position = Vector2(-230, -170)
	_choose.custom_minimum_size = Vector2(460, 0)
	add_child(_choose)
	var t := Label.new()
	t.text = "Texas Hold'em: Tisch wählen"
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	t.add_theme_constant_override("outline_size", 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choose.add_child(t)
	for k in STAKES.size():
		var s: Array = STAKES[k]
		var b := _btn("Blinds %d/%d  ·  Buy-in %s" % [s[0], s[1], SaveGame.fmt_money(s[2])], func(): _sit(k), Color(0.12, 0.3, 0.2))
		b.name = "stake%d" % k
		_choose.add_child(b)
	_choose.add_child(_btn("Zurück", func(): closed.emit(), Color(0.3, 0.3, 0.3)))

	_broke = VBoxContainer.new()
	_broke.set_anchors_preset(Control.PRESET_CENTER)
	_broke.position = Vector2(-200, -60)
	_broke.custom_minimum_size = Vector2(400, 0)
	_broke.add_theme_constant_override("separation", 10)
	add_child(_broke)
	_broke.add_child(_btn("Nachkaufen", _rebuy, Color(0.12, 0.3, 0.2)))
	_broke.add_child(_btn("Aufstehen", _on_leave, Color(0.35, 0.12, 0.12)))
	_broke.visible = false


func _show_choose() -> void:
	_state = "choose"
	_choose.visible = true
	_actions.get_parent().visible = false
	_leave.visible = false
	_hand.text = ""
	for k in STAKES.size():
		var b := _choose.get_node("stake%d" % k) as Button
		b.disabled = save.money < int(STAKES[k][2])
	_top.text = "GOLDEN DUNE  ·  POKER"
	_info.text = "Du hast %s. Beim Aufstehen bekommst du deine Chips als Geld zurück." % SaveGame.fmt_money(save.money)
	if table:
		table.clear_cards()


func _sit(k: int) -> void:
	var s: Array = STAKES[k]
	if save.money < int(s[2]):
		return
	stake = k
	save.money -= int(s[2])
	save.save_game()
	changed.emit()
	game = Holdem.new()
	game.rng.randomize()
	game.small_blind = s[0]
	game.big_blind = s[1]
	game.add_player("Du", s[2], true)
	for i in 4:
		game.add_player(_new_name(), int(s[2] * _rng.randf_range(0.7, 1.4)) / 5 * 5)
		_styles[i + 1] = _rng.randi_range(0, 2)
	game.event.connect(_on_event)
	if table:
		table.seat_people(_names())
	_choose.visible = false
	_actions.get_parent().visible = true
	_leave.visible = true
	_next_hand()


func _new_name() -> String:
	if _name_pool.is_empty():
		_name_pool = NAMES.duplicate()
		_name_pool.shuffle()
	return _name_pool.pop_back()


func _names() -> Array:
	var out := []
	for p in game.players:
		out.append("" if p.out else p.name)
	return out


func _next_hand() -> void:
	# Pleite gegangene Mitspieler werden durch neue ersetzt
	var replaced := false
	for i in range(1, game.players.size()):
		if game.players[i].chips <= 0:
			game.players[i].name = _new_name()
			game.players[i].chips = int(STAKES[stake][2] * _rng.randf_range(0.8, 1.3)) / 5 * 5
			game.players[i].out = false
			_styles[i] = _rng.randi_range(0, 2)
			replaced = true
	if replaced and table:
		table.seat_people(_names())
	if game.players[0].chips <= 0:
		_state = "broke"
		_broke.visible = true
		_info.text = "Deine Chips sind weg. Nachkaufen (%s) oder aufstehen?" % SaveGame.fmt_money(STAKES[stake][2])
		(_broke.get_child(0) as Button).disabled = save.money < int(STAKES[stake][2])
		_refresh()
		return
	_broke.visible = false
	_last = ["", "", "", "", ""]
	game.start_hand()
	_state = "play"
	_timer = 0.0
	_refresh()


func _rebuy() -> void:
	var b: int = STAKES[stake][2]
	if save.money < b:
		return
	save.money -= b
	save.save_game()
	changed.emit()
	game.players[0].chips += b
	game.players[0].out = false
	_next_hand()


func _on_leave() -> void:
	if game == null:
		closed.emit()
		return
	if game.stage in Holdem.STAGES and not game.players[0].folded:
		# Mitten in der Hand: deine Karten gehen zurück, Einsätze bleiben im Topf
		game.players[0].folded = true
		if game.current == 0:
			game.act("fold")
	save.money += int(game.players[0].chips)
	game.players[0].chips = 0
	save.save_game()
	changed.emit()
	closed.emit()


func _on_event(kind: String, data: Dictionary) -> void:
	match kind:
		"action":
			var i: int = data.player
			var txt: String = ACTION_NAMES.get(data.kind, data.kind)
			if data.kind in ["raise", "allin"]:
				txt += " " + SaveGame.fmt_money(data.bet).replace(" $", "")
			elif data.kind == "call" and int(data.to_call) > 0:
				txt += " " + str(int(data.to_call))
			_last[i] = txt
			_info.text = "%s: %s" % [game.players[i].name, txt]
		"board":
			for i in _last.size():
				if _last[i] != "Aussteigen" and _last[i] != "All-in" and not _last[i].begins_with("All-in"):
					_last[i] = ""
			var nm := {"flop": "Flop", "turn": "Turn", "river": "River"}
			_info.text = "%s liegt." % nm.get(data.stage, data.stage)
		"hand":
			_info.text = "Neue Hand. Dealer-Button bei %s." % game.players[data.button].name
		"win":
			var parts := []
			for r in data.results:
				var who: String = game.players[r.player].name
				var line := "%s gewinnt %s" % [who, SaveGame.fmt_money(r.amount)]
				if r.hand != "":
					line += " mit " + r.hand
				parts.append(line)
			_info.text = ".  ".join(parts) + "."
			_state = "result"
			_timer = 0.0


func _process(delta: float) -> void:
	if game == null:
		return
	_timer += delta
	match _state:
		"play":
			if game.current > 0 and _timer > BOT_DELAY:
				var d: Array = game.bot_decide(_styles[game.current])
				if not game.act(d[0], d[1]):
					game.act("call") if game.to_call() > 0 else game.act("check")
				_timer = 0.0
				_refresh()
		"result":
			if _timer > 3.6:
				_next_hand()


func _human(kind: String) -> void:
	if game == null or game.current != 0 or _state != "play":
		return
	var ok := false
	match kind:
		"call":
			ok = game.act("check" if game.to_call() == 0 else "call")
		"raise":
			ok = game.act("raise", int(_slider.value))
		_:
			ok = game.act(kind)
	if ok:
		_timer = 0.0
		_refresh()


func _update_raise_text() -> void:
	if game == null or game.current != 0:
		return
	var v := int(_slider.value)
	var word := "Setzen" if game.current_bet == 0 else "Erhöhen auf"
	_raise.text = "%s %s" % [word, SaveGame.fmt_money(v).replace(" $", "")]


func _refresh() -> void:
	var labels := []
	for i in game.players.size():
		var p: Dictionary = game.players[i]
		if p.out and i > 0:
			labels.append("")
			continue
		var l: String = "%s\n%s" % [p.name, SaveGame.fmt_money(p.chips)]
		if _last[i] != "":
			l += "\n" + _last[i]
		labels.append(l)
	var reveal := game.stage == "done" and game.results.size() > 0 and str(game.results[0].hand) != ""
	if table:
		table.show_game(game, reveal, labels)
	var s: Array = STAKES[stake]
	_top.text = "Texas Hold'em  ·  Blinds %d/%d  ·  Topf %s" % [s[0], s[1], SaveGame.fmt_money(game.pot())]
	var me: Dictionary = game.players[0]
	if me.hole.size() == 2 and not me.folded:
		var sc := Holdem.best_score(me.hole + game.board)
		_hand.text = "Deine Hand: " + Holdem.hand_name(sc)
	elif me.folded and game.stage in Holdem.STAGES:
		_hand.text = "Du bist ausgestiegen"
	else:
		_hand.text = ""
	var my_turn := _state == "play" and game.current == 0
	_fold.disabled = not my_turn
	_call.disabled = not my_turn
	_raise.disabled = not my_turn or not game.can_raise(0)
	_allin.disabled = not my_turn or int(me.chips) <= 0
	_slider.editable = my_turn and game.can_raise(0)
	if my_turn:
		var need := game.to_call(0)
		_call.text = "Schieben" if need == 0 else "Mitgehen %s" % SaveGame.fmt_money(mini(need, me.chips)).replace(" $", "")
		_fold.text = "Aussteigen"
		if game.can_raise(0):
			_slider.min_value = game.min_raise_to(0)
			_slider.max_value = game.max_raise_to(0)
			_slider.step = game.small_blind
			_slider.value = clampf(game.min_raise_to(0), _slider.min_value, _slider.max_value)
		_update_raise_text()
		_info.text = "Du bist dran." + ("" if need == 0 else " Zum Mitgehen: %s." % SaveGame.fmt_money(need))
	elif _state == "play" and game.current > 0:
		_call.text = "Mitgehen"
		_raise.text = "Erhöhen"
