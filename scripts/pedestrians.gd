class_name Pedestrians
extends Node3D
## Fußgänger auf den Gehwegen der Stadt. Sie laufen die Straßen entlang, biegen an
## Kreuzungen ab und weichen aus, wenn ein Auto auf sie zukommt.
## Nur in der Nähe des Spielers unterwegs (spart Rechenzeit auf dem Handy).

const COUNT := 16
const NEAR := 95.0           ## weiter weg: Fußgänger wird neu in der Nähe platziert
const ALWAYS_NEAR := 22.0    ## so nah läuft ein Fußgänger immer, auch hinter der Kamera
const WALK_OFFSET := 9.2     ## Abstand des Gehwegs von der Straßenmitte
const SHIRTS := [Color(0.85, 0.85, 0.82), Color(0.15, 0.2, 0.4), Color(0.6, 0.15, 0.15), Color(0.2, 0.4, 0.25),
	Color(0.95, 0.7, 0.2), Color(0.45, 0.3, 0.55), Color(0.3, 0.3, 0.32), Color(0.1, 0.5, 0.6)]
const PANTS := [Color(0.15, 0.15, 0.2), Color(0.25, 0.3, 0.45), Color(0.4, 0.35, 0.3), Color(0.1, 0.1, 0.1)]

var city: City
var player: Node3D
var main: Node
var people: Array = []       # {node, axis ("x"/"z"), line, side, dir, pos, speed, flee, flee_dir}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9090
	for k in COUNT:
		var n := PersonModel.build(SHIRTS[k % SHIRTS.size()], PANTS[k % PANTS.size()], Color(), k % 3)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		var p := {"node": n, "speed": _rng.randf_range(1.4, 1.9), "flee": 0.0, "flee_dir": Vector3.ZERO}
		people.append(p)
		_place(p, true)


## Setzt einen Fußgänger auf ein zufälliges Gehwegstück in der Nähe des Spielers
func _place(p: Dictionary, anywhere := false) -> void:
	var center := player.global_position if player else city.node_pos(3, 3)
	for t in 20:
		var axis: String = "z" if _rng.randf() < 0.5 else "x"
		var line: int = _rng.randi_range(0, (City.NX if axis == "z" else City.NZ) - 1)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var a := city.node_pos(0, 0)
		var b := city.node_pos(City.NX - 1, City.NZ - 1)
		var pos: Vector3
		if axis == "z":
			# Straße in Nord-Süd-Richtung: Gehweg bei x = Straße ± Abstand
			var x := a.x + line * City.SPACING + side * WALK_OFFSET
			var z := clampf(center.z + _rng.randf_range(-70, 70), a.z - 8.0, b.z + 8.0)
			pos = Vector3(x, 0.03, z)
		else:
			var z2 := a.z + line * City.SPACING + side * WALK_OFFSET
			var x2 := clampf(center.x + _rng.randf_range(-70, 70), a.x - 8.0, b.x + 8.0)
			pos = Vector3(x2, 0.03, z2)
		var d := pos.distance_to(Vector3(center.x, 0, center.z))
		if d > NEAR - 10.0 or (not anywhere and d < 30.0):
			continue
		p.axis = axis
		p.line = line
		p.side = side
		p.dir = -1.0 if _rng.randf() < 0.5 else 1.0
		p.pos = pos
		p.flee = 0.0
		(p.node as Node3D).global_position = pos
		return
	(p.node as Node3D).visible = false


func _process(delta: float) -> void:
	if city == null:
		return
	var center := player.global_position if player else Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	# Autos, vor denen man ausweichen muss: dein Auto und der Verkehr in der Nähe
	var threats := []
	if main and main.car and not main.on_foot:
		threats.append(main.car)
	var a := city.node_pos(0, 0)
	var b := city.node_pos(City.NX - 1, City.NZ - 1)
	for p in people:
		var n: Node3D = p.node
		if not p.has("pos"):
			if Engine.get_process_frames() % 15 == 0:
				_place(p, true)
			continue
		var pos: Vector3 = p.pos
		if Vector2(pos.x - center.x, pos.z - center.z).length() > NEAR:
			_place(p)
			continue
		n.visible = true
		# Außerhalb des Bildes (und nicht direkt neben dir) bleibt der Fußgänger stehen,
		# auch die Animation ruht. Spart Rechenzeit auf dem Handy.
		var near := Vector2(pos.x - center.x, pos.z - center.z).length() < ALWAYS_NEAR
		var seen := near or cam == null or cam.is_position_in_frustum(pos + Vector3.UP)
		var ap: AnimationPlayer = n.get_meta("anim", null)
		if ap and ap.active != seen:
			ap.active = seen
		if not seen:
			continue
		var fwd := Vector3(0, 0, p.dir) if p.axis == "z" else Vector3(p.dir, 0, 0)
		var speed: float = p.speed
		# Ausweichen: Auto kommt schnell näher
		if p.flee <= 0.0:
			for t in threats:
				var tv: Vector3 = t.linear_velocity
				var rel: Vector3 = pos - t.global_position
				rel.y = 0.0
				if rel.length() < 9.0 and tv.length() > 3.0 and tv.normalized().dot(rel.normalized()) > 0.5:
					p.flee = 1.4
					var side := tv.cross(Vector3.UP).normalized()
					p.flee_dir = side if side.dot(rel) > 0.0 else -side
		var move := fwd * speed
		if p.flee > 0.0:
			p.flee -= delta
			move = p.flee_dir * 5.5
		pos += move * delta
		# Gehweg-Ende: an der Kreuzung umdrehen oder um die Ecke gehen
		if p.axis == "z" and (pos.z < a.z - 10.0 or pos.z > b.z + 10.0):
			p.dir = -p.dir
		elif p.axis == "x" and (pos.x < a.x - 10.0 or pos.x > b.x + 10.0):
			p.dir = -p.dir
		# Nach dem Ausweichen zurück auf die Gehweglinie
		if p.flee <= 0.0:
			if p.axis == "z":
				var lx: float = a.x + p.line * City.SPACING + p.side * WALK_OFFSET
				pos.x = move_toward(pos.x, lx, delta * 1.5)
			else:
				var lz: float = a.z + p.line * City.SPACING + p.side * WALK_OFFSET
				pos.z = move_toward(pos.z, lz, delta * 1.5)
		p.pos = pos
		n.global_position = pos
		var look := move if move.length() > 0.1 else fwd
		n.rotation.y = lerp_angle(n.rotation.y, atan2(look.x, look.z), 1.0 - exp(-delta * 8.0))
		PersonModel.animate(n, 0.0, 1.0 if p.flee > 0.0 else 0.3)
