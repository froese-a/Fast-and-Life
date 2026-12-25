extends "res://tools/build_vehicles.gd"
## Baut die neueren Motorräder (Roller, Naked Bike, Motocross, legendäre Motocross) und das
## Schwebe-Bike aus Code. Bausteine und Materialien kommen aus build_vehicles.gd.
## Aufruf (Ergebnis liegt im Repo):  godot --headless -s tools/build_bikes.gd
## Danach: godot --headless --import  und  godot --headless -s tools/bake_simple_cars.gd

var gold := _mat("Gold", Color(0.85, 0.6, 0.16), 0.25, 0.9)
var carbon := _mat("Carbon", Color(0.055, 0.06, 0.07), 0.3, 0.5)
var led := _mat("Led", Color(0.12, 0.75, 0.95), 0.2, 0.0, 1.1)
var plasma := _mat("Plasma", Color(0.06, 0.42, 0.95), 0.3, 0.0, 1.5)


func _initialize() -> void:
	_save(_scooter(), BIKES + "scooter.glb")
	_save(_naked(), BIKES + "naked.glb")
	_save(_cross(0), BIKES + "cross.glb")
	_save(_cross(1), BIKES + "cross_pro.glb")
	_save(_cross(2), BIKES + "cross_volt.glb")
	_save(_hover(), BIKES + "hover.glb")
	quit()


## Grobstolliges Rad für Motocross: Speichenrad mit zwei versetzten Stollenreihen
func _knobby(name: String, r: float, width: float, rim: Material) -> MeshInstance3D:
	var k := Kit.new()
	var tr := 0.06
	k.add(rubber, Kit.torus(Vector3.ZERO, r - tr - 0.012, tr, width * 0.5, 32, 10, 2.8))
	k.add(rim, Kit.torus(Vector3.ZERO, r - tr * 2.1, 0.017, width * 0.4, 32, 8, 4.0))
	k.add(rim, Kit.cone(Vector3(-0.06, 0, 0), Vector3(0.06, 0, 0), 0.04, 0.04))
	for i in 48:
		var a := TAU * i / 48.0
		var d := Vector3(0, cos(a), sin(a))
		var sx: float = [-0.32, 0.0, 0.32][i % 3]
		k.add(rubber, Kit.box(Vector3(width * 0.3, 0.024, 0.03), d * (r - 0.012 - absf(sx) * 0.03) + Vector3(sx * width, 0, 0), Vector3(a, 0, 0), 0.8))
	for s in 18:
		var a := TAU * s / 18.0
		var d := Vector3(0, sin(a), cos(a))
		for sx in [-0.04, 0.04]:
			k.add(chrome, Kit.tube([Vector3(sx, 0, 0) + d * 0.03, d.rotated(Vector3.RIGHT, signf(sx) * 0.25) * (r - tr * 2.1)], 0.004, 4))
	k.add(chrome, Kit.torus(Vector3(0.062, 0, 0), 0.115, 0.03, 0.003, 28, 6, 4.0))
	return k.node(name)


## Motocross. style 0 = normal, 1 = legendär mit Goldgabel und Doppelauspuff, 2 = legendär elektrisch
func _cross(style: int) -> Node3D:
	var fa := Vector3(0, 0.36, 0.78)
	var ra := Vector3(0, 0.345, -0.72)
	var top := Vector3(0, 1.0, 0.42)
	var frame: Material = [metal, gold, carbon][style]
	var plastic: Material = [paint2, carbon, carbon][style]
	var k := Kit.new()
	# Rahmen und Schwinge
	k.add(frame, Kit.tube([Vector3(0.05, 0.98, 0.39), Vector3(0.1, 0.64, 0.32), Vector3(0.11, 0.38, 0.2), Vector3(0.11, 0.35, -0.16), Vector3(0.1, 0.52, -0.25), Vector3(0.07, 0.86, -0.12), Vector3(0.05, 0.97, 0.35)], 0.024), true)
	k.add(frame, Kit.tube([Vector3(0.1, 0.47, -0.2), Vector3(0.115, 0.44, -0.45), Vector3(0.105, 0.345, -0.74)], 0.03), true)
	k.add(frame, Kit.tube([Vector3(0.06, 0.86, -0.1), Vector3(0.07, 0.9, -0.62)], 0.014), true)
	k.add(chrome, Kit.cone(Vector3(-0.12, 0.345, -0.72), Vector3(0.12, 0.345, -0.72), 0.018, 0.018))
	k.add(gold if style == 1 else (led if style == 2 else tail), Kit.tube([Vector3(0, 0.48, -0.32), Vector3(0, 0.84, -0.2)], 0.036))
	if style == 2:
		# Akkublock mit Leuchtstreifen statt Motor
		k.add(carbon, Kit.loft([[-0.2, 0.55, 0.1, 0.17, 0.17, 4.5], [0.05, 0.57, 0.14, 0.22, 0.2, 4.5], [0.28, 0.6, 0.1, 0.18, 0.17, 4.5]]))
		for i in 4:
			k.add(led, Kit.box(Vector3(0.006, 0.012, 0.2 - i * 0.02), Vector3(0.139 - i * 0.003, 0.48 + i * 0.055, 0.05), Vector3(0.12, 0, 0)), true)
		k.add(metal, Kit.cone(Vector3(0.1, 0.42, -0.14), Vector3(0.15, 0.42, -0.14), 0.085, 0.07), true)
	else:
		k.add(black, Kit.loft([[-0.18, 0.47, 0.09, 0.12, 0.1, 3.5], [0.03, 0.47, 0.12, 0.14, 0.13, 3.5], [0.24, 0.51, 0.09, 0.12, 0.12, 3.5]]))
		k.add(metal, Kit.box(Vector3(0.15, 0.24, 0.16), Vector3(0, 0.68, 0.06), Vector3(0.15, 0, 0)))
		for i in 5:
			k.add(black, Kit.box(Vector3(0.18, 0.012, 0.19), Vector3(0, 0.59 + i * 0.036, 0.05 + i * 0.006), Vector3(0.15, 0, 0)))
		k.add(gold if style == 1 else metal, Kit.cone(Vector3(0.1, 0.45, 0.0), Vector3(0.145, 0.45, 0.0), 0.08, 0.062), true)
		# Auspuff: normal einer rechts, legendär zwei hoch unter dem Heck
		k.add(chrome, Kit.tube([Vector3(-0.03, 0.62, 0.17), Vector3(-0.13, 0.54, 0.26), Vector3(-0.155, 0.6, 0.05), Vector3(-0.15, 0.74, -0.24)], 0.026), style == 1)
		k.add(gold if style == 1 else metal, Kit.cone(Vector3(-0.15, 0.74, -0.22), Vector3(-0.155, 0.88, -0.78), 0.045, 0.058), style == 1)
		k.add(black, Kit.cone(Vector3(-0.155, 0.88, -0.78), Vector3(-0.155, 0.888, -0.81), 0.05, 0.04), style == 1)
	# Unterfahrschutz
	k.add(plastic, Kit.loft([[-0.2, 0.34, 0.1, 0.02, 0.02, 4.0], [0.12, 0.33, 0.12, 0.03, 0.03, 4.0], [0.33, 0.44, 0.09, 0.05, 0.03, 4.0]]))
	# Kühlerverkleidung: kantig, nach vorn gezogen
	k.add(paint, Kit.loft([[-0.12, 0.9, 0.01, 0.05, 0.05, 3.5], [0.14, 0.87, 0.02, 0.12, 0.13, 3.5], [0.38, 0.8, 0.022, 0.12, 0.2, 3.5], [0.58, 0.76, 0.008, 0.03, 0.06, 3.5]], 0.17), true)
	k.add(plastic, Kit.loft([[0.05, 0.72, 0.008, 0.02, 0.02, 3.5], [0.3, 0.68, 0.014, 0.05, 0.07, 3.5], [0.5, 0.67, 0.006, 0.02, 0.03, 3.5]], 0.19), true)
	k.add(paint, Kit.loft([[-0.02, 0.92, 0.085, 0.06, 0.12, 2.6], [0.14, 0.96, 0.11, 0.07, 0.14, 2.6], [0.32, 0.98, 0.075, 0.05, 0.1, 2.6]]))
	# Lange flache Sitzbank, steil stehendes Heck, Startnummern an der Seite
	k.add(seat, Kit.loft([[-0.76, 1.01, 0.06, 0.02, 0.04, 3.0], [-0.4, 0.96, 0.095, 0.03, 0.05, 3.0], [-0.1, 0.95, 0.08, 0.03, 0.05, 3.0], [0.14, 1.03, 0.05, 0.022, 0.04, 3.0]]))
	k.add(paint, Kit.loft([[-1.2, 1.12, 0.035, 0.007, 0.012, 3.0], [-0.9, 1.03, 0.09, 0.014, 0.028, 3.0], [-0.55, 0.94, 0.1, 0.02, 0.04, 3.0], [-0.2, 0.89, 0.085, 0.02, 0.05, 3.0]]))
	k.add(paint2, Kit.loft([[-0.76, 0.88, 0.008, 0.06, 0.08, 4.0], [-0.45, 0.82, 0.014, 0.1, 0.13, 4.0], [-0.18, 0.79, 0.008, 0.08, 0.1, 4.0]], 0.13), true)
	k.add(metal, Kit.tube([Vector3(0.08, 0.39, -0.1), Vector3(0.23, 0.39, -0.12)], 0.015), true)
	k.add(tail, Kit.box(Vector3(0.08, 0.025, 0.02), Vector3(0, 1.055, -1.04), Vector3(0.25, 0, 0)))
	if style > 0:
		# Kleine Flügel am Heck und Leuchtlinien
		k.add(plastic, Kit.wing([Vector3(0.09, 0.99, -0.68), 0.26, 0.02], [Vector3(0.2, 1.08, -0.86), 0.14, 0.01]), true)
		var line: Material = led if style == 2 else gold
		k.add(line, Kit.tube([Vector3(0.195, 0.95, 0.12), Vector3(0.197, 0.88, 0.36), Vector3(0.184, 0.79, 0.56)], 0.006, 5), true)
		k.add(line, Kit.tube([Vector3(0.1, 0.93, -0.5), Vector3(0.09, 1.03, -0.88), Vector3(0.04, 1.115, -1.17)], 0.006, 5), true)
	_bike_lamps(k, 0.44, 0.9, -0.94, 0.97, 0.17)
	var chassis := k.node("chassis")
	# Gabel, Lenker mit Polster und Handschützern, Startnummer vorn, hohes Schutzblech
	k.add(chrome, Kit.tube([fa + Vector3(0.1, 0, 0), fa.lerp(top, 0.5) + Vector3(0.1, 0, 0)], 0.026), true)
	k.add(gold if style != 0 else metal, Kit.tube([fa.lerp(top, 0.42) + Vector3(0.1, 0, 0), top + Vector3(0.1, 0.02, 0)], 0.034), true)
	k.add(plastic, Kit.tube([fa + Vector3(0.105, 0.0, 0.03), fa.lerp(top, 0.4) + Vector3(0.105, 0, 0.03)], 0.03, 6), true)
	k.add(chrome, Kit.cone(fa - Vector3(0.12, 0, 0), fa + Vector3(0.12, 0, 0), 0.018, 0.018))
	k.add(black, Kit.box(Vector3(0.27, 0.035, 0.08), top + Vector3(0, 0.03, 0)))
	k.add(metal, Kit.tube([top + Vector3(0, 0.1, -0.01), top + Vector3(0.1, 0.1, -0.01), top + Vector3(0.24, 0.16, -0.03), top + Vector3(0.38, 0.17, -0.09)], 0.014), true)
	k.add(paint, Kit.cone(top + Vector3(-0.11, 0.155, -0.02), top + Vector3(0.11, 0.155, -0.02), 0.028, 0.028))
	k.add(rubber, Kit.tube([top + Vector3(0.28, 0.165, -0.045), top + Vector3(0.41, 0.172, -0.1)], 0.02), true)
	k.add(paint2 if style == 0 else plastic, Kit.loft([[0.4, 1.18, 0.02, 0.03, 0.05], [0.47, 1.16, 0.03, 0.065, 0.075]], 0.35), true)
	k.add(paint2, Kit.loft([[0.45, 1.06, 0.09, 0.12, 0.14, 4.0], [0.53, 1.03, 0.1, 0.11, 0.13, 4.0], [0.56, 1.01, 0.08, 0.07, 0.1, 4.0]]))
	k.add(head if style != 2 else led, Kit.box(Vector3(0.12, 0.03, 0.02), Vector3(0, 0.93, 0.555)))
	if style == 2:
		k.add(head, Kit.box(Vector3(0.12, 0.014, 0.022), Vector3(0, 0.955, 0.556)))
	k.add(paint, Kit.loft([[0.3, 0.83, 0.055, 0.012, 0.012, 3.0], [0.6, 0.88, 0.085, 0.018, 0.02, 3.0], [0.95, 0.9, 0.075, 0.014, 0.016, 3.0], [1.24, 0.84, 0.03, 0.008, 0.008, 3.0]]))
	var rim: Material = [chrome, gold, carbon][style]
	return _assemble("Motocross", chassis, _steer(top, fa, _knobby("wheel-front", 0.36, 0.095, rim), k), _knobby("wheel-rear", 0.345, 0.13, rim), ra)


## Roller: kleine Räder, Beinschild, Trittbrett
func _scooter() -> Node3D:
	var fa := Vector3(0, 0.24, 0.66)
	var ra := Vector3(0, 0.24, -0.66)
	var top := Vector3(0, 0.92, 0.42)
	var k := Kit.new()
	k.add(paint, Kit.loft([[0.3, 0.55, 0.2, 0.28, 0.24, 3.0], [0.4, 0.6, 0.23, 0.32, 0.26, 3.0], [0.5, 0.62, 0.12, 0.26, 0.22, 2.6]]))
	k.add(black, Kit.loft([[0.27, 0.56, 0.17, 0.24, 0.2, 3.0], [0.33, 0.57, 0.19, 0.27, 0.22, 3.0]]))
	k.add(paint, Kit.loft([[-0.2, 0.27, 0.16, 0.05, 0.07, 4.0], [0.1, 0.27, 0.19, 0.05, 0.07, 4.0], [0.36, 0.32, 0.19, 0.06, 0.08, 4.0]]))
	k.add(rubber, Kit.box(Vector3(0.32, 0.012, 0.4), Vector3(0, 0.327, 0.08)))
	# Heck mit Motor darunter
	k.add(paint, Kit.loft([[-0.94, 0.68, 0.08, 0.06, 0.08, 2.4], [-0.75, 0.62, 0.19, 0.12, 0.2, 2.4], [-0.45, 0.56, 0.22, 0.16, 0.25, 2.5], [-0.18, 0.5, 0.17, 0.2, 0.22, 2.8], [-0.12, 0.48, 0.14, 0.18, 0.2, 2.8]]))
	k.add(metal, Kit.loft([[-0.76, 0.27, 0.05, 0.08, 0.06, 3.0], [-0.4, 0.3, 0.09, 0.1, 0.09, 3.0], [-0.2, 0.32, 0.06, 0.08, 0.06, 3.0]], 0.08))
	k.add(chrome, Kit.cone(Vector3(-0.17, 0.27, -0.35), Vector3(-0.18, 0.3, -0.82), 0.05, 0.045))
	k.add(chrome, Kit.cone(Vector3(-0.12, 0.24, -0.66), Vector3(0.12, 0.24, -0.66), 0.018, 0.018))
	k.add(seat, Kit.loft([[-0.9, 0.78, 0.1, 0.03, 0.05, 2.8], [-0.6, 0.76, 0.16, 0.05, 0.06, 2.8], [-0.4, 0.73, 0.17, 0.045, 0.06, 2.8], [-0.14, 0.71, 0.1, 0.035, 0.05, 2.8]]))
	k.add(chrome, Kit.tube([Vector3(0.12, 0.74, -0.8), Vector3(0.12, 0.84, -0.93), Vector3(0, 0.85, -0.96)], 0.012), true)
	k.add(tail, Kit.ball(Vector3(0, 0.67, -0.93), Vector3(0.07, 0.035, 0.03)))
	k.add(paint2, Kit.box(Vector3(0.17, 0.12, 0.01), Vector3(0, 0.52, -0.9), Vector3(0.25, 0, 0)))
	_bike_lamps(k, 0.52, 0.72, -0.9, 0.6, 0.2)
	var chassis := k.node("chassis")
	k.add(metal, Kit.tube([fa + Vector3(0.09, 0, 0), Vector3(0.09, 0.42, 0.6), Vector3(0.0, 0.5, 0.57), top], 0.024), true)
	k.add(chrome, Kit.cone(fa - Vector3(0.1, 0, 0), fa + Vector3(0.1, 0, 0), 0.016, 0.016))
	k.add(paint, Kit.loft([[0.3, 0.96, 0.09, 0.05, 0.06, 2.5], [0.42, 0.97, 0.13, 0.07, 0.09, 2.5], [0.54, 0.95, 0.08, 0.06, 0.07, 2.2]]))
	k.add(head, Kit.ball(Vector3(0, 0.95, 0.54), Vector3(0.065, 0.055, 0.03)))
	k.add(chrome, Kit.tube([top + Vector3(0.08, 0.06, -0.02), top + Vector3(0.2, 0.09, -0.06), top + Vector3(0.33, 0.08, -0.12)], 0.014), true)
	k.add(rubber, Kit.tube([top + Vector3(0.23, 0.09, -0.073), top + Vector3(0.36, 0.077, -0.13)], 0.02), true)
	k.add(chrome, Kit.tube([top + Vector3(0.18, 0.09, -0.05), top + Vector3(0.26, 0.24, -0.02)], 0.007, 6), true)
	k.add(chrome, Kit.ball(top + Vector3(0.27, 0.28, -0.02), Vector3(0.05, 0.05, 0.014)), true)
	_fender(k, paint, fa, 0.265, 0.085, 0.25, 2.7)
	return _assemble("Roller", chassis, _steer(top, fa, _wheel("wheel-front", 0.24, 0.11, 5), k), _wheel("wheel-rear", 0.24, 0.12, 5), ra)


## Naked Bike: sichtbarer Motor im Gitterrahmen, runder Scheinwerfer, breiter Lenker
func _naked() -> Node3D:
	var fa := Vector3(0, 0.32, 0.72)
	var ra := Vector3(0, 0.325, -0.7)
	var top := Vector3(0, 0.9, 0.42)
	var k := Kit.new()
	k.add(black, Kit.loft([[-0.22, 0.44, 0.13, 0.14, 0.14, 4.0], [0.05, 0.42, 0.16, 0.18, 0.18, 4.0], [0.3, 0.44, 0.13, 0.15, 0.16, 4.0]]))
	k.add(metal, Kit.box(Vector3(0.28, 0.2, 0.19), Vector3(0, 0.65, 0.12), Vector3(0.3, 0, 0)))
	for i in 5:
		k.add(black, Kit.box(Vector3(0.31, 0.01, 0.21), Vector3(0, 0.58 + i * 0.036, 0.1 + i * 0.01), Vector3(0.3, 0, 0)))
	k.add(metal, Kit.cone(Vector3(0.14, 0.42, 0.02), Vector3(0.185, 0.42, 0.02), 0.1, 0.08), true)
	k.add(paint, Kit.tube([Vector3(0.05, 0.88, 0.4), Vector3(0.15, 0.78, 0.18), Vector3(0.15, 0.72, -0.1), Vector3(0.13, 0.42, -0.25)], 0.018), true)
	k.add(paint, Kit.tube([Vector3(0.05, 0.76, 0.42), Vector3(0.16, 0.6, 0.2), Vector3(0.15, 0.72, -0.1)], 0.018), true)
	k.add(paint, Kit.tube([Vector3(0.15, 0.78, 0.18), Vector3(0.16, 0.6, 0.2)], 0.016), true)
	k.add(metal, Kit.tube([Vector3(0.11, 0.43, -0.2), Vector3(0.12, 0.4, -0.45), Vector3(0.115, 0.325, -0.72)], 0.03), true)
	k.add(chrome, Kit.cone(Vector3(-0.13, 0.325, -0.7), Vector3(0.13, 0.325, -0.7), 0.02, 0.02))
	k.add(tail, Kit.tube([Vector3(0, 0.44, -0.36), Vector3(0, 0.72, -0.24)], 0.032))
	# Muskulöser Tank, geteilte Sitzbank, kurzes Heck
	k.add(paint, Kit.loft([[-0.18, 0.78, 0.08, 0.04, 0.05, 2.6], [-0.04, 0.83, 0.13, 0.08, 0.09, 2.6], [0.16, 0.88, 0.175, 0.1, 0.11, 2.7], [0.36, 0.87, 0.13, 0.07, 0.1, 2.5]]))
	k.add(chrome, Kit.cone(Vector3(0, 0.965, 0.14), Vector3(0, 0.985, 0.145), 0.035, 0.032))
	k.add(black, Kit.loft([[0.12, 0.76, 0.01, 0.03, 0.03, 3.0], [0.34, 0.76, 0.02, 0.07, 0.07, 3.0], [0.5, 0.74, 0.008, 0.03, 0.03, 3.0]], 0.17), true)
	k.add(seat, Kit.loft([[-0.8, 0.88, 0.08, 0.025, 0.05, 2.8], [-0.56, 0.86, 0.11, 0.035, 0.05, 2.8], [-0.46, 0.81, 0.13, 0.03, 0.05, 2.8], [-0.15, 0.79, 0.09, 0.035, 0.06, 2.8]]))
	k.add(paint, Kit.loft([[-0.92, 0.88, 0.04, 0.015, 0.02, 2.5], [-0.7, 0.83, 0.1, 0.02, 0.05, 2.5], [-0.3, 0.76, 0.1, 0.03, 0.06, 2.5]]))
	k.add(black, Kit.box(Vector3(0.14, 0.012, 0.3), Vector3(0, 0.7, -0.84), Vector3(-0.8, 0, 0)))
	k.add(paint2, Kit.box(Vector3(0.17, 0.12, 0.01), Vector3(0, 0.62, -0.93), Vector3(0.2, 0, 0)))
	# Kurzer Auspuff unten
	for x in [-0.08, 0.0, 0.08]:
		k.add(chrome, Kit.tube([Vector3(x, 0.62, 0.24), Vector3(x * 1.1, 0.42, 0.36), Vector3(x, 0.25, 0.2), Vector3(-0.08, 0.23, -0.02)], 0.022))
	k.add(metal, Kit.cone(Vector3(-0.12, 0.24, -0.02), Vector3(-0.19, 0.36, -0.44), 0.06, 0.065))
	k.add(black, Kit.cone(Vector3(-0.19, 0.36, -0.44), Vector3(-0.195, 0.37, -0.47), 0.05, 0.045))
	k.add(metal, Kit.tube([Vector3(0.1, 0.42, -0.24), Vector3(0.25, 0.42, -0.26)], 0.013), true)
	k.add(tail, Kit.box(Vector3(0.1, 0.025, 0.02), Vector3(0, 0.865, -0.91)))
	_bike_lamps(k, 0.5, 0.78, -0.86, 0.78, 0.2)
	var chassis := k.node("chassis")
	k.add(chrome, Kit.tube([fa + Vector3(0.1, 0, 0), fa.lerp(top, 0.5) + Vector3(0.1, 0, 0)], 0.028), true)
	k.add(gold, Kit.tube([fa.lerp(top, 0.45) + Vector3(0.1, 0, 0), top + Vector3(0.1, 0.03, 0)], 0.034), true)
	k.add(chrome, Kit.cone(fa - Vector3(0.12, 0, 0), fa + Vector3(0.12, 0, 0), 0.018, 0.018))
	k.add(black, Kit.box(Vector3(0.27, 0.03, 0.08), top + Vector3(0, 0.03, 0)))
	k.add(black, Kit.tube([top + Vector3(0, 0.08, 0), top + Vector3(0.1, 0.08, 0), top + Vector3(0.22, 0.13, -0.02), top + Vector3(0.38, 0.13, -0.1)], 0.014), true)
	k.add(rubber, Kit.tube([top + Vector3(0.27, 0.132, -0.045), top + Vector3(0.4, 0.13, -0.11)], 0.02), true)
	k.add(black, Kit.ball(top + Vector3(0, -0.03, 0.12), Vector3(0.105, 0.105, 0.1)))
	k.add(head, Kit.cone(top + Vector3(0, -0.03, 0.18), top + Vector3(0, -0.03, 0.225), 0.09, 0.075))
	k.add(black, Kit.tube([top + Vector3(0.24, 0.135, -0.03), top + Vector3(0.3, 0.27, 0.0)], 0.008, 6), true)
	k.add(black, Kit.ball(top + Vector3(0.31, 0.3, 0.0), Vector3(0.055, 0.05, 0.015)), true)
	_fender(k, paint, fa, 0.345, 0.075, 0.45, 2.4)
	return _assemble("Naked Bike", chassis, _steer(top, fa, _wheel("wheel-front", 0.32, 0.12, 5), k), _wheel("wheel-rear", 0.325, 0.18, 5), ra)


## Schwebe-Bike: keine Räder. Die Unterkante liegt 50 cm über dem Boden (y = 0), vorn und
## hinten sitzt je ein dunkler Schweber. Das Licht am Boden macht scripts/underglow.gd.
func _hover() -> Node3D:
	var k := Kit.new()
	# Tragender Kiel aus Carbon, vorn und hinten je ein flacher Schweber
	k.add(carbon, Kit.loft([[-1.05, 0.74, 0.1, 0.07, 0.08, 3.0], [-0.5, 0.7, 0.17, 0.12, 0.12, 3.0], [0.1, 0.7, 0.16, 0.12, 0.12, 3.0], [0.7, 0.74, 0.12, 0.08, 0.1, 3.0], [1.15, 0.76, 0.05, 0.03, 0.05, 2.5]]))
	for z in [0.78, -0.78]:
		var r: float = 0.3 if z > 0.0 else 0.34
		k.add(carbon, Kit.cone(Vector3(0, 0.66, z), Vector3(0, 0.545, z), r * 0.72, r, 32))
		k.add(chrome, Kit.cone(Vector3(0, 0.548, z), Vector3(0, 0.525, z), r * 1.02, r * 0.98, 32))
		k.add(carbon, Kit.cone(Vector3(0, 0.527, z), Vector3(0, 0.5, z), r * 0.86, r * 0.6, 32))
	# Karosserie: langer Bug, der sich in zwei Klingen teilt, schmale Taille, hochgezogenes Heck
	k.add(paint, Kit.loft([[-0.22, 0.9, 0.09, 0.05, 0.1, 2.6], [0.05, 0.96, 0.17, 0.1, 0.16, 2.6], [0.34, 0.95, 0.19, 0.1, 0.17, 2.6], [0.66, 0.87, 0.14, 0.07, 0.12, 2.4], [0.95, 0.8, 0.05, 0.03, 0.05, 2.2]]))
	k.add(paint, Kit.loft([[0.1, 0.8, 0.012, 0.05, 0.06, 2.6], [0.45, 0.8, 0.04, 0.1, 0.12, 2.6], [0.9, 0.74, 0.036, 0.07, 0.08, 2.4], [1.42, 0.66, 0.006, 0.012, 0.012]], 0.2), true)
	k.add(paint, Kit.loft([[-1.32, 1.12, 0.03, 0.01, 0.015, 2.4], [-1.0, 1.03, 0.11, 0.03, 0.06, 2.4], [-0.65, 0.93, 0.16, 0.05, 0.12, 2.5], [-0.3, 0.87, 0.12, 0.04, 0.1, 2.6]]))
	k.add(paint2, Kit.loft([[-1.0, 0.78, 0.008, 0.03, 0.03, 2.6], [-0.65, 0.77, 0.035, 0.08, 0.08, 2.6], [-0.2, 0.74, 0.03, 0.07, 0.07, 2.6], [0.12, 0.72, 0.008, 0.02, 0.02, 2.6]], 0.17), true)
	k.add(seat, Kit.loft([[-0.72, 1.01, 0.08, 0.025, 0.05, 2.8], [-0.5, 0.95, 0.13, 0.03, 0.05, 2.8], [-0.2, 0.93, 0.1, 0.03, 0.05, 2.8], [-0.04, 0.97, 0.06, 0.02, 0.04, 2.8]]))
	k.add(window, Kit.loft([[0.3, 1.08, 0.06, 0.04, 0.05], [0.46, 1.05, 0.12, 0.06, 0.08], [0.72, 0.93, 0.1, 0.03, 0.05], [0.86, 0.86, 0.03, 0.01, 0.02]]))
	# Heckflossen und Triebwerk mit Leuchtring
	k.add(carbon, Kit.wing([Vector3(0.1, 0.92, -0.72), 0.42, 0.03], [Vector3(0.36, 1.12, -1.12), 0.2, 0.012]), true)
	k.add(led, Kit.tube([Vector3(0.362, 1.125, -1.12), Vector3(0.362, 1.125, -1.32)], 0.009, 6), true)
	k.add(chrome, Kit.cone(Vector3(0, 0.8, -0.98), Vector3(0, 0.82, -1.16), 0.09, 0.115, 24))
	k.add(plasma, Kit.cone(Vector3(0, 0.82, -1.15), Vector3(0, 0.821, -1.17), 0.095, 0.08, 24))
	# Leuchtlinien entlang der Klingen und Seiten
	k.add(led, Kit.tube([Vector3(0.243, 0.82, 0.42), Vector3(0.24, 0.765, 0.88), Vector3(0.212, 0.675, 1.34)], 0.008, 6), true)
	k.add(led, Kit.tube([Vector3(0.2, 0.8, -0.95), Vector3(0.207, 0.775, -0.62), Vector3(0.203, 0.74, -0.2)], 0.007, 6), true)
	k.add(metal, Kit.tube([Vector3(0.12, 0.66, -0.34), Vector3(0.27, 0.66, -0.36)], 0.016), true)
	k.add(head, Kit.box(Vector3(0.09, 0.018, 0.03), Vector3(0.075, 0.845, 0.82), Vector3(0.2, 0.3, 0)), true)
	k.add(tail, Kit.box(Vector3(0.16, 0.018, 0.02), Vector3(0, 1.085, -1.25), Vector3(0.25, 0, 0)))
	k.add(sig, Kit.ball(Vector3(0.235, 0.78, 0.74), Vector3(0.014, 0.018, 0.05)), true)
	k.add(sig, Kit.ball(Vector3(0.24, 1.05, -1.17), Vector3(0.05, 0.014, 0.03)), true)
	var chassis := k.node("chassis")
	# Lenkerstummel
	var top := Vector3(0, 1.05, 0.36)
	k.add(carbon, Kit.box(Vector3(0.24, 0.035, 0.08), top))
	k.add(metal, Kit.tube([top + Vector3(0.1, 0, 0), top + Vector3(0.23, 0.05, -0.04)], 0.016), true)
	k.add(rubber, Kit.tube([top + Vector3(0.21, 0.045, -0.035), top + Vector3(0.35, 0.03, -0.1)], 0.021), true)
	k.add(led, Kit.ball(top + Vector3(0.355, 0.029, -0.103), Vector3(0.012, 0.016, 0.016)), true)
	var root := Node3D.new()
	root.name = "Schwebe-Bike"
	root.add_child(chassis)
	root.add_child(k.node("steer", Transform3D(Basis(Vector3.RIGHT, -0.4), top)))
	return root
