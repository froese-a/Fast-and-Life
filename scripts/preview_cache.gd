class_name PreviewCache
extends Node
## Macht einmalig ein Vorschaubild (kein laufendes 3D) von einem Modell.
## Jedes Modell wird nur ein einziges Mal gerendert, danach ist es ein festes Bild.

var _cache := {}


## tire: Reifengröße (Monstertruck: große Räder unter hochgesetzter Karosserie)
## race: Rennstreifen und Startnummer
## paint: Lackfarbe (Alpha 0 = Farbe aus dem Modell). pickup: Werte aus CarData, um das Modell zum Pickup zu machen
func get_preview(path: String, dist := 3.0, paint := Color(0, 0, 0, 0), pickup := {}, tire := 1.0, race := false) -> Texture2D:
	if path == "":
		return null
	var key := "%s@%s@%s@%s@%s@%s" % [path, dist, paint.to_html(), str(pickup), tire, race]
	if _cache.has(key):
		return _cache[key]
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 200)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var model: Node3D = load(path).instantiate()
	vp.add_child(model)
	if not pickup.is_empty() and CarModel.is_real(model):
		CarModel.make_pickup(model, path, pickup.belt, pickup.cut, float(pickup.get("depth", 0.35)))
	if tire > 1.0:
		for w in model.get_children():
			if w is Node3D and String(w.name).begins_with("wheel"):
				w.scale *= tire
				w.position += Vector3(signf(w.position.x) * 0.25, -0.5, 0)
	if paint.a > 0.0 and CarModel.is_real(model):
		CarModel.real_paint(model, paint, race)
	var box := CarModel.aabb(model)
	var c := box.get_center()
	var r := box.size.length() * 0.5
	var cam := Camera3D.new()
	cam.fov = 40.0
	var dir := Vector3(0.9, 0.55, 1.2).normalized()
	cam.position = c + dir * r * dist
	vp.add_child(cam)
	cam.look_at(c, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
	sun.light_color = Color(1, 0.88, 0.75)
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.7)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var tex := vp.get_texture()
	_cache[key] = tex
	return tex
