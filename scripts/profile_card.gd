class_name ProfileCard
extends Button
## Profil oben links im Startmenü: Bild und Benutzername. Antippen öffnet das Profil-Fenster
## der Webseite (web/konto.js), dort lassen sich Bild, Name und Google-Konto ändern.
## Das Fenster ist HTML, weil nur so auf dem iPad die Tastatur und die Fotoauswahl aufgehen.

const PICTURE := 64.0

var save: SaveGame
var _picture: Texture2D
var _callback: JavaScriptObject     ## muss gehalten werden, sonst kommt die Antwort nicht an


func _ready() -> void:
	position = Vector2(28, 14)
	custom_minimum_size = Vector2(400, PICTURE + 16)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.03, 0.08, 0.82)
		sb.border_color = Color(1, 0.8, 0.3) if state != "normal" else Color(1, 0.25, 0.75)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(PICTURE / 2 + 8))
		add_theme_stylebox_override(state, sb)
	pressed.connect(_open)
	var k := SaveGame.konto()
	if k != null:
		_callback = JavaScriptBridge.create_callback(_on_profile)
		k.beiProfil(_callback)
	refresh()


func refresh() -> void:
	_picture = null
	var data := Marshalls.base64_to_raw(str(save.profile.get("bild", ""))) if save.profile.get("bild", "") != "" else PackedByteArray()
	var img := Image.new()
	if not data.is_empty() and img.load_jpg_from_buffer(data) == OK:
		_picture = ImageTexture.create_from_image(img)
	else:
		_picture = load("res://assets/ui/fahrer.jpg")
	queue_redraw()


func display_name() -> String:
	var n := str(save.profile.get("name", ""))
	return n if n != "" else "Dein Profil"


func _draw() -> void:
	var r := PICTURE / 2
	var c := Vector2(8 + r, size.y / 2)
	# Bild rund ausschneiden: Kreis als Vieleck mit Bildkoordinaten
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var d := Vector2.from_angle(TAU * i / 48.0)
		pts.append(c + d * r)
		uvs.append(Vector2(0.5, 0.5) + d * 0.5)
	draw_colored_polygon(pts, Color.WHITE, uvs, _picture)
	var font := get_theme_default_font()
	var x := 8 + PICTURE + 14
	draw_string(font, Vector2(x, size.y / 2 - 2), display_name(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 24, 24, Color.WHITE)
	draw_string(font, Vector2(x, size.y / 2 + 22), "Bild, Name und Google-Konto", HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 24, 16, Color(0.75, 0.72, 0.85))


func _open() -> void:
	var k := SaveGame.konto()
	if k != null:
		k.oeffnen(JSON.stringify(save.profile))


func _on_profile(args: Array) -> void:
	var p: Variant = JSON.parse_string(str(args[0]))
	if p is Dictionary:
		set_profile(str(p.get("name", "")), str(p.get("bild", "")))


func set_profile(n: String, picture: String) -> void:
	save.profile = {"name": n.strip_edges().left(16), "bild": picture}
	save.save_game()
	refresh()
