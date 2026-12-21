class_name CasinoLogic
extends RefCounted
## Spielregeln und Auszahlungen für das Kasino (ohne Oberfläche, damit sie testbar sind).
## Karten: Zahl 0..51. rank = c % 13 (0 = Zwei ... 12 = Ass), suit = c / 13 (0 Pik, 1 Herz, 2 Karo, 3 Kreuz).

const RANK_NAMES := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "B", "D", "K", "A"]
const MIN_BET := 10


static func rank(c: int) -> int:
	return c % 13


static func suit(c: int) -> int:
	return c / 13


static func new_deck(rng: RandomNumberGenerator) -> Array[int]:
	var d: Array[int] = []
	for i in 52:
		d.append(i)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t := d[i]
		d[i] = d[j]
		d[j] = t
	return d


# ---------------------------------------------------------------- Blackjack

## Wert einer Blackjack-Hand. Gibt [Summe, weich] zurück (weich = ein Ass zählt als 11).
static func bj_value(hand: Array) -> Array:
	var total := 0
	var aces := 0
	for c in hand:
		var r := rank(c)
		if r == 12:
			aces += 1
			total += 11
		elif r >= 8:
			total += 10
		else:
			total += r + 2
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return [total, aces > 0]


static func bj_is_blackjack(hand: Array) -> bool:
	return hand.size() == 2 and bj_value(hand)[0] == 21


## Ergebnis aus Sicht des Spielers: Auszahlung als Vielfaches des Einsatzes (inkl. Einsatz).
## 0 = verloren, 1 = Unentschieden (Einsatz zurück), 2 = gewonnen, 2.5 = Blackjack.
static func bj_payout(player: Array, dealer: Array) -> float:
	var pv: int = bj_value(player)[0]
	var dv: int = bj_value(dealer)[0]
	if pv > 21:
		return 0.0
	var pbj := bj_is_blackjack(player)
	var dbj := bj_is_blackjack(dealer)
	if pbj and not dbj:
		return 2.5
	if dbj and not pbj:
		return 0.0
	if dv > 21:
		return 2.0
	if pv > dv:
		return 2.0
	if pv == dv:
		return 1.0
	return 0.0


# ---------------------------------------------------------------- Spielautomat

## Symbole mit Gewicht (Häufigkeit) und Gewinn bei drei Gleichen (Vielfaches des Einsatzes)
const SLOT_SYMBOLS := [
	{"name": "7", "weight": 2, "pay3": 100, "color": Color(1, 0.2, 0.2)},
	{"name": "BAR", "weight": 4, "pay3": 45, "color": Color(1, 0.8, 0.2)},
	{"name": "$", "weight": 6, "pay3": 22, "color": Color(0.3, 0.9, 0.4)},
	{"name": "A", "weight": 9, "pay3": 12, "color": Color(0.4, 0.7, 1)},
	{"name": "K", "weight": 12, "pay3": 7, "color": Color(0.8, 0.5, 1)},
	{"name": "Q", "weight": 14, "pay3": 5, "color": Color(1, 0.6, 0.3)},
]
const SLOT_TWO_SEVENS := 3     ## zwei Siebener irgendwo: kleine Prämie
const SLOT_PAIR_PAY := [0, 2, 1, 1, 1, 1]   ## genau zwei gleiche Symbole (je Symbol)


static func slot_pick(rng: RandomNumberGenerator) -> int:
	var total := 0
	for s in SLOT_SYMBOLS:
		total += int(s.weight)
	var r := rng.randi_range(0, total - 1)
	for i in SLOT_SYMBOLS.size():
		r -= int(SLOT_SYMBOLS[i].weight)
		if r < 0:
			return i
	return SLOT_SYMBOLS.size() - 1


static func slot_spin(rng: RandomNumberGenerator) -> Array[int]:
	return [slot_pick(rng), slot_pick(rng), slot_pick(rng)]


## Auszahlung (Vielfaches des Einsatzes) für drei Walzen
static func slot_payout(reels: Array) -> int:
	if reels[0] == reels[1] and reels[1] == reels[2]:
		return int(SLOT_SYMBOLS[reels[0]].pay3)
	var sevens := 0
	for r in reels:
		if r == 0:
			sevens += 1
	if sevens == 2:
		return SLOT_TWO_SEVENS
	for k in range(1, SLOT_SYMBOLS.size()):
		var n := 0
		for r in reels:
			if r == k:
				n += 1
		if n == 2:
			return int(SLOT_PAIR_PAY[k])
	return 0


# ---------------------------------------------------------------- Video-Poker (Jacks or Better)

const POKER_NAMES := ["Nichts", "Ein Paar (Buben oder besser)", "Zwei Paare", "Drilling", "Straße", "Flush",
	"Full House", "Vierling", "Straight Flush", "Royal Flush"]
const POKER_PAY := [0, 1, 2, 3, 4, 6, 9, 25, 50, 800]


## Pokerhand (5 Karten) auswerten: Index in POKER_NAMES
static func poker_rank(hand: Array) -> int:
	var ranks: Array = []
	var suits := {}
	for c in hand:
		ranks.append(rank(c))
		suits[suit(c)] = true
	ranks.sort()
	var flush := suits.size() == 1
	var counts := {}
	for r in ranks:
		counts[r] = counts.get(r, 0) + 1
	var groups: Array = counts.values()
	groups.sort()
	groups.reverse()
	var straight := false
	if counts.size() == 5:
		if ranks[4] - ranks[0] == 4:
			straight = true
		elif ranks == [0, 1, 2, 3, 12]:    # A-2-3-4-5
			straight = true
	if straight and flush:
		if ranks == [8, 9, 10, 11, 12]:
			return 9
		return 8
	if groups[0] == 4:
		return 7
	if groups[0] == 3 and groups[1] == 2:
		return 6
	if flush:
		return 5
	if straight:
		return 4
	if groups[0] == 3:
		return 3
	if groups[0] == 2 and groups[1] == 2:
		return 2
	if groups[0] == 2:
		for r in counts:
			if counts[r] == 2 and r >= 9:
				return 1
	return 0
