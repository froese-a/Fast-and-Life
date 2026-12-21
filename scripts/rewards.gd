class_name Rewards
extends RefCounted
## Belohnungen aus Missionen und Tagesaufgaben: Sonderlacke, Unterbodenbeleuchtung
## und Rabatt-Gutscheine (Autohaus, Turbo Garage). Alles liegt in save.quests.

## Sonderlacke: ID, Name, Farbe. Gibt es nur als Belohnung, danach in der Turbo Garage.
const PAINTS := [
	["pearl", "Perlweiß", Color(0.96, 0.94, 0.9)],
	["gold", "Chrom-Gold", Color(0.95, 0.72, 0.18)],
	["lime", "Neon-Grün", Color(0.45, 1.0, 0.1)],
	["candy", "Candy-Rot", Color(0.75, 0.0, 0.12)],
	["ice", "Eisblau", Color(0.55, 0.85, 1.0)],
	["matte", "Mattschwarz", Color(0.03, 0.03, 0.035)],
	["sunset", "Sunset-Orange", Color(1.0, 0.42, 0.18)],
	["violet", "Nachtviolett", Color(0.32, 0.08, 0.55)],
	["mint", "Mint", Color(0.55, 0.95, 0.75)],
	["copper", "Kupfer", Color(0.72, 0.38, 0.2)],
]
## Unterbodenbeleuchtung: ID, Name, Farbe ("rainbow" wechselt die Farbe)
const GLOWS := [
	["blue", "Neon-Blau", Color(0.15, 0.5, 1.0)],
	["green", "Neon-Grün", Color(0.2, 1.0, 0.35)],
	["pink", "Pink", Color(1.0, 0.2, 0.75)],
	["red", "Rot", Color(1.0, 0.12, 0.1)],
	["white", "Weiß", Color(0.95, 0.95, 1.0)],
	["purple", "Lila", Color(0.6, 0.2, 1.0)],
	["yellow", "Gelb", Color(1.0, 0.85, 0.1)],
	["rainbow", "Regenbogen", Color(1, 1, 1)],
]
const GLOW_PRICE := 0       ## Unterbodenbeleuchtung einbauen kostet nichts, wenn freigeschaltet


static func data(save: SaveGame) -> Dictionary:
	var q := save.quests
	for k in ["paints", "glows", "coupons", "done"]:
		if not q.has(k):
			q[k] = []
	return q


static func paint(id: String) -> Array:
	for p in PAINTS:
		if p[0] == id:
			return p
	return []


static func glow(id: String) -> Array:
	for g in GLOWS:
		if g[0] == id:
			return g
	return []


## Farbe der Unterbodenbeleuchtung (Regenbogen: wechselt mit der Zeit)
static func glow_color(id: String, t := 0.0) -> Color:
	if id == "rainbow":
		return Color.from_hsv(fmod(t * 0.15, 1.0), 0.9, 1.0)
	var g := glow(id)
	return g[2] if not g.is_empty() else Color(0, 0, 0, 0)


static func has_paint(save: SaveGame, id: String) -> bool:
	return data(save).paints.has(id)


static func has_glow(save: SaveGame, id: String) -> bool:
	return data(save).glows.has(id)


## Belohnung vergeben. r: {"money": int, "paint": id, "glow": id, "coupon": {"kind", "pct"}}
static func grant(save: SaveGame, r: Dictionary) -> void:
	var q := data(save)
	save.money += int(r.get("money", 0))
	if r.has("paint") and not q.paints.has(r.paint):
		q.paints.append(r.paint)
	if r.has("glow") and not q.glows.has(r.glow):
		q.glows.append(r.glow)
	if r.has("coupon"):
		q.coupons.append(r.coupon.duplicate())


## Kurzer Text zu einer Belohnung (für die Aufgabenliste)
static func describe(r: Dictionary) -> String:
	var parts := []
	if int(r.get("money", 0)) > 0:
		parts.append(SaveGame.fmt_money(int(r.money)))
	if r.has("paint"):
		parts.append("Lack " + str(paint(r.paint)[1]))
	if r.has("glow"):
		parts.append("Unterboden " + str(glow(r.glow)[1]))
	if r.has("coupon"):
		parts.append("-%d %% %s" % [int(r.coupon.pct), "Autohaus" if r.coupon.kind == "dealer" else "Garage"])
	return "  +  ".join(parts)


## Bester Gutschein einer Art (Prozent), 0 = keiner
static func coupon_pct(save: SaveGame, kind: String) -> int:
	var best := 0
	for c in data(save).coupons:
		if c.kind == kind:
			best = maxi(best, int(c.pct))
	return best


static func discounted(price: int, pct: int) -> int:
	if pct <= 0:
		return price
	return int(round(price * (100 - pct) / 100.0 / 50.0) * 50)


## Gutschein einlösen (den besten dieser Art)
static func use_coupon(save: SaveGame, kind: String) -> void:
	var q := data(save)
	var best := -1
	for i in q.coupons.size():
		var c: Dictionary = q.coupons[i]
		if c.kind == kind and (best < 0 or int(c.pct) > int(q.coupons[best].pct)):
			best = i
	if best >= 0:
		q.coupons.remove_at(best)


## Preis im Autohaus mit Gutschein
static func dealer_price(save: SaveGame, id: String) -> int:
	return discounted(int(CarData.get_model(id).price), coupon_pct(save, "dealer"))


## Preis in der Turbo Garage mit Gutschein
static func garage_price(save: SaveGame, price: int) -> int:
	return discounted(price, coupon_pct(save, "garage"))
