class_name Underglow
extends Node3D
## Unterbodenbeleuchtung: ein Schein auf dem Boden, der sich an Straße, Bordstein, Rampe und (beim
## Schwebe-Bike) Wasser anschmiegt, und ein Licht, das Fahrzeug und Umgebung von unten anstrahlt.
## Hängt am Auto. Im Sprung bleibt der Schein am Boden und wird schwächer.

const SHADER := preload("res://scripts/underglow.gdshader")
const NX := 3                 ## Raster der Bodenhöhen, wie im Shader
const NZ := 5
const UP := 0.5               ## so weit über und unter dem Fahrzeug wird Boden gesucht (m)
const DOWN := 2.6
const FADE_OUT := 40.0        ## ab da (m) wird der Boden nicht mehr abgetastet

var light: OmniLight3D
var _mat: ShaderMaterial
var _car: Car
var _rest := 0.0
var _size := Vector2.ZERO
var _heights := PackedFloat32Array()
var _query := PhysicsRayQueryParameters3D.new()


## half: halbe Breite und Länge des Fahrzeugs, rest: Höhe des Bodens im Stand (Fahrzeug-Koordinaten)
static func create(car: Car, half: Vector2, rest: float) -> Underglow:
	var u := Underglow.new()
	u.name = "Unterboden"
	u._car = car
	u._rest = rest
	var bike := car.is_bike
	var reach := 0.8 if car.is_hover else (0.62 if bike else 0.6)
	var body := Vector2(0.12, half.y * 0.6) if bike else half * Vector2(0.88, 0.9)
	u._size = (body + Vector2.ONE * reach * 2.4) * 2.0
	u._heights.resize(NX * NZ)
	u._heights.fill(rest)

	u._mat = ShaderMaterial.new()
	u._mat.shader = SHADER
	u._mat.set_shader_parameter("size", u._size)
	u._mat.set_shader_parameter("body", body)
	u._mat.set_shader_parameter("reach", reach)
	u._mat.set_shader_parameter("rest", rest)
	u._mat.set_shader_parameter("heights", u._heights)
	u._mat.set_shader_parameter("pads", Car.HOVER_WHEEL.y if car.is_hover else 0.0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = u._size
	pm.subdivide_width = 7
	pm.subdivide_depth = 15
	mi.mesh = pm
	mi.material_override = u._mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-u._size.x * 0.5, rest - DOWN, -u._size.y * 0.5), Vector3(u._size.x, DOWN + UP + 0.1, u._size.y))
	u.add_child(mi)

	u.light = OmniLight3D.new()
	u.light.position = Vector3(0, rest + (0.4 if car.is_hover else 0.22), 0)
	u.light.omni_range = maxf(half.y, half.x) + 1.6
	u.light.omni_attenuation = 1.4
	u.light.light_energy = 2.6 if car.is_hover else 1.6
	u.light.light_specular = 0.0        # sonst glitzert die Körnung im Asphalt
	u.light.shadow_enabled = false
	u.add_child(u.light)

	u._query.exclude = [car.get_rid()]
	u._query.collision_mask = Terrain.SOLID | (Terrain.WATER_LAYER if car.is_hover else 0)
	return u


func set_color(c: Color) -> void:
	light.light_color = c
	_mat.set_shader_parameter("color", c)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	_mat.set_shader_parameter("energy", 0.75 if Gfx.night else 0.95)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > FADE_OUT * FADE_OUT:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var xf := _car.global_transform
	for z in NZ:
		for x in NX:
			var px := (float(x) / (NX - 1) - 0.5) * _size.x
			var pz := (float(z) / (NZ - 1) - 0.5) * _size.y
			_query.from = xf * Vector3(px, _rest + UP, pz)
			_query.to = xf * Vector3(px, _rest - DOWN, pz)
			var hit := space.intersect_ray(_query)
			var k := z * NX + x
			if hit.is_empty():
				# Kein Boden: im Flug nichts zu sehen, auf der Drehscheibe (ohne Physik) flach
				_heights[k] = _rest if _car.freeze else _rest - DOWN
			elif not hit.collider is RigidBody3D and not hit.collider is CharacterBody3D:
				_heights[k] = (xf.affine_inverse() * (hit.position as Vector3)).y
	_mat.set_shader_parameter("heights", _heights)
