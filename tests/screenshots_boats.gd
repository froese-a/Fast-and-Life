extends SceneTree
## Bilder der Boote im Spiel: Hafen, Fahrt mit Kielwasser, Zusammenstoß, Polizeiboot
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s tests/screenshots_boats.gd -- <ordner>
const TestArgs := preload("res://tests/test_args.gd")
var main: Node3D
var dir := ""
var cam: Camera3D


func _initialize() -> void:
	SaveGame.disabled = true
	dir = TestArgs.own()[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func wait(n: int) -> void:
	for k in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])


## Freie Kamera auf eine Stelle
func look(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.current = true


func boat(kind: String, at: Vector3, yaw: float, col: Color) -> Boat:
	var b: Boat = main.boats.add_boat(kind, at, col, "")
	b.rotation.y = yaw
	return b


func shove(b: Boat, v: float) -> void:
	b.speed = v
	b._vel = b.global_basis.z * v


func _run() -> void:
	await wait(5)
	main.hud._help.visible = false
	main.traffic.set_physics_process(false)
	main._exit_car()
	main.walker.global_position = Vector3(440, 0.6, -262)
	cam = Camera3D.new()
	cam.fov = 55
	root.add_child(cam)
	await wait(10)
	main.hud.visible = false
	look(Vector3(484, 6, -276), Vector3(455, 0, -284))
	await wait(4)
	await shot("hafen")
	# Fahrt im Sportboot aus Spielersicht
	var lake := Vector3(560, -0.6, -215)
	main.hud.visible = true
	var s := boat("speed", lake + Vector3(-45, 0, 0), PI / 2, Color(0.05, 0.2, 0.55))
	main.walker.global_position = s.global_position + Vector3(0, 0.5, 2)
	main._enter_boat(s)
	main.cam.current = true
	main.cam.snap_behind()
	shove(s, 15.0)
	Input.action_press("gas")
	await wait(50)
	await shot("fahrt")
	Input.action_press("steer_left")
	await wait(22)
	main.hud.visible = false
	look(s.global_position + Vector3(5, 5, -13), s.global_position + Vector3(0, 0, 1))
	await wait(1)
	await shot("kurve")
	Input.action_release("steer_left")
	Input.action_release("gas")
	# Zusammenstoß von der Seite
	var o := boat("rental", lake, 0.3, Color(0.8, 0.15, 0.12))
	s.global_position = lake + Vector3(-13, 0, -0.5)
	s.rotation.y = PI / 2
	s._yaw_rate = 0.0
	shove(s, 15.0)
	look(lake + Vector3(4, 5.5, 12), lake + Vector3(-1, 0.3, 0))
	await wait(24)
	await shot("zusammenstoss")
	await wait(25)
	await shot("zusammenstoss_danach")
	main.boats.remove(o)
	# Polizeiboot mit Besatzung
	main._exit_boat(true)
	var p := boat("police", lake + Vector3(0, 0, 25), 0.9, Color.WHITE)
	shove(p, 9.0)
	p.siren_on = true
	await wait(12)
	look(p.global_position + Vector3(8.5, 3.6, 5.5), p.global_position + Vector3(0, 0.7, 0))
	await wait(1)
	await shot("polizei")
	quit()
