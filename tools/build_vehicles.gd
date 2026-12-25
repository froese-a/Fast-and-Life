extends SceneTree
## Baut Motorräder, Jetski, Jets, Hubschrauber und Wasserflugzeug aus Code und speichert sie als .glb.
## Alle Formen sind selbst entworfen (keine fremden Modelle, keine echten Marken).
## Aufruf (Ergebnis liegt im Repo):  godot --headless -s tools/build_vehicles.gd
## Nur Motorboot, Polizeiboot, Sportboot und Yacht:  ... -s tools/build_vehicles.gd -- boote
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
var teak := _mat("Teak", Color(0.5, 0.32, 0.18), 0.7, 0.0)
var carpet := _mat("Carpet", Color(0.2, 0.21, 0.23), 0.95, 0.0)
var cream := _mat("Cushion", Color(0.78, 0.72, 0.62), 0.7, 0.0)
var blue := _mat("PoliceBlue", Color(0.03, 0.12, 0.42), 0.25, 0.2)
var green := _mat("NavGreen", Color(0.03, 0.5, 0.15), 0.1, 0.0, 0.5)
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
	if "boote" in OS.get_cmdline_user_args():
		_boats()
		quit()
		return
	for d in [BIKES, CRAFT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	_save(_sport(), BIKES + "sport.glb")
	_save(_cruiser(), BIKES + "cruiser.glb")
	_save(_enduro(), BIKES + "enduro.glb")
	_save(_jetski(), CRAFT + "jetski.glb")
	_boats()
	_save(_jet(), CRAFT + "jet.glb")
	_save(_bizjet(), CRAFT + "bizjet.glb")
	_save(_heli(), CRAFT + "heli.glb")
	_save(_seaplane(), CRAFT + "seaplane.glb")
	quit()


func _boats() -> void:
	_save(_motorboat(), CRAFT + "motorboat.glb")
	_save(_policeboat(), CRAFT + "policeboat.glb")
	_save(_speedboat(), CRAFT + "speedboat.glb")
	_save(_yacht(), CRAFT + "yacht.glb")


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


# ---------------------------------------------------------------- Boote (y = 0 ist die Wasserlinie)

## Bootsrumpf mit Kiel, Kimmkante und ausgestellten Bordwänden.
## stations: [z, halbe Breite oben, Höhe der Bordkante, halbe Breite an der Kimm, Höhe der Kimm, Höhe des Kiels], von hinten nach vorn
## bands: Farben der Bordwand von unten nach oben: [Anteil bis (0..1), Material]
## zones: Aufteilung innen, lückenlos von hinten nach vorn: {to (z), floor (Höhe, fehlt = Deck), mat, rim (Breite der Bordkante), camber (Wölbung des Decks)}
func _hull(k: Kit, stations: Array, bands: Array, zones: Array, bottom: Material, rail: Material) -> Array:
	# Dichte Tabelle der Spanten
	var ribs := []
	for i in stations.size() - 1:
		for j in 6:
			var s := []
			for q in 6:
				s.append(cubic_interpolate(stations[i][q], stations[i + 1][q], stations[maxi(i - 1, 0)][q], stations[mini(i + 2, stations.size() - 1)][q], j / 6.0))
			ribs.append(s)
	ribs.append(stations[-1])
	var away := func(p: Vector3) -> Vector3: return p - Vector3(0, _rib(ribs, p.z)[2] + 0.1, p.z)
	var up := func(_p: Vector3) -> Vector3: return Vector3.UP
	var aft := func(_p: Vector3) -> Vector3: return Vector3.FORWARD
	# Unterseite mit einer Längsstufe
	var lines := []
	for s in ribs:
		lines.append([Vector3(0, s[5], s[0]), Vector3(s[3] * 0.5, lerpf(s[5], s[4], 0.46), s[0]), Vector3(s[3] * 0.54, lerpf(s[5], s[4], 0.46), s[0]), Vector3(s[3], s[4], s[0])])
	k.add_open(bottom, Kit.sheet(lines), away, true, 20.0)
	k.add_open(bottom, _to_center(lines[0]), aft, true)
	# Bordwand in Farbstreifen
	var t0 := 0.0
	for b in bands:
		lines = []
		for s in ribs:
			var l := []
			for j in 5:
				l.append(_side(s, lerpf(t0, b[0], j / 4.0)))
			lines.append(l)
		k.add_open(b[1], Kit.sheet(lines), away, true)
		k.add_open(b[1], _to_center(lines[0]), aft, true)
		t0 = b[0]
	# Scheuerleiste rundum
	var edge := []
	for s in ribs:
		edge.append(Vector3(s[1] + 0.012, s[2] - 0.045, s[0]))
	k.add(rail, Kit.tube(edge, 0.036, 6), true)
	k.add(rail, Kit.tube([edge[0], Vector3(0, edge[0].y, edge[0].z - 0.01)], 0.036, 6), true)
	# Deck und offene Bereiche
	var z0: float = ribs[0][0]
	for i in zones.size():
		var zo: Dictionary = zones[i]
		var zs := []
		for j in 13:
			zs.append(lerpf(z0, zo.to, j / 12.0))
		if not zo.has("floor"):
			var c: float = zo.get("camber", 0.0)
			lines = []
			for z in zs:
				var s := _rib(ribs, z)
				var l := []
				for j in 7:
					l.append(Vector3(s[1] * j / 6.0, _deck_y(s, j / 6.0, c), z))
				lines.append(l)
			k.add_open(zo.mat, Kit.sheet(lines), up, true)
		else:
			var rim: float = zo.get("rim", 0.15)
			var tops := []
			var walls := []
			var floors := []
			for z in zs:
				var s := _rib(ribs, z)
				var x: float = s[1] - rim
				tops.append([Vector3(s[1], s[2], z), Vector3(s[1] - rim * 0.5, s[2] + 0.025, z), Vector3(x, s[2], z)])
				walls.append([Vector3(x, s[2], z), Vector3(x - 0.03, zo.floor, z)])
				floors.append([Vector3(x - 0.03, zo.floor, z), Vector3(0, zo.floor, z)])
			k.add_open(paint2, Kit.sheet(tops), up, true)
			k.add_open(zo.get("wall", paint2), Kit.sheet(walls), func(_p: Vector3) -> Vector3: return Vector3.LEFT, true)
			k.add_open(zo.mat, Kit.sheet(floors), up, true)
			# Schotten vorn und hinten bis zum Deck dahinter
			for e in [[z0, i - 1, Vector3.BACK], [zo.to, i + 1, Vector3.FORWARD]]:
				var s := _rib(ribs, e[0])
				var c2: float = zones[e[1]].get("camber", 0.0)
				var top: float = zones[e[1]].get("floor", -99.0)
				var lo := []
				var hi := []
				for j in 7:
					var x: float = (s[1] - rim) * j / 6.0
					lo.append(Vector3(x, zo.floor, e[0]))
					hi.append(Vector3(x, maxf(top, zo.floor) if top > -90.0 else _deck_y(s, x / s[1], c2), e[0]))
				k.add_open(paint2, Kit.sheet([lo, hi]), func(_p: Vector3) -> Vector3: return e[2], true)
		z0 = zo.to
	return ribs


## Spant an der Stelle z
static func _rib(ribs: Array, z: float) -> Array:
	for i in ribs.size() - 1:
		if z <= ribs[i + 1][0]:
			var t := clampf((z - ribs[i][0]) / maxf(ribs[i + 1][0] - ribs[i][0], 0.0001), 0.0, 1.0)
			var out := []
			for q in 6:
				out.append(lerpf(ribs[i][q], ribs[i + 1][q], t))
			out[0] = z
			return out
	return ribs[-1]


## Punkt auf der Bordwand: t = 0 an der Kimm, 1 an der Bordkante. Vorn lädt sie nach oben aus.
static func _side(s: Array, t: float) -> Vector3:
	var flare := clampf((s[1] - s[3]) * 2.0, 0.0, 0.9)
	return Vector3(lerpf(s[3] + 0.03, s[1], pow(t, 1.0 + flare)), lerpf(s[4], s[2], t), s[0])


static func _deck_y(s: Array, f: float, camber: float) -> float:
	return s[2] + camber * (1.0 - f * f) * clampf(s[1] * 1.6, 0.0, 1.0)


static func _to_center(line: Array) -> PackedVector3Array:
	return Kit.sheet([line, line.map(func(p: Vector3) -> Vector3: return Vector3(0, p.y, p.z))])


## Linie auf der Bordkante von z0 bis z1, um in nach innen und up nach oben versetzt (Reling, Beschläge)
func _along(ribs: Array, z0: float, z1: float, inset: float, up: float, n := 10) -> Array:
	var out := []
	for i in n + 1:
		var s := _rib(ribs, lerpf(z0, z1, float(i) / n))
		out.append(Vector3(maxf(s[1] - inset, 0.02), s[2] + up, s[0]))
	return out


## Reling aus Chromrohr mit Stützen, vorn geschlossen
func _railing(k: Kit, ribs: Array, z0: float, z1: float, h: float, posts: int, r := 0.016) -> void:
	var top := _along(ribs, z0, z1, 0.1, h)
	k.add(chrome, Kit.tube([_along(ribs, z0 - 0.15, z0, 0.1, 0.0, 1)[0]] + top + [Vector3(0, top[-1].y, top[-1].z + 0.04)], r, 6), true)
	for i in posts:
		var z := lerpf(z0, z1, (i + 0.5) / posts)
		k.add(chrome, Kit.tube([_along(ribs, z, z, 0.1, 0.0, 1)[0], _along(ribs, z, z, 0.1, h, 1)[0]], r * 0.8, 6), true)


## Klampe zum Festmachen
func _cleat(k: Kit, p: Vector3) -> void:
	k.add(chrome, Kit.tube([p + Vector3(0, 0.05, -0.1), p + Vector3(0, 0.05, 0.1)], 0.014, 6), true)
	k.add(chrome, Kit.cone(p, p + Vector3(0, 0.05, 0), 0.03, 0.018, 8), true)


## Gebogene Frontscheibe mit Rahmen. half: halbe Breite, z: Mitte vorn, bend: Enden so weit hinten, h: Höhe, rake: Neigung nach hinten
func _windscreen(k: Kit, half: float, z: float, bend: float, base: Callable, h: float, rake: float) -> void:
	var lo := []
	var hi := []
	for i in 15:
		var f := i / 7.0 - 1.0
		var g := pow(absf(f), 2.6)
		var zz := z - bend * g
		lo.append(Vector3(half * f, base.call(half * f, zz), zz))
		hi.append(Vector3(half * f * 0.95, base.call(half * f, zz) + h * (1.0 - 0.3 * g), zz - rake * (1.0 - 0.3 * g)))
	var pane := Kit.sheet([lo, hi])
	var front := func(p: Vector3) -> Vector3: return Vector3(p.x * 0.6, 0.4, 1.0)
	k.add_open(glass, pane, front)
	k.add_open(glass, pane, func(p: Vector3) -> Vector3: return -front.call(p))
	k.add(chrome, Kit.tube(hi, 0.016, 6))
	k.add(black, Kit.tube(lo, 0.02, 6))
	for i in [0, 5, 9, 14]:
		k.add(chrome, Kit.tube([lo[i], hi[i]], 0.013, 6))


## Umriss einer Kajüte: hinten gerade, vorn rund. w: halbe Breite, z0/z1: hinten/vorn, r: Länge der Rundung
static func _plan(w: float, z0: float, z1: float, r: float, y: float) -> Array:
	var out := [Vector3(0, y, z0), Vector3(w * 0.5, y, z0), Vector3(w - 0.06, y, z0), Vector3(w, y, z0 + 0.08)]
	for i in 4:
		out.append(Vector3(w, y, lerpf(z0 + 0.1, z1 - r, (i + 1) / 4.0)))
	for i in range(1, 9):
		var a := PI * 0.5 * i / 8.0
		out.append(Vector3(w * pow(cos(a), 0.62) if i < 8 else 0.0, y, z1 - r + r * pow(sin(a), 0.8)))
	return out


## Wand zwischen zwei Umrissen, von außen und innen sichtbar
func _wall(k: Kit, mat: Material, lo: Array, hi: Array, from := 0) -> void:
	var c := Vector3(0, 0, (lo[0].z + lo[-1].z) * 0.5)
	var t := Kit.sheet([lo.slice(from), hi.slice(from)])
	k.add_open(mat, t, func(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z - c.z), true)
	k.add_open(mat, t, func(p: Vector3) -> Vector3: return Vector3(-p.x, 0, c.z - p.z), true)


## Flache Platte mit rundem Umriss (Dach): Ober- und Unterseite plus Kante
func _slab(k: Kit, mat: Material, plan: Array, h: float, dome := 0.05) -> void:
	var rows := []
	for f in [1.0, 0.8, 0.5, 0.0]:
		rows.append(plan.map(func(p: Vector3) -> Vector3:
			var m := Vector3(0, p.y, (plan[0].z + plan[-1].z) * 0.5)
			var q := m.lerp(p, f)
			return Vector3(q.x, p.y + h + dome * (1.0 - f * f), q.z)))
	k.add_open(mat, Kit.sheet(rows), func(_p: Vector3) -> Vector3: return Vector3.UP, true)
	var low := plan.map(func(p: Vector3) -> Vector3: return Vector3(0, p.y, p.z))
	k.add_open(mat, Kit.sheet([plan, low]), func(_p: Vector3) -> Vector3: return Vector3.DOWN, true)
	var c: float = (plan[0].z + plan[-1].z) * 0.5
	k.add_open(mat, Kit.sheet([plan, rows[0]]), func(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z - c), true)


## Außenborder: Haube, Schaft, Antiventilationsplatte, Getriebe und Schraube
func _outboard(k: Kit, at: Vector3, s: float, both: bool) -> void:
	var x := at.x
	var y := at.y
	var z := at.z
	var cowl := func(zz: float, yy: float, w: float, u: float, d: float) -> Array: return [z + zz * s, y + yy * s, w * s, u * s, d * s, 3.2]
	k.add(black, Kit.loft([cowl.call(-0.42, 0.42, 0.1, 0.12, 0.22), cowl.call(-0.3, 0.46, 0.18, 0.2, 0.3), cowl.call(0.0, 0.5, 0.2, 0.22, 0.32), cowl.call(0.22, 0.48, 0.15, 0.17, 0.28), cowl.call(0.28, 0.46, 0.09, 0.1, 0.2)], x), both)
	k.add(paint, Kit.loft([cowl.call(-0.34, 0.5, 0.172, 0.035, 0.035), cowl.call(0.0, 0.54, 0.207, 0.035, 0.035), cowl.call(0.22, 0.52, 0.155, 0.03, 0.03)], x), both)
	k.add(chrome, Kit.box(Vector3(0.405, 0.012, 0.36) * s, Vector3(x, y + 0.36 * s, z - 0.08 * s)), both)
	k.add(black, Kit.box(Vector3(0.13, 0.75, 0.26) * s, Vector3(x, y - 0.12 * s, z - 0.06 * s), Vector3.ZERO, 1.2), both)
	k.add(black, Kit.box(Vector3(0.24, 0.02, 0.44) * s, Vector3(x, y - 0.42 * s, z - 0.12 * s)), both)
	k.add(black, Kit.loft([[z - 0.34 * s, y - 0.68 * s, 0.04 * s, 0.04 * s, 0.04 * s], [z - 0.1 * s, y - 0.68 * s, 0.065 * s, 0.065 * s, 0.065 * s], [z + 0.16 * s, y - 0.68 * s, 0.01 * s, 0.01 * s, 0.01 * s]], x), both)
	for i in 3:
		var a := TAU * i / 3.0
		k.add(metal, Kit.box(Vector3(0.085, 0.14, 0.012) * s, Vector3(x, y - 0.68 * s, z - 0.36 * s) + Vector3(sin(a), cos(a), 0) * 0.1 * s, Vector3(0, 0.5, -a)), both)
	k.add(metal, Kit.box(Vector3(0.22, 0.34, 0.16) * s, Vector3(x, y + 0.05 * s, z + 0.24 * s)), both)


## Steuerrad mit drei Speichen, Mitte c, zum Fahrer geneigt
func _wheel_boat(k: Kit, c: Vector3, r: float) -> void:
	var b := Basis(Vector3.RIGHT, -0.5)
	var pts := []
	for i in 17:
		var a := TAU * i / 16.0
		pts.append(c + b * Vector3(cos(a) * r, sin(a) * r, 0))
	k.add(rubber, Kit.tube(pts, 0.018, 6))
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		k.add(chrome, Kit.tube([c, c + b * Vector3(cos(a) * r, sin(a) * r, 0)], 0.01, 5))
	k.add(black, Kit.tube([c + b * Vector3(0, 0, -0.02), c + b * Vector3(0, 0, 0.22)], 0.035, 8))


## Bootssessel: Sockel, Sitz, Lehne, Seitenwangen
func _chair(k: Kit, p: Vector3, floor_y: float, mat: Material, both: bool, w := 0.52) -> void:
	k.add(chrome, Kit.cone(Vector3(p.x, floor_y, p.z), Vector3(p.x, p.y - 0.08, p.z), 0.07, 0.06, 10), both)
	k.add(mat, Kit.loft([[p.z - 0.26, p.y, w * 0.46, 0.07, 0.09, 4.0], [p.z, p.y, w * 0.5, 0.06, 0.09, 4.0], [p.z + 0.28, p.y + 0.01, w * 0.46, 0.05, 0.08, 4.0]], p.x), both)
	var b := []
	for q in [[0.0, 0.46, 0.08], [0.25, 0.5, 0.08], [0.5, 0.48, 0.06], [0.62, 0.36, 0.04]]:
		b.append(_flat_ring(Vector3(p.x, p.y + q[0], p.z - 0.27 - q[0] * 0.2), w * q[1], q[2]))
	k.add(mat, Kit.skin(b), both)
	k.add(paint, Kit.box(Vector3(w * 0.5, 0.03, 0.02), Vector3(p.x, p.y + 0.46, p.z - 0.29)), both)


## Waagerechter, abgerundeter Querschnitt (Lehnen, Polster)
static func _flat_ring(c: Vector3, hx: float, hz: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 16:
		var a := TAU * i / 16.0
		out.append(c + Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.5) * hx, 0, signf(sin(a)) * pow(absf(sin(a)), 0.7) * hz))
	return out


## Bank mit Polster und Lehne quer im Boot
func _bench(k: Kit, z: float, y: float, floor_y: float, half: float, mat: Material) -> void:
	k.add(paint2, Kit.box(Vector3(half * 2.0, y - floor_y - 0.08, 0.5), Vector3(0, (y + floor_y - 0.08) * 0.5, z)))
	for sx in [-1.0, 1.0]:
		k.add(mat, Kit.loft([[z - 0.26, y, half * 0.47, 0.06, 0.09, 5.0], [z + 0.28, y, half * 0.47, 0.05, 0.09, 5.0]], sx * half * 0.5))
		k.add(mat, Kit.skin([_flat_ring(Vector3(sx * half * 0.5, y, z - 0.24), half * 0.47, 0.08), _flat_ring(Vector3(sx * half * 0.5, y + 0.36, z - 0.31), half * 0.47, 0.07), _flat_ring(Vector3(sx * half * 0.5, y + 0.41, z - 0.32), half * 0.42, 0.04)]))


## Positionslichter am Bug: links rot, rechts grün
func _nav_lights(k: Kit, p: Vector3) -> void:
	k.add(tail, Kit.ball(p, Vector3(0.035, 0.03, 0.06), 8))
	k.add(green, Kit.ball(Vector3(-p.x, p.y, p.z), Vector3(0.035, 0.03, 0.06), 8))


## Offenes Motorboot, 5,7 m: Leihboote und Ausflugsboote
func _motorboat() -> Node3D:
	var k := Kit.new()
	var ribs := _hull(k, [[-2.55, 1.02, 0.66, 0.9, 0.04, -0.26], [-1.2, 1.1, 0.68, 0.96, 0.04, -0.32], [0.4, 1.1, 0.73, 0.92, 0.06, -0.33], [1.6, 0.92, 0.82, 0.66, 0.14, -0.28], [2.4, 0.56, 0.92, 0.3, 0.3, -0.1], [2.85, 0.24, 0.99, 0.09, 0.55, 0.3], [3.08, 0.03, 1.03, 0.015, 0.9, 0.82]],
		[[0.16, paint2], [0.72, paint], [0.8, paint2], [1.0, paint]],
		[{"to": -2.1, "mat": paint2}, {"to": 0.75, "floor": 0.27, "mat": teak, "rim": 0.17}, {"to": 3.08, "mat": paint2, "camber": 0.09}], black, rubber)
	var deck := func(x: float, z: float) -> float:
		var s := _rib(ribs, z)
		return _deck_y(s, minf(absf(x) / s[1], 1.0), 0.09 if z > 0.75 else 0.0)
	_windscreen(k, 0.92, 1.15, 0.75, deck, 0.42, 0.22)
	# Steuerstand links, Ablage rechts
	k.add(paint2, Kit.box(Vector3(0.62, 0.42, 0.34), Vector3(0.46, 0.68, 0.62), Vector3.ZERO, 0.92), true)
	k.add(black, Kit.box(Vector3(0.5, 0.2, 0.03), Vector3(0.46, 0.8, 0.445), Vector3(0.35, 0, 0)))
	for x in [0.32, 0.46, 0.6]:
		k.add(chrome, Kit.cone(Vector3(x, 0.83, 0.445), Vector3(x, 0.835, 0.42), 0.05, 0.05, 12))
	_wheel_boat(k, Vector3(0.46, 0.8, 0.24), 0.17)
	_chair(k, Vector3(0.46, 0.66, -0.42), 0.27, cream, true)
	_bench(k, -1.78, 0.62, 0.27, 0.86, cream)
	# Luke und Polster auf dem Vordeck, Reling, Klampen, Lichter
	k.add(cream, Kit.loft([[1.35, 0.92, 0.42, 0.045, 0.06, 4.0], [1.8, 0.94, 0.36, 0.045, 0.06, 3.4], [2.2, 0.98, 0.2, 0.03, 0.06, 3.0]]))
	_railing(k, ribs, 1.5, 2.85, 0.22, 3)
	_cleat(k, _along(ribs, -1.9, -1.9, 0.08, 0.02, 1)[0])
	_cleat(k, _along(ribs, 1.25, 1.25, 0.12, 0.0, 1)[0])
	_nav_lights(k, _along(ribs, 2.6, 2.6, 0.06, 0.03, 1)[0])
	k.add(chrome, Kit.tube([Vector3(-0.8, 0.66, -2.3), Vector3(-0.8, 1.45, -2.3)], 0.012, 6))
	k.add(head, Kit.ball(Vector3(-0.8, 1.48, -2.3), Vector3(0.035, 0.045, 0.035), 8))
	_outboard(k, Vector3(0, 0.62, -2.86), 1.0, false)
	k.add(teak, Kit.box(Vector3(0.5, 0.05, 0.36), Vector3(0.66, 0.2, -2.72)), true)
	return _craft("Motorboot", [k.node("chassis")])


## Polizeiboot, 7,5 m: Steuerhaus mit Rundumsicht, zwei Außenborder, Blaulichtbalken (Lichter baut Boat)
func _policeboat() -> Node3D:
	var k := Kit.new()
	var ribs := _hull(k, [[-3.3, 1.2, 0.8, 1.06, 0.05, -0.32], [-1.5, 1.3, 0.83, 1.14, 0.05, -0.4], [0.6, 1.3, 0.9, 1.08, 0.08, -0.42], [2.2, 1.06, 1.02, 0.74, 0.2, -0.34], [3.2, 0.64, 1.14, 0.32, 0.4, -0.1], [3.75, 0.27, 1.22, 0.1, 0.68, 0.4], [4.02, 0.03, 1.27, 0.015, 1.1, 1.0]],
		[[0.14, black], [0.36, paint2], [0.7, blue], [1.0, paint2]],
		[{"to": -2.85, "mat": paint2}, {"to": 1.2, "floor": 0.36, "mat": carpet, "rim": 0.2}, {"to": 4.02, "mat": paint2, "camber": 0.08}], black, rubber)
	# Steuerhaus: Sockel, Scheiben, Dach
	var lo := _plan(0.95, -1.15, 1.75, 0.75, 0.8)
	var mid := _plan(0.93, -1.12, 1.62, 0.7, 1.28)
	var hi := _plan(0.84, -1.0, 1.05, 0.55, 2.02)
	_wall(k, paint2, lo, mid, 2)
	_wall(k, glass, mid, hi, 2)
	for i in [3, 5, 7, 11, 13]:
		k.add(paint2, Kit.tube([mid[i], hi[i]], 0.032, 6), true)
	k.add(black, Kit.tube(mid.slice(2), 0.02, 6), true)
	_slab(k, paint2, _plan(0.95, -1.35, 1.2, 0.6, 2.02), 0.09, 0.04)
	k.add(blue, Kit.tube(_plan(0.955, -1.35, 1.2, 0.6, 2.065), 0.03, 6), true)
	# Innen: Pult, Steuerrad, Sitze, Bildschirm
	k.add(black, Kit.box(Vector3(1.6, 0.6, 0.5), Vector3(0, 0.82, 0.82), Vector3.ZERO, 0.9))
	k.add(window, Kit.box(Vector3(0.42, 0.26, 0.03), Vector3(-0.1, 1.26, 0.62), Vector3(0.2, 0, 0)))
	_wheel_boat(k, Vector3(0.42, 1.1, 0.42), 0.18)
	_chair(k, Vector3(0.42, 0.92, -0.25), 0.36, seat, true)
	_bench(k, -2.45, 0.74, 0.36, 0.9, seat)
	# Balken fürs Blaulicht, Radar, Antennen, Suchscheinwerfer
	k.add(black, Kit.box(Vector3(1.24, 0.07, 0.24), Vector3(0, 2.17, 0.35)))
	k.add(paint2, Kit.cone(Vector3(0, 2.13, -0.75), Vector3(0, 2.3, -0.75), 0.1, 0.07, 10))
	k.add(paint2, Kit.loft([[-0.98, 2.36, 0.12, 0.05, 0.06, 2.6], [-0.75, 2.36, 0.26, 0.07, 0.06, 2.6], [-0.52, 2.36, 0.12, 0.05, 0.06, 2.6]]))
	k.add(paint2, Kit.tube([Vector3(0.7, 2.1, -1.15), Vector3(0.74, 2.62, -1.4)], 0.01, 5), true)
	k.add(metal, Kit.cone(Vector3(-0.6, 2.2, 0.8), Vector3(-0.6, 2.2, 0.98), 0.06, 0.085, 12))
	k.add(head, Kit.cone(Vector3(-0.6, 2.2, 0.98), Vector3(-0.6, 2.2, 0.99), 0.08, 0.07, 12))
	# Schlauchwulst am Bug als Fender, Reling, Klampen
	k.add(rubber, Kit.tube(_along(ribs, 2.0, 3.95, -0.03, -0.14), 0.09, 8), true)
	_railing(k, ribs, 1.9, 3.7, 0.4, 4, 0.02)
	_railing(k, ribs, -2.7, -1.4, 0.35, 2, 0.02)
	_cleat(k, _along(ribs, -2.95, -2.95, 0.12, 0.0, 1)[0])
	_cleat(k, _along(ribs, 1.6, 1.6, 0.1, 0.0, 1)[0])
	_nav_lights(k, _along(ribs, 3.3, 3.3, 0.06, 0.03, 1)[0])
	_outboard(k, Vector3(0.42, 0.74, -3.65), 1.1, true)
	return _craft("Polizeiboot", [k.node("chassis")])


## Sportboot, 8 m: langer Bug, tiefes Cockpit, zwei große Außenborder
func _speedboat() -> Node3D:
	var k := Kit.new()
	var ribs := _hull(k, [[-3.45, 1.1, 0.7, 0.96, 0.04, -0.3], [-1.6, 1.18, 0.7, 1.0, 0.04, -0.38], [0.4, 1.12, 0.73, 0.9, 0.08, -0.38], [2.1, 0.84, 0.79, 0.54, 0.19, -0.28], [3.3, 0.48, 0.85, 0.22, 0.36, 0.0], [4.1, 0.18, 0.89, 0.06, 0.58, 0.38], [4.5, 0.02, 0.91, 0.01, 0.82, 0.76]],
		[[0.2, paint2], [0.3, black], [0.86, paint], [1.0, black]],
		[{"to": -2.75, "mat": paint, "camber": 0.05}, {"to": 0.55, "floor": 0.28, "mat": carpet, "rim": 0.2, "wall": black}, {"to": 4.5, "mat": paint2, "camber": 0.12}], paint2, chrome)
	var deck := func(x: float, z: float) -> float:
		var s := _rib(ribs, z)
		return _deck_y(s, minf(absf(x) / s[1], 1.0), 0.12 if z > 0.55 else 0.0)
	_windscreen(k, 0.95, 1.15, 0.95, deck, 0.36, 0.34)
	# Farbige Streifen und Lufteinlässe auf dem langen Vordeck
	for w in [[0.1, 0.24], [0.29, 0.33]]:
		var lines := []
		for i in 13:
			var z := lerpf(1.3, 4.25, i / 12.0)
			var f: float = _rib(ribs, z)[1]
			lines.append([Vector3(f * w[0], deck.call(f * w[0], z) + 0.006, z), Vector3(f * w[1], deck.call(f * w[1], z) + 0.006, z)])
		k.add_open(paint, Kit.sheet(lines), func(_p: Vector3) -> Vector3: return Vector3.UP, true)
	# Cockpit
	k.add(black, Kit.box(Vector3(1.7, 0.26, 0.36), Vector3(0, 0.72, 0.42), Vector3(0.2, 0, 0), 0.92))
	for x in [0.3, 0.45, 0.6]:
		k.add(chrome, Kit.cone(Vector3(x, 0.8, 0.25), Vector3(x, 0.806, 0.225), 0.055, 0.055, 12))
	k.add(window, Kit.box(Vector3(0.36, 0.2, 0.02), Vector3(-0.1, 0.8, 0.23), Vector3(0.2, 0, 0)))
	_wheel_boat(k, Vector3(0.45, 0.78, 0.05), 0.17)
	_chair(k, Vector3(0.45, 0.62, -0.62), 0.28, seat, true, 0.6)
	_bench(k, -2.3, 0.6, 0.28, 0.9, seat)
	# Überrollbügel mit Flügel
	k.add(paint, Kit.tube([Vector3(1.03, 0.72, -2.2), Vector3(0.98, 1.25, -2.55), Vector3(0.8, 1.52, -2.75), Vector3(0, 1.58, -2.8)], 0.05, 10), true)
	k.add(black, Kit.box(Vector3(1.5, 0.03, 0.34), Vector3(0, 1.62, -2.82), Vector3(-0.12, 0, 0)))
	_railing(k, ribs, 2.6, 4.1, 0.13, 3, 0.013)
	_cleat(k, _along(ribs, -3.1, -3.1, 0.12, 0.02, 1)[0])
	_nav_lights(k, _along(ribs, 3.6, 3.6, 0.05, 0.02, 1)[0])
	_outboard(k, Vector3(0.42, 0.68, -3.8), 1.15, true)
	return _craft("Sportboot", [k.node("chassis")])


## Yacht mit Salon, 12,5 m lang und so flach, dass sie unter den Brücken durchpasst
func _yacht() -> Node3D:
	var k := Kit.new()
	var ribs := _hull(k, [[-5.7, 1.78, 1.02, 1.6, 0.06, -0.5], [-3.0, 1.95, 1.04, 1.74, 0.06, -0.62], [0.5, 1.95, 1.12, 1.66, 0.1, -0.66], [3.0, 1.55, 1.26, 1.08, 0.26, -0.56], [4.9, 0.9, 1.4, 0.44, 0.5, -0.2], [5.9, 0.36, 1.49, 0.13, 0.85, 0.5], [6.35, 0.03, 1.54, 0.015, 1.3, 1.15]],
		[[0.12, paint2], [0.8, paint], [0.86, chrome], [1.0, paint2]],
		[{"to": -5.3, "mat": teak}, {"to": -2.55, "floor": 0.66, "mat": teak, "rim": 0.26}, {"to": 1.9, "floor": 0.7, "mat": carpet, "rim": 0.5}, {"to": 6.35, "mat": paint2, "camber": 0.1}], black, chrome)
	# Fensterband im Rumpf, der Bordwand folgend
	for w in [[-3.4, -1.7], [-1.4, 0.3], [0.6, 2.0], [2.3, 3.4]]:
		var rows := []
		for i in 9:
			var s := _rib(ribs, lerpf(w[0], w[1], i / 8.0))
			var e := 0.12 * pow(absf(i / 4.0 - 1.0), 4.0)
			rows.append([_side(s, 0.47 + e) + Vector3(0.012, 0, 0), _side(s, 0.58) + Vector3(0.014, 0, 0), _side(s, 0.69 - e) + Vector3(0.012, 0, 0)])
		k.add_open(window, Kit.sheet(rows), func(_p: Vector3) -> Vector3: return Vector3.RIGHT, true)
	# Salon: Sockel, große Scheiben mit Pfosten, Dach mit Überstand übers Achterdeck
	var lo := _plan(1.45, -2.5, 3.1, 1.6, 1.08)
	var mid := _plan(1.42, -2.45, 2.85, 1.5, 1.52)
	var hi := _plan(1.24, -2.35, 1.55, 1.1, 2.3)
	_wall(k, paint2, lo, mid, 2)
	_wall(k, glass, mid, hi, 2)
	k.add(black, Kit.tube(mid.slice(2), 0.022, 6), true)
	for i in [3, 5, 6, 7, 11, 13]:
		k.add(paint2 if i < 8 else black, Kit.tube([mid[i], hi[i]], 0.045 if i < 8 else 0.026, 6), true)
	_slab(k, paint2, _plan(1.42, -4.3, 1.75, 1.2, 2.3), 0.12, 0.08)
	k.add(window, Kit.box(Vector3(1.3, 0.02, 1.2), Vector3(0, 2.495, -0.2)))
	k.add(paint2, Kit.box(Vector3(0.12, 1.3, 0.42), Vector3(1.3, 1.7, -3.95), Vector3(0.28, 0, 0)), true)
	# Innen: Steuerstand, Sessel, Sofa, Tisch
	k.add(black, Kit.box(Vector3(2.0, 0.6, 0.6), Vector3(0, 1.1, 1.75), Vector3.ZERO, 0.9))
	k.add(window, Kit.box(Vector3(0.6, 0.3, 0.03), Vector3(-0.15, 1.5, 1.5), Vector3(0.3, 0, 0)))
	_wheel_boat(k, Vector3(0.55, 1.45, 1.22), 0.2)
	_chair(k, Vector3(0.55, 1.28, 0.55), 0.7, cream, true, 0.6)
	k.add(cream, Kit.box(Vector3(0.6, 0.42, 2.0), Vector3(-0.98, 0.95, -1.2)), true)
	k.add(teak, Kit.box(Vector3(0.7, 0.05, 1.0), Vector3(0, 1.2, -1.2)))
	k.add(chrome, Kit.cone(Vector3(0, 0.7, -1.2), Vector3(0, 1.18, -1.2), 0.05, 0.05, 10))
	# Achterdeck: Sofa und Tisch, Badeplattform mit Leiter
	_bench(k, -4.95, 1.05, 0.66, 1.3, cream)
	k.add(teak, Kit.box(Vector3(1.2, 0.05, 0.6), Vector3(0, 1.22, -4.1)))
	k.add(chrome, Kit.cone(Vector3(0, 0.66, -4.1), Vector3(0, 1.2, -4.1), 0.05, 0.05, 10))
	k.add(paint2, Kit.box(Vector3(3.3, 0.12, 0.95), Vector3(0, 0.27, -6.15)))
	k.add(teak, Kit.box(Vector3(3.1, 0.03, 0.85), Vector3(0, 0.345, -6.15)))
	k.add(chrome, Kit.tube([Vector3(1.2, 0.36, -6.6), Vector3(1.2, 0.75, -6.5), Vector3(0.9, 0.75, -6.5), Vector3(0.9, 0.36, -6.6)], 0.018, 6), true)
	# Sonnenliege, Luke, Anker, Reling, Klampen, Fender
	k.add(cream, Kit.loft([[3.15, 1.42, 0.66, 0.07, 0.08, 4.0], [3.8, 1.46, 0.6, 0.07, 0.08, 4.0], [4.5, 1.5, 0.42, 0.05, 0.08, 3.4]]))
	k.add(metal, Kit.box(Vector3(0.1, 0.06, 0.5), Vector3(0, 1.62, 6.1)))
	k.add(metal, Kit.cone(Vector3(-0.09, 1.6, 5.6), Vector3(0.09, 1.6, 5.6), 0.09, 0.09, 12))
	_railing(k, ribs, 0.6, 6.1, 0.55, 7, 0.02)
	k.add(chrome, Kit.tube(_along(ribs, 0.8, 6.05, 0.1, 0.28), 0.011, 5), true)
	_cleat(k, _along(ribs, -5.45, -5.45, 0.15, 0.02, 1)[0])
	_cleat(k, _along(ribs, -1.0, -1.0, 0.12, 0.02, 1)[0])
	_cleat(k, _along(ribs, 5.0, 5.0, 0.2, 0.02, 1)[0])
	for z in [-4.4, -2.0, 0.3]:
		var p: Vector3 = _along(ribs, z, z, -0.12, -0.25, 1)[0]
		k.add(rubber, Kit.ball(p + Vector3(0, -0.12, 0), Vector3(0.1, 0.28, 0.1), 10), true)
		k.add(paint2, Kit.tube([p + Vector3(0, 0.14, 0), p + Vector3(-0.2, 0.27, 0)], 0.008, 4), true)
	# Radar und Lichter auf dem Dach
	k.add(paint2, Kit.loft([[-2.95, 2.6, 0.3, 0.05, 0.1, 2.6], [-2.6, 2.62, 0.38, 0.07, 0.12, 2.6], [-2.2, 2.6, 0.2, 0.04, 0.1, 2.6]]))
	k.add(paint2, Kit.tube([Vector3(1.0, 2.42, -3.6), Vector3(1.05, 2.72, -4.0)], 0.012, 5), true)
	_nav_lights(k, _along(ribs, 4.9, 4.9, 0.08, 0.04, 1)[0])
	k.add(tail, Kit.box(Vector3(0.3, 0.07, 0.03), Vector3(1.4, 0.86, -5.72)), true)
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
