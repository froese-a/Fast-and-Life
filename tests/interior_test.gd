extends SceneTree
## Kasino und eigenes Autohaus zu Fuß betreten, Poker spielen, wieder raus:
##   godot --headless --fixed-fps 120 -s tests/interior_test.gd

var main: Node3D
var f := 0
var fails: Array[String] = []
var money0 := 0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		print("FALSCH: ", what)


func _spot(kind: String) -> Dictionary:
	for s in main.interior.spots:
		if s.kind == kind:
			return s
	return {}


func _process(_d: float) -> bool:
	f += 1
	match f:
		5:
			main.save.money = 50000
			money0 = main.save.money
			main._enter_interior("casino")
			_check(main.interior != null, "Kasino lässt sich betreten")
			_check(main.on_foot, "Im Kasino ist man zu Fuß")
		60:
			var room: AABB = main.interior.global_room()
			_check(room.grow(0.5).has_point(main.walker.global_position), "Figur steht im Kasino")
			_check(main.walker.is_on_floor(), "Figur steht auf dem Boden")
			main.walker.global_position = main.interior.to_global(_spot("poker").pos) + Vector3.UP * 0.2
		80:
			_check(main._interior_spot.get("kind", "") == "poker", "Am Pokertisch erscheint das Banner")
			main._open_poker()
			_check(main.poker_ui != null, "Pokertisch öffnet")
		85:
			main.poker_ui._sit(0)
			_check(main.save.money == money0 - 1000, "Buy-in wird abgebucht")
		400:
			main.poker_ui._on_leave()
		410:
			_check(main.poker_ui == null, "Aufstehen schließt den Tisch")
			var chips_back: int = main.save.money - (money0 - 1000)
			_check(chips_back >= 0, "Chips kommen als Geld zurück")
			main.walker.global_position = main.interior.to_global(_spot("exit").pos) + Vector3.UP * 0.2
		430:
			_check(main._interior_spot.get("kind", "") == "exit", "Am Ausgang erscheint das Banner")
			main._exit_interior()
			_check(main.interior == null, "Kasino verlassen")
			_check(main.walker.global_position.y < 50.0, "Wieder auf der Straße")
		450:
			main.save.owned = ["pico", "ranger"]
			main._enter_interior("home")
			_check(main.interior != null, "Autohaus lässt sich betreten")
		500:
			var cars := 0
			for s in main.interior.spots:
				if s.kind == "car":
					cars += 1
			_check(cars == 2, "Beide eigenen Autos stehen im Autohaus (%d)" % cars)
			var s2: Dictionary = {}
			for s in main.interior.spots:
				if s.kind == "car" and s.id == "ranger":
					s2 = s
			main.walker.global_position = main.interior.to_global(s2.pos) + Vector3.UP * 0.2
		520:
			Input.action_press("interact")
		521:
			Input.action_release("interact")
		540:
			_check(main.interior == null, "Losfahren verlässt das Autohaus")
			_check(not main.on_foot and main.car.model_id == "ranger", "Du sitzt im gewählten Auto")
			print("FEHLER: ", "keine" if fails.is_empty() else str(fails.size()))
			quit(1 if fails.size() > 0 else 0)
	return false
