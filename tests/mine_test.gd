extends SceneTree
## Tagebau: Man kann bis ganz nach unten fahren, ohne auf die Straße gesetzt zu werden.
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			var c := Terrain.PIT_C
			var y := Terrain.height(c.x, c.y)
			print("Boden in der Grube: %.1f m" % y)
			main.car.place_at(Vector3(c.x, y + 0.5, c.y), Vector3(0, 0, 1))
		200:
			var p: Vector3 = main.car.global_position
			print("Auto nach 3 s: y=%.1f, Abstand zur Grubenmitte %.1f m" % [p.y, Vector2(p.x, p.z).distance_to(Terrain.PIT_C)])
			if Vector2(p.x, p.z).distance_to(Terrain.PIT_C) > 20.0 or p.y > -30.0:
				fails.append("Auto wird vom Grubenboden weggesetzt")
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	return false
