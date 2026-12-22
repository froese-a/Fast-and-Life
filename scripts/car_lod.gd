class_name CarLod
extends MeshInstance3D
## Einfaches Ersatzmodell für Autos in der Ferne (ein Zeichenaufruf statt etwa 30).
## Die Modelle erzeugt tools/bake_simple_cars.gd.

const DIR := "res://assets/models/cars/simple"
const SHADER := preload("res://scripts/car_simple.gdshader")

var _hidden: Array[Node3D] = []


static func path(mesh_id: String) -> String:
	return "%s/%s.res" % [DIR, mesh_id.get_file()]


## Ab welcher Entfernung reicht das einfache Modell? low/mobile/normal in Metern
static func distance(low: float, mobile: float, normal: float) -> float:
	return low if Gfx.low else (mobile if Gfx.is_mobile() else normal)


## model: das echte Modell unter dem Auto, gibt Lage und Größe vor
static func create(car: Node3D, model: Node3D, mesh_id: String, paint: Color) -> CarLod:
	var l := CarLod.new()
	l.mesh = load(path(mesh_id))
	l.transform = model.transform
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("paint", paint)
	l.material_override = m
	l.visible = false
	car.add_child(l)
	return l


## Teil, das neu dazukam, während das einfache Modell zu sehen ist
func hide_also(n: Node3D) -> void:
	n.visible = false
	_hidden.append(n)


## true: nur das einfache Modell zeigen. false: alles wieder wie vorher.
func use_simple(on: bool) -> void:
	if on == visible:
		return
	visible = on
	if on:
		for c in get_parent().get_children():
			if c is Node3D and c != self and c.visible and not c is CollisionShape3D:
				c.visible = false
				_hidden.append(c)
	else:
		for c in _hidden:
			if is_instance_valid(c):
				c.visible = true
		_hidden.clear()
