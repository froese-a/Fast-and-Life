extends SceneTree
## Test für das Autohaus Sunset Motors: Einfahrt und Hof sind frei, das Auto kommt bis vor den
## Pavillon und nicht durch die Wand, die Drehscheibe dreht sich.
##   godot --headless --fixed-fps 60 -s tests/dealer_test.gd   (auch mit -- --karte=klein)

var main: Node3D
var place: Dealership
var frame := 0
var fails: Array[String] = []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func _free(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.2, 1.2, 4.8)
	q.shape = b
	q.exclude = [main.car.get_rid()]
	q.transform = place.global_transform * Transform3D(Basis(), p + Vector3.UP)
	return main.get_world_3d().direct_space_state.intersect_shape(q).is_empty()


func _physics_process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		place = main.city.get_node("Dealership")
		# Einfahrt links an der Drehscheibe vorbei, dann geradeaus auf den Pavillon zu
		main.car.place_at(place.to_global(Vector3(-6.2, 0.3, place.half - 1.0)), -place.global_basis.z)
		for p in [Vector3.ZERO, Vector3(-6.2, 0, place.half - 12.5), Vector3(6.2, 0, place.half - 12.5), Vector3(0, 0, place.half - 3.0)]:
			_check(_free(p), "Hof versperrt bei %s" % p)
		_check(not _free(Vector3(0, 0, place.half - 12.5)), "Drehscheibe ohne Kollision")
		_check(not _free(Vector3(-6, 0, -place.half + 9.0)), "Pavillon ohne Kollision")
	if frame > 30:
		Input.action_press("gas", 1.0)
	if frame == 480:
		Input.action_release("gas")
		var l: Vector3 = place.to_local(main.car.global_position)
		print("Auto auf dem Hof bei ", l, ", Front des Pavillons bei ", place._zf)
		_check(l.z < place._zf + 8.0, "Auto kommt nicht bis zum Pavillon: %s" % l)
		_check(l.z > place._zf, "Auto fährt durch die Wand: %s" % l)
		_check(absf(place.get_node("Drehscheibe").rotation.y) > 0.1, "Drehscheibe steht still")
		print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
		quit(0 if fails.is_empty() else 1)
	return false
