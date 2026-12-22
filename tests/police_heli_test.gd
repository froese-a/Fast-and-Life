extends SceneTree
## Fünfter Stern und Polizei-Heli: kommt, folgt, rammt Auto, Figur und Hubschrauber,
## verfehlt beim Ausweichen, zerschellt am Haus, dreht ab.
## Mit Ordner als Argument (-- <ordner>) werden Bilder gespeichert (braucht ein Fenster).
var main: Node3D
var fails := []
var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
		DirAccess.make_dir_recursive_absolute(out_dir)
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func check(ok: bool, text: String) -> void:
	print(("ok    " if ok else "FEHLT ") + text)
	if not ok:
		fails.append(text)


func wait(sec: float) -> void:
	for k in int(sec * Engine.physics_ticks_per_second):
		await physics_frame


func save_shot(name: String) -> void:
	if out_dir != "":
		await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


## Heli schräg über das Ziel stellen und sofort angreifen lassen
func attack(h: PoliceHeli, off := Vector3(0, 14, -24)) -> void:
	h.global_position = main.avatar.global_position + off
	h.vel = Vector3.ZERO
	h._air_time = 0.0
	h._begin_dive(h._player_pos())


func dive_end(h: PoliceHeli) -> void:
	for k in 500:
		if h.state != PoliceHeli.State.DIVE:
			return
		await physics_frame


func _run() -> void:
	await wait(0.5)
	main.hud._help.visible = false
	var crime: Crime = main.crime
	var h: PoliceHeli = crime.heli
	h.spread = 0.0
	# Auf der Rennstrecke (frei von Häusern)
	crime.set_wanted(4)
	await wait(0.5)
	check(not h.active, "kein Heli bei 4 Sternen")
	crime.set_wanted(9)
	check(crime.wanted == 5 and crime.cops.size() == 4, "5 Sterne, 4 Streifenwagen")
	await wait(0.5)
	check(h.active, "Heli kommt bei 5 Sternen")
	for c in crime.cops:
		c.freeze = true
	# Er findet dich von allein und greift an
	var found := false
	for k in 40:
		await wait(0.5)
		if h.state == PoliceHeli.State.AIM:
			found = true
			await wait(0.2)
			await save_shot("heli_zielt")
			break
	check(found, "Heli findet dich und zielt (Abstand %.0f m)" % h.global_position.distance_to(main.car.global_position))
	check(h.sees_player(), "Heli hat dich im Blick")
	# Auto rammen
	main.car.damage = 0.0
	var n := h.hits
	attack(h)
	await dive_end(h)
	check(h.hits == n + 1 and main.car.damage > 5.0, "Auto gerammt, Schaden %.0f" % main.car.damage)
	await save_shot("heli_rammt")
	await wait(3.0)
	check(h.global_position.y > main.car.global_position.y + 8.0, "steigt danach wieder")
	# Ausweichen: kurz nach Beginn des Sturzflugs zur Seite
	n = h.hits
	attack(h, Vector3(0, 16, -45))
	await wait(0.35)
	main.car.global_position += main.car.global_basis.x * 11.0
	await dive_end(h)
	check(h.hits == n, "Ausweichen hilft")
	# Zu Fuß
	main._exit_car()
	await wait(0.5)
	main.person_health = 100.0
	attack(h)
	await dive_end(h)
	check(main.person_health < 80.0, "Figur getroffen, Leben %.0f" % main.person_health)
	# Hauswand dazwischen: Heli zerschellt
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40, 60, 3)
	cs.shape = bs
	wall.add_child(cs)
	main.add_child(wall)
	wall.global_position = main.avatar.global_position + Vector3(0, 5, -9)
	await wait(0.1)
	h.global_position = main.avatar.global_position + Vector3(0, 14, -24)
	h._look_t = 0.0
	await wait(0.02)
	check(not h._sees, "hinter der Wand unsichtbar")
	attack(h)
	await dive_end(h)
	check(h.wrecks == 1 and not h.active, "Heli zerschellt an der Wand")
	wall.queue_free()
	crime.set_wanted(0)
	# Du fliegst selbst: Heli kommt schon bei einem Stern
	var mine: Aircraft = null
	for a in main.fleet.list:
		if a.kind == "heli":
			mine = a
			break
	main.walker.global_position = mine.global_position + mine.global_basis.x * 3.0 + Vector3.UP * 0.3
	await wait(0.2)
	main._enter_boat(mine)
	Input.action_press("fly_gas")
	await wait(6.0)
	Input.action_release("fly_gas")
	h._away = 0.0
	crime.set_wanted(1)
	await wait(0.3)
	check(h.active, "Heli kommt, wenn du selbst Hubschrauber fliegst")
	main.cam.snap()
	for k in 3:
		attack(h, Vector3(0, 12, -24))
		await dive_end(h)
		if k == 0:
			check(mine.hull < 100.0 and not mine.crashed, "Hubschrauber getroffen, noch %.0f %%" % mine.hull)
			await save_shot("heli_luftkampf")
	check(mine.crashed, "dritter Treffer: Absturz")
	await wait(3.0)
	check(main.riding == null and mine.hull == 100.0, "wieder zu Fuß, Hubschrauber heil am Platz")
	crime.set_wanted(0)
	await wait(8.0)
	check(not h.active, "Heli dreht ohne Fahndung ab")
	print("FEHLER: ", "keine" if fails.is_empty() else str(fails))
	quit(0 if fails.is_empty() else 1)
