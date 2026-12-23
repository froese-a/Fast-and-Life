extends SceneTree
## Test der neuen Stadt (ohne Bildschirm):
##   godot --headless --fixed-fps 60 -s tests/city_test.gd
## Fährt über eine Brücke und über die große Rampe im Stunt-Park,
## prüft Navi-Wege und den Kleiderladen.

var main: Node3D
var f := 0
var phase := "bridge"
var t := 0.0
var max_y := -100.0
var min_y := 100.0
var start := Vector3.ZERO
var fails: Array[String] = []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _physics_process(delta: float) -> bool:
	f += 1
	if f < 10:
		return false
	var c: City = main.city
	var car: Car = main.car
	t += delta
	match phase:
		"bridge":
			if t < delta * 1.5:
				for tc in main.traffic.cars:
					tc.process_mode = Node.PROCESS_MODE_DISABLED
					tc.position.y = -50.0
				var bi := -1
				for ei in c.edges.size():
					if c.edges[ei].bridge.x >= 0.0 and c.edges[ei].kind == "street":
						bi = ei
						break
				var br: Vector2 = c.edges[bi].bridge
				var ps: Dictionary = c.pose_at(bi, br.x - City.BRIDGE_RAMP - 25.0)
				car.place_at(ps.pos + ps.right * City.LANE, ps.dir)
				start = car.global_position
				max_y = -100.0
				min_y = 100.0
			Input.action_press("gas", 0.6)
			max_y = maxf(max_y, car.global_position.y)
			min_y = minf(min_y, car.global_position.y)
			if t > 7.0:
				Input.action_release("gas")
				print("BRIDGE dist ", start.distance_to(car.global_position), " max_y ", max_y, " min_y ", min_y)
				if max_y < City.BRIDGE_H * 0.8:
					fails.append("Auto ist nicht über die Brücke gefahren")
				if min_y < -1.0:
					fails.append("Auto ist von der Brücke gefallen")
				phase = "ramp"
				t = 0.0
		"ramp":
			if t < delta * 1.5:
				# erste Rampe in der Liste ist die große im ersten Stunt-Park
				var r0: Dictionary = c.ramps[0]
				car.place_at(r0.pos - r0.dir * 18.0, r0.dir)   # Anlauf innerhalb des Parks
				max_y = -100.0
			Input.action_press("gas", 1.0)
			max_y = maxf(max_y, car.global_position.y)
			if t > 6.0:
				Input.action_release("gas")
				print("RAMP max_y ", max_y)
				if max_y < 2.5:
					fails.append("Sprung über die Rampe zu niedrig: %.1f m" % max_y)
				phase = "nav"
				t = 0.0
		"nav":
			var p: PackedVector3Array = main.nav.find_path(c.dealer_pos, main.race_zone)
			var q: PackedVector3Array = main.nav.find_path(main._building_pos("home"), Vector3(Terrain.MINE_C.x, 0, Terrain.MINE_C.y))
			print("NAV race ", p.size(), " mine ", q.size())
			if p.size() < 5 or q.size() < 5:
				fails.append("Navi findet keinen Weg")
			# Alle besonderen Orte vorhanden?
			for kind in ["home", "exchange", "casino", "garage", "police", "fence", "clothes", "paint", "dealer", "stunt"]:
				if main._building_pos(kind) == Vector3.ZERO:
					fails.append("Ort fehlt: " + kind)
			phase = "clothes"
			t = 0.0
		"clothes":
			main.save.money = 1000
			main._open_clothes()
			var ui: ClothesUI = main.clothes_ui
			ui._selected = 2
			ui._on_buy()
			print("CLOTHES money ", main.save.money, " shirt ", GameSettings.shirt, " owned ", main.save.shirts)
			if GameSettings.shirt != 2 or main.save.money != 1000 - GameSettings.SHIRT_PRICES[2]:
				fails.append("Kleiderladen: Kauf hat nicht geklappt")
			main._close_clothes()
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			return true
	return false
