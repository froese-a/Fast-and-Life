extends SceneTree
## Zu Fuß: Kamera drehen, dann loslaufen. Die Figur dreht sich in Kamerarichtung,
## die Kamera springt dabei nicht.
var main: Node3D
var frame := 0
var fails := []
var cam_dir := Vector3.ZERO
var start := Vector3.ZERO


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _view(c: Camera3D) -> Vector3:
	var v := -c.global_basis.z
	v.y = 0.0
	return v.normalized()


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		10:
			main.hud._help.visible = false
			main._exit_car()
		40:
			# Kamera um 110° gedreht (wie nach dem Wischen)
			main.cam.look_yaw = deg_to_rad(110.0)
			main.cam._since_drag = 0.3
		70:
			cam_dir = main.cam._dir.rotated(Vector3.UP, main.cam.look_yaw)
			Input.action_press("gas", 1.0)
		90:
			start = main.walker.global_position
		72:
			var now: Vector3 = main.cam._dir.rotated(Vector3.UP, main.cam.look_yaw)
			var jump := rad_to_deg(cam_dir.angle_to(now))
			print("Kamerasprung beim Loslaufen: %.1f°" % jump)
			if jump > 8.0:
				fails.append("Kamera springt beim Loslaufen (%.1f°)" % jump)
		130:
			Input.action_release("gas")
			var fwd: Vector3 = main.walker.global_basis.z
			fwd.y = 0.0
			var off := rad_to_deg(fwd.normalized().angle_to(cam_dir))
			var moved: Vector3 = main.walker.global_position - start
			moved.y = 0.0
			var off_move := rad_to_deg(moved.normalized().angle_to(cam_dir))
			print("Figur zu Kamera: %.1f°, Laufrichtung zu Kamera: %.1f°, Kamera-Drehung übrig: %.1f°" % [off, off_move, rad_to_deg(main.cam.look_yaw)])
			if off > 10.0:
				fails.append("Figur dreht sich nicht in Kamerarichtung (%.1f°)" % off)
			if off_move > 25.0:
				fails.append("Figur läuft nicht in Kamerarichtung (%.1f°)" % off_move)
		140:
			print("FEHLER: ", "keine" if fails.is_empty() else ", ".join(fails))
			quit(1 if fails.size() > 0 else 0)
	return false
