extends SceneTree
## Bilder der Jeeps und Pickups bei Tageslicht, schräg von vorn und von hinten.
##   xvfb-run godot --rendering-driver opengl3 -s tests/screenshots_offroad.gd -- /pfad/zum/ordner [id ...]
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
	ids = a.slice(1) if a.size() > 1 else Array(CarData.ORDER).filter(func(id): return CarData.is_offroad_style(id))
	holder = Node3D.new()
	root.add_child(holder)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.7
	holder.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.shadow_enabled = true
	holder.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.6, 0.52, 0.4)
	floor.material_override = fm
	holder.add_child(floor)
	cam = Camera3D.new()
	cam.fov = 38
	holder.add_child(cam)
	root.size = Vector2i(800, 560)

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

func _process(_d: float) -> bool:
	if i >= ids.size():
		return true
	if phase == 0:
		_spawn()
		cam.position = Vector3(3.4, 2.3, 5.4)
		cam.look_at(Vector3(0, 0.85, 0.2))
	elif phase == 3:
		root.get_texture().get_image().save_png("%s/%s_front.png" % [out, ids[i]])
		cam.position = Vector3(-3.4, 2.2, -5.4)
		cam.look_at(Vector3(0, 0.85, -0.2))
	elif phase == 5:
		root.get_texture().get_image().save_png("%s/%s_back.png" % [out, ids[i]])
		phase = -1
		i += 1
	phase += 1
	return false
