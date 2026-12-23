extends SceneTree
## Test: Tagesaufgaben (3 pro Tag, Fortschritt, Bonus), Missionen (Kurier, Taxi, Diebstahl-Auftrag),
## Belohnungen (Sonderlack, Unterboden, Gutscheine), Aufgabenliste öffnen und schließen.
var main: Node3D
var m: Missions
var frame := 0
var fails := []
var money0 := 0
var start := Vector3.ZERO
var t_pause := 0.0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _giver(id: String) -> Dictionary:
	for g in m.givers:
		if g.def.id == id:
			return g
	return {}


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			m = main.missions
			var ts := m.tasks()
			if ts.size() != 3:
				fails.append("nicht 3 Tagesaufgaben: %d" % ts.size())
			var cats := {}
			for t in ts:
				cats[Missions.template(t.id)[1]] = true
				print("Aufgabe: ", Missions.task_text(t), "  ->  ", Rewards.describe(t.reward))
			if cats.size() != ts.size():
				fails.append("Aufgaben aus derselben Kategorie")
			# Vielfalt: an 20 Tagen viele verschiedene Aufgaben
			var seen := {}
			var recent := []
			for k in 20:
				var day := Missions.new_day("2027-01-%02d" % (k + 1), recent, 123, Rewards.data(main.save))
				recent = []
				for t in day.tasks:
					seen[t.id] = true
					recent.append(t.id)
			print("verschiedene Aufgaben in 20 Tagen: ", seen.size())
			if seen.size() < 20:
				fails.append("zu wenig Abwechslung: %d" % seen.size())
			# Neuer Tag: gestern nicht dieselben
			var old: Array = ts.map(func(t): return t.id)
			m.daily().date = "2000-01-01"
			m._ensure_day()
			for t in m.tasks():
				if old.has(t.id):
					fails.append("Aufgabe vom Vortag wiederholt: " + t.id)
			# Für den Test feste Aufgaben
			m.daily().tasks = [
				{"id": "drive_km", "target": 0.001, "progress": 0.0, "done": false, "reward": {"money": 300}},
				{"id": "mission", "target": 2, "progress": 0.0, "done": false, "reward": {"money": 300}},
				{"id": "fence", "target": 1, "progress": 0.0, "done": false, "reward": {"money": 300}},
			]
			m.daily().bonus = false
			money0 = main.save.money
			Input.action_press("gas", 1.0)
		150:
			Input.action_release("gas")
			var t0: Dictionary = m.tasks()[0]
			print("gefahren: %.3f km, erledigt: %s" % [t0.progress, t0.done])
			if not t0.done:
				fails.append("Fahr-Aufgabe nicht erledigt")
			if main.save.money != money0 + 300:
				fails.append("Belohnung Tagesaufgabe fehlt: %d" % (main.save.money - money0))
			# Story-Mission 1: Kurier
			var g := _giver("s_courier")
			if g.is_empty():
				fails.append("kein Auftraggeber für die erste Mission")
			if _giver("job_courier").is_empty() or _giver("job_taxi").is_empty():
				fails.append("Kurier/Taxi-Aufträge fehlen")
			main.car.place_at(g.pos, Vector3(0, 0, 1))
		160:
			var near := m.giver_near(main.avatar.global_position)
			if near.is_empty():
				fails.append("Auftraggeber nicht in der Nähe erkannt")
			if main._zone != "mission":
				fails.append("kein Banner am Auftraggeber: " + main._zone)
			m.accept(_giver("s_courier"))
			if m.active.get("type", "") != "courier" or not main.nav.has_target:
				fails.append("Kurier-Mission startet nicht")
			if m.time_left() <= 0.0:
				fails.append("keine Zeit beim Kurier")
			print("Kurier: Zeit %.0f s, Ziel %s" % [m.time_left(), m.active.dest])
			money0 = main.save.money
			var dest: Vector3 = m.active.dest
			main.car.place_at(dest, Vector3(0, 0, 1))
		170:
			if not m.active.is_empty():
				fails.append("Kurier nicht abgeschlossen")
			if not Rewards.data(main.save).done.has("s_courier"):
				fails.append("Mission nicht als geschafft gespeichert")
			if main.save.money < money0 + 800:
				fails.append("Kurier-Belohnung fehlt")
			if _giver("s_taxi").is_empty():
				fails.append("nächste Mission erscheint nicht")
			# Taxi
			var g2 := _giver("s_taxi")
			main.car.place_at(g2.pos, Vector3(0, 0, 1))
		175:
			m.accept(_giver("s_taxi"))
			if m.active.get("type", "") != "taxi" or m._passenger == null:
				fails.append("Taxi: kein Fahrgast")
			main.car.place_at(m.active.pickup, Vector3(0, 0, 1))
		185:
			if int(m.active.get("phase", 0)) != 1:
				fails.append("Fahrgast steigt nicht ein")
			main.car.place_at(m.active.get("dest", Vector3.ZERO), Vector3(0, 0, 1))
		195:
			if not m.active.is_empty():
				fails.append("Taxi nicht abgeschlossen")
			if not Rewards.has_paint(main.save, "pearl"):
				fails.append("Sonderlack Perlweiß nicht freigeschaltet")
			if not m.tasks()[1].done:
				fails.append("Aufgabe 'Aufträge abschließen' zählt nicht")
			# Rusty Joe: seltenes Auto bestellen
			Rewards.data(main.save).done.append("s_school")
			m._refresh_givers()
			var g3 := _giver("s_order")
			if g3.is_empty():
				fails.append("Rusty Joe hat keinen Auftrag")
			else:
				main.car.place_at(g3.pos, Vector3(0, 0, 1))
		200:
			m.accept(_giver("s_order"))
			if m.active.get("type", "") != "theft":
				fails.append("Diebstahl-Auftrag startet nicht")
			var rare: Car = null
			for c in main.crime.parked:
				if CarData.get_model(c.model_id).rarity >= 2:
					rare = c
			if rare == null:
				rare = main.crime.parked[0]
				print("kein seltenes Auto geparkt, nehme ", rare.model_id)
			main.car.place_at(rare.global_position + Vector3(4, 0, 0), Vector3(0, 0, 1))
			main.crime.steal(rare, false)
		205:
			main.crime.set_wanted(0)
		210:
			var pay: int = main.crime.sell_to_fence()
			main.save.money += pay
			main.save.cars_stolen += 1
		215:
			if CarData.get_model(main.car.model_id).rarity >= 0 and m._stolen_rarity >= 2:
				if not m.active.is_empty():
					fails.append("Diebstahl-Auftrag nicht abgeschlossen")
				if not Rewards.has_glow(main.save, "blue"):
					fails.append("Unterboden Neon-Blau nicht freigeschaltet")
			if not m.tasks()[2].done:
				fails.append("Hehler-Aufgabe zählt nicht")
			if not m.daily().bonus:
				fails.append("Tagesbonus nicht vergeben")
			print("Serie: ", m.streak(), "  Bonus: ", m.daily().get("bonus_reward", {}))
			# Gutschein im Autohaus
			main.save.money = 500000
			Rewards.grant(main.save, {"coupon": {"kind": "dealer", "pct": 20}})
			var id := "vortex_classic"
			var full: int = CarData.get_model(id).price
			var cheap := Rewards.dealer_price(main.save, id)
			if cheap >= full:
				fails.append("Gutschein senkt den Preis nicht")
			main.save.garage_slots = 20
			main._on_buy(id)
			if main.save.money != 500000 - cheap:
				fails.append("Kaufpreis mit Gutschein falsch: %d" % (500000 - main.save.money))
			if Rewards.coupon_pct(main.save, "dealer") != 0:
				fails.append("Gutschein nicht verbraucht")
			# Unterbodenbeleuchtung am Auto
			Rewards.grant(main.save, {"glow": "rainbow"})
			main.save.tune(main.save.current)["glow"] = "rainbow"
			var pose: Dictionary = main.city.nearest_road_pose(main.car.global_position)
			main._spawn_car(main.save.current, pose.pos, pose.dir)
		220:
			if main.car.get_node_or_null("Unterboden") == null or main.car._glow_light == null:
				fails.append("keine Unterbodenbeleuchtung am Auto")
			main.car.controls_enabled = true
			main._open_missions()
			if main.missions_ui == null:
				fails.append("Aufgabenliste geht nicht auf")
		225:
			main._close_missions()
			if main.missions_ui != null:
				fails.append("Aufgabenliste geht nicht zu")
			# Garage zeigt Sonderlack und Unterboden
			main._open_garage()
		230:
			var txt := ""
			for n in main.garage_ui._parts.get_children():
				if n is HBoxContainer and n.get_child(0) is Label:
					txt += n.get_child(0).text + "|"
			print("Garage: ", txt)
			if not "Sonderlack" in txt or not "Unterboden" in txt:
				fails.append("Garage zeigt Belohnungen nicht")
			main._close_garage()
			# Bootsrennen: Ufer an Land, Bojen im Wasser
			var shore := m._lake_shore(1)
			if Terrain.depth(shore.x, shore.z) > 0.0:
				fails.append("Auftraggeber Bootsrennen steht im Wasser")
			var gates := m._boat_gates(1, shore)
			print("Bojen: ", gates.size())
			if gates.size() < 4:
				fails.append("zu wenig Bojen: %d" % gates.size())
			for gp in gates:
				if Terrain.depth(gp.x, gp.z) < 1.0:
					fails.append("Boje nicht im Wasser")
		232:
			# Fußgänger anfahren
			main.crime.set_wanted(0)
			m.daily().tasks = [
				{"id": "ped_hit", "target": 1, "progress": 0.0, "done": false, "reward": {"money": 300}},
				{"id": "jump_far", "target": 15, "progress": 0.0, "done": false, "reward": {"money": 300}},
				{"id": "jump_m", "target": 40, "progress": 0.0, "done": false, "reward": {"money": 300}},
			]
			var ped: Dictionary = {}
			for pp in main.pedestrians.people:
				if pp.has("pos") and (pp.node as Node3D).visible:
					ped = pp
					break
			if ped.is_empty():
				fails.append("kein Fußgänger da")
			else:
				var pos: Vector3 = ped.pos
				main.car.place_at(pos + Vector3(0, 0, -1.0), Vector3(0, 0, 1))
				main.car.global_position = Vector3(pos.x, main.car.global_position.y, pos.z)
				main.car.linear_velocity = Vector3(0, 0, 12)
				if not main.pedestrians._hit_by(main.car, pos):
					fails.append("Treffer nicht erkannt")
				main.pedestrians._knock(ped, main.car)
		236:
			if main.crime.attention <= 0.0 and main.crime.wanted < 1:
				fails.append("keine Polizeiaufmerksamkeit nach dem Anfahren")
			if not m.tasks()[0].done:
				fails.append("Aufgabe Fußgänger anfahren zählt nicht")
			# Sprungweite und Stunt-Mission
			m.active = {}
			main.crime.set_wanted(0)
			Rewards.data(main.save).done.append_array(["s_desert", "s_escape"])
			m._refresh_givers()
			var gs := _giver("s_stunt")
			if gs.is_empty():
				fails.append("Stunt-Mission fehlt")
			else:
				m.accept(gs)
				m._on_jump(12.0)
				m._on_jump(28.0)
				if not m.active.is_empty():
					fails.append("Stunt-Mission nicht geschafft")
			if not m.tasks()[1].done or not m.tasks()[2].done:
				fails.append("Sprung-Aufgaben zählen nicht")
			if int(Rewards.data(main.save).get("best_jump", 0)) != 28:
				fails.append("weitester Sprung nicht gemerkt")
			# Chaos-Mission
			var gc := _giver("s_chaos")
			if gc.is_empty():
				fails.append("Chaos-Mission fehlt")
			else:
				m.accept(gc)
				for k in 4:
					m._on_knocked(Vector3.ZERO, 50.0)
				if not m.active.is_empty() or not Rewards.has_paint(main.save, "candy"):
					fails.append("Chaos-Mission nicht geschafft")
		240:
			# Pause mit laufendem Auftrag: Frage erscheint, Zeit steht still
			main.crime.set_wanted(0)
			m.active = {}
			var gj := _giver("job_courier")
			main.car.place_at(gj.pos, Vector3(0, 0, 1))
			m.accept(gj)
			main._open_start_menu()
			if main.pause_question == null:
				fails.append("keine Frage beim Pausieren")
			t_pause = m.time_left()
		250:
			if absf(m.time_left() - t_pause) > 0.01:
				fails.append("Zeit läuft in der Pause weiter")
			main.pause_question.done.emit()
			if main.pause_question != null or main.start_menu == null:
				fails.append("Pausieren schließt nicht nur die Frage")
			main._start_normal(false)
			if m.active.is_empty():
				fails.append("Auftrag nach dem Weiterspielen weg")
		255:
			main._open_start_menu()
			m.cancel()
			main._start_normal(false)
			if not m.active.is_empty():
				fails.append("Auftrag lässt sich nicht abbrechen")
			# Ohne Mission: kein Pausenfenster, auch wenn Tagesaufgaben angefangen sind
			m.daily().tasks[1] = {"id": "drive_km", "target": 5, "progress": 1.0, "done": false, "reward": {"money": 300}}
			main._open_start_menu()
			if main.pause_question != null:
				fails.append("Pausenfenster ohne Mission")
			main._start_normal(false)
			# Tagesaufgabe abbrechen: neue kommt
			m.daily().tasks[0] = {"id": "drive_km", "target": 5, "progress": 1.0, "done": false, "reward": {"money": 300}}
			m.daily().swaps = 0
			m.cancel_task(0)
			if m.tasks()[0].id == "drive_km" or m.swaps_left() != 2:
				fails.append("Tagesaufgabe lässt sich nicht abbrechen")
		258:
			# StVO zählt nur in der Stadt, nicht auf der Rennstrecke
			if m._in_city_streets(main.track.sample(10.0).pos):
				fails.append("Rennstrecke zählt als Stadt")
			if not m._in_city_streets(main.city.node_pos(6, 4)):
				fails.append("Stadt wird nicht erkannt")
		260:
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
