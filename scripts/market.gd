class_name Market
extends Node
## Börse "Vegas Exchange": erfundene Firmen, Kurse bewegen sich zufällig
## und reagieren auf Nachrichten und auf das, was du im Spiel machst.
## Dazu ein Sparkonto mit Zinseszins.

signal news(text: String, col: Color)
signal ticked
signal traded(kind: String, amount: int, profit: int)   ## "buy" oder "sell" (für Tagesaufgaben)

const TICK := 8.0              ## Sekunden pro Kursbewegung
const HISTORY := 90            ## so viele Kurse merken wir uns
const FEE := 10                ## Ordergebühr pro Kauf/Verkauf
const INTEREST := 0.0025       ## Zins pro Minute auf dem Sparkonto (0,25 %)
const DIVIDEND_EVERY := 40     ## Kursbewegungen bis zur Dividende

## sym, Name, Branche, Startkurs, Trend pro Tick, Schwankung, Dividende (Anteil vom Kurs)
const STOCKS := [
	["VRTX", "Vortex Motors", "Sportwagen", 120.0, 0.0012, 0.025, 0.01],
	["OASR", "Oasis Resorts", "Hotels und Casinos", 80.0, 0.0008, 0.02, 0.02],
	["DUNE", "Dune Oil", "Öl und Tankstellen", 60.0, 0.0002, 0.03, 0.03],
	["VOLT", "Voltline", "Elektroautos", 45.0, 0.0025, 0.055, 0.0],
	["IRON", "Ironclad Insurance", "Versicherungen", 95.0, 0.0006, 0.012, 0.025],
	["SAFE", "SafeLock", "Alarmanlagen", 30.0, 0.0010, 0.035, 0.0],
]
const INDEX := "VG6"           ## Indexfonds: alle sechs Firmen auf einmal

const TIPS := [
	"Wusstest du? Ein Indexfonds kauft viele Firmen auf einmal. Fällt eine, fängt der Rest das oft auf. Das nennt man Streuung.",
	"Wusstest du? Zinseszins: Du bekommst auch Zinsen auf deine alten Zinsen. Je länger, desto stärker wächst das Geld.",
	"Wusstest du? Eine Dividende ist ein Teil vom Gewinn, den eine Firma an ihre Aktionäre auszahlt.",
	"Wusstest du? Jede Order kostet hier 10 $ Gebühr. Wer ständig kauft und verkauft, zahlt viel Gebühren.",
	"Wusstest du? Aktien mit großen Schwankungen können schnell steigen, aber genauso schnell fallen. Das ist das Risiko.",
	"Wusstest du? Niemand weiß sicher, wie ein Kurs morgen steht. Investiere nur Geld, das du gerade nicht brauchst.",
	"Wusstest du? Der Unterschied zwischen Kaufpreis und aktuellem Kurs ist dein Gewinn oder Verlust, solange du nicht verkaufst.",
]

const NEWS := [
	["VRTX", 0.10, "Vortex Motors stellt neuen Supersportwagen vor!"],
	["VRTX", -0.08, "Rückruf bei Vortex Motors: Bremsen fehlerhaft."],
	["OASR", 0.09, "Rekord-Wochenende: Las Vegas Hotels ausgebucht."],
	["OASR", -0.07, "Weniger Touristen: Oasis Resorts senkt Prognose."],
	["DUNE", 0.12, "Ölpreis steigt: Dune Oil verdient mehr."],
	["DUNE", -0.10, "Neue Ölquelle versiegt: Dune Oil enttäuscht."],
	["VOLT", 0.18, "Voltline: Neuer Akku mit doppelter Reichweite!"],
	["VOLT", -0.15, "Voltline verfehlt Produktionsziel deutlich."],
	["IRON", 0.05, "Ironclad Insurance erhöht die Dividende."],
	["IRON", -0.05, "Unwetter in der Wüste: Ironclad muss viel zahlen."],
	["SAFE", 0.10, "SafeLock gewinnt Großauftrag der Stadt."],
	["SAFE", -0.08, "Hacker knacken SafeLock-Alarmanlagen."],
]

var save: SaveGame
var _t := 0.0
var _interest_t := 0.0
var _ticks := 0
var last_news := ""
var tip_index := 0


func _ready() -> void:
	tip_index = randi() % TIPS.size()
	for s in STOCKS:
		var h: Array = save.stock_prices.get(s[0], [])
		if h.is_empty():
			# Ein bisschen Vorgeschichte, damit das Diagramm nicht leer ist
			var p: float = s[3]
			for i in 40:
				p = _step(p, s)
				h.append(p)
		save.stock_prices[s[0]] = h
	_update_index()


static func info(sym: String) -> Array:
	for s in STOCKS:
		if s[0] == sym:
			return s
	return [INDEX, "Vegas Six Index", "Indexfonds: alle sechs Firmen", 100.0, 0.0, 0.0, 0.0]


static func symbols() -> Array:
	var out := [INDEX]
	for s in STOCKS:
		out.append(s[0])
	return out


func price(sym: String) -> float:
	var h: Array = save.stock_prices.get(sym, [])
	return h[-1] if not h.is_empty() else 0.0


func history(sym: String) -> Array:
	return save.stock_prices.get(sym, [])


## Veränderung in Prozent über die letzten n Kurse
func change(sym: String, n := 20) -> float:
	var h := history(sym)
	if h.size() < 2:
		return 0.0
	var old: float = h[maxi(0, h.size() - 1 - n)]
	return (h[-1] / old - 1.0) * 100.0


func owned(sym: String) -> int:
	return int(save.shares.get(sym, [0, 0])[0])


func cost(sym: String) -> int:
	return int(save.shares.get(sym, [0, 0])[1])


func portfolio_value() -> int:
	var v := 0.0
	for sym in symbols():
		v += owned(sym) * price(sym)
	return int(v)


func buy(sym: String, n: int) -> bool:
	var total := int(ceil(price(sym) * n)) + FEE
	if n <= 0 or save.money < total:
		return false
	save.money -= total
	save.shares[sym] = [owned(sym) + n, cost(sym) + total - FEE]
	save.save_game()
	traded.emit("buy", total, 0)
	return true


func sell(sym: String, n: int) -> bool:
	n = mini(n, owned(sym))
	if n <= 0:
		return false
	var have := owned(sym)
	var gain := int(floor(price(sym) * n)) - FEE
	var basis := int(cost(sym) * float(n) / have)
	save.money += gain
	var rest := have - n
	save.shares[sym] = [rest, int(cost(sym) * float(rest) / have)]
	if rest == 0:
		save.shares.erase(sym)
	save.save_game()
	traded.emit("sell", gain, gain - basis)
	return true


func max_buy(sym: String) -> int:
	var p := price(sym)
	if p <= 0.0:
		return 0
	return maxi(0, int(floor((save.money - FEE) / p)))


func deposit(amount: int) -> void:
	amount = mini(amount, save.money)
	if amount <= 0:
		return
	save.money -= amount
	save.savings += amount
	save.save_game()


func withdraw(amount: int) -> void:
	amount = mini(amount, int(save.savings))
	if amount <= 0:
		return
	save.savings -= amount
	save.money += amount
	save.save_game()


func next_tip() -> String:
	tip_index = (tip_index + 1) % TIPS.size()
	return TIPS[tip_index]


## Ereignisse aus dem Spiel bewegen die Kurse
func game_event(kind: String) -> void:
	match kind:
		"car_stolen":
			_jump("SAFE", 0.04, "Autodiebstahl in Vegas: Alarmanlagen gefragt. SafeLock steigt.")
			_jump("IRON", -0.02, "")
		"race_won":
			_jump("VRTX", 0.03, "Sieg auf der Rennstrecke: Vortex Motors im Gespräch.")
		"car_bought":
			_jump("VRTX", 0.01, "")


func _process(delta: float) -> void:
	if save == null:
		return
	_t += delta
	_interest_t += delta
	if _interest_t >= 60.0:
		_interest_t -= 60.0
		if save.savings > 0.0:
			save.savings *= 1.0 + INTEREST
	if _t >= TICK:
		_t -= TICK
		tick()


func tick() -> void:
	_ticks += 1
	for s in STOCKS:
		var h: Array = save.stock_prices[s[0]]
		h.append(_step(h[-1], s))
		while h.size() > HISTORY:
			h.pop_front()
	# Manchmal gibt es Nachrichten
	if randf() < 0.12:
		var n: Array = NEWS[randi() % NEWS.size()]
		_jump(n[0], n[1], n[2])
	# Dividende
	if _ticks % DIVIDEND_EVERY == 0:
		var paid := 0
		for s in STOCKS:
			if s[6] > 0.0 and owned(s[0]) > 0:
				paid += int(owned(s[0]) * price(s[0]) * s[6])
		if paid > 0:
			save.money += paid
			news.emit("Dividende ausgezahlt: +%s" % SaveGame.fmt_money(paid), Color(0.5, 1, 0.55))
	_update_index()
	save.save_game()
	ticked.emit()


func _step(p: float, s: Array) -> float:
	var g := randfn(0.0, 1.0)
	# Leicht zum Startwert zurückziehen, damit nichts ins Unendliche läuft.
	# Der Trend sorgt dafür, dass gute Firmen langfristig etwas höher stehen.
	var pull := -0.01 * log(p / s[3])
	return maxf(1.0, p * exp(s[4] + pull + s[5] * g))


func _jump(sym: String, pct: float, text: String) -> void:
	var h: Array = save.stock_prices.get(sym, [])
	if h.is_empty():
		return
	h[-1] = maxf(1.0, h[-1] * (1.0 + pct))
	_update_index()
	if text != "":
		last_news = text
		news.emit(text, Color(0.5, 1, 0.55) if pct > 0 else Color(1, 0.5, 0.4))


func _update_index() -> void:
	# Index = Durchschnitt der Kursentwicklung aller Firmen, Start bei 100
	var n := 0
	for s in STOCKS:
		n = maxi(n, history(s[0]).size())
	var idx := []
	for i in n:
		var sum := 0.0
		for s in STOCKS:
			var h := history(s[0])
			var j := clampi(i - (n - h.size()), 0, h.size() - 1)
			sum += h[j] / s[3]
		idx.append(100.0 * sum / STOCKS.size())
	save.stock_prices[INDEX] = idx
