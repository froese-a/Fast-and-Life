extends SceneTree
## Test: Profil oben links im Startmenü zeigt Name und Bild, Änderungen landen im Spielstand
var main: Node3D
var frame := 0
var fails := []


func _initialize() -> void:
	SaveGame.disabled = true
	StartMenu.force = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		var card: ProfileCard = main.start_menu.profile_card
		if card.display_name() != "Dein Profil" or card._picture == null:
			fails.append("Standardprofil fehlt")
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		img.fill(Color.RED)
		card._on_profile([JSON.stringify({"name": "  Turbo Andi mit viel zu langem Namen ", "bild": Marshalls.raw_to_base64(img.save_jpg_to_buffer())})])
		if main.save.profile.name != "Turbo Andi mit v" or card._picture.get_image().get_pixel(5, 5).r < 0.9:
			fails.append("Profil nicht übernommen: %s" % main.save.profile.name)
		card.set_profile("X", "kein-bild")
		if card._picture == null:
			fails.append("kaputtes Bild ohne Ersatz")
		main.start_menu._show_settings()
		if card.visible:
			fails.append("Profil verdeckt die Einstellungen")
		print("FEHLER: ", fails if not fails.is_empty() else "keine")
		quit()
	return false
