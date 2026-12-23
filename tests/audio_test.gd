extends SceneTree
## Test: Motorklang je Seltenheit, Musikwechsel bei Fahndung, Lautstärke, Hupe, Sirene, Stille zu Fuß
var main: Node3D
var frame := 0
var fails := []
var last_rpm := 0.0
var pops := 0


func _initialize() -> void:
	SaveGame.disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)


func playing(list: Array) -> int:
	return list.filter(func(p): return p.playing).size()


func swap(id: String) -> void:
	main._spawn_car(id, main.car.global_position, main.car.global_basis.z)


func _process(_d: float) -> bool:
	frame += 1
	var a: GameAudio = main.audio
	match frame:
		1:
			# Jedes Modell hat einen Motor, dessen Aufnahmen da sind und als Schleife laufen
			for id in CarData.MODELS:
				var kind := EngineSound.kind_for(id)
				for tag in ["on1", "on2", "on3", "on4", "on5", "off1", "off2", "off3"]:
					var s := EngineSound.stream(kind, tag) as AudioStreamWAV
					check(s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_end > 1000, "%s: keine Schleife %s_%s" % [id, kind, tag])
			for n in ["skid", "wind", "gravel", "siren", "horn", "heli", "jet", "prop", "boat"]:
				check((load(GameAudio.FX % n) as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "keine Schleife: " + n)
			# Je seltener, desto lauter
			var before := -99.0
			for r in EngineSound.BY_RARITY:
				check(EngineSound.PROFILES[r].db > before, "nicht lauter als davor: " + r)
				before = EngineSound.PROFILES[r].db
			check(EngineSound.kind_for("pico") == "small", "Pico klingt falsch")
			check(EngineSound.kind_for("halcyon_phantom") == "race", "Phantom ohne Rennmotor")
			check(EngineSound.kind_for("grizzly_goliath") == "muscle", "Goliath ohne V8")
			check(EngineSound.kind_for("voltline_surge") == "electric", "Surge nicht elektrisch")
			main.hud._help.visible = false
		10:
			swap("halcyon_phantom")
		40:
			check(a.engine_kind == "race", "falscher Motor: " + a.engine_kind)
			check(playing(a._on + a._off) >= 1, "Motor stumm")
			check(a.song in GameAudio.CALM, "keine ruhige Musik: " + a.song)
			last_rpm = a.engine_rpm
			Input.action_press("gas", 1.0)
			Input.action_press("horn")
		200:
			check(a.engine_rpm > last_rpm + 1500.0, "Drehzahl steigt nicht: %.0f -> %.0f" % [last_rpm, a.engine_rpm])
			check(a._loops.horn.playing, "Hupe stumm")
			Input.action_release("horn")
		420:
			print("Drehzahl %.0f bei %.0f km/h" % [a.engine_rpm, main.car.speed_kmh])
			check(a.pop_count >= 3, "kein Knallen beim Anfahren und Schalten: %d" % a.pop_count)
			pops = a.pop_count
			Input.action_release("gas")
		423:
			check(a.pop_count > pops, "kein Knall beim Gaswegnehmen")
		480:
			print("Knaller in der ersten Sekunde ohne Gas: ", a.pop_count - pops)
			check(a.pop_count >= pops + 4, "zu wenig Knallen im Schub")
			check(not a._loops.horn.playing or a._levels.horn < 0.5, "Hupe geht nicht aus")
			main.crime.set_wanted(2)
		900:
			check(a.song == GameAudio.ACTION, "keine schnelle Musik bei Fahndung: " + a.song)
			check(a._sirens.any(func(s): return s.player.playing) or main.crime.cops.is_empty(), "Sirene stumm")
			main.crime.set_wanted(0)
			main.crime.attention = 0.0
			GameSettings.music_volume = 0.0
			GameAudio.apply_volume()
		905:
			check(not a.music_playing(), "Musik trotz Lautstärke 0")
			check(AudioServer.is_bus_mute(AudioServer.get_bus_index(GameAudio.BUS_MUSIC)), "Musikkanal nicht stumm")
			GameSettings.music_volume = 0.7
			GameAudio.apply_volume()
			swap("pico")
		950:
			pops = a.pop_count
			Input.action_press("gas", 1.0)
		1200:
			Input.action_release("gas")
		1300:
			check(a.pop_count == pops, "gewöhnliches Auto knallt")
		1700:
			check(a.engine_kind == "small", "Motor nicht gewechselt: " + a.engine_kind)
			check(a.song in GameAudio.CALM and a.music_playing(), "Musik kommt nicht zurück: " + a.song)
			main._exit_car()
		1800:
			check(main.on_foot and playing(a._on + a._off) == 0, "Motor läuft zu Fuß weiter")
			if main.fleet == null:      # Karte ohne Flughafen
				print("FEHLER: ", fails if not fails.is_empty() else "keine")
				quit()
				return false
			var heli: Aircraft
			for c in main.fleet.list:
				if c.is_heli():
					heli = c
			main._enter_boat(heli)
			Input.action_press("gas", 1.0)
		2000:
			check(a._ride.playing and a._ride_sound.contains("heli"), "Hubschrauber stumm")
			Input.action_release("gas")
			print("FEHLER: ", fails if not fails.is_empty() else "keine")
			quit()
	return false
