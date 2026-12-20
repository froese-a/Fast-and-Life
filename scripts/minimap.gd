class_name Minimap
extends Control
## Kleine Karte oben rechts: Rennstrecke, Stadtstraßen, Ziele und der Spieler.

var track: Track
var city: City
var player: Node3D
var markers: Array = []   # [{pos: Vector3, color: Color}]

const WORLD_RECT := Rect2(-240, -800, 480, 1020)   # x, z Bereich der Karte
var _track_pts := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if track:
		var n := 120
		for k in n + 1:
			var p: Vector3 = track.sample(track.length * k / n).pos
			_track_pts.append(Vector2(p.x, p.z))


func _map(p: Vector2) -> Vector2:
	return (p - WORLD_RECT.position) / WORLD_RECT.size * size


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
	var road := Color(0.85, 0.85, 0.85, 0.85)
	if city:
		var a := city.node_pos(0, 0)
		var b := city.node_pos(City.NX - 1, City.NZ - 1)
		for j in City.NZ:
			var z := a.z + j * City.SPACING
			draw_line(_map(Vector2(a.x, z)), _map(Vector2(b.x, z)), road, 2.0)
		for i in City.NX:
			var x := a.x + i * City.SPACING
			draw_line(_map(Vector2(x, a.z)), _map(Vector2(x, b.z)), road, 2.0)
		draw_line(_map(Vector2(City.CONNECTOR_X, b.z)), _map(Vector2(City.CONNECTOR_X, City.CONNECTOR_Z_END)), road, 2.0)
	if _track_pts.size() > 1:
		var pts := PackedVector2Array()
		for p in _track_pts:
			pts.append(_map(p))
		draw_polyline(pts, Color(1, 0.35, 0.35, 0.9), 2.5)
	for m in markers:
		var mp: Vector3 = m.pos
		draw_circle(_map(Vector2(mp.x, mp.z)), 5.0, m.color)
	if player:
		var pp := _map(Vector2(player.global_position.x, player.global_position.z))
		var f: Vector3 = player.global_basis.z
		var d := Vector2(f.x, f.z).normalized()
		var r := Vector2(-d.y, d.x)
		var tri := PackedVector2Array([pp + d * 8.0, pp - d * 5.0 + r * 5.0, pp - d * 5.0 - r * 5.0])
		draw_colored_polygon(tri, Color(1, 0.9, 0.2))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.4), false, 1.0)
