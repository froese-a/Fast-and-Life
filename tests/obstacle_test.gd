extends SceneTree
## Test: Palmen sind fest, Ampeln fallen beim Anfahren um, keine "Rums"-Meldung
var main: Node3D
var frame := 0
var fails := []
var palm: Vector3
var light: Dictionary
var dir: Vector3


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _drive(target: Vector3, d: Vector3, speed: float) -> void:
	main.car.place_at(target - d * 14.0, d)
	main.car.linear_velocity = d * speed


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			palm = main.city.palm_spots[0]
			_drive(palm, Vector3(1, 0, 0), 16.0)
		100:
			var past: float = (main.car.global_position - palm).dot(Vector3(1, 0, 0))
			print("Palme: Auto steht %.1f m vor/hinter dem Stamm" % past)
			if past > 0.0:
				fails.append("durch die Palme gefahren")
			light = main.city._lights[0]
			var body: RigidBody3D = light.body
			dir = body.global_transform.basis.z
			dir.y = 0.0
			dir = dir.normalized()
			main.car.damage = 0.0
			_drive(body.global_position, dir, 14.0)
		220:
			var body: RigidBody3D = light.body
			var tilt: float = body.global_transform.basis.y.dot(Vector3.UP)
			var past: float = (main.car.global_position - (light.home as Transform3D).origin).dot(dir)
			print("Ampel: umgefallen=%s Neigung=%.2f Auto hinter der Ampel=%.1f m Schaden=%.1f" % [light.down, tilt, past, main.car.damage])
			if not light.down or tilt > 0.6:
				fails.append("Ampel nicht umgefallen")
			if past < 0.0:
				fails.append("Auto prallt an der Ampel ab")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
