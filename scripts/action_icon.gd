class_name ActionIcon
extends Control
## Rundes Symbol für eine Aktion (Rennen, Kasino, Laufen, Klettern ...).
## Wird mit Vektorbefehlen gezeichnet (scharf, kein Bild nötig).
## Hat einen TouchScreenButton als Kind, der die Eingabe-Aktion auslöst.

var kind := "" : set = set_kind
var accent := Color(0.15, 0.75, 1.0) : set = set_accent
var button: TouchScreenButton
var _pressed := false

const WHITE := Color(1, 1, 1, 0.97)

## Zeichenziel: normalerweise das Symbol selbst. paint() zeichnet damit auf eine
## andere Fläche (z. B. die Karte), an Position _o mit Kantenlänge _sz.
var _ci: CanvasItem = self
var _o := Vector2.ZERO
var _sz := -1.0
static var _painter: ActionIcon


## Symbol auf eine fremde Fläche zeichnen (nur innerhalb von deren draw-Aufruf).
## center: Mitte, px: Durchmesser in Pixeln.
static func paint(ci: CanvasItem, center: Vector2, px: float, kind_name: String, col: Color) -> void:
	if _painter == null:
		_painter = ActionIcon.new("", 10)
	_painter._ci = ci
	_painter._o = center - Vector2(px, px) * 0.5
	_painter._sz = px
	_painter.kind = kind_name
	_painter.accent = col
	_painter._draw()
	_painter._ci = _painter


func _init(action := "interact", size_px := 84) -> void:
	custom_minimum_size = Vector2(size_px, size_px)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button = TouchScreenButton.new()
	button.action = action
	var sh := CircleShape2D.new()
	sh.radius = size_px * 0.55
	button.shape = sh
	button.position = Vector2(size_px, size_px) * 0.5
	add_child(button)


func set_kind(k: String) -> void:
	if k != kind:
		kind = k
		queue_redraw()


func set_accent(c: Color) -> void:
	accent = c
	queue_redraw()


func _process(_d: float) -> void:
	var p := button.is_pressed()
	if p != _pressed:
		_pressed = p
		queue_redraw()


# Koordinaten in einem 100er-Raster auf die echte Größe umrechnen
func _p(x: float, y: float) -> Vector2:
	return _o + Vector2(x, y) * _w() / 100.0


## Wie _p, aber ohne Verschiebung (für Größen und gedrehte Teile)
func _v(x: float, y: float) -> Vector2:
	return Vector2(x, y) * _w() / 100.0


func _s(v: float) -> float:
	return v * _w() / 100.0


func _w() -> float:
	return _sz if _sz > 0.0 else size.x


func _line(pts: Array, w: float, col := WHITE) -> void:
	var pv := PackedVector2Array()
	for q in pts:
		pv.append(_p(q.x, q.y))
	_ci.draw_polyline(pv, col, _s(w), true)
	for q in pv:
		_ci.draw_circle(q, _s(w) * 0.5, col, true, -1.0, true)


func _poly(pts: Array, col := WHITE) -> void:
	var pv := PackedVector2Array()
	for q in pts:
		pv.append(_p(q.x, q.y))
	_ci.draw_colored_polygon(pv, col)


func _rect(x0: float, y0: float, x1: float, y1: float, col := WHITE) -> void:
	_ci.draw_rect(Rect2(_p(x0, y0), _v(x1 - x0, y1 - y0)), col)


func _circle(x: float, y: float, r: float, col := WHITE) -> void:
	_ci.draw_circle(_p(x, y), _s(r), col, true, -1.0, true)


func _ring(x: float, y: float, r: float, w: float, col := WHITE) -> void:
	_ci.draw_arc(_p(x, y), _s(r), 0, TAU, 48, col, _s(w), true)


func _draw() -> void:
	var bg := accent.darkened(0.45)
	bg.a = 0.82
	if _pressed:
		bg = accent.darkened(0.1)
		bg.a = 0.95
	_circle(50, 50, 47, bg)
	_ring(50, 50, 46, 3.5, accent.lightened(0.35))
	var hole := bg   # "Löcher" im Symbol in Hintergrundfarbe
	match kind:
		"nitro":
			# Gasflasche mit Flamme
			_rect(34, 34, 58, 80)
			_circle(46, 35, 12)
			_rect(42, 16, 50, 26)
			_rect(37, 14, 55, 19)
			_rect(34, 48, 58, 62, hole)
			_poly([Vector2(70, 78), Vector2(63, 66), Vector2(71, 46), Vector2(80, 66)])
		"race":
			_line([Vector2(28, 20), Vector2(28, 82)], 5)
			for row in 3:
				for col in 4:
					var c := WHITE if (row + col) % 2 == 0 else Color(0.08, 0.08, 0.1, 0.95)
					_rect(30 + col * 12, 22 + row * 11, 42 + col * 12, 33 + row * 11, c)
			_ring(54, 38.5, 0, 0)
		"dealer":
			_poly([Vector2(14, 64), Vector2(14, 52), Vector2(28, 47), Vector2(38, 34), Vector2(64, 34),
				Vector2(74, 46), Vector2(86, 50), Vector2(86, 64)])
			_poly([Vector2(41, 38), Vector2(50, 38), Vector2(50, 46), Vector2(33, 46)], hole)
			_poly([Vector2(54, 38), Vector2(62, 38), Vector2(69, 46), Vector2(54, 46)], hole)
			for wx in [31.0, 70.0]:
				_circle(wx, 65, 10, hole)
				_circle(wx, 65, 7.5)
				_circle(wx, 65, 3, hole)
		"car":
			# Lenkrad = Losfahren
			_ring(50, 50, 28, 8)
			_circle(50, 52, 9)
			_line([Vector2(22, 48), Vector2(50, 52), Vector2(78, 48)], 7)
			_line([Vector2(50, 52), Vector2(50, 78)], 7)
		"garage":
			_line([Vector2(30, 72), Vector2(60, 42)], 11)
			_circle(66, 35, 15)
			_poly([Vector2(66, 35), Vector2(74, 16), Vector2(88, 30)], bg)
			_circle(66, 35, 5, hole)
			_circle(30, 72, 3, hole)
		"home", "manage":
			_poly([Vector2(16, 50), Vector2(50, 20), Vector2(84, 50)])
			_rect(27, 48, 73, 80)
			_rect(44, 60, 56, 80, hole)
			_rect(31, 54, 40, 63, hole)
			_rect(60, 54, 69, 63, hole)
		"bank":
			# Bankgebäude mit Säulen
			_poly([Vector2(16, 42), Vector2(50, 20), Vector2(84, 42)])
			_circle(50, 34, 4, hole)
			for x in [24.0, 40.0, 54.0, 70.0]:
				_rect(x, 46, x + 7, 69)
			_rect(18, 72, 82, 80)
		"casino", "poker":
			# Spielchip
			_circle(50, 50, 30)
			for i in 8:
				var a := i * TAU / 8.0
				var q := Vector2(50, 50) + Vector2(cos(a), sin(a)) * 25.0
				_circle(q.x, q.y, 4.5, accent.darkened(0.15))
			_circle(50, 50, 18, accent.darkened(0.15))
			_circle(50, 50, 13)
			_poly(_star(50, 50, 9, 4), accent.darkened(0.15))
		"bj":
			_card(32, 20, 0.0)
			_spade(50, 50, Color(0.08, 0.08, 0.1))
		"videopoker":
			_card(22, 24, -0.18)
			_card(42, 20, 0.15)
			_heart(60, 50, Color(0.9, 0.12, 0.15))
		"slot":
			_rect(22, 26, 70, 80)
			_rect(26, 20, 66, 28)
			for i in 3:
				_rect(27 + i * 14, 40, 37 + i * 14, 60, hole)
				_circle(32 + i * 14, 50, 3.5, Color(1, 0.8, 0.2))
			_line([Vector2(78, 34), Vector2(78, 60), Vector2(70, 60)], 4)
			_circle(78, 30, 5.5, Color(1, 0.3, 0.3))
		"fence":
			_rect(16, 34, 84, 68)
			_rect(20, 38, 80, 64, hole)
			_rect(23, 41, 77, 61)
			var font := ThemeDB.fallback_font
			var fs := int(_s(30))
			_ci.draw_string(font, _p(23, 61) + Vector2(0, -_s(3)), "$", HORIZONTAL_ALIGNMENT_CENTER, _s(54), fs, bg)
		"steal":
			# Schlüssel
			_circle(32, 50, 16)
			_circle(32, 50, 7, hole)
			_line([Vector2(46, 50), Vector2(82, 50)], 8)
			_rect(66, 50, 72, 64)
			_rect(76, 50, 82, 60)
		"exit":
			_line([Vector2(48, 30), Vector2(48, 20), Vector2(22, 20), Vector2(22, 80), Vector2(48, 80), Vector2(48, 70)], 5)
			_line([Vector2(34, 50), Vector2(72, 50)], 7)
			_poly([Vector2(84, 50), Vector2(68, 36), Vector2(68, 64)])
		"run":
			_circle(62, 20, 8.5)
			_line([Vector2(57, 33), Vector2(47, 57)], 9)
			_line([Vector2(56, 36), Vector2(68, 46), Vector2(78, 40)], 6)
			_line([Vector2(54, 36), Vector2(40, 40), Vector2(32, 50)], 6)
			_line([Vector2(47, 57), Vector2(62, 65), Vector2(64, 82)], 7)
			_line([Vector2(47, 57), Vector2(38, 72), Vector2(22, 74)], 7)
		"climb":
			# Mauer rechts, Figur zieht sich hoch, Pfeil nach oben
			_rect(60, 34, 86, 84)
			for r in 4:
				_rect(60, 45 + r * 11, 86, 47 + r * 11, hole)
				var bx := 72.0 if r % 2 == 0 else 66.0
				_rect(bx, 34 + r * 11 + (2 if r > 0 else 0), bx + 2, 45 + r * 11, hole)
			_circle(44, 28, 8)
			_line([Vector2(45, 38), Vector2(43, 60)], 8.5)
			_line([Vector2(46, 40), Vector2(55, 33), Vector2(62, 30)], 6)
			_line([Vector2(45, 44), Vector2(58, 48)], 6)
			_line([Vector2(43, 60), Vector2(56, 64), Vector2(58, 72)], 6.5)
			_line([Vector2(43, 60), Vector2(38, 74), Vector2(40, 86)], 6.5)
			_line([Vector2(20, 72), Vector2(20, 40)], 5)
			_poly([Vector2(20, 28), Vector2(12, 42), Vector2(28, 42)])
		"mission":
			# Stern: Auftrag annehmen
			_poly(_star(50, 52, 32, 13))
		"courier":
			# Paket mit Schnur
			_poly([Vector2(20, 38), Vector2(50, 26), Vector2(80, 38), Vector2(50, 50)])
			_poly([Vector2(20, 42), Vector2(48, 54), Vector2(48, 82), Vector2(20, 70)])
			_poly([Vector2(52, 54), Vector2(80, 42), Vector2(80, 70), Vector2(52, 82)])
			_line([Vector2(35, 32), Vector2(65, 44), Vector2(65, 76)], 3.5, hole)
		"taxi":
			# Auto mit Taxischild
			_rect(40, 22, 60, 32)
			_poly([Vector2(14, 70), Vector2(14, 56), Vector2(26, 52), Vector2(36, 36), Vector2(64, 36),
				Vector2(74, 52), Vector2(86, 56), Vector2(86, 70)])
			_poly([Vector2(39, 40), Vector2(48, 40), Vector2(48, 50), Vector2(31, 50)], hole)
			_poly([Vector2(52, 40), Vector2(61, 40), Vector2(68, 50), Vector2(52, 50)], hole)
			for wx in [30.0, 70.0]:
				_circle(wx, 71, 9, hole)
				_circle(wx, 71, 6.5)
		"stvo":
			# Tempo-Schild
			_circle(50, 50, 32)
			_ring(50, 50, 27, 8, Color(0.85, 0.1, 0.1))
			var f := ThemeDB.fallback_font
			_ci.draw_string(f, _p(30, 61), "50", HORIZONTAL_ALIGNMENT_CENTER, _s(40), int(_s(28)), Color(0.08, 0.08, 0.1))
		"wanted":
			# Polizeistern
			_poly(_star(50, 50, 34, 16))
			_circle(50, 50, 10, hole)
		"boat":
			_poly([Vector2(14, 56), Vector2(86, 56), Vector2(74, 72), Vector2(24, 72)])
			_line([Vector2(48, 20), Vector2(48, 54)], 4)
			_poly([Vector2(52, 22), Vector2(74, 50), Vector2(52, 50)])
			_line([Vector2(14, 82), Vector2(30, 78), Vector2(46, 82), Vector2(62, 78), Vector2(78, 82)], 3.5)
		"airport":
			# Flugzeug von oben, Nase schräg nach oben
			_line([Vector2(26, 76), Vector2(72, 28)], 9)
			_poly([Vector2(56, 34), Vector2(66, 46), Vector2(72, 78), Vector2(64, 82), Vector2(46, 56)])
			_poly([Vector2(66, 46), Vector2(54, 32), Vector2(20, 26), Vector2(16, 34), Vector2(44, 54)])
			_poly([Vector2(26, 66), Vector2(36, 76), Vector2(38, 88), Vector2(32, 88), Vector2(26, 76), Vector2(14, 70), Vector2(14, 64)])
		"heli":
			_line([Vector2(16, 26), Vector2(84, 26)], 5)
			_line([Vector2(50, 26), Vector2(50, 40)], 5)
			_circle(56, 52, 15)
			_line([Vector2(48, 50), Vector2(16, 44)], 6)
			_line([Vector2(16, 36), Vector2(16, 54)], 4)
			_line([Vector2(38, 76), Vector2(74, 76)], 4.5)
			_circle(63, 50, 6, hole)
		"hangar":
			# Halle mit rundem Dach, darin ein Boot
			_ci.draw_arc(_p(50, 50), _s(32), PI, TAU, 32, WHITE, _s(7), true)
			_line([Vector2(18, 50), Vector2(18, 80)], 7)
			_line([Vector2(82, 50), Vector2(82, 80)], 7)
			_poly([Vector2(28, 62), Vector2(72, 62), Vector2(64, 76), Vector2(35, 76)])
			_poly([Vector2(42, 59), Vector2(48, 49), Vector2(60, 59)])
		"harbor":
			# Anker
			_ring(50, 24, 7, 5)
			_line([Vector2(50, 32), Vector2(50, 80)], 6)
			_line([Vector2(34, 42), Vector2(66, 42)], 5.5)
			_ci.draw_arc(_p(50, 52), _s(28), 0.15, PI - 0.15, 32, WHITE, _s(6), true)
			_poly([Vector2(14, 60), Vector2(24, 48), Vector2(30, 62)])
			_poly([Vector2(86, 60), Vector2(76, 48), Vector2(70, 62)])
		"swim":
			_circle(66, 34, 8)
			_line([Vector2(22, 52), Vector2(40, 44), Vector2(58, 48), Vector2(74, 44)], 7)
			for k in 2:
				var y := 64.0 + k * 12.0
				_line([Vector2(14, y), Vector2(26, y - 4), Vector2(38, y), Vector2(50, y - 4), Vector2(62, y), Vector2(74, y - 4), Vector2(86, y)], 3.5)
		"offroad", "mine":
			# Berge
			_poly([Vector2(12, 78), Vector2(40, 30), Vector2(62, 78)])
			_poly([Vector2(42, 78), Vector2(66, 40), Vector2(88, 78)])
			_poly([Vector2(40, 30), Vector2(33, 42), Vector2(47, 42)], hole)
		"drift":
			# Auto schräg mit Rauchwolken
			_ci.draw_set_transform(_p(56, 50), -0.5, Vector2.ONE)
			_ci.draw_rect(Rect2(-_v(12, 22), _v(24, 44)), WHITE)
			_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_circle(26, 70, 9)
			_circle(18, 58, 6)
			_circle(34, 80, 6)
		"jump":
			_poly([Vector2(12, 80), Vector2(44, 80), Vector2(44, 64)])
			_ci.draw_set_transform(_p(66, 40), -0.35, Vector2.ONE)
			_ci.draw_rect(Rect2(-_v(18, 7), _v(36, 14)), WHITE)
			_ci.draw_circle(_v(-10, 9), _s(6), WHITE)
			_ci.draw_circle(_v(10, 9), _s(6), WHITE)
			_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_line([Vector2(30, 52), Vector2(40, 46)], 3)
			_line([Vector2(26, 42), Vector2(36, 36)], 3)
		"halfpipe":
			# U-förmige Rinne, darüber ein Pfeil im Kreis
			var u: Array = [Vector2(12, 46)]
			for k in 13:
				var a := PI - PI * k / 12.0
				u.append(Vector2(50 + cos(a) * 32, 50 + sin(a) * 28))
			u.append(Vector2(88, 46))
			_line(u, 7)
			_ci.draw_arc(_p(50, 40), _s(15), -PI * 1.1, PI * 0.35, 24, WHITE, _s(5), true)
			_poly([Vector2(48, 58), Vector2(66, 57), Vector2(58, 43)])
		"loop":
			# Looping mit Ein- und Ausfahrt
			_ring(50, 42, 24, 7)
			_line([Vector2(12, 74), Vector2(52, 66)], 7)
			_line([Vector2(48, 66), Vector2(88, 74)], 7)
		"speed":
			# Tacho
			_ci.draw_arc(_p(50, 58), _s(30), PI, TAU, 32, WHITE, _s(7), true)
			_line([Vector2(50, 58), Vector2(72, 38)], 6)
			_circle(50, 58, 7)
		"map":
			# Ortsmarke
			_circle(50, 40, 20)
			_poly([Vector2(32, 48), Vector2(68, 48), Vector2(50, 82)])
			_circle(50, 40, 8, hole)
		"bike":
			# Motorrad
			_ring(26, 64, 13, 5)
			_ring(74, 64, 13, 5)
			_poly([Vector2(26, 64), Vector2(44, 44), Vector2(66, 44), Vector2(74, 64), Vector2(58, 58), Vector2(40, 58)])
			_line([Vector2(62, 44), Vector2(68, 30), Vector2(76, 30)], 5)
		"plane":
			# Flugzeug von oben
			_poly([Vector2(47, 14), Vector2(53, 14), Vector2(55, 86), Vector2(45, 86)])
			_poly([Vector2(14, 52), Vector2(86, 52), Vector2(86, 60), Vector2(14, 60)])
			_poly([Vector2(32, 80), Vector2(68, 80), Vector2(68, 86), Vector2(32, 86)])
		"parachute":
			draw_arc(_p(50, 46), _s(32), PI, TAU, 24, WHITE, _s(8), true)
			_line([Vector2(18, 46), Vector2(50, 78)], 3)
			_line([Vector2(82, 46), Vector2(50, 78)], 3)
			_line([Vector2(50, 14), Vector2(50, 78)], 3)
			_circle(50, 80, 6)
		"ped":
			# Fußgänger
			_circle(50, 22, 9)
			_line([Vector2(50, 34), Vector2(50, 58)], 9)
			_line([Vector2(50, 38), Vector2(36, 52)], 6)
			_line([Vector2(50, 38), Vector2(64, 52)], 6)
			_line([Vector2(50, 58), Vector2(40, 82)], 7)
			_line([Vector2(50, 58), Vector2(60, 82)], 7)
		"gift":
			_rect(20, 44, 80, 82)
			_rect(16, 34, 84, 46)
			_rect(46, 34, 54, 82, hole)
			_circle(40, 26, 8)
			_circle(60, 26, 8)
		"daily":
			# Kalenderblatt mit Haken
			_rect(20, 24, 80, 82)
			_rect(20, 24, 80, 36, accent.lightened(0.2))
			_rect(30, 16, 36, 30)
			_rect(64, 16, 70, 30)
			_line([Vector2(34, 58), Vector2(46, 70), Vector2(68, 46)], 7, hole)
		"police":
			# Polizeistern
			_poly(_star(50, 52, 36, 16))
			_circle(50, 52, 8, hole)
		"clothes":
			# T-Shirt
			_poly([Vector2(16, 36), Vector2(36, 20), Vector2(64, 20), Vector2(84, 36), Vector2(74, 50),
				Vector2(68, 45), Vector2(68, 82), Vector2(32, 82), Vector2(32, 45), Vector2(26, 50)])
			_circle(50, 20, 9, hole)
		"paint":
			# Farbroller
			_rect(20, 20, 70, 42)
			_line([Vector2(70, 31), Vector2(81, 31), Vector2(81, 53), Vector2(48, 53), Vector2(48, 62)], 5)
			_rect(42, 60, 54, 84)
		"hotel":
			# Bett
			_rect(16, 30, 24, 78)
			_rect(16, 50, 84, 66)
			_rect(76, 56, 84, 78)
			_rect(28, 38, 46, 48)
			_rect(48, 40, 84, 50)
		"office":
			# Hochhaus mit Fenstern
			_rect(30, 16, 70, 84)
			for row in 4:
				for col in 3:
					_rect(36 + col * 11, 22 + row * 13, 42 + col * 11, 30 + row * 13, hole)
			_rect(45, 72, 55, 84, hole)
		"park":
			# Baum
			_rect(45, 54, 55, 84)
			_circle(50, 38, 24)
			_circle(34, 50, 12)
			_circle(66, 50, 12)
		"parking":
			# P
			_line([Vector2(38, 80), Vector2(38, 22), Vector2(54, 22)], 10)
			_line([Vector2(38, 54), Vector2(54, 54)], 10)
			_ci.draw_arc(_p(54, 38), _s(16), -PI / 2, PI / 2, 20, WHITE, _s(10), true)
		_:
			# Unbekannt: Pfeil nach rechts
			_poly([Vector2(38, 28), Vector2(72, 50), Vector2(38, 72)])


func _card(x: float, y: float, rot: float) -> void:
	var c := _p(x + 18, y + 30)
	_ci.draw_set_transform(c, rot, Vector2.ONE)
	var r := Rect2(-_v(18, 30), _v(36, 60))
	var sb := StyleBoxFlat.new()
	sb.bg_color = WHITE
	sb.set_corner_radius_all(int(_s(5)))
	sb.border_color = Color(0.2, 0.2, 0.25)
	sb.set_border_width_all(maxi(1, int(_s(1.5))))
	_ci.draw_style_box(sb, r)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _spade(x: float, y: float, col: Color) -> void:
	_poly([Vector2(x, y - 16), Vector2(x - 13, y + 1), Vector2(x + 13, y + 1)], col)
	_circle(x - 6.5, y + 2, 7, col)
	_circle(x + 6.5, y + 2, 7, col)
	_poly([Vector2(x, y + 2), Vector2(x - 6, y + 15), Vector2(x + 6, y + 15)], col)


func _heart(x: float, y: float, col: Color) -> void:
	_circle(x - 6, y - 4, 7, col)
	_circle(x + 6, y - 4, 7, col)
	_poly([Vector2(x - 12.6, y - 1.5), Vector2(x + 12.6, y - 1.5), Vector2(x, y + 14)], col)


func _star(x: float, y: float, ro: float, ri: float) -> Array:
	var pts := []
	for q in 10:
		var r := ro if q % 2 == 0 else ri
		var a := -PI / 2 + q * PI / 5
		pts.append(Vector2(x + cos(a) * r, y + sin(a) * r))
	return pts
