extends SceneTree
## Test: Kasino-Regeln, Auszahlungen und Oberfläche
var main: Node3D
const SPIN_END := 400
var frame := 0
var slot_expected := -1
var close_expected := -1
var fails := []
func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_logic_tests()
func _logic_tests() -> void:
	# Blackjack
	var bj_a := CasinoLogic.bj_value([12, 8])        # Ass + 10 = 21
	if bj_a[0] != 21: fails.append("Ass+10 sollte 21 sein: %s" % [bj_a])
	if not CasinoLogic.bj_is_blackjack([12, 11]): fails.append("Blackjack nicht erkannt")
	if CasinoLogic.bj_value([12, 12, 12])[0] != 13: fails.append("Drei Asse = 13")
	if CasinoLogic.bj_value([8, 9, 5])[0] != 27: fails.append("Bust-Wert")
	if CasinoLogic.bj_payout([12, 11], [8, 7]) != 2.5: fails.append("Blackjack 3:2")
	if CasinoLogic.bj_payout([8, 9, 5], [3, 3]) != 0.0: fails.append("Bust verliert")
	if CasinoLogic.bj_payout([8, 7], [8, 7]) != 1.0: fails.append("Push")
	# Poker
	var cases := {
		"royal": [[8, 9, 10, 11, 12], 9],
		"sf": [[0, 1, 2, 3, 4], 8],
		"wheel": [[0, 1, 2, 3, 12 + 13], 4],
		"4k": [[5, 5 + 13, 5 + 26, 5 + 39, 1], 7],
		"fh": [[5, 5 + 13, 5 + 26, 1, 1 + 13], 6],
		"flush": [[0, 2, 4, 6, 9], 5],
		"3k": [[5, 5 + 13, 5 + 26, 1, 2 + 13], 3],
		"2p": [[5, 5 + 13, 3, 3 + 13, 9], 2],
		"jacks": [[9, 9 + 13, 3, 5 + 13, 7], 1],
		"lowpair": [[2, 2 + 13, 4, 6 + 13, 8 + 26], 0],
	}
	for k in cases:
		var got := CasinoLogic.poker_rank(cases[k][0])
		if got != cases[k][1]:
			fails.append("Poker %s: erwartet %d, bekam %d" % [k, cases[k][1], got])
	# Spielautomat: Rückzahlquote
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var n := 200000
	var total := 0
	for i in n:
		total += CasinoLogic.slot_payout(CasinoLogic.slot_spin(rng))
	var rtp := float(total) / n
	print("RTP Slots: ", rtp)
	if rtp < 0.85 or rtp > 0.99:
		fails.append("Slot-Quote unpassend: %.3f" % rtp)
	if CasinoLogic.slot_payout([0, 0, 0]) != 100: fails.append("777 = 100x")
	# Deck
	var d := CasinoLogic.new_deck(rng)
	var seen := {}
	for c in d: seen[c] = true
	if d.size() != 52 or seen.size() != 52: fails.append("Kartenstapel")
func _process(_d: float) -> bool:
	frame += 1
	if frame > 10 and frame < SPIN_END and slot_expected < 0:
		var ui: CasinoUI = main.casino_ui
		if ui and ui._slot_busy:
			slot_expected = main.save.money + ui._slot_bet * CasinoLogic.slot_payout(ui._slot_result)
	match frame:
		5:
			main.hud._help.visible = false
			main.save.money = 5000
			main._open_casino()
		10:
			var c: CasinoUI = main.casino_ui
			if c == null or not main.ui_blocked():
				fails.append("Kasino öffnet nicht")
			else:
				c.bj_deal()
				if c._bj_state == "playing":
					c.bj_stand()
				if c._bj_state != "done":
					fails.append("Blackjack-Runde endet nicht")
				c.poker_action()
				if c._pk_state != "holding": fails.append("Poker teilt nicht aus")
				c._pk_hold[0] = true
				c.poker_action()
				if c._pk_state != "idle": fails.append("Poker zieht nicht")
				var before: int = main.save.money
				c.slot_spin()
				if main.save.money != before - c._bet(): fails.append("Automat zieht Einsatz nicht ab")
		SPIN_END:
			# Walzen stehen, Gewinn ist ausgezahlt und angezeigt wird, was gezogen wurde
			var c: CasinoUI = main.casino_ui
			if c._slot_busy: fails.append("Automat bleibt nicht stehen")
			if main.save.money != slot_expected: fails.append("Automat zahlt falsch aus")
			# Beim Schließen während der Drehung geht der Gewinn nicht verloren
			var before: int = main.save.money
			c.slot_spin()
			c._slot_result = [0, 0, 0]
			close_expected = before + c._bet() * 99
			c.closed.emit()
		SPIN_END + 10:
			if main.save.money != close_expected: fails.append("Gewinn beim Schließen verloren")
			if main.casino_ui != null: fails.append("Kasino schließt nicht")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
