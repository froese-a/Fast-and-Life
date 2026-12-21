class_name PersonModel
extends RefCounted
## Einfache Spielfigur aus Klötzen (Kopf, Körper, Arme, Beine), die beim Laufen schwingt.


static func build(shirt: Color, pants: Color, skin := Color(0.9, 0.72, 0.58)) -> Node3D:
	var root := Node3D.new()
	var parts := {}
	parts["body"] = _box(root, Vector3(0.5, 0.65, 0.28), Vector3(0, 1.1, 0), shirt)
	parts["head"] = _box(root, Vector3(0.28, 0.3, 0.28), Vector3(0, 1.62, 0), skin)
	_box(root, Vector3(0.3, 0.1, 0.3), Vector3(0, 1.8, 0), pants.darkened(0.4))   # Haare/Mütze
	# Arme und Beine hängen an Gelenken, damit sie schwingen können
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.34, 1.38, 0)
		root.add_child(arm)
		_box(arm, Vector3(0.14, 0.6, 0.16), Vector3(0, -0.28, 0), shirt)
		parts["arm%d" % side] = arm
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.13, 0.78, 0)
		root.add_child(leg)
		_box(leg, Vector3(0.2, 0.78, 0.22), Vector3(0, -0.39, 0), pants)
		parts["leg%d" % side] = leg
	root.set_meta("parts", parts)
	return root


## phase: Laufphase, amount 0..1 wie stark die Gliedmaßen schwingen
static func animate(root: Node3D, phase: float, amount: float) -> void:
	var parts: Dictionary = root.get_meta("parts")
	var s := sin(phase) * 0.7 * amount
	parts["leg1"].rotation.x = s
	parts["leg-1"].rotation.x = -s
	parts["arm1"].rotation.x = -s
	parts["arm-1"].rotation.x = s


static func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi
