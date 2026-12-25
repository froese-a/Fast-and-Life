class_name RaceGates
extends Node3D
## Checkpoints im Rennen: Neonstreifen quer über die Fahrspur, von Randlinie zu Randlinie.
## Eine Runde zählt nur, wenn man über alle Streifen in der richtigen Reihenfolge gefahren ist.
## Checkpoint 0 ist die Ziellinie, dort liegt kein eigener Streifen.
## Ein Fahrer ist ein Dictionary mit lap, last und progress (wie bei Race.count_laps), dazu:
## gate (zuletzt überfahrener Checkpoint), prev (Ort im letzten Schritt), missed (Checkpoint verpasst).

const SHADER := preload("res://scripts/race_gate.gdshader")
const SPACING := 115.0       ## ungefährer Abstand der Checkpoints (m)
const STRIPE := 4.0          ## Länge des Streifens samt Schein (m), das Neonband darin ist etwa 1,3 m
const VEIL := 1.8            ## Höhe des Lichtschleiers (m)
const REACH := Track.ROAD_WIDTH * 0.5 + Track.CURB_WIDTH     ## so weit neben der Mitte zählt es noch
const JUMP := 25.0           ## weiter in einem Schritt: umgesetzt, nicht gefahren (m)
const SLACK := 6.0           ## so weit hinter dem Streifen gilt er als verpasst (m)
const FLASH := 0.7           ## so lange leuchtet ein überfahrener Streifen grün (s)
const IDLE_COLOR := Color(0.0, 0.7, 1.0)
const NEXT_COLOR := Color(1.0, 0.0, 0.6)
const HIT_COLOR := Color(0.25, 1.0, 0.4)
const MISSED_COLOR := Color(1.0, 0.45, 0.0)

var track: Track
var count := 0
var step := 0.0              ## genauer Abstand (m)
var run := {}                ## Fahrer, für den die Streifen gerade leuchten
var _mats: Array[ShaderMaterial] = []
var _flash := {}             ## Checkpoint -> restliche Zeit grün


static func create(on: Track) -> RaceGates:
	var g := RaceGates.new()
	g.track = on
	g.count = maxi(3, roundi(on.length / SPACING))
	g.step = on.length / g.count
	for k in g.count:
		g._mats.append(g._build(k) if k > 0 else null)
	g.visible = false
	return g


func pose(k: int) -> Dictionary:
	return track.sample(k * step)


func next_gate(r: Dictionary) -> int:
	return (r.gate + 1) % count


# ---------------------------------------------------------------- Zählen

## Fahrer steht vor der Ziellinie in der Startaufstellung
func begin(r: Dictionary) -> void:
	r.gate = count - 1
	r.prev = Vector3.INF
	r.missed = false


## Ein Schritt weiter: true = alle Runden mit allen Checkpoints geschafft
func advance(r: Dictionary, pos: Vector3) -> bool:
	var next := next_gate(r)
	if _crossed(next, r.prev, pos):
		r.gate = next
		r.missed = false
		if next == 0:
			r.lap += 1
		_flash[next] = FLASH
	r.prev = pos
	r.last = track.offset_of(pos)
	var ahead := fposmod(r.last - r.gate * step, track.length)
	var behind := ahead > track.length * 0.75      # ein Stück zurückgefahren
	if behind:
		ahead -= track.length
	# Nur auf der Straße entscheiden: im Gelände liegt schnell ein anderes Stück Strecke näher
	if track.is_on_road(pos):
		r.missed = ahead > step + SLACK or r.missed and behind
	# Abkürzen bringt auch keinen Platz: weiter als bis zum nächsten Checkpoint zählt es nicht
	r.progress = r.lap * track.length + r.gate * step + minf(ahead, step)
	return r.lap >= Race.LAPS + 1


## Vorwärts über den Streifen gefahren? Daneben vorbei zählt nicht.
func _crossed(k: int, from: Vector3, to: Vector3) -> bool:
	if not from.is_finite() or from.distance_to(to) > JUMP:
		return false
	var p := pose(k)
	var dir: Vector3 = p.dir
	var a: float = (from - p.pos).dot(dir)
	var b: float = (to - p.pos).dot(dir)
	if a >= 0.0 or b < 0.0:
		return false
	var at: Vector3 = from.lerp(to, a / (a - b)) - (p.pos as Vector3)
	return absf(at.dot(dir.cross(Vector3.UP).normalized())) <= REACH


## Nach einem verpassten Checkpoint geht es am letzten richtigen weiter, nie weiter vorn
func retry_pose(r: Dictionary) -> Dictionary:
	return track.sample(r.gate * step + 3.0)


func status_text(r: Dictionary) -> String:
	return "Checkpoint %d/%d" % [r.gate if r.lap > 0 else 0, count - 1]


# ---------------------------------------------------------------- Anzeige

func open(r: Dictionary) -> void:
	run = r
	_flash.clear()
	visible = true


func close() -> void:
	run = {}
	visible = false


## Nächster Checkpoint für die Minikarte
func next_pos() -> Vector3:
	return pose(next_gate(run)).pos


func next_color() -> Color:
	return MISSED_COLOR if run.missed else NEXT_COLOR


func _process(delta: float) -> void:
	if not visible or run.is_empty():
		return
	var next := next_gate(run)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
	for k in range(1, count):
		var col := IDLE_COLOR
		var energy := 0.7
		if _flash.get(k, 0.0) > 0.0:
			_flash[k] -= delta
			col = HIT_COLOR
			energy = 1.2
		elif k == next:
			col = next_color()
			energy = 1.0 + 0.25 * pulse
		_mats[k].set_shader_parameter("color", col)
		_mats[k].set_shader_parameter("energy", energy)


func _build(k: int) -> ShaderMaterial:
	var p := pose(k)
	var half := Track.ROAD_WIDTH * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := STRIPE * 0.5
	_quad(st, [Vector3(-half, 0.07, -z), Vector3(half, 0.07, -z), Vector3(half, 0.07, z), Vector3(-half, 0.07, z)], 0.0)
	_quad(st, [Vector3(-half, 0.07, 0), Vector3(half, 0.07, 0), Vector3(half, VEIL, 0), Vector3(-half, VEIL, 0)], 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis.looking_at(p.dir, Vector3.UP), p.pos)
	add_child(mi)
	return mat


func _quad(st: SurfaceTool, q: Array, veil: float) -> void:
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.set_uv2(Vector2(veil, 0))
		st.add_vertex(q[i])
