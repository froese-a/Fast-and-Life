extends SceneTree
## Test: Totalschaden mitten im Rennen. Das neue Auto übernimmt Runde und Platz, die Bots fahren
## weiter und man kommt noch ins Ziel.
##   godot --headless --fixed-fps 120 -s tests/race_explode_test.gd

var main: Node3D
var frame := 0             ## Physik-Schritte (120 pro Sekunde)
var fails := []
var old_car: Car
var bots_before := 0.0
var place := 0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _physics_process(_d: float) -> bool:
	frame += 1
	var race: Race = main.race
	match frame:
		10:
			main.save.money = 5000
			main._start_race(1)
			race.finished.connect(func(p: int, _prize: int): place = p)
		800:
			_check(race.state == Race.State.RUNNING, "Rennen läuft nicht")
			old_car = main.car
			_me().lap = 2
			bots_before = _bots()
			main.car.explode.emit()
		1400:
			var me := _me()
			_check(not is_instance_valid(old_car) and main.car.visible, "kein neues Auto")
			_check(race.state == Race.State.RUNNING and race.racers.size() == Race.BOTS + 1, "Rennen läuft nicht weiter")
			_check(me.car == main.car and race.player == main.car, "neues Auto fährt nicht im Rennen mit")
			_check(me.lap == 2, "Runde verloren: %s" % me.lap)
			_check(main.car.controls_enabled and not main.car.freeze, "neues Auto gesperrt")
			var s: Dictionary = main.track.sample(main.track.offset_of(main.car.global_position))
			_check(main.track.is_on_road(main.car.global_position) and main.car.global_basis.z.dot(s.dir) > 0.9, "Auto steht falsch")
			_check(_bots() > bots_before + 100.0, "Bots fahren nicht weiter")
			_check(race.status_text().contains("Runde 2/3"), "Anzeige falsch: " + race.status_text())
			# Letzte Meter bis ins Ziel
			me.lap = Race.LAPS
			me.gate = race.gates.count - 1
			var p: Dictionary = main.track.sample(main.track.length - 30.0)
			main.car.place_at(p.pos, p.dir)
			Input.action_press("gas", 1.0)
		2600:
			Input.action_release("gas")
			_check(place > 0, "Zieleinlauf zählt nicht")
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
			return true
	return false


func _me() -> Dictionary:
	return main.race.racers.filter(func(r): return r.bot == null)[0]


## Strecke, die alle Bots zusammen geschafft haben
func _bots() -> float:
	var sum := 0.0
	for r in main.race.racers:
		if r.bot:
			sum += r.progress
	return sum


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)
