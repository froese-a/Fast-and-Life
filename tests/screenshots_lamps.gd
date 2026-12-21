extends SceneTree
## Bilder aller Autohaus-Modelle mit Warnblinker und Licht an (Scheinwerfer/Blinker prüfen).
##   xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_lamps.gd -- /pfad/zum/ordner [id ...]
var out := "/tmp"
var ids: Array = []
var i := 0
var phase := 0
var cam: Camera3D
var car: Car
var holder: Node3D

func _initialize() -> void:
	SaveGame.disabled = true
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	ids = a.slice(1) if a.size() > 1 else Array(CarData.ORDER)
	holder = Node3D.new()
	root.add_child(holder)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.27, 0.3)
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment.ambient_light_energy = 0.8
	holder.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	holder.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor.mesh = pm
	holder.add_child(floor)
	cam = Camera3D.new()
	cam.fov = 40
	holder.add_child(cam)
	root.size = Vector2i(800, 450)

func _spawn() -> void:
	if car:
		car.free()
	car = Car.new()
	car.model_id = ids[i]
	car.is_player = false
	car.high_detail = true
	car.freeze = true
	holder.add_child(car)
	car.position.y = car.show_lift()
	car.blinker = 2
	car.set_lights(true)

func _process(_d: float) -> bool:
	if i >= ids.size():
		return true
	if phase == 0:
		_spawn()
		cam.position = Vector3(3.2, 1.6, 5.5)
		cam.look_at(Vector3(0, 0.6, 0.5))
	elif phase == 3:
		car._blink_time = 0.1
	elif phase == 4:
		root.get_texture().get_image().save_png("%s/%s_front.png" % [out, ids[i]])
		cam.position = Vector3(-3.2, 1.6, -5.5)
		cam.look_at(Vector3(0, 0.6, -0.5))
	elif phase == 6:
		car._blink_time = 0.1
	elif phase == 7:
		root.get_texture().get_image().save_png("%s/%s_back.png" % [out, ids[i]])
		phase = -1
		i += 1
	phase += 1
	return false
