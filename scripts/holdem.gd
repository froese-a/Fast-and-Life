class_name Holdem
extends RefCounted
## Texas Hold'em (No Limit) nach den üblichen Kasino-Regeln, ohne Oberfläche (testbar).
## - Dealer-Button wandert jede Hand eine Position weiter, links davon Small Blind und Big Blind.
## - Heads-up (nur noch zwei Spieler): der Button ist Small Blind und spricht vor dem Flop zuerst,
##   nach dem Flop zuerst der Big Blind.
## - Vor dem Flop beginnt der Spieler links vom Big Blind, danach der erste aktive links vom Button.
## - Mindesterhöhung = Größe der letzten vollen Erhöhung (mindestens Big Blind).
## - Ein All-in unter der Mindesterhöhung eröffnet die Erhöhung für Spieler, die schon gehandelt
##   haben, nicht neu (sie dürfen nur mitgehen oder aussteigen).
## - Seitentöpfe bei All-in. Gleichstand: Topf wird geteilt, ein übriger Chip geht an den ersten
##   Gewinner links vom Button.
## - Gewertet wird die beste Hand aus 5 von 7 Karten (2 eigene + 5 Gemeinschaftskarten).
## Karten: Zahl 0..51 wie in CasinoLogic (rank = c % 13, 0 = Zwei ... 12 = Ass).

signal event(kind: String, data: Dictionary)

const HAND_NAMES := ["Höchste Karte", "Ein Paar", "Zwei Paare", "Drilling", "Straße", "Flush",
	"Full House", "Vierling", "Straight Flush", "Royal Flush"]
const STAGES := ["preflop", "flop", "turn", "river"]

var players: Array = []      ## je Spieler: {name, chips, hole, folded, all_in, bet, total, acted, raise_seen, human}
var button := -1
var small_blind := 10
var big_blind := 20
var board: Array = []
var deck: Array = []
var stage := "idle"          ## idle, preflop, flop, turn, river, showdown, done
var current := -1            ## wer ist dran
var current_bet := 0         ## höchster Einsatz in dieser Setzrunde
var min_raise := 0           ## Mindestgröße einer Erhöhung
var full_raises := 0         ## Zähler der vollen Erhöhungen in dieser Runde
var results: Array = []      ## nach der Hand: [{player, amount, hand}]
var rng := RandomNumberGenerator.new()


func add_player(name: String, chips: int, human := false) -> int:
	players.append({"name": name, "chips": chips, "hole": [], "folded": true, "all_in": false,
		"bet": 0, "total": 0, "acted": false, "raise_seen": 0, "human": human, "out": chips <= 0})
	return players.size() - 1


func seated() -> Array:
	var out := []
	for i in players.size():
		if not players[i].out:
			out.append(i)
	return out


func pot() -> int:
	var s := 0
	for p in players:
		s += int(p.total)
	return s


func _next_seated(i: int) -> int:
	for k in range(1, players.size() + 1):
		var j := (i + k) % players.size()
		if not players[j].out:
			return j
	return -1


## Nächster Spieler, der noch handeln kann (nicht ausgestiegen, nicht all-in)
func _next_active(i: int) -> int:
	for k in range(1, players.size() + 1):
		var j := (i + k) % players.size()
		var p: Dictionary = players[j]
		if not p.out and not p.folded and not p.all_in:
			return j
	return -1


## Neue Hand. Gibt false zurück, wenn weniger als zwei Spieler Chips haben.
func start_hand() -> bool:
	for p in players:
		if p.chips <= 0:
			p.out = true
	var s := seated()
	if s.size() < 2:
		stage = "idle"
		return false
	button = _next_seated(button if button >= 0 else players.size() - 1)
	board = []
	results = []
	deck = CasinoLogic.new_deck(rng)
	for p in players:
		p.hole = []
		p.folded = p.out
		p.all_in = false
		p.bet = 0
		p.total = 0
		p.acted = false
		p.raise_seen = 0
	var sb_i: int
	var bb_i: int
	if s.size() == 2:
		sb_i = button
		bb_i = _next_seated(button)
	else:
		sb_i = _next_seated(button)
		bb_i = _next_seated(sb_i)
	# Karten einzeln reihum austeilen, beginnend links vom Button
	for r in 2:
		var j := _next_seated(button)
		for k in s.size():
			players[j].hole.append(deck.pop_back())
			j = _next_seated(j)
	stage = "preflop"
	current_bet = 0
	full_raises = 0
	_post(sb_i, small_blind)
	_post(bb_i, big_blind)
	current_bet = big_blind
	min_raise = big_blind
	event.emit("hand", {"button": button, "sb": sb_i, "bb": bb_i})
	current = _next_active(bb_i)
	# Sonderfall: alle bis auf einen schon all-in durch die Blinds
	_check_round_end()
	return true


func _post(i: int, amount: int) -> void:
	var p: Dictionary = players[i]
	var a := mini(amount, p.chips)
	p.chips -= a
	p.bet += a
	p.total += a
	if p.chips == 0:
		p.all_in = true
	event.emit("blind", {"player": i, "amount": a})


func to_call(i := current) -> int:
	if i < 0:
		return 0
	return maxi(current_bet - int(players[i].bet), 0)


## Darf der Spieler erhöhen? (Nicht, wenn nach seiner Aktion nur ein zu kleines All-in kam)
func can_raise(i := current) -> bool:
	if i < 0:
		return false
	var p: Dictionary = players[i]
	if p.chips <= to_call(i):
		return false
	if p.acted and int(p.raise_seen) >= full_raises:
		return false
	# Gibt es noch jemanden, der auf eine Erhöhung reagieren könnte?
	for j in players.size():
		if j != i and not players[j].out and not players[j].folded and not players[j].all_in:
			return true
	return false


## Kleinster erlaubter Gesamteinsatz bei einer Erhöhung ("erhöhen auf")
func min_raise_to(i := current) -> int:
	var p: Dictionary = players[i]
	return mini(current_bet + min_raise, int(p.bet) + int(p.chips))


func max_raise_to(i := current) -> int:
	var p: Dictionary = players[i]
	return int(p.bet) + int(p.chips)


## Aktion des Spielers, der dran ist. kind: fold, check, call, raise (amount = erhöhen auf), allin
func act(kind: String, amount := 0) -> bool:
	if current < 0 or not (stage in STAGES):
		return false
	var i := current
	var p: Dictionary = players[i]
	var need := to_call(i)
	match kind:
		"fold":
			p.folded = true
		"check":
			if need > 0:
				return false
		"call":
			var a := mini(need, p.chips)
			p.chips -= a
			p.bet += a
			p.total += a
			if p.chips == 0:
				p.all_in = true
		"raise", "allin":
			var target: int = max_raise_to(i) if kind == "allin" else amount
			target = mini(target, max_raise_to(i))
			if target <= current_bet:
				# All-in, das nicht einmal zum Mitgehen reicht, zählt als Mitgehen
				if kind == "allin":
					return act("call")
				return false
			if not can_raise(i):
				if kind == "allin" and p.chips <= need:
					return act("call")
				return false
			var inc := target - current_bet
			if inc < min_raise and target < max_raise_to(i):
				return false
			var a2 := target - int(p.bet)
			p.chips -= a2
			p.bet = target
			p.total += a2
			if p.chips == 0:
				p.all_in = true
			if inc >= min_raise:
				# volle Erhöhung: alle anderen müssen neu handeln
				min_raise = inc
				full_raises += 1
			current_bet = target
			kind = "allin" if p.all_in else "raise"
		_:
			return false
	p.acted = true
	p.raise_seen = full_raises
	event.emit("action", {"player": i, "kind": kind, "bet": p.bet, "to_call": need})
	current = _next_active(i)
	_check_round_end()
	return true


func _remaining() -> Array:
	var out := []
	for i in players.size():
		if not players[i].out and not players[i].folded:
			out.append(i)
	return out


func _round_done() -> bool:
	for i in players.size():
		var p: Dictionary = players[i]
		if p.out or p.folded or p.all_in:
			continue
		if not p.acted or int(p.bet) < current_bet:
			return false
	return true


func _check_round_end() -> void:
	var left := _remaining()
	if left.size() == 1:
		_award_uncontested(left[0])
		return
	if not _round_done():
		# Wer dran ist, muss noch handeln
		if current >= 0:
			var p: Dictionary = players[current]
			if p.acted and int(p.bet) >= current_bet:
				current = _next_needing(current)
		return
	# Setzrunde vorbei
	var can_act := 0
	for i in left:
		if not players[i].all_in:
			can_act += 1
	_next_stage()
	if not (stage in STAGES):
		return
	if can_act < 2:
		# Keiner kann mehr setzen: restliche Karten aufdecken
		while stage in STAGES:
			_next_stage()


func _next_needing(from: int) -> int:
	var j := from
	for k in players.size():
		j = _next_active(j)
		if j < 0:
			return -1
		var p: Dictionary = players[j]
		if not p.acted or int(p.bet) < current_bet:
			return j
	return -1


func _next_stage() -> void:
	# Einsätze der Runde gehen in den Topf (sie stecken schon in total)
	for p in players:
		p.bet = 0
		p.acted = false
		p.raise_seen = 0
	current_bet = 0
	min_raise = big_blind
	full_raises = 0
	var idx := STAGES.find(stage)
	if idx == STAGES.size() - 1:
		_showdown()
		return
	stage = STAGES[idx + 1]
	deck.pop_back()        # eine Karte verbrennen
	var n := 3 if stage == "flop" else 1
	for k in n:
		board.append(deck.pop_back())
	event.emit("board", {"stage": stage, "board": board.duplicate()})
	# Nach dem Flop beginnt der erste aktive Spieler links vom Button
	current = _next_active(button)
	var active := 0
	for i in _remaining():
		if not players[i].all_in:
			active += 1
	if active < 2:
		current = -1


func _award_uncontested(i: int) -> void:
	var total := pot()
	players[i].chips += total
	results = [{"player": i, "amount": total, "hand": ""}]
	for p in players:
		p.bet = 0
		p.total = 0
	stage = "done"
	current = -1
	event.emit("win", {"results": results, "showdown": false})


## Seitentöpfe: [{amount, eligible: [Spieler]}]
func side_pots() -> Array:
	var levels := []
	for p in players:
		if int(p.total) > 0 and not p.folded and not (int(p.total) in levels):
			levels.append(int(p.total))
	levels.sort()
	var pots := []
	var prev := 0
	for lv in levels:
		var amount := 0
		for p in players:
			amount += clampi(int(p.total) - prev, 0, lv - prev)
		var elig := []
		for i in players.size():
			var p: Dictionary = players[i]
			if not p.folded and not p.out and int(p.total) >= lv:
				elig.append(i)
		pots.append({"amount": amount, "eligible": elig})
		prev = lv
	# Einsätze von Ausgestiegenen über dem höchsten Level gehören in den letzten Topf
	var extra := 0
	for p in players:
		extra += maxi(int(p.total) - prev, 0)
	if extra > 0 and not pots.is_empty():
		pots[pots.size() - 1].amount += extra
	return pots


func _showdown() -> void:
	stage = "showdown"
	current = -1
	results = []
	var scores := {}
	for i in _remaining():
		scores[i] = best_score(players[i].hole + board)
	var won := {}
	for sp in side_pots():
		var best := -1
		var winners := []
		for i in sp.eligible:
			var s: int = scores[i]
			if s > best:
				best = s
				winners = [i]
			elif s == best:
				winners.append(i)
		if winners.is_empty():
			continue
		# Reihenfolge ab links vom Button (für den übrigen Chip)
		winners.sort_custom(func(a, b): return _seat_order(a) < _seat_order(b))
		var share: int = sp.amount / winners.size()
		var rest: int = sp.amount - share * winners.size()
		for k in winners.size():
			var w: int = winners[k]
			var amt := share + (rest if k == 0 else 0)
			won[w] = won.get(w, 0) + amt
	for w in won:
		players[w].chips += won[w]
		results.append({"player": w, "amount": won[w], "hand": hand_name(scores[w])})
	for p in players:
		p.bet = 0
		p.total = 0
	stage = "done"
	event.emit("win", {"results": results, "showdown": true, "scores": scores})


func _seat_order(i: int) -> int:
	return (i - button - 1 + players.size()) % players.size()


# ---------------------------------------------------------------- Handbewertung

## Wertung der besten 5-Karten-Hand aus 5 bis 7 Karten. Größer ist besser.
## Aufbau: Kategorie * 13^5 + bis zu fünf Ränge (Kicker) in absteigender Wichtigkeit.
static func best_score(cards: Array) -> int:
	var rc := []
	rc.resize(13)
	rc.fill(0)
	var by_suit := [[], [], [], []]
	for c in cards:
		rc[c % 13] += 1
		by_suit[c / 13].append(c % 13)
	# Straight Flush
	for s in 4:
		if by_suit[s].size() >= 5:
			var hi := _straight_high(by_suit[s])
			if hi >= 0:
				return _enc(9 if hi == 12 else 8, [hi])
	var quads := []
	var trips := []
	var pairs := []
	var singles := []
	for r in range(12, -1, -1):
		match rc[r]:
			4: quads.append(r)
			3: trips.append(r)
			2: pairs.append(r)
			1: singles.append(r)
	if not quads.is_empty():
		var kick := []
		for r in range(12, -1, -1):
			if rc[r] > 0 and r != quads[0]:
				kick.append(r)
				break
		return _enc(7, [quads[0]] + kick)
	if trips.size() >= 2 or (trips.size() == 1 and not pairs.is_empty()):
		var pr: int = trips[1] if trips.size() >= 2 and (pairs.is_empty() or trips[1] > pairs[0]) else pairs[0]
		return _enc(6, [trips[0], pr])
	for s in 4:
		if by_suit[s].size() >= 5:
			var fl: Array = by_suit[s].duplicate()
			fl.sort()
			fl.reverse()
			return _enc(5, fl.slice(0, 5))
	var all_r := []
	for r in 13:
		if rc[r] > 0:
			all_r.append(r)
	var sh := _straight_high(all_r)
	if sh >= 0:
		return _enc(4, [sh])
	if not trips.is_empty():
		return _enc(3, [trips[0]] + _kickers(rc, [trips[0]], 2))
	if pairs.size() >= 2:
		return _enc(2, [pairs[0], pairs[1]] + _kickers(rc, [pairs[0], pairs[1]], 1))
	if pairs.size() == 1:
		return _enc(1, [pairs[0]] + _kickers(rc, [pairs[0]], 3))
	return _enc(0, _kickers(rc, [], 5))


static func _kickers(rc: Array, skip: Array, n: int) -> Array:
	var out := []
	for r in range(12, -1, -1):
		if rc[r] > 0 and not (r in skip):
			out.append(r)
			if out.size() == n:
				break
	return out


## Höchste Karte einer Straße in den Rängen oder -1 (A-2-3-4-5 zählt mit der 5 = Rang 3)
static func _straight_high(ranks: Array) -> int:
	var has := {}
	for r in ranks:
		has[r] = true
	for hi in range(12, 3, -1):
		var ok := true
		for k in 5:
			if not has.has(hi - k):
				ok = false
				break
		if ok:
			return hi
	if has.has(12) and has.has(0) and has.has(1) and has.has(2) and has.has(3):
		return 3
	return -1


static func _enc(cat: int, ranks: Array) -> int:
	var v := cat
	for k in 5:
		v = v * 13 + (int(ranks[k]) if k < ranks.size() else 0)
	return v


static func category(score: int) -> int:
	return score / 371293      # 13^5


static func hand_name(score: int) -> String:
	return HAND_NAMES[category(score)]


# ---------------------------------------------------------------- Gewinnchance (für die Mitspieler)

## Geschätzte Gewinnchance 0..1 gegen n Gegner (Monte-Carlo, sims Durchläufe)
static func equity(hole: Array, board_now: Array, opponents: int, sims: int, r: RandomNumberGenerator) -> float:
	if opponents <= 0:
		return 1.0
	var used := {}
	for c in hole + board_now:
		used[c] = true
	var rest := []
	for c in 52:
		if not used.has(c):
			rest.append(c)
	var wins := 0.0
	for s in sims:
		# Teilweise mischen: nur so viele Karten wie nötig
		var need := (5 - board_now.size()) + opponents * 2
		for k in need:
			var j := r.randi_range(k, rest.size() - 1)
			var t = rest[k]
			rest[k] = rest[j]
			rest[j] = t
		var b: Array = board_now + rest.slice(0, 5 - board_now.size())
		var mine := best_score(hole + b)
		var best_opp := -1
		var o := 5 - board_now.size()
		for k in opponents:
			best_opp = maxi(best_opp, best_score([rest[o + k * 2], rest[o + k * 2 + 1]] + b))
		if mine > best_opp:
			wins += 1.0
		elif mine == best_opp:
			wins += 0.5
	return wins / float(sims)


## Entscheidung eines Computer-Mitspielers: [Aktion, Betrag]
## style: 0 = vorsichtig, 1 = normal, 2 = draufgängerisch
func bot_decide(style: int) -> Array:
	var i := current
	var p: Dictionary = players[i]
	var opp := _remaining().size() - 1
	var eq := equity(p.hole, board, opp, 140, rng)
	var need := to_call(i)
	var pot_now := pot()
	var odds := float(need) / float(pot_now + need) if need > 0 else 0.0
	var aggr: float = [0.85, 1.0, 1.2][style]
	var bluff: float = [0.03, 0.07, 0.14][style]
	# Stärke relativ zur Gegnerzahl (bei vielen Gegnern ist 30 % schon gut)
	var strength: float = eq * (1.0 + 0.35 * (opp - 1)) * aggr
	var r := rng.randf()
	if can_raise(i) and (strength > 0.78 or (r < bluff and need <= big_blind * 2)):
		var frac := rng.randf_range(0.5, 1.0)
		var target := current_bet + maxi(int(pot_now * frac), min_raise)
		if strength > 1.05 and rng.randf() < 0.25:
			return ["allin", 0]
		target = clampi(_round_chips(target), min_raise_to(i), max_raise_to(i))
		return ["raise", target]
	if need == 0:
		return ["check", 0]
	if strength > odds + 0.08 or (need <= big_blind and strength > 0.3):
		return ["call", 0]
	if need >= p.chips and strength > 0.65:
		return ["call", 0]
	return ["fold", 0]


func _round_chips(v: int) -> int:
	var step := maxi(small_blind, 1)
	return int(round(float(v) / step)) * step
