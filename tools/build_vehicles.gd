extends SceneTree
## Baut Motorräder, Jetski, Jets, Hubschrauber und Wasserflugzeug aus Code und speichert sie als .glb.
## Alle Formen sind selbst entworfen (keine fremden Modelle, keine echten Marken).
## Aufruf (Ergebnis liegt im Repo):  godot --headless -s tools/build_vehicles.gd
## Vorn ist +Z, links ist +X, Boden y = 0. Der Lack heißt "Paint", Leuchten wie bei den Autos.

const Kit := preload("res://tools/mesh_kit.gd")
const BIKES := "res://assets/models/cars/bike/"
const CRAFT := "res://assets/models/craft/"

var paint := _mat("Paint", Color(0.8, 0.1, 0.1), 0.2, 0.4)
var paint2 := _mat("Trim", Color(0.93, 0.93, 0.95), 0.25, 0.1)
var black := _mat("Black", Color(0.035, 0.035, 0.04), 0.5, 0.2)
var rubber := _mat("Rubber", Color(0.025, 0.025, 0.027), 0.92, 0.0)
var seat := _mat("Seat", Color(0.06, 0.055, 0.055), 0.75, 0.0)
var metal := _mat("Metal", Color(0.36, 0.37, 0.39), 0.4, 0.8)
var chrome := _mat("Chrome", Color(0.82, 0.83, 0.86), 0.14, 1.0)
var glass := _glass()
var window := _mat("Window", Color(0.03, 0.05, 0.08), 0.06, 0.6)
var head := _mat("Headlight", Color(1, 0.97, 0.9), 0.1, 0.0, 1.2)
var tail := _mat("Brakelight", Color(0.55, 0.02, 0.02), 0.1, 0.0, 0.4)
var sig := _mat("Signallight", Color(0.55, 0.32, 0.04), 0.1, 0.0, 0.4)


static func _mat(n: String, c: Color, rough: float, metallic: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func _glass() -> StandardMaterial3D:
	var m := _mat("Glass", Color(0.25, 0.4, 0.5, 0.38), 0.05, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _initialize() -> void:
	for d in [BIKES, CRAFT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	_save(_sport(), BIKES + "sport.glb")
	_save(_cruiser(), BIKES + "cruiser.glb")
	_save(_enduro(), BIKES + "enduro.glb")
	_save(_jetski(), CRAFT + "jetski.glb")
	_save(_speedboat(), CRAFT + "speedboat.glb")
	_save(_yacht(), CRAFT + "yacht.glb")
	_save(_jet(), CRAFT + "jet.glb")
	_save(_bizjet(), CRAFT + "bizjet.glb")
	_save(_heli(), CRAFT + "heli.glb")
	_save(_seaplane(), CRAFT + "seaplane.glb")
	quit()


func _save(root: Node3D, path: String) -> void:
	for c in root.find_children("*", "", true, false):
		c.owner = root
	var tris := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			tris += mi.mesh.surface_get_array_index_len(s) / 3
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_scene(root, state)
	var err := doc.write_to_filesystem(state, ProjectSettings.globalize_path(path))
	print("gespeichert %s (%d Dreiecke) err=%d" % [path, tris, err])
	root.free()


# ---------------------------------------------------------------- Motorräder

## Rad um seine Mitte: Reifen, Felge, Speichen, Bremsscheiben
func _wheel(name: String, r: float, width: float, spokes: int, wire := false) -> MeshInstance3D:
	var k := Kit.new()
	var tr := 0.075 if not wire else 0.06
	k.add(rubber, Kit.torus(Vector3.ZERO, r - tr, tr, width * 0.5, 32, 12, 2.6))
	k.add(metal if not wire else chrome, Kit.torus(Vector3.ZERO, r - tr * 1.95, 0.016, width * 0.42, 32, 8, 4.0))
	k.add(metal, Kit.cone(Vector3(-0.055, 0, 0), Vector3(0.055, 0, 0), 0.045, 0.045))
	var rr := r - tr * 1.9
	for s in spokes:
		var a := TAU * s / spokes
		var d := Vector3(0, sin(a), cos(a))
		if wire:
			for sx in [-0.04, 0.04]:
				k.add(chrome, Kit.tube([Vector3(sx, 0, 0) + d * 0.03, d.rotated(Vector3.RIGHT, signf(sx) * 0.25) * rr], 0.004, 4))
		else:
			k.add(metal, Kit.box(Vector3(0.028, rr, 0.034), d * rr * 0.5, Vector3(PI * 0.5 - a, 0, 0), 0.8))
	for sx in [-1.0, 1.0]:
		k.add(chrome, Kit.torus(Vector3(sx * 0.062, 0, 0), 0.115, 0.03, 0.003, 28, 6, 4.0))
	return k.node(name)


## Lenkung mit Gabel: Drehpunkt am Lenkkopf, Achse entlang der Gabel. parts baut die Teile
func _steer(top: Vector3, axle: Vector3, wheel: MeshInstance3D, k: Kit) -> Node3D:
	var up := (top - axle)
	up.x = 0.0
	up = up.normalized()
	var fr := Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), top)
	var n := k.node("steer", fr)
	n.add_child(wheel)
	wheel.transform = Transform3D(fr.basis.inverse(), fr.affine_inverse() * axle)
	return n


func _assemble(name: String, chassis: MeshInstance3D, steer: Node3D, rear: MeshInstance3D, axle: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.add_child(chassis)
	root.add_child(steer)
	rear.position = axle
	root.add_child(rear)
	return root


## Vier Blinker an den Ecken und die runden Spiegel
func _bike_lamps(k: Kit, zf: float, yf: float, zb: float, yb: float, w := 0.2) -> void:
	k.add(sig, Kit.ball(Vector3(w, yf, zf), Vector3(0.035, 0.022, 0.026)), true)
	k.add(black, Kit.tube([Vector3(0.06, yf, zf - 0.02), Vector3(w, yf, zf)], 0.008, 6), true)
	k.add(sig, Kit.ball(Vector3(w * 0.8, yb, zb), Vector3(0.035, 0.022, 0.026)), true)
	k.add(black, Kit.tube([Vector3(0.03, yb, zb), Vector3(w * 0.8, yb, zb)], 0.008, 6), true)


func _sport() -> Node3D:
	var fa := Vector3(0, 0.31, 0.70)
	var ra := Vector3(0, 0.32, -0.70)
	var top := Vector3(0, 0.88, 0.45)
	var k := Kit.new()
	# Motor, Rahmen, Schwinge
	k.add(black, Kit.loft([[-0.22, 0.45, 0.13, 0.14, 0.14, 4.0], [0.05, 0.42, 0.16, 0.2, 0.2, 4.0], [0.3, 0.45, 0.14, 0.18, 0.18, 4.0]]))
	for i in 4:
		k.add(metal, Kit.box(Vector3(0.33 - i * 0.012, 0.012, 0.2), Vector3(0, 0.52 + i * 0.03, 0.12), Vector3(0.25, 0, 0)))
	k.add(metal, Kit.cone(Vector3(0.15, 0.42, 0.0), Vector3(0.19, 0.42, 0.0), 0.09, 0.075), true)
	k.add(metal, Kit.tube([Vector3(0.1, 0.84, 0.40), Vector3(0.16, 0.68, 0.12), Vector3(0.13, 0.42, -0.24)], 0.032), true)
	k.add(metal, Kit.tube([Vector3(0.11, 0.43, -0.2), Vector3(0.115, 0.40, -0.45), Vector3(0.115, 0.32, -0.72)], 0.03), true)
	k.add(chrome, Kit.cone(Vector3(-0.13, 0.32, -0.70), Vector3(0.13, 0.32, -0.70), 0.02, 0.02))
	k.add(tail, Kit.tube([Vector3(0, 0.44, -0.36), Vector3(0, 0.70, -0.26)], 0.03))
	# Verkleidung: Bug, Seiten, Bugspoiler
	k.add(paint, Kit.loft([[0.22, 0.80, 0.18, 0.11, 0.15, 2.4], [0.45, 0.83, 0.205, 0.13, 0.17, 2.4], [0.66, 0.80, 0.15, 0.1, 0.12, 2.2], [0.86, 0.73, 0.03, 0.02, 0.03]]))
	k.add(paint, Kit.loft([[-0.24, 0.42, 0.012, 0.04, 0.05], [-0.05, 0.50, 0.03, 0.14, 0.15, 3.0], [0.2, 0.58, 0.035, 0.18, 0.22, 3.0], [0.46, 0.68, 0.03, 0.14, 0.16, 3.0], [0.6, 0.72, 0.01, 0.05, 0.06]], 0.185), true)
	k.add(paint2, Kit.loft([[-0.2, 0.31, 0.06, 0.05, 0.03, 3.0], [0.12, 0.26, 0.15, 0.09, 0.05, 3.0], [0.4, 0.33, 0.09, 0.09, 0.05, 3.0]]))
	k.add(glass, Kit.loft([[0.28, 1.04, 0.09, 0.03, 0.05], [0.45, 0.96, 0.13, 0.05, 0.08], [0.66, 0.86, 0.08, 0.03, 0.05]]))
	# Tank, Sitz, Heck
	k.add(paint, Kit.loft([[-0.2, 0.79, 0.09, 0.04, 0.08, 2.6], [-0.05, 0.83, 0.13, 0.08, 0.12, 2.6], [0.15, 0.87, 0.16, 0.1, 0.14, 2.6], [0.33, 0.85, 0.13, 0.07, 0.12, 2.4]]))
	k.add(chrome, Kit.cone(Vector3(0, 0.955, 0.13), Vector3(0, 0.975, 0.135), 0.035, 0.032))
	k.add(seat, Kit.loft([[-0.58, 0.88, 0.09, 0.025, 0.05, 2.8], [-0.4, 0.82, 0.13, 0.03, 0.05, 2.8], [-0.16, 0.79, 0.09, 0.035, 0.06, 2.8]]))
	k.add(paint, Kit.loft([[-0.98, 0.98, 0.03, 0.012, 0.02, 2.5], [-0.8, 0.95, 0.085, 0.03, 0.05, 2.5], [-0.55, 0.86, 0.115, 0.04, 0.07, 2.5], [-0.28, 0.77, 0.11, 0.03, 0.07, 2.5]]))
	k.add(black, Kit.box(Vector3(0.14, 0.012, 0.3), Vector3(0, 0.74, -0.86), Vector3(-0.75, 0, 0)))
	k.add(paint2, Kit.box(Vector3(0.17, 0.12, 0.01), Vector3(0, 0.68, -0.96), Vector3(0.2, 0, 0)))
	# Auspuff und Fußrasten
	k.add(chrome, Kit.tube([Vector3(-0.1, 0.3, 0.3), Vector3(-0.13, 0.24, 0.05), Vector3(-0.17, 0.28, -0.25), Vector3(-0.19, 0.42, -0.45)], 0.026))
	k.add(metal, Kit.cone(Vector3(-0.19, 0.42, -0.42), Vector3(-0.215, 0.58, -0.84), 0.05, 0.062))
	k.add(black, Kit.cone(Vector3(-0.215, 0.58, -0.84), Vector3(-0.217, 0.592, -0.87), 0.05, 0.045))
	k.add(metal, Kit.tube([Vector3(0.1, 0.43, -0.28), Vector3(0.25, 0.43, -0.3)], 0.013), true)
	# Leuchten
	k.add(head, Kit.ball(Vector3(0.075, 0.775, 0.755), Vector3(0.05, 0.026, 0.05)), true)
	k.add(tail, Kit.box(Vector3(0.1, 0.025, 0.02), Vector3(0, 0.965, -0.965)))
	_bike_lamps(k, 0.55, 0.72, -0.9, 0.86, 0.24)
	var chassis := k.node("chassis")
	# Gabel, Lenkerstummel, Schutzblech, Spiegel
	k.add(chrome, Kit.tube([fa + Vector3(0.1, 0, 0), Vector3(0.1, 0.62, 0.565)], 0.028), true)
	k.add(metal, Kit.tube([Vector3(0.1, 0.60, 0.57), top + Vector3(0.1, 0.02, 0)], 0.034), true)
	k.add(chrome, Kit.cone(fa - Vector3(0.12, 0, 0), fa + Vector3(0.12, 0, 0), 0.018, 0.018))
	k.add(black, Kit.box(Vector3(0.27, 0.03, 0.07), top + Vector3(0, 0.03, 0)))
	k.add(metal, Kit.tube([top + Vector3(0.1, 0.03, 0), top + Vector3(0.21, 0.05, -0.03)], 0.014), true)
	k.add(rubber, Kit.tube([top + Vector3(0.2, 0.05, -0.027), top + Vector3(0.34, 0.03, -0.09)], 0.019), true)
	k.add(chrome, Kit.tube([top + Vector3(0.19, 0.055, 0.03), top + Vector3(0.33, 0.04, 0.0)], 0.007, 6), true)
	k.add(black, Kit.tube([top + Vector3(0.13, 0.05, 0.1), top + Vector3(0.27, 0.2, 0.1)], 0.009, 6), true)
	k.add(black, Kit.ball(top + Vector3(0.3, 0.22, 0.1), Vector3(0.06, 0.035, 0.018)), true)
	_fender(k, paint, fa, 0.335, 0.075, 0.35, 2.3)
	return _assemble("Sportmotorrad", chassis, _steer(top, fa, _wheel("wheel-front", 0.31, 0.125, 5), k), _wheel("wheel-rear", 0.32, 0.19, 5), ra)


## Schutzblech: Bogen über dem Rad von Winkel a0 bis a1 (0 = vorn, PI/2 = oben)
func _fender(k: Kit, mat: Material, c: Vector3, r: float, w: float, a0: float, a1: float) -> void:
	var rings := []
	for i in 13:
		var a := lerpf(a0, a1, i / 12.0)
		var d := Vector3(0, sin(a), cos(a))
		var pr := PackedVector3Array()
		for q in [[-1.0, -0.045], [-0.85, 0.0], [-0.5, 0.018], [0.0, 0.024], [0.5, 0.018], [0.85, 0.0], [1.0, -0.045], [0.8, -0.012], [0.0, 0.008], [-0.8, -0.012]]:
			pr.append(c + Vector3(q[0] * w, 0, 0) + d * (r + q[1]))
		rings.append(pr)
	k.add(mat, Kit.skin(rings))


func _cruiser() -> Node3D:
	var fa := Vector3(0, 0.34, 0.95)
	var ra := Vector3(0, 0.33, -0.72)
	var top := Vector3(0, 0.86, 0.48)
	var k := Kit.new()
	# Rahmen und V2-Motor mit Kühlrippen
	k.add(black, Kit.tube([Vector3(0.05, 0.84, 0.46), Vector3(0.15, 0.3, 0.36), Vector3(0.16, 0.2, 0.1), Vector3(0.16, 0.22, -0.3), Vector3(0.14, 0.45, -0.45), Vector3(0.12, 0.6, -0.5)], 0.024), true)
	k.add(black, Kit.tube([Vector3(0, 0.84, 0.44), Vector3(0, 0.74, 0.0), Vector3(0, 0.56, -0.45)], 0.03))
	k.add(metal, Kit.loft([[-0.3, 0.34, 0.09, 0.1, 0.1, 3.0], [-0.02, 0.33, 0.13, 0.13, 0.12, 3.0], [0.24, 0.34, 0.1, 0.11, 0.1, 3.0]]))
	k.add(chrome, Kit.cone(Vector3(0.12, 0.33, 0.02), Vector3(0.17, 0.33, 0.02), 0.11, 0.09), true)
	for v in [0.42, -0.42]:
		var d := Vector3(0, cos(v), sin(v))
		var o := Vector3(0, 0.42, 0.0)
		k.add(black, Kit.cone(o, o + d * 0.24, 0.065, 0.065))
		for i in 6:
			k.add(chrome, Kit.cone(o + d * (0.06 + i * 0.03), o + d * (0.072 + i * 0.03), 0.088, 0.088))
		k.add(chrome, Kit.cone(o + d * 0.24, o + d * 0.31, 0.085, 0.06))
	k.add(chrome, Kit.cone(Vector3(-0.1, 0.56, 0.0), Vector3(-0.17, 0.56, 0.0), 0.085, 0.075))
	# Tropfentank, tiefer Sitz, Schutzbleche
	k.add(paint, Kit.loft([[-0.22, 0.75, 0.04, 0.03, 0.03], [-0.05, 0.79, 0.12, 0.07, 0.08, 2.3], [0.18, 0.83, 0.17, 0.1, 0.1, 2.3], [0.38, 0.85, 0.11, 0.08, 0.08, 2.2], [0.45, 0.85, 0.05, 0.04, 0.04]]))
	k.add(chrome, Kit.box(Vector3(0.05, 0.012, 0.3), Vector3(0, 0.925, 0.17), Vector3(-0.1, 0, 0)))
	k.add(seat, Kit.loft([[-0.92, 0.79, 0.08, 0.04, 0.04, 2.6], [-0.66, 0.76, 0.11, 0.045, 0.05, 2.6], [-0.52, 0.71, 0.14, 0.05, 0.06, 2.6], [-0.3, 0.66, 0.17, 0.045, 0.06, 2.6], [-0.12, 0.72, 0.09, 0.04, 0.05, 2.6]]))
	_fender(k, paint, ra, 0.375, 0.13, 0.75, 3.0)
	k.add(chrome, Kit.tube([Vector3(0.12, 0.6, -0.5), Vector3(0.13, 0.33, -0.72)], 0.022), true)
	k.add(chrome, Kit.tube([Vector3(0.12, 0.32, -0.3), Vector3(0.125, 0.33, -0.72)], 0.02), true)
	# Zwei lange Auspuffrohre rechts
	for i in 2:
		var y := 0.24 + i * 0.1
		k.add(chrome, Kit.tube([Vector3(-0.08, 0.52, 0.12 - i * 0.18), Vector3(-0.19, 0.42, 0.16 - i * 0.16), Vector3(-0.21, y + 0.03, 0.06 - i * 0.1), Vector3(-0.21, y, -0.2)], 0.024))
		k.add(chrome, Kit.cone(Vector3(-0.21, y, -0.18), Vector3(-0.215, y + 0.03, -1.0), 0.034, 0.048))
	# Trittbretter, Seitentasche, Leuchten
	k.add(black, Kit.box(Vector3(0.12, 0.02, 0.28), Vector3(0.27, 0.28, 0.22)), true)
	k.add(seat, Kit.loft([[-0.98, 0.56, 0.07, 0.15, 0.13, 3.5], [-0.7, 0.56, 0.08, 0.16, 0.14, 3.5], [-0.5, 0.57, 0.06, 0.13, 0.12, 3.5]], 0.24), true)
	k.add(tail, Kit.ball(Vector3(0, 0.67, -1.06), Vector3(0.05, 0.035, 0.03)))
	k.add(paint2, Kit.box(Vector3(0.18, 0.12, 0.01), Vector3(0, 0.55, -1.11), Vector3(0.1, 0, 0)))
	_bike_lamps(k, 0.52, 0.72, -1.05, 0.67, 0.2)
	var chassis := k.node("chassis")
	# Lange Gabel, hoher Lenker, runder Scheinwerfer
	k.add(chrome, Kit.tube([fa + Vector3(0.1, 0, 0), top + Vector3(0.1, 0.03, 0)], 0.026), true)
	k.add(black, Kit.tube([fa + Vector3(0.1, 0.0, 0.0), fa.lerp(top, 0.42) + Vector3(0.1, 0, 0)], 0.036), true)
	k.add(chrome, Kit.cone(fa - Vector3(0.13, 0, 0), fa + Vector3(0.13, 0, 0), 0.02, 0.02))
	k.add(chrome, Kit.box(Vector3(0.28, 0.035, 0.09), top + Vector3(0, 0.04, 0)))
	k.add(chrome, Kit.tube([top + Vector3(0, 0.07, 0), top + Vector3(0.12, 0.08, 0), top + Vector3(0.24, 0.27, -0.02), top + Vector3(0.33, 0.29, -0.12), top + Vector3(0.42, 0.26, -0.28)], 0.014), true)
	k.add(rubber, Kit.tube([top + Vector3(0.36, 0.28, -0.17), top + Vector3(0.43, 0.255, -0.3)], 0.021), true)
	k.add(chrome, Kit.ball(top + Vector3(0, -0.06, 0.13), Vector3(0.1, 0.1, 0.11)))
	k.add(head, Kit.cone(top + Vector3(0, -0.06, 0.2), top + Vector3(0, -0.06, 0.245), 0.085, 0.07))
	k.add(chrome, Kit.tube([top + Vector3(0.3, 0.29, -0.08), top + Vector3(0.36, 0.42, -0.05)], 0.008, 6), true)
	k.add(chrome, Kit.ball(top + Vector3(0.37, 0.45, -0.05), Vector3(0.055, 0.04, 0.015)), true)
	_fender(k, paint, fa, 0.375, 0.09, 0.45, 2.6)
	return _assemble("Chopper", chassis, _steer(top, fa, _wheel("wheel-front", 0.34, 0.11, 16, true), k), _wheel("wheel-rear", 0.33, 0.2, 16, true), ra)


func _enduro() -> Node3D:
	var fa := Vector3(0, 0.35, 0.74)
	var ra := Vector3(0, 0.34, -0.70)
	var top := Vector3(0, 0.98, 0.40)
	var k := Kit.new()
	k.add(black, Kit.loft([[-0.18, 0.46, 0.09, 0.12, 0.1, 3.5], [0.03, 0.46, 0.12, 0.14, 0.13, 3.5], [0.22, 0.5, 0.09, 0.12, 0.12, 3.5]]))
	k.add(metal, Kit.box(Vector3(0.15, 0.24, 0.16), Vector3(0, 0.66, 0.06), Vector3(0.15, 0, 0)))
	for i in 5:
		k.add(black, Kit.box(Vector3(0.18, 0.012, 0.19), Vector3(0, 0.57 + i * 0.036, 0.05 + i * 0.006), Vector3(0.15, 0, 0)))
	k.add(metal, Kit.cone(Vector3(0.1, 0.44, 0.0), Vector3(0.145, 0.44, 0.0), 0.075, 0.06), true)
	k.add(paint2, Kit.tube([Vector3(0.05, 0.95, 0.38), Vector3(0.1, 0.6, 0.28), Vector3(0.11, 0.36, 0.18), Vector3(0.11, 0.34, -0.16), Vector3(0.1, 0.5, -0.24), Vector3(0.07, 0.82, -0.12), Vector3(0.05, 0.95, 0.34)], 0.022), true)
	k.add(metal, Kit.tube([Vector3(0.1, 0.45, -0.2), Vector3(0.105, 0.42, -0.45), Vector3(0.1, 0.34, -0.72)], 0.028), true)
	k.add(chrome, Kit.cone(Vector3(-0.12, 0.34, -0.7), Vector3(0.12, 0.34, -0.7), 0.018, 0.018))
	k.add(tail, Kit.tube([Vector3(0, 0.46, -0.32), Vector3(0, 0.8, -0.2)], 0.034))
	# Schmaler Tank mit Seitenteilen, lange flache Sitzbank, hohes Heck
	k.add(paint, Kit.loft([[-0.02, 0.9, 0.09, 0.06, 0.12, 2.6], [0.14, 0.94, 0.12, 0.08, 0.14, 2.6], [0.3, 0.96, 0.08, 0.05, 0.1, 2.6]]))
	k.add(paint, Kit.loft([[-0.02, 0.84, 0.012, 0.06, 0.05, 3.0], [0.2, 0.82, 0.02, 0.12, 0.15, 3.0], [0.42, 0.78, 0.012, 0.07, 0.12, 3.0]], 0.16), true)
	k.add(seat, Kit.loft([[-0.72, 0.97, 0.07, 0.025, 0.04, 3.0], [-0.4, 0.94, 0.1, 0.03, 0.05, 3.0], [-0.1, 0.93, 0.085, 0.03, 0.05, 3.0], [0.1, 0.99, 0.055, 0.025, 0.04, 3.0]]))
	k.add(paint, Kit.loft([[-1.08, 1.0, 0.05, 0.008, 0.015, 3.0], [-0.8, 0.96, 0.095, 0.015, 0.03, 3.0], [-0.5, 0.9, 0.1, 0.02, 0.04, 3.0], [-0.2, 0.87, 0.09, 0.02, 0.05, 3.0]]))
	k.add(paint2, Kit.loft([[-0.68, 0.84, 0.01, 0.08, 0.07, 3.0], [-0.42, 0.8, 0.018, 0.1, 0.12, 3.0], [-0.2, 0.78, 0.01, 0.08, 0.1, 3.0]], 0.13), true)
	# Hoher Auspuff
	k.add(chrome, Kit.tube([Vector3(-0.03, 0.6, 0.17), Vector3(-0.12, 0.52, 0.24), Vector3(-0.15, 0.56, 0.05), Vector3(-0.15, 0.7, -0.2)], 0.022))
	k.add(metal, Kit.cone(Vector3(-0.155, 0.7, -0.18), Vector3(-0.17, 0.86, -0.72), 0.045, 0.05))
	k.add(metal, Kit.tube([Vector3(0.08, 0.38, -0.1), Vector3(0.22, 0.38, -0.12)], 0.014), true)
	k.add(tail, Kit.box(Vector3(0.09, 0.03, 0.02), Vector3(0, 0.955, -1.0)))
	k.add(paint2, Kit.box(Vector3(0.15, 0.12, 0.01), Vector3(0, 0.83, -0.98), Vector3(0.35, 0, 0)))
	_bike_lamps(k, 0.42, 0.86, -0.92, 0.9, 0.2)
	var chassis := k.node("chassis")
	k.add(chrome, Kit.tube([fa + Vector3(0.1, 0, 0), fa.lerp(top, 0.5) + Vector3(0.1, 0, 0)], 0.026), true)
	k.add(paint2, Kit.tube([fa.lerp(top, 0.45) + Vector3(0.1, 0, 0), top + Vector3(0.1, 0.02, 0)], 0.032), true)
	k.add(chrome, Kit.cone(fa - Vector3(0.12, 0, 0), fa + Vector3(0.12, 0, 0), 0.018, 0.018))
	k.add(black, Kit.box(Vector3(0.27, 0.035, 0.08), top + Vector3(0, 0.03, 0)))
	k.add(metal, Kit.tube([top + Vector3(0, 0.12, -0.01), top + Vector3(0.12, 0.12, -0.01), top + Vector3(0.24, 0.17, -0.03), top + Vector3(0.38, 0.18, -0.09)], 0.013), true)
	k.add(metal, Kit.tube([top + Vector3(0.05, 0.03, 0), top + Vector3(0.05, 0.12, -0.01)], 0.018), true)
	k.add(rubber, Kit.tube([top + Vector3(0.28, 0.172, -0.045), top + Vector3(0.41, 0.18, -0.1)], 0.02), true)
	k.add(paint2, Kit.loft([[0.38, 1.17, 0.02, 0.03, 0.05], [0.44, 1.15, 0.025, 0.06, 0.07]], 0.36), true)
	k.add(paint, Kit.loft([[0.44, 1.0, 0.08, 0.14, 0.13, 3.0], [0.52, 0.98, 0.09, 0.12, 0.12, 3.0], [0.56, 0.96, 0.07, 0.07, 0.08, 3.0]]))
	k.add(head, Kit.ball(Vector3(0, 0.95, 0.55), Vector3(0.06, 0.05, 0.03)))
	k.add(paint, Kit.loft([[0.3, 0.8, 0.06, 0.012, 0.012, 3.0], [0.6, 0.83, 0.085, 0.018, 0.018, 3.0], [0.9, 0.8, 0.075, 0.015, 0.015, 3.0], [1.12, 0.72, 0.035, 0.01, 0.01, 3.0]]))
	return _assemble("Enduro", chassis, _steer(top, fa, _wheel("wheel-front", 0.35, 0.095, 18, true), k), _wheel("wheel-rear", 0.34, 0.13, 18, true), ra)


# ---------------------------------------------------------------- Jetski

func _jetski() -> Node3D:
	var k := Kit.new()
	# Rumpf (y = 0 ist die Wasserlinie)
	k.add(black, Kit.loft([[-1.55, 0.1, 0.5, 0.14, 0.2, 3.2], [-0.6, 0.1, 0.57, 0.15, 0.3, 2.8], [0.5, 0.13, 0.55, 0.15, 0.33, 2.4], [1.2, 0.22, 0.34, 0.14, 0.28, 2.2], [1.75, 0.38, 0.03, 0.04, 0.05]]))
	k.add(paint2, Kit.loft([[-1.57, 0.25, 0.54, 0.04, 0.04, 3.5], [-0.6, 0.25, 0.61, 0.04, 0.04, 3.5], [0.5, 0.28, 0.59, 0.045, 0.045, 3.2], [1.22, 0.36, 0.37, 0.04, 0.04, 2.6], [1.78, 0.45, 0.04, 0.02, 0.02]]))
	k.add(paint, Kit.loft([[-1.5, 0.28, 0.5, 0.1, 0.05, 3.0], [-1.0, 0.3, 0.52, 0.1, 0.05, 3.0], [-0.3, 0.3, 0.5, 0.06, 0.05, 3.0], [0.4, 0.34, 0.55, 0.2, 0.05, 2.6], [0.8, 0.4, 0.5, 0.28, 0.08, 2.3], [1.25, 0.44, 0.33, 0.17, 0.08, 2.2], [1.72, 0.46, 0.05, 0.03, 0.03]]))
	# Mittelteil mit Sitzbank
	k.add(paint, Kit.loft([[-1.25, 0.4, 0.24, 0.2, 0.1, 3.0], [-0.6, 0.42, 0.23, 0.2, 0.1, 3.0], [0.1, 0.45, 0.22, 0.2, 0.1, 3.0], [0.55, 0.6, 0.24, 0.2, 0.2, 2.4], [0.9, 0.58, 0.16, 0.12, 0.2, 2.2]]))
	k.add(seat, Kit.loft([[-1.28, 0.68, 0.17, 0.05, 0.1, 2.8], [-0.8, 0.68, 0.2, 0.06, 0.1, 2.8], [-0.55, 0.64, 0.21, 0.05, 0.1, 2.8], [-0.15, 0.62, 0.18, 0.05, 0.1, 2.8], [0.2, 0.68, 0.12, 0.05, 0.1, 2.8]]))
	k.add(rubber, Kit.box(Vector3(0.2, 0.02, 1.5), Vector3(0.38, 0.37, -0.65)), true)
	k.add(window, Kit.loft([[0.42, 0.9, 0.16, 0.06, 0.05], [0.62, 0.85, 0.17, 0.06, 0.06], [0.85, 0.72, 0.1, 0.03, 0.04]]))
	k.add(metal, Kit.cone(Vector3(0, 0.02, -1.5), Vector3(0, 0.02, -1.72), 0.12, 0.09))
	k.add(paint2, Kit.loft([[0.5, 0.55, 0.008, 0.03, 0.03], [0.9, 0.55, 0.01, 0.05, 0.04], [1.3, 0.5, 0.006, 0.02, 0.02]], 0.47), true)
	var chassis := k.node("chassis")
	var top := Vector3(0, 0.88, 0.33)
	k.add(black, Kit.tube([top + Vector3(0, -0.15, 0.12), top], 0.05))
	k.add(black, Kit.tube([top, top + Vector3(0.15, 0.06, -0.01), top + Vector3(0.25, 0.07, -0.05)], 0.022), true)
	k.add(rubber, Kit.tube([top + Vector3(0.23, 0.07, -0.04), top + Vector3(0.38, 0.055, -0.11)], 0.024), true)
	var root := Node3D.new()
	root.name = "Jetski"
	root.add_child(chassis)
	root.add_child(k.node("steer", Transform3D(Basis(Vector3.RIGHT, -0.45), top)))
	return root


## Sportboot: langer, flacher Rumpf mit offenem Cockpit und zwei Außenbordern (y = 0 Wasserlinie)
func _speedboat() -> Node3D:
	var k := Kit.new()
	k.add(paint2, Kit.loft([[-3.6, 0.05, 1.05, 0.2, 0.4, 4.0], [-1.0, 0.05, 1.15, 0.2, 0.5, 3.4], [1.5, 0.1, 0.98, 0.2, 0.48, 2.6], [3.2, 0.25, 0.5, 0.2, 0.4, 2.2], [4.4, 0.55, 0.04, 0.06, 0.1]]))
	k.add(paint, Kit.loft([[-3.62, 0.42, 1.08, 0.26, 0.2, 5.0], [-1.0, 0.45, 1.19, 0.27, 0.22, 4.4], [1.5, 0.52, 1.03, 0.28, 0.24, 3.2], [3.2, 0.62, 0.56, 0.24, 0.2, 2.6], [4.55, 0.76, 0.04, 0.05, 0.08]]))
	k.add(black, Kit.loft([[-3.64, 0.5, 1.1, 0.03, 0.03, 6.0], [-1.0, 0.53, 1.215, 0.03, 0.03, 6.0], [1.5, 0.6, 1.055, 0.03, 0.03, 5.0], [3.2, 0.7, 0.585, 0.03, 0.03, 4.0], [4.56, 0.8, 0.05, 0.02, 0.02]]))
	# Vordeck gewölbt, Cockpit mit Teppich und Sitzen
	k.add(paint2, Kit.loft([[0.7, 0.74, 0.92, 0.16, 0.05, 2.8], [1.6, 0.76, 0.88, 0.2, 0.05, 2.5], [3.0, 0.8, 0.52, 0.14, 0.05, 2.2], [4.3, 0.8, 0.07, 0.03, 0.03]]))
	k.add(rubber, Kit.box(Vector3(1.7, 0.03, 3.3), Vector3(0, 0.72, -1.2)))
	for z in [-0.35, -2.2]:
		k.add(seat, Kit.box(Vector3(0.62, 0.2, 0.55), Vector3(0.45, 0.86, z)), true)
		k.add(seat, Kit.box(Vector3(0.62, 0.55, 0.14), Vector3(0.45, 1.15, z - 0.3), Vector3(-0.2, 0, 0), 0.9), true)
	k.add(paint2, Kit.loft([[-3.5, 0.72, 1.0, 0.14, 0.05, 4.0], [-2.75, 0.72, 1.02, 0.16, 0.05, 4.0]]))
	# Instrumente, Lenkrad, Frontscheibe
	k.add(black, Kit.box(Vector3(1.75, 0.3, 0.4), Vector3(0, 0.92, 0.55), Vector3(0.35, 0, 0), 0.92))
	k.add(rubber, Kit.tube([Vector3(0.3, 1.05, 0.2), Vector3(0.45, 1.2, 0.17), Vector3(0.6, 1.05, 0.2), Vector3(0.45, 0.92, 0.25), Vector3(0.3, 1.05, 0.2)], 0.022))
	k.add(window, Kit.loft([[0.45, 1.05, 0.86, 0.36, 0.1, 4.0], [0.75, 1.02, 0.84, 0.2, 0.1, 3.4], [1.35, 0.95, 0.66, 0.02, 0.05, 2.8]]))
	k.add(chrome, Kit.tube([Vector3(0.98, 0.78, 1.5), Vector3(0.9, 1.0, 1.9), Vector3(0.55, 1.05, 3.1), Vector3(0.2, 0.95, 4.0)], 0.022), true)
	# Außenborder
	k.add(black, Kit.loft([[-4.35, 1.0, 0.16, 0.18, 0.3, 3.0], [-4.05, 1.05, 0.24, 0.24, 0.35, 3.0], [-3.7, 1.0, 0.18, 0.18, 0.3, 3.0]], 0.45), true)
	k.add(black, Kit.box(Vector3(0.12, 1.1, 0.3), Vector3(0.45, 0.2, -4.0)), true)
	k.add(sig, Kit.ball(Vector3(0.35, 0.86, 3.6), Vector3(0.05, 0.05, 0.09)), true)
	return _craft("Sportboot", [k.node("chassis")])


## Yacht mit Kajüte, 12 m lang und so flach, dass sie unter den Brücken durchpasst
func _yacht() -> Node3D:
	var k := Kit.new()
	k.add(paint, Kit.loft([[-5.9, 0.25, 1.75, 0.5, 0.75, 5.0], [-2.0, 0.28, 1.95, 0.55, 0.9, 4.2], [2.0, 0.36, 1.8, 0.6, 0.95, 3.0], [4.6, 0.55, 0.95, 0.6, 0.95, 2.4], [6.4, 1.0, 0.06, 0.2, 0.3]]))
	k.add(paint2, Kit.loft([[-5.95, 0.78, 1.8, 0.12, 0.1, 6.0], [-2.0, 0.86, 2.0, 0.12, 0.1, 6.0], [2.0, 0.98, 1.86, 0.12, 0.1, 5.0], [4.6, 1.14, 1.0, 0.1, 0.1, 4.0], [6.5, 1.22, 0.07, 0.05, 0.06]]))
	for z in [2.2, 0.8, -0.6, -2.0]:
		k.add(window, Kit.ball(Vector3(1.8 if z > 2.0 else 1.93, 0.48, z), Vector3(0.06, 0.13, 0.42)), true)
	# Aufbau: Kajüte mit dunklem Fensterband, Dach darüber
	k.add(paint2, Kit.loft([[-2.6, 1.2, 1.35, 0.5, 0.3, 5.0], [1.2, 1.25, 1.32, 0.5, 0.3, 4.0], [2.6, 1.25, 1.05, 0.28, 0.3, 3.0], [4.4, 1.2, 0.5, 0.06, 0.2, 2.6]]))
	k.add(window, Kit.loft([[-2.5, 1.85, 1.24, 0.42, 0.25, 5.0], [0.6, 1.85, 1.22, 0.42, 0.25, 4.0], [1.3, 1.75, 1.14, 0.2, 0.2, 3.4], [2.1, 1.55, 0.95, 0.03, 0.1, 3.0]]))
	k.add(paint2, Kit.loft([[-4.2, 2.4, 1.2, 0.07, 0.07, 5.0], [-2.4, 2.4, 1.36, 0.09, 0.09, 5.0], [0.4, 2.36, 1.3, 0.09, 0.08, 4.0], [0.95, 2.28, 1.1, 0.04, 0.04, 3.0]]))
	k.add(paint2, Kit.box(Vector3(0.12, 1.2, 0.5), Vector3(1.25, 1.75, -3.7), Vector3(0.35, 0, 0)), true)
	# Achterdeck: Teak, Sofa, Badeplattform
	var teak := _mat("Teak", Color(0.5, 0.32, 0.18), 0.7, 0.0)
	k.add(teak, Kit.box(Vector3(3.3, 0.05, 3.2), Vector3(0, 0.93, -4.2)))
	k.add(teak, Kit.box(Vector3(3.0, 0.1, 0.9), Vector3(0, 0.35, -6.25)))
	k.add(paint2, Kit.box(Vector3(2.6, 0.35, 0.7), Vector3(0, 1.12, -5.3)))
	k.add(seat, Kit.box(Vector3(2.5, 0.1, 0.65), Vector3(0, 1.33, -5.3)))
	k.add(seat, Kit.box(Vector3(2.5, 0.4, 0.14), Vector3(0, 1.5, -5.62), Vector3(-0.15, 0, 0)))
	k.add(seat, Kit.box(Vector3(1.3, 0.08, 1.5), Vector3(0, 1.45, 3.2), Vector3(0.05, 0, 0)))
	# Reling, Radarbügel, Lichter
	k.add(chrome, Kit.tube([Vector3(1.75, 1.05, 1.8), Vector3(1.72, 1.55, 2.0), Vector3(1.0, 1.72, 4.5), Vector3(0.12, 1.75, 6.2)], 0.025), true)
	for q in [Vector3(1.35, 1.1, 3.5), Vector3(0.85, 1.15, 4.8), Vector3(0.4, 1.2, 5.7)]:
		k.add(chrome, Kit.tube([q, q + Vector3(0, 0.52, 0)], 0.02), true)
	k.add(paint2, Kit.loft([[-2.9, 2.62, 0.3, 0.08, 0.14], [-2.4, 2.65, 0.36, 0.1, 0.16], [-1.9, 2.6, 0.2, 0.05, 0.1]]))
	k.add(tail, Kit.box(Vector3(0.3, 0.08, 0.04), Vector3(1.4, 0.62, -5.93)), true)
	return _craft("Yacht", [k.node("chassis")])


# ---------------------------------------------------------------- Flugzeuge

## Fahrwerksbein mit Rad (Boden y = 0)
func _gear(k: Kit, x: float, z: float, y_top: float, r: float, both: bool) -> void:
	k.add(metal, Kit.tube([Vector3(x, r, z), Vector3(x, y_top, z)], 0.06), both)
	k.add(rubber, Kit.torus(Vector3(x + 0.12, r, z), r * 0.68, r * 0.32, 0.1, 20, 8, 3.0), both)
	k.add(metal, Kit.cone(Vector3(x, r, z), Vector3(x + 0.2, r, z), r * 0.42, r * 0.42), both)


func _jet() -> Node3D:
	var k := Kit.new()
	# Rumpf mit spitzer Nase, seitliche Lufteinläufe, zwei Triebwerke
	k.add(paint, Kit.loft([[-6.2, 2.0, 0.75, 0.42, 0.42, 3.0], [-4.0, 2.0, 1.15, 0.6, 0.55, 2.8], [-1.0, 2.0, 1.05, 0.72, 0.6, 2.5], [1.6, 2.0, 0.72, 0.66, 0.6, 2.2], [3.6, 1.95, 0.6, 0.55, 0.55], [5.4, 1.85, 0.38, 0.34, 0.36], [6.7, 1.75, 0.13, 0.12, 0.13], [7.4, 1.72, 0.015, 0.015, 0.015]]))
	k.add(black, Kit.loft([[6.35, 1.778, 0.21, 0.195, 0.205], [6.75, 1.746, 0.125, 0.115, 0.125], [7.42, 1.72, 0.018, 0.018, 0.018]]))
	k.add(paint, Kit.loft([[-5.6, 1.9, 0.5, 0.42, 0.42, 3.0], [-2.0, 1.85, 0.6, 0.5, 0.5, 4.0], [0.6, 1.85, 0.42, 0.5, 0.5, 5.0], [2.0, 1.9, 0.36, 0.48, 0.45, 6.0]], 1.0), true)
	k.add(black, Kit.box(Vector3(0.6, 0.8, 0.04), Vector3(1.0, 1.91, 2.0), Vector3(0, 0.0, 0)), true)
	k.add(metal, Kit.cone(Vector3(0.62, 1.95, -5.6), Vector3(0.62, 1.95, -6.9), 0.55, 0.42, 20), true)
	k.add(black, Kit.cone(Vector3(0.62, 1.95, -6.88), Vector3(0.62, 1.95, -6.92), 0.36, 0.36, 20), true)
	# Kanzel
	k.add(glass, Kit.loft([[0.9, 2.55, 0.25, 0.1, 0.2], [1.8, 2.55, 0.42, 0.42, 0.3], [2.8, 2.45, 0.44, 0.52, 0.3], [3.8, 2.3, 0.36, 0.34, 0.3], [4.7, 2.15, 0.12, 0.06, 0.1]]))
	k.add(black, Kit.loft([[1.2, 2.55, 0.16, 0.45, 0.2, 3.0], [1.45, 2.55, 0.18, 0.4, 0.2, 3.0]]))
	# Deltaflügel, Höhenruder, zwei schräge Seitenleitwerke
	k.add(paint, Kit.wing([Vector3(0.9, 1.95, 1.2), 5.6, 0.26], [Vector3(5.4, 1.9, -2.9), 1.3, 0.07]), true)
	k.add(paint, Kit.wing([Vector3(1.0, 2.0, -4.6), 2.2, 0.14], [Vector3(3.3, 1.95, -6.2), 0.9, 0.05]), true)
	k.add(paint, Kit.wing([Vector3(0.95, 2.3, -3.4), 2.4, 0.16], [Vector3(1.65, 4.3, -5.2), 1.0, 0.06]), true)
	k.add(paint2, Kit.wing([Vector3(1.5, 3.86, -4.8), 1.32, 0.1], [Vector3(1.66, 4.32, -5.21), 1.02, 0.075]), true)
	k.add(paint2, Kit.wing([Vector3(4.6, 1.915, -2.17), 2.06, 0.115], [Vector3(5.42, 1.905, -2.915), 1.32, 0.085]), true)
	k.add(black, Kit.tube([Vector3(5.45, 1.92, -4.4), Vector3(5.45, 1.92, -2.2)], 0.07), true)
	k.add(tail, Kit.ball(Vector3(5.5, 1.92, -2.6), Vector3(0.06, 0.05, 0.12)))
	k.add(sig, Kit.ball(Vector3(-5.5, 1.92, -2.6), Vector3(0.06, 0.05, 0.12)))
	var chassis := k.node("chassis")
	_gear(k, 0.0, 3.6, 1.6, 0.28, false)
	_gear(k, 1.25, -1.8, 1.6, 0.38, true)
	var gear := k.node("gear")
	# Nachbrenner-Flamme (nur bei viel Schub sichtbar)
	var fire := _mat("Flame", Color(1.0, 0.55, 0.2, 0.75), 1.0, 0.0, 4.0)
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	k.add(fire, Kit.cone(Vector3(0.62, 1.95, -6.9), Vector3(0.62, 1.95, -9.0), 0.33, 0.03, 14), true)
	return _craft("Jet", [chassis, gear, k.node("flame", Transform3D(Basis(), Vector3(0, 1.95, -6.9)))])


func _craft(name: String, parts: Array) -> Node3D:
	var root := Node3D.new()
	root.name = name
	for p in parts:
		root.add_child(p)
	return root


func _bizjet() -> Node3D:
	var k := Kit.new()
	k.add(paint2, Kit.loft([[-7.2, 2.7, 0.12, 0.14, 0.1], [-5.4, 2.45, 0.6, 0.6, 0.55], [-3.0, 2.15, 0.98, 0.98, 0.95], [0.0, 2.1, 1.05, 1.05, 1.02], [3.4, 2.1, 1.03, 1.03, 1.0], [5.2, 2.0, 0.85, 0.78, 0.85], [6.5, 1.8, 0.48, 0.42, 0.5], [7.2, 1.68, 0.05, 0.05, 0.05]]))
	k.add(paint, Kit.loft([[-6.0, 2.1, 0.32, 0.12, 0.2], [-3.0, 1.75, 0.94, 0.22, 0.6], [0.0, 1.62, 1.0, 0.22, 0.58], [3.4, 1.62, 0.98, 0.22, 0.56], [5.2, 1.58, 0.8, 0.2, 0.48], [6.4, 1.5, 0.44, 0.1, 0.26]]))
	# Cockpit- und Kabinenfenster
	k.add(window, Kit.loft([[4.35, 2.5, 0.8, 0.36, 0.05, 2.0], [5.0, 2.42, 0.77, 0.32, 0.08, 2.0], [5.75, 2.2, 0.55, 0.2, 0.05, 2.0]]))
	for i in 7:
		k.add(window, Kit.loft([[3.05 - i * 0.85, 2.38, 0.02, 0.05, 0.05], [3.25 - i * 0.85, 2.38, 0.03, 0.17, 0.17, 3.0], [3.45 - i * 0.85, 2.38, 0.02, 0.05, 0.05]], 1.005), true)
	k.add(metal, Kit.box(Vector3(0.02, 1.5, 0.03), Vector3(1.03, 1.95, 4.0)))
	# Flügel mit Winglets, T-Leitwerk
	k.add(paint2, Kit.wing([Vector3(0.7, 1.5, 0.9), 3.2, 0.36], [Vector3(7.0, 1.95, -2.2), 1.15, 0.12]), true)
	k.add(paint, Kit.wing([Vector3(6.98, 1.94, -2.2), 1.15, 0.1], [Vector3(7.35, 3.1, -3.0), 0.55, 0.05]), true)
	k.add(paint, Kit.wing([Vector3(0.0, 2.75, -4.1), 2.7, 0.26], [Vector3(0.001, 5.3, -6.2), 1.5, 0.14]))
	k.add(paint2, Kit.wing([Vector3(0.0, 5.3, -6.1), 1.5, 0.16], [Vector3(2.7, 5.4, -7.0), 0.75, 0.07]), true)
	# Triebwerke am Heck
	k.add(paint2, Kit.loft([[-5.0, 2.65, 0.3, 0.3, 0.3], [-4.0, 2.65, 0.47, 0.47, 0.47], [-2.9, 2.65, 0.5, 0.5, 0.5], [-2.2, 2.65, 0.44, 0.44, 0.44]], 1.6), true)
	k.add(black, Kit.cone(Vector3(1.6, 2.65, -2.21), Vector3(1.6, 2.65, -2.17), 0.37, 0.37), true)
	k.add(metal, Kit.cone(Vector3(1.6, 2.65, -4.9), Vector3(1.6, 2.65, -5.3), 0.28, 0.18), true)
	k.add(paint2, Kit.box(Vector3(0.8, 0.14, 1.4), Vector3(1.05, 2.6, -3.6)), true)
	k.add(tail, Kit.ball(Vector3(7.05, 1.97, -2.3), Vector3(0.06, 0.05, 0.1)))
	k.add(sig, Kit.ball(Vector3(-7.05, 1.97, -2.3), Vector3(0.06, 0.05, 0.1)))
	var chassis := k.node("chassis")
	_gear(k, 0.0, 5.0, 1.5, 0.3, false)
	_gear(k, 1.7, -1.2, 1.6, 0.4, true)
	return _craft("Privatjet", [chassis, k.node("gear")])


func _seaplane() -> Node3D:
	var k := Kit.new()
	var y := 2.5
	k.add(paint, Kit.loft([[-4.9, y + 0.35, 0.08, 0.12, 0.1], [-3.0, y + 0.15, 0.35, 0.38, 0.4, 2.4], [-0.8, y, 0.62, 0.72, 0.62, 2.8], [1.0, y, 0.68, 0.78, 0.68, 3.0], [1.9, y - 0.08, 0.64, 0.55, 0.6, 2.8], [3.0, y - 0.12, 0.52, 0.42, 0.5, 2.4], [3.55, y - 0.12, 0.36, 0.32, 0.36]]))
	k.add(paint2, Kit.loft([[-4.4, y + 0.26, 0.17, 0.05, 0.05, 3.0], [-0.8, y - 0.08, 0.635, 0.07, 0.07, 6.0], [1.0, y - 0.08, 0.695, 0.07, 0.07, 6.0], [3.0, y - 0.16, 0.535, 0.06, 0.06, 6.0], [3.5, y - 0.16, 0.38, 0.04, 0.04, 4.0]]))
	# Fenster: Frontscheibe und Seiten
	k.add(window, Kit.loft([[1.1, y + 0.45, 0.6, 0.31, 0.08, 3.0], [1.7, y + 0.4, 0.59, 0.24, 0.1, 3.0], [2.15, y + 0.25, 0.5, 0.12, 0.1, 2.6]]))
	for z in [0.55, -0.35, -1.2]:
		k.add(window, Kit.loft([[z - 0.36, y + 0.33, 0.02, 0.16, 0.13, 5.0], [z + 0.36, y + 0.33, 0.02, 0.2, 0.15, 5.0]], 0.665 if z > -1.0 else 0.6, 1), true)
	# Hochgesetzter Flügel mit Streben
	k.add(paint2, Kit.wing([Vector3(0.0, y + 0.82, 1.15), 1.75, 0.26], [Vector3(6.6, y + 1.05, 1.0), 1.35, 0.14]), true)
	k.add(paint, Kit.wing([Vector3(5.6, y + 1.016, 1.025), 1.42, 0.17], [Vector3(6.65, y + 1.053, 1.0), 1.37, 0.155]), true)
	k.add(metal, Kit.tube([Vector3(0.62, y - 0.45, 0.4), Vector3(3.3, y + 0.86, 0.45)], 0.045), true)
	k.add(paint2, Kit.wing([Vector3(0.1, y + 0.4, -3.8), 1.15, 0.14], [Vector3(2.2, y + 0.45, -4.1), 0.8, 0.07]), true)
	k.add(paint, Kit.wing([Vector3(0.0, y + 0.4, -3.3), 1.75, 0.16], [Vector3(0.001, y + 2.0, -4.4), 0.95, 0.09]))
	# Zwei Schwimmer mit Streben
	k.add(paint2, Kit.loft([[-3.3, 0.62, 0.1, 0.1, 0.1, 2.5], [-1.6, 0.52, 0.33, 0.22, 0.32, 2.8], [0.6, 0.5, 0.4, 0.24, 0.44, 2.8], [2.4, 0.56, 0.36, 0.2, 0.4, 2.5], [3.6, 0.78, 0.06, 0.05, 0.08]], 1.45), true)
	k.add(paint, Kit.loft([[-3.0, 0.7, 0.14, 0.06, 0.04, 3.0], [-1.6, 0.72, 0.29, 0.04, 0.04, 3.0], [0.6, 0.72, 0.35, 0.04, 0.04, 3.0], [2.4, 0.73, 0.31, 0.04, 0.04, 3.0], [3.4, 0.81, 0.09, 0.03, 0.03, 3.0]], 1.45), true)
	for z in [1.7, -1.0]:
		k.add(metal, Kit.tube([Vector3(1.45, 0.7, z), Vector3(0.5, y - 0.5, z - 0.1)], 0.045), true)
		k.add(metal, Kit.tube([Vector3(-1.45, 0.72, z), Vector3(1.45, 0.72, z)], 0.035))
	k.add(metal, Kit.tube([Vector3(1.45, 0.7, 1.7), Vector3(0.5, y - 0.5, -1.0)], 0.03), true)
	k.add(rubber, Kit.torus(Vector3(1.45, 0.2, 0.2), 0.13, 0.07, 0.07, 16, 8), true)
	k.add(tail, Kit.ball(Vector3(6.65, y + 1.05, 0.9), Vector3(0.05, 0.05, 0.1)))
	k.add(sig, Kit.ball(Vector3(-6.65, y + 1.05, 0.9), Vector3(0.05, 0.05, 0.1)))
	k.add(black, Kit.tube([Vector3(0.3, y - 0.5, 3.0), Vector3(0.36, y - 0.62, 2.5)], 0.06), true)
	var chassis := k.node("chassis")
	var hub := Vector3(0, y - 0.12, 3.62)
	k.add(chrome, Kit.loft([[3.5, y - 0.12, 0.2, 0.2, 0.2], [3.75, y - 0.12, 0.15, 0.15, 0.15], [3.98, y - 0.12, 0.02, 0.02, 0.02]]))
	for i in 3:
		var b := Basis(Vector3.BACK, TAU * i / 3.0)
		var blade := PackedVector3Array()
		for v in Kit.box(Vector3(0.17, 1.15, 0.035), Vector3(0, 0.68, 0), Vector3(0, 0.45, 0), 0.7):
			blade.append(hub + b * v)
		k.add(black, blade)
	return _craft("Wasserflugzeug", [chassis, k.node("prop", Transform3D(Basis(), hub))])


func _heli() -> Node3D:
	var k := Kit.new()
	# Kabine: unten Lack, oben Glaskanzel
	k.add(paint, Kit.loft([[-1.9, 1.75, 0.35, 0.4, 0.35, 2.4], [-1.1, 1.6, 0.8, 0.7, 0.75, 2.5], [0.1, 1.35, 0.92, 0.3, 0.62, 2.7], [1.3, 1.2, 0.86, 0.14, 0.48, 2.6], [2.3, 1.12, 0.5, 0.1, 0.28, 2.3], [2.85, 1.12, 0.05, 0.04, 0.04]]))
	k.add(glass, Kit.loft([[-0.75, 1.65, 0.8, 0.72, 0.4, 2.4], [0.2, 1.55, 0.88, 0.85, 0.35, 2.4], [1.2, 1.4, 0.82, 0.8, 0.3, 2.3], [2.1, 1.2, 0.58, 0.5, 0.2, 2.2], [2.75, 1.13, 0.08, 0.06, 0.04]]))
	k.add(paint, Kit.loft([[-1.6, 2.2, 0.3, 0.2, 0.3, 2.6], [-0.9, 2.3, 0.5, 0.3, 0.3, 2.8], [0.2, 2.38, 0.42, 0.2, 0.14, 2.8], [0.8, 2.3, 0.12, 0.05, 0.06, 2.4]]))
	k.add(black, Kit.tube([Vector3(0.86, 1.4, 0.35), Vector3(0.78, 2.05, 0.3), Vector3(0.4, 2.35, 0.25)], 0.035), true)
	k.add(black, Kit.tube([Vector3(0, 1.25, 2.55), Vector3(0, 1.85, 1.8), Vector3(0, 2.28, 0.7)], 0.03))
	k.add(seat, Kit.box(Vector3(0.5, 0.75, 0.14), Vector3(0.4, 1.75, -0.28), Vector3(-0.12, 0, 0)), true)
	k.add(seat, Kit.box(Vector3(0.5, 0.14, 0.5), Vector3(0.4, 1.42, 0.0)), true)
	k.add(black, Kit.box(Vector3(0.9, 0.3, 0.25), Vector3(0, 1.42, 1.35), Vector3(-0.4, 0, 0)))
	# Heckausleger mit Leitwerk
	k.add(paint, Kit.loft([[-6.3, 2.15, 0.1, 0.1, 0.1], [-4.0, 1.98, 0.16, 0.17, 0.17], [-1.7, 1.8, 0.33, 0.35, 0.32]]))
	k.add(paint2, Kit.wing([Vector3(0.0, 2.1, -5.6), 0.85, 0.12], [Vector3(0.001, 3.35, -6.4), 0.5, 0.06]))
	k.add(paint2, Kit.wing([Vector3(0.001, 2.1, -5.7), 0.7, 0.1], [Vector3(0.0, 1.35, -6.2), 0.4, 0.05]))
	k.add(paint2, Kit.wing([Vector3(0.1, 2.05, -4.7), 0.6, 0.08], [Vector3(1.0, 2.05, -4.85), 0.42, 0.05]), true)
	k.add(paint2, Kit.loft([[-1.8, 1.62, 0.55, 0.05, 0.05, 4.0], [-1.0, 1.42, 0.82, 0.06, 0.06, 4.0], [0.1, 1.14, 0.925, 0.06, 0.06, 4.0], [1.3, 1.02, 0.85, 0.05, 0.05, 4.0], [2.2, 1.0, 0.5, 0.04, 0.04, 3.0]]))
	k.add(metal, Kit.cone(Vector3(0.3, 2.35, -1.3), Vector3(0.4, 2.45, -1.8), 0.12, 0.14), true)
	k.add(metal, Kit.cone(Vector3(0, 2.5, -0.35), Vector3(0, 2.95, -0.35), 0.1, 0.06))
	# Kufen
	k.add(black, Kit.tube([Vector3(1.05, 0.3, 2.1), Vector3(1.05, 0.08, 1.8), Vector3(1.05, 0.05, 1.4), Vector3(1.05, 0.05, -1.5)], 0.05), true)
	for z in [0.9, -0.9]:
		k.add(black, Kit.tube([Vector3(1.05, 0.06, z), Vector3(0.75, 0.75, z), Vector3(0.4, 0.95, z)], 0.04), true)
	k.add(head, Kit.ball(Vector3(0, 0.82, 1.7), Vector3(0.12, 0.08, 0.12)))
	k.add(tail, Kit.ball(Vector3(0, 1.98, 0.0) + Vector3(0, 0.62, -0.75), Vector3(0.06, 0.06, 0.06)))
	var chassis := k.node("chassis")
	var hub := Vector3(0, 2.98, -0.35)
	k.add(metal, Kit.cone(hub - Vector3(0, 0.08, 0), hub + Vector3(0, 0.1, 0), 0.17, 0.12))
	for i in 4:
		var b := Basis(Vector3.UP, TAU * i / 4.0)
		var blade := PackedVector3Array()
		for v in Kit.box(Vector3(0.28, 0.035, 4.6), Vector3(0, 0.02, 2.45), Vector3(0, 0, 0.08)):
			blade.append(hub + b * (v - Vector3(0, v.z * v.z * 0.006, 0)))
		k.add(black, blade)
	var rotor := k.node("rotor", Transform3D(Basis(), hub))
	var th := Vector3(0.16, 2.2, -6.25)
	for i in 4:
		var b2 := Basis(Vector3.RIGHT, TAU * i / 4.0)
		var bl := PackedVector3Array()
		for v in Kit.box(Vector3(0.025, 0.72, 0.12), Vector3(0, 0.4, 0)):
			bl.append(th + b2 * v)
		k.add(paint2, bl)
	k.add(metal, Kit.cone(th - Vector3(0.1, 0, 0), th + Vector3(0.06, 0, 0), 0.06, 0.05))
	return _craft("Hubschrauber", [chassis, rotor, k.node("tailrotor", Transform3D(Basis(), th))])
