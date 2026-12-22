class_name Hangar
extends Node3D
## Dein eigener Hangar am Kai des Hafens. Drinnen stehen die Boote, die du behalten hast, davor
## dein Hubschrauber, im Wasser dahinter dein Wasserflugzeug. Hier bringst du geklaute Boote hin,
## um sie zu behalten oder zu verkaufen (Menü: HangarUI).

const CENTER := Vector3(388, Harbor.TOP, -243)
const SIZE := Vector2(26, 30)                      ## Tiefe (Ost-West), Breite
const LAND_SPOT := Vector2(366, -254)              ## Lichtsäule auf der Landseite
const DOCK := Vector3(417, 0, -247)                ## Anlegeplatz im Wasser vor dem Tor
const DOCK_R := 8.0
const COLOR := Color(1.0, 0.7, 0.25)
const MAX_SLOTS := 6
const LEAVE_DIST := 260.0
const CRAFT_SPOTS := {
	"heli": {"pos": Vector3(350, 0, -243), "yaw": -PI / 2},
	"seaplane": {"pos": Vector3(452, 0, -243), "yaw": PI / 2},
}
## Boote, die es zu klauen gibt: Name und Neupreis
const BOATS := {
	"jetski": {"name": "Jetski", "price": 9000},
	"speed": {"name": "Sportboot", "price": 60000},
	"yacht": {"name": "Yacht", "price": 240000},
}
const SELL_SHARE := 0.2        ## so viel vom Neupreis gibt es für ein geklautes Boot (wie beim Hehler)

var main: Node3D
var save: SaveGame
var boat_out: Boat             ## eigenes Boot, das gerade im Wasser ist
var out_index := -1            ## sein Platz in der Liste
var crafts := {}               ## "heli"/"seaplane" -> Aircraft, die dir gehören
var _stalls: Array[Node3D] = []
var _t := 0.0


static func boat_name(kind: String) -> String:
	return BOATS[kind].name


static func sell_price(kind: String) -> int:
	return int(BOATS[kind].price * SELL_SHARE)


static func slot_price(slots: int) -> int:
	return 15000 * (slots - 1)


static func default_data() -> Dictionary:
	return {"slots": 3, "boats": [], "craft": {}}


## Modell eines Boots oder Fluggeräts zum Anschauen (ohne Physik)
static func show_model(kind: String, color: Color) -> Node3D:
	var file: String = {"speed": "speedboat"}.get(kind, kind)
	var m: Node3D = load("res://assets/models/craft/%s.glb" % file).instantiate()
	CarModel.real_paint(m, color)
	return m


func _ready() -> void:
	_build()
	for k in MAX_SLOTS:
		var n := Node3D.new()
		n.position = CENTER + Vector3(0, 0, (k - (MAX_SLOTS - 1) * 0.5) * 4.6)
		n.rotation.y = PI / 2
		add_child(n)
		_stalls.append(n)


## Nach dem Laden: Boote hineinstellen, eigene Fluggeräte aufstellen
func setup(m: Node3D) -> void:
	main = m
	save = main.save
	for kind: String in save.hangar.craft:
		_place_craft(kind, Color.html(save.hangar.craft[kind]))
	refresh()


func refresh() -> void:
	for k in MAX_SLOTS:
		for c in _stalls[k].get_children():
			c.queue_free()
		if k >= save.hangar.boats.size() or (k == out_index and boat_out != null):
			continue
		var e: Dictionary = save.hangar.boats[k]
		var m := show_model(e.kind, Color.html(e.color))
		m.position.y = 0.45 - CarModel.aabb(m).position.y   # Rumpf liegt auf den Böcken
		_stalls[k].add_child(m)


func full() -> bool:
	return save.hangar.boats.size() >= int(save.hangar.slots)


## Steht der Spieler am Hangar? (an Land in der Lichtsäule oder mit dem Boot am Anleger)
func at_dock(b: Boat) -> bool:
	return Vector2(b.global_position.x - DOCK.x, b.global_position.z - DOCK.z).length() < DOCK_R


## Gelandetes Fluggerät nahe genug, um es hier abzustellen?
func can_park(a: Aircraft) -> bool:
	return CRAFT_SPOTS.has(a.kind) and not a.airborne and absf(a.speed) < 3.0 \
		and Vector2(a.global_position.x - CENTER.x, a.global_position.z - CENTER.z).length() < 75.0


func keep_boat(b: Boat) -> bool:
	if full():
		return false
	save.hangar.boats.append({"kind": b.kind, "color": b.color.to_html(false)})
	save.save_game()
	refresh()
	return true


func remove_boat(i: int) -> void:
	if i == out_index and boat_out != null:
		put_back()
	save.hangar.boats.remove_at(i)
	if out_index > i:
		out_index -= 1
	save.save_game()
	refresh()


## Eigenes Boot ins Wasser lassen
func launch(i: int) -> Boat:
	put_back()
	var e: Dictionary = save.hangar.boats[i]
	boat_out = main.boats.add_boat(e.kind, Vector3(DOCK.x, Terrain.WATER_Y, DOCK.z), Color.html(e.color), "mine")
	boat_out.rotation.y = PI / 2
	out_index = i
	refresh()
	return boat_out


## Eigenes Boot zurück in den Hangar
func put_back() -> void:
	if boat_out != null and is_instance_valid(boat_out):
		main.boats.remove(boat_out)
	boat_out = null
	out_index = -1
	refresh()


func _place_craft(kind: String, col: Color) -> Aircraft:
	remove_craft(kind)
	var s: Dictionary = CRAFT_SPOTS[kind]
	var a: Aircraft = main.fleet.add_spots([{"kind": kind, "pos": s.pos, "yaw": s.yaw, "color": col}])[0]
	crafts[kind] = a
	return a


## Fluggerät hier abstellen: es gehört ab jetzt dir und steht immer am Hangar
func keep_craft(a: Aircraft) -> void:
	if crafts.get(a.kind) == a:
		a.reset_home()
		return
	var col := a.color
	a.reset_home()
	_place_craft(a.kind, col)
	save.hangar.craft[a.kind] = col.to_html(false)
	save.save_game()


func remove_craft(kind: String) -> void:
	var a: Aircraft = crafts.get(kind)
	if a != null:
		main.fleet.list.erase(a)
		a.queue_free()
	crafts.erase(kind)
	save.hangar.craft.erase(kind)
	save.save_game()


## Verlassenes eigenes Boot kommt von selbst zurück, wenn du weit weg bist
func _physics_process(delta: float) -> void:
	_t += delta
	if _t < 2.0 or boat_out == null or main == null:
		return
	_t = 0.0
	if not boat_out.is_player and boat_out.global_position.distance_to(main.avatar.global_position) > LEAVE_DIST:
		put_back()


# ---------------------------------------------------------------- Gebäude

func _build() -> void:
	var b := SiteBuilder.new()
	var c := CENTER
	var wall := Color(0.32, 0.38, 0.48)
	var trim := COLOR
	var hx := SIZE.x * 0.5
	var hz := SIZE.y * 0.5
	var h := 5.5
	var rise := 4.2
	b.floor_rect(Rect2(c.x - hx, c.z - hz, SIZE.x, SIZE.y), Harbor.TOP + 0.03, Color(0.62, 0.64, 0.68))
	for s in [-1.0, 1.0]:
		b.box(c + Vector3(0, 0, s * (hz - 0.25)), Vector3(SIZE.x, h, 0.5), wall, true)
		b.box(c + Vector3(0, 3.4, s * hz), Vector3(SIZE.x - 3, 1.1, 0.7), Color(0.3, 0.5, 0.62), false, 0.0, "glass")
		b.box(c + Vector3(0, h - 0.5, s * hz), Vector3(SIZE.x + 0.3, 0.5, 0.8), trim)
		for x in [-1.0, 1.0]:
			b.box(c + Vector3(x * (hx - 0.4), 0, s * (hz - 0.5)), Vector3(0.9, h, 1.2), trim, true)
	# Rundes Dach entlang der Ost-West-Achse, an beiden Seiten offen
	var n := 14
	for k in n:
		var a0 := PI * k / n
		var a1 := PI * (k + 1) / n
		var p := Vector3(0, h + sin(a0) * rise, -cos(a0) * hz)
		var q := Vector3(0, h + sin(a1) * rise, -cos(a1) * hz)
		var m := Vector3(0, sin(a0) + sin(a1), -(cos(a0) + cos(a1))).normalized()
		var x0 := Vector3(-hx, 0, 0)
		var x1 := Vector3(hx, 0, 0)
		b._quad(b._solid, c + p + x0, c + q + x0, c + q + x1, c + p + x1, m, wall.lightened(0.2))
		var d := Vector3(0, -0.2, 0)
		b._quad(b._solid, c + p + x0 + d, c + q + x0 + d, c + q + x1 + d, c + p + x1 + d, -m, Color(0.6, 0.62, 0.66))
		for x in [x0, x1]:
			b.beam(c + p + x, c + q + x, 0.55, trim)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(SIZE.x, 0.3, p.distance_to(q))
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.RIGHT, -atan2(q.y - p.y, q.z - p.z)), c + (p + q) * 0.5)
		b.body.add_child(cs)
	# Deckenlicht
	for z in [-8.0, 0.0, 8.0]:
		b.box(c + Vector3(0, h + 2.2, z), Vector3(SIZE.x - 6, 0.12, 0.4), Color(1, 0.96, 0.85), false, 0.0, "light")
	# Lagerböcke und Schienen zum Wasser
	for k in MAX_SLOTS:
		var z := (k - (MAX_SLOTS - 1) * 0.5) * 4.6
		for x in [-1.3, 1.2]:
			b.box(c + Vector3(x, 0.03, z), Vector3(0.35, 0.42, 2.6), Color(0.45, 0.32, 0.2))
		b.floor_rect(Rect2(c.x - hx + 0.6, c.z + z + 2.2, SIZE.x - 1.2, 0.12), Harbor.TOP + 0.05, trim)
	for z in [-0.9, 0.9]:
		b.box(Vector3(405.5, Harbor.TOP, DOCK.z + z), Vector3(9, 0.1, 0.16), Color(0.35, 0.36, 0.4))
		b.beam(Vector3(410, Harbor.TOP + 0.05, DOCK.z + z), Vector3(413.5, -2.5, DOCK.z + z), 0.16, Color(0.35, 0.36, 0.4))
	# Schriftzug zur Straße und zum Wasser
	b.label("MEIN HANGAR", c + Vector3(-hx - 0.4, h + rise + 1.3, 0), -PI / 2, 190, trim)
	b.label("MEIN HANGAR", c + Vector3(hx + 0.4, h + rise + 1.3, 0), PI / 2, 190, trim)
	# Werkbank und Regal
	b.box(c + Vector3(-9, 0, hz - 1.2), Vector3(4, 1.0, 1.0), Color(0.5, 0.35, 0.2), true)
	b.box(c + Vector3(-4, 0, hz - 1.0), Vector3(2.4, 2.4, 0.7), Color(0.75, 0.2, 0.15), true)
	# Platz für den Hubschrauber
	var pad: Vector3 = CRAFT_SPOTS.heli.pos
	b.floor_ring(Vector2(pad.x, pad.z), 6.6, 7.2, 0.08, trim)
	b.floor_ring(Vector2(pad.x, pad.z), 0.0, 6.6, 0.06, Color(0.26, 0.28, 0.32))
	for dz in [-2.0, 2.0]:
		b.floor_rect(Rect2(pad.x - 2.8, pad.z + dz - 0.35, 5.6, 0.7), 0.09, Color(0.95, 0.95, 0.95))
	b.floor_rect(Rect2(pad.x - 0.35, pad.z - 2.0, 0.7, 4.0), 0.09, Color(0.95, 0.95, 0.95))
	b.commit(self)
	var lamp := OmniLight3D.new()
	lamp.position = c + Vector3(0, 5.5, 0)
	lamp.light_color = Color(1, 0.93, 0.8)
	lamp.light_energy = 2.2
	lamp.omni_range = 20.0
	lamp.omni_attenuation = 0.7
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	add_child(lamp)
