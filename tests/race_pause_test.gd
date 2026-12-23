extends SceneTree
## Test: Aufstellung in Fahrtrichtung (auch wenn man verkehrt herum ankommt),
## Pause, Weiterfahren und Abbrechen im Rennen.
##   godot --headless --fixed-fps 60 -s tests/race_pause_test.gd
## Mit Fenster und Ordner dahinter ("-- /pfad") entstehen dabei auch Bilder.

var main: Node3D
var frame := 0
var fails := []
var shots := ""
var frozen_t := 0.0
var frozen_pos := Vector3.ZERO


func _initialize() -> void:
	var args := preload("res://tests/test_args.gd").own()
	if args.size() > 0:
		shots = args[0]
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	var race: Race = main.race
	match frame:
		5:
			main.hud._help.visible = false
			main.save.money = 5000
			# Verkehrt herum in die Lichtsäule fahren
			main.car.place_at(main.race_zone, -main.track.sample(main.track.length - 60.0).dir)
			main.cam.snap()
			main.cam.look_yaw = 1.0
		30:
			main._open_race()
			main.race_ui.select(2)
			# Echter Tastendruck statt Signal: Eingaben kommen zwischen zwei Bildern an, und genau
			# dann hat die Physik das Umstellen des Autos früher wieder überschrieben
			_key(KEY_ENTER)
		33:
			_check_grid()
			_shot("aufstellung")
		60:
			main.hud.pause_pressed.emit()          # Pause im Countdown
			_check(main.race_pause != null and paused, "Pause im Countdown geht nicht auf")
			frozen_t = race._t
		80:
			_check(race._t == frozen_t, "Countdown läuft in der Pause weiter")
			main.race_pause._resume.pressed.emit()
			_check(not paused and race.state == Race.State.COUNTDOWN and not main.car.controls_enabled, "Nach der Pause stimmt der Countdown nicht")
		240:
			Input.action_press("gas", 1.0)
		340:
			_check(race.state == Race.State.RUNNING and main.car.speed_kmh > 5.0, "Rennen läuft nach der Pause nicht")
			_key(KEY_ESCAPE)
		343:
			_check(main.race_pause != null and paused, "Esc pausiert das Rennen nicht")
			_check(not main.hud._help.visible, "Esc öffnet im Rennen die Hilfe")
			frozen_pos = main.car.global_position
			_shot("pause")
		360:
			_check(main.car.global_position == frozen_pos, "Auto fährt in der Pause weiter")
			_key(KEY_ESCAPE)
		363:
			_check(main.race_pause == null and not paused and race.is_active() and main.hud.visible, "Esc setzt das Rennen nicht fort")
		370:
			_check(main.car.global_position != frozen_pos, "Auto steht nach der Pause")
			Input.action_release("gas")
			main.hud.pause_pressed.emit()
			main.race_pause._abort.pressed.emit()
			_check(not race.is_active() and not paused and race.racers.is_empty(), "Abbrechen beendet das Rennen nicht")
			_check(main.car.controls_enabled and main.hud.visible and main.race_pause == null, "Nach dem Abbrechen kann man nicht fahren")
			_check(main.save.money == 5000 - Race.level(2).fee, "Geld nach dem Abbrechen falsch")
		380:
			# Im Ziel: Pause schließt das Rennen und öffnet das normale Menü
			main._start_race(1)
			race.state = Race.State.DONE
			main.hud.pause_pressed.emit()
			_check(not race.is_active() and main.start_menu != null, "Pause nach dem Ziel öffnet das Menü nicht")
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
			return true
	return false


func _check_grid() -> void:
	var race: Race = main.race
	var offs := []
	for r in race.racers:
		var car: Car = r.car
		var s: Dictionary = main.track.sample(main.track.offset_of(car.global_position))
		_check(car.global_basis.z.dot(s.dir) > 0.98, "%s steht nicht in Fahrtrichtung" % r.name)
		_check(main.track.is_on_road(car.global_position), "%s steht neben der Strecke" % r.name)
		offs.append(main.track.offset_of(car.global_position))
	for i in range(1, offs.size()):
		_check(offs[i - 1] - offs[i] > 7.0, "Startplätze zu eng")
	var fwd: Vector3 = main.car.global_basis.z
	_check((-main.cam.global_basis.z).dot(fwd) > 0.9, "Kamera schaut nicht in Fahrtrichtung")
	_check((main.car.global_position - main.cam.global_position).dot(fwd) > 3.0, "Kamera steht nicht hinter dem Auto")


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _key(k: int) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = p
		Input.parse_input_event(e)


func _shot(name: String) -> void:
	if shots != "":
		root.get_texture().get_image().save_png(shots.path_join(name + ".png"))
