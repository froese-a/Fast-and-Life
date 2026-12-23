extends SceneTree
## Profilbilder aus den Modellen des Spiels rendern: web/avatare/*.jpg
## Das Bild "fahrer" ist auch das Standardbild im Spiel (assets/ui/fahrer.jpg).
## Aufruf (braucht ein Bild, also nicht --headless): godot -s tools/bake_avatars.gd

const PEOPLE := {"fahrerin": [2, "e0457b", "ffb347"], "fahrer": [0, "2d7dd2", "7b4bd6"], "pilot": [1, "3aa76d", "1f8a8a"], "biker": [0, "22222a", "e2553d"]}
const CARS := {"coupe": ["halcyon_phantom", "5a2fb0"], "limousine": ["crest_classic", "d98a29"], "jeep": ["mesa_canyon", "2b8c74"], "superbike": ["b_blade", "b8325f"]}

var _shots := []
var _wait := 0


func _initialize() -> void:
	SaveGame.disabled = true
	for id in PEOPLE:
		var p: Array = PEOPLE[id]
		var m := PersonModel.build(Color(p[1]), Color(0.15, 0.15, 0.2), Color(), p[0])
		_stage(id, m, Color(p[2]), true)
	for id in CARS:
		var car := Car.new()
		car.model_id = CARS[id][0]
		car.is_player = false
		car.high_detail = true
		car.freeze = true
		_stage(id, car, Color(CARS[id][1]), false)


func _stage(id: String, m: Node3D, back: Color, person: bool) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(m)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	if person:
		cam.fov = 17.0
		cam.look_at_from_position(Vector3(0.45, 1.72, 1.75), Vector3(0, 1.64, 0))
	else:
		var box := CarModel.aabb(m)
		var c := box.get_center()
		cam.look_at_from_position(c + Vector3(0.8, 0.35, 1.0).normalized() * box.size.length() * (1.9 if id == "superbike" else 3.3), c)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(35), 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = back
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.9)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	_shots.append([id, vp])


func _process(_d: float) -> bool:
	_wait += 1
	if _wait < 20:
		return false
	for s in _shots:
		var img: Image = s[1].get_texture().get_image()
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		img.save_jpg("res://web/avatare/%s.jpg" % s[0], 0.88)
	DirAccess.copy_absolute("res://web/avatare/fahrer.jpg", "res://assets/ui/fahrer.jpg")
	return true
