extends SceneTree
## Regeltest für Texas Hold'em und Video-Poker:
##   godot --headless -s tests/poker_test.gd

var fails: Array[String] = []


func _c(s: String) -> int:
	# "As" = Pik-Ass, "Th" = Herz-Zehn ... Farben: s Pik, h Herz, d Karo, c Kreuz
	var r := "23456789TJQKA".find(s[0])
	var f := "shdc".find(s[1])
	return f * 13 + r


func _cards(s: String) -> Array:
	var out := []
	for t in s.split(" "):
		out.append(_c(t))
	return out


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		print("FALSCH: ", what)


func _initialize() -> void:
	_test_ranking()
	_test_video_poker()
	_test_heads_up()
	_test_preflop_order()
	_test_side_pot()
	_test_short_allin()
	_test_split()
	_test_simulation()
	print("FEHLER: ", "keine" if fails.is_empty() else str(fails.size()))
	quit(1 if fails.size() > 0 else 0)


func _test_ranking() -> void:
	var s := func(t: String) -> int: return Holdem.best_score(_cards(t))
	var names := {
		"As Ks Qs Js Ts 2d 3c": "Royal Flush",
		"9h 8h 7h 6h 5h Ad Ac": "Straight Flush",
		"Ah 2h 3h 4h 5h Kd Kc": "Straight Flush",
		"7s 7h 7d 7c 2d 3c 9h": "Vierling",
		"Ks Kh Kd 2c 2d 3c 9h": "Full House",
		"Ks Kh Kd 2c 2d 2h 9h": "Full House",
		"Ah 9h 7h 4h 2h Kd Kc": "Flush",
		"As 2d 3c 4h 5s Kd Qc": "Straße",
		"Ts Jd Qc Kh As 2d 2c": "Straße",
		"7s 7h 7d Kc 2d 3c 9h": "Drilling",
		"7s 7h Kd Kc 2d 3c 9h": "Zwei Paare",
		"7s 7h Ad Kc 2d 3c 9h": "Ein Paar",
		"As Jh 9d 7c 5d 3c 2h": "Höchste Karte",
	}
	for k in names:
		_check(Holdem.hand_name(s.call(k)) == names[k], "Hand %s ist %s, nicht %s" % [k, names[k], Holdem.hand_name(s.call(k))])
	# Reihenfolge und Kicker
	_check(s.call("As Ks Qs Js Ts") > s.call("Ks Qs Js Ts 9s"), "Royal > Straight Flush")
	_check(s.call("Ah 2d 3c 4s 5h") < s.call("2h 3d 4c 5s 6h"), "A-5 ist die kleinste Straße")
	_check(s.call("Ah Ad Kc 7s 3h 2d 4c") > s.call("Ah Ad Qc 7s 3h 2d 4c"), "Paar Asse: König-Kicker schlägt Dame")
	_check(s.call("Kh Kd 9c 9s 2h") > s.call("Kh Kd 8c 8s Ah"), "Zwei Paare: zweites Paar zählt vor Kicker")
	_check(s.call("Kh Kd 9c 9s 7h 7d Ac") == s.call("Kh Kd 9c 9s Ah"), "Drei Paare: nur die zwei höchsten zählen")
	_check(s.call("2h 2d 2c 3s 3h") < s.call("3h 3d 3c 2s 2h"), "Full House nach Drilling")
	_check(s.call("Ah Kh 9h 7h 2h") > s.call("Ah Kh 9h 7h 5c 4h 3h") == false, "Flush: fünf höchste Karten der Farbe")


func _test_video_poker() -> void:
	# Bestehende Video-Poker-Wertung (Buben oder besser)
	_check(CasinoLogic.poker_rank(_cards("Js Jh 4d 7c 9s")) == 1, "Video-Poker: Paar Buben gewinnt")
	_check(CasinoLogic.poker_rank(_cards("Ts Th 4d 7c 9s")) == 0, "Video-Poker: Paar Zehnen gewinnt nicht")
	_check(CasinoLogic.poker_rank(_cards("As 2h 3d 4c 5s")) == 4, "Video-Poker: A-2-3-4-5 ist Straße")
	_check(CasinoLogic.poker_rank(_cards("Ts Js Qs Ks As")) == 9, "Video-Poker: Royal Flush")
	_check(CasinoLogic.poker_rank(_cards("Qs Ks As 2s 3s")) == 5, "Video-Poker: K-A-2 ist keine Straße")


func _game(chips: Array) -> Holdem:
	var g := Holdem.new()
	g.rng.seed = 7
	for i in chips.size():
		g.add_player("P%d" % i, chips[i], i == 0)
	return g


func _test_heads_up() -> void:
	var g := _game([1000, 1000])
	g.start_hand()
	var b := g.button
	_check(g.players[b].total == 10, "Heads-up: Button zahlt Small Blind")
	_check(g.players[1 - b].total == 20, "Heads-up: anderer zahlt Big Blind")
	_check(g.current == b, "Heads-up: Button spricht vor dem Flop zuerst")
	g.act("call")
	_check(g.stage == "preflop" and g.current == 1 - b, "Big Blind darf nach dem Mitgehen noch handeln")
	g.act("check")
	_check(g.stage == "flop" and g.board.size() == 3, "Flop kommt nach der Runde")
	_check(g.current == 1 - b, "Heads-up: nach dem Flop spricht der Big Blind zuerst")


func _test_preflop_order() -> void:
	var g := _game([1000, 1000, 1000, 1000])
	g.start_hand()
	var bt := g.button
	var sb := (bt + 1) % 4
	var bb := (bt + 2) % 4
	var utg := (bt + 3) % 4
	_check(g.players[sb].total == 10 and g.players[bb].total == 20, "Blinds links vom Button")
	_check(g.current == utg, "Vor dem Flop beginnt links vom Big Blind")
	_check(not g.act("raise", 30), "Erhöhung unter Mindestbetrag ist verboten")
	_check(g.act("raise", 60), "Erhöhen auf 60")
	_check(g.min_raise_to() == 100, "Nächste Mindesterhöhung auf 100 (40 + 60)")
	g.act("fold")      # Button
	g.act("fold")      # SB
	g.act("call")      # BB
	_check(g.stage == "flop", "Flop nach Mitgehen")
	_check(g.current == bb, "Nach dem Flop beginnt der erste aktive links vom Button")
	_check(g.pot() == 130, "Topf 60 + 60 + 10 = 130 (ist %d)" % g.pot())
	g.act("check")
	g.act("check")
	_check(g.stage == "turn" and g.board.size() == 4, "Turn nach zwei Checks")
	g.act("raise", 50)
	g.act("fold")
	_check(g.stage == "done", "Hand vorbei, wenn alle anderen aussteigen")
	var total := 0
	for p in g.players:
		total += p.chips
	_check(total == 4000, "Keine Chips verloren")


func _test_side_pot() -> void:
	var g := Holdem.new()
	g.add_player("A", 100)
	g.add_player("B", 300)
	g.add_player("C", 300)
	for p in g.players:
		p.folded = false
		p.out = false
	g.players[0].total = 100
	g.players[1].total = 300
	g.players[2].total = 300
	var pots := g.side_pots()
	_check(pots.size() == 2, "Zwei Töpfe bei kurzem All-in")
	_check(pots[0].amount == 300 and pots[0].eligible.size() == 3, "Haupttopf 300 für alle drei")
	_check(pots[1].amount == 400 and pots[1].eligible.size() == 2, "Seitentopf 400 nur für B und C")
	# Ausgestiegener Spieler zahlt in den Topf, gewinnt aber nicht
	g.players[2].folded = true
	g.players[2].total = 150
	pots = g.side_pots()
	var sum := 0
	for p in pots:
		sum += p.amount
		_check(not (2 in p.eligible), "Ausgestiegene haben keinen Anspruch")
	_check(sum == 550, "Alle Einsätze landen in Töpfen (%d)" % sum)


func _test_short_allin() -> void:
	var g := _game([1000, 1000, 90])
	g.start_hand()
	# Reihenfolge herstellen: wer ist wer
	var short := 2
	# alle gehen bis zum Flop mit
	while g.stage == "preflop":
		g.act("call") if g.to_call() > 0 else g.act("check")
	_check(g.stage == "flop", "Flop erreicht")
	# Erster setzt 40, kurzer geht all-in (nicht volle Erhöhung), Erster darf nicht neu erhöhen
	var order := []
	var first := g.current
	g.act("raise", 40)
	var guard := 0
	while g.current != short and g.stage == "flop" and guard < 5:
		g.act("call")
		guard += 1
	if g.current == short:
		var left: int = g.players[short].chips
		g.act("allin")
		_check(g.players[short].all_in, "Kurzer Spieler ist all-in (%d)" % left)
		if left + 40 < 80:
			# Erhöhung von weniger als 40 öffnet die Runde nicht neu
			var guard2 := 0
			while g.current >= 0 and g.current != first and guard2 < 5:
				g.act("call")
				guard2 += 1
			if g.current == first:
				_check(not g.can_raise(), "Nach zu kleinem All-in darf der Erste nicht neu erhöhen")
				_check(g.act("call"), "Er darf aber mitgehen")
	order.append(first)


func _test_split() -> void:
	var g := _game([1000, 1000])
	g.start_hand()
	# gleiche Hand auf dem Board: Royal Flush für beide
	g.board = []
	g.players[0].hole = _cards("2c 3d")
	g.players[1].hole = _cards("2d 3c")
	g.deck = _cards("4h 4h As 4h Ks 4h Qs Js Ts")   # wird von hinten gezogen
	g.deck.reverse()
	g.act("call")
	g.act("check")
	while g.stage != "done":
		g.act("check")
	_check(g.players[0].chips == 1000 and g.players[1].chips == 1000, "Geteilter Topf bei gleicher Hand")


func _test_simulation() -> void:
	var g := _game([2000, 2000, 2000, 2000, 2000, 2000])
	var hands := 0
	var steps := 0
	while hands < 150 and g.start_hand():
		hands += 1
		var guard := 0
		while g.stage in Holdem.STAGES and g.current >= 0 and guard < 200:
			var d: Array = g.bot_decide(randi() % 3)
			if not g.act(d[0], d[1]):
				_check(false, "Bot-Aktion %s %d abgelehnt" % [d[0], d[1]])
				g.act("fold")
			guard += 1
			steps += 1
		_check(g.stage == "done", "Hand %d endet (Stufe %s)" % [hands, g.stage])
		var total := 0
		for p in g.players:
			total += p.chips
			_check(p.chips >= 0, "Keine negativen Chips")
		_check(total == 12000, "Chips bleiben erhalten (Hand %d: %d)" % [hands, total])
		if fails.size() > 5:
			return
	print("Simulation: %d Hände, %d Aktionen" % [hands, steps])
