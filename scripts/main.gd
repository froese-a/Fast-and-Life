extends Node3D
## Fast and Life, Phase 2: Stadtviertel mit Verkehr und Ampeln,
## Rennstrecke mit Bots, Geld verdienen und Autos kaufen.
## Baut die Welt im Code auf und verbindet alle Teile.

const NEW_BEST_BONUS := 250

var save := SaveGame.new()
var track: Track
var city: City
var traffic: Traffic
var car: Car
var cam: ChaseCamera
var hud: Hud
var race: Race
var dealer_ui: DealerUI
var garage_ui: GarageUI
var nav: Navigation
var stvo: StVO
var crime: Crime
var boats: Boats
var riding: Ride             ## Boot, Jetski, Flugzeug oder Hubschrauber
var airport: Airport
var harbor: Harbor
var fleet: AirFleet
var hangar: Hangar           ## eigener Hangar am Hafen
var theft: BoatTheft         ## fremde Boote zum Klauen
var hangar_ui: HangarUI
var audio: GameAudio           ## Motoren, Geräusche und Musik
var taxi: TaxiService          ## Taxi per Handy
var online: OnlinePlay         ## die anderen Spieler, nur auf den Online-Karten
var _water_time := 0.0
## Leben der Figur 0..100. Aussteigen in voller Fahrt tut weh; erholt sich langsam von selbst.
var person_health := 100.0
var _hurt_cooldown := 0.0
const PERSON_REGEN := 1.5          ## Lebenspunkte pro Sekunde, wenn man eine Weile nicht verletzt wurde
const SAFE_EXIT_KMH := 15.0        ## bis zu diesem Tempo landet man unverletzt
var bank: Bank
var walker: Walker
var avatar: Node3D            ## Auto oder Spielfigur: das, was die Kamera verfolgt
var on_foot := false
var packs: RepairPacks
var nitros: Nitros
var start_menu: StartMenu
var menu_cam: Camera3D
var menu_person: Node3D
## Startmenü offen, Spiel wird angehalten, sobald das Auto auf den Rädern steht
var _menu_pause_pending := false
var _menu_settle_t := 0.0
var _menu_t := 0.0
var home_ui: HomeUI
var bank_ui: BankUI
var clothes_ui: ClothesUI
var _garage_paint: Variant        # Lack beim Betreten der Turbo Garage
var casino_ui: CasinoUI
var poker_ui: PokerUI
var pedestrians: Pedestrians
var interior: Interior          ## Begehbarer Innenraum (Kasino, deine Garage) oder null
var _interior_spot := {}
var _outside_pos := Vector3.ZERO
var crack_ui: CrackUI
var _steal_target: Car
var world_map: WorldMap
var markers: Array = []
var missions: Missions
var missions_ui: MissionsUI
var race_ui: RaceUI
var race_pause: RacePause
var pause_question: PauseQuestion
var events: Events             ## Events der Woche, null auf Karten ohne Stadt
var events_ui: EventsUI
var _giver := {}

var race_zone := Vector3.ZERO
var race_pillar := Vector3.ZERO   # Lichtsäule der Rennstrecke, neben der Fahrbahn
var dealer_zone := Vector3.ZERO
var _zone := ""          # "race", "dealer" oder ""
var _near_building := {}

# Freies Fahren: Rundenzeit auf der Strecke
var _lap_running := false
var _lap_time := 0.0
var _last_lap := -1.0
var _online_best := -1.0
var _laps := 0
var _last_offset := 0.0
var _checkpoints := [false, false, false]


func _ready() -> void:
	InputSetup.setup()
	save.load_game()
	_build_environment()

	track = Track.new()
	track.name = "Track"
	add_child(track)

	if Gfx.has_city:
		city = City.new()
	else:
		var park := OnlineMap.new() if Gfx.site != "" else RacePark.new()
		park.track = track
		city = park
	city.name = "City"
	add_child(city)

	_build_ground()
	# Nicht jede Karte hat alle Orte (siehe Gfx.has_...), dann bleiben die Variablen null
	if Gfx.has_mine:
		var mine := Mine.new()
		mine.name = "Mine"
		add_child(mine)
	if Gfx.has_airport:
		airport = Airport.new()
		airport.name = "Airport"
		add_child(airport)
	if Gfx.has_harbor:
		harbor = Harbor.new()
		harbor.name = "Harbor"
		add_child(harbor)
		hangar = Hangar.new()
		hangar.name = "Hangar"
		add_child(hangar)
	_register_sites()
	var deco := Decoration.new()
	deco.track = track
	deco.city = city
	add_child(deco)
	Gfx.upgrade(self)

	hud = Hud.new()
	add_child(hud)

	cam = ChaseCamera.new()
	cam.hud = hud
	add_child(cam)
	cam.current = true

	GameSettings.load_settings()
	if not save.shirts.has(GameSettings.shirt):
		save.shirts.append(GameSettings.shirt)     # früher in den Einstellungen gewählt
	var with_menu := not SaveGame.disabled or StartMenu.force
	if with_menu:
		# Start in der Stadt, mit Startbildschirm
		var spawn: Dictionary = city.spawn_pose() if city is OnlineMap else city.nearest_road_pose(_building_pos("home"))
		_spawn_car(save.current, spawn.pos, spawn.dir)
		_last_offset = 0.0
	else:
		var start := _outside_pose()
		_spawn_car(save.current, start.pos, start.dir)
		_last_offset = track.length - 25.0

	traffic = Traffic.new()
	traffic.city = city
	traffic.player = car
	add_child(traffic)
	pedestrians = Pedestrians.new()
	pedestrians.city = city
	pedestrians.main = self
	pedestrians.player = car
	add_child(pedestrians)
	# Fußgänger angefahren: die Polizei wird aufmerksamer
	pedestrians.knocked.connect(func(p, s): crime.on_ped_hit(p, s))

	race = Race.new()
	race.track = track
	race.player = car
	race.hud = hud
	race.world = self
	race.finished.connect(_on_race_finished)
	add_child(race)

	# Orte zum Hinfahren
	var rz := track.sample(track.length - 60.0)
	race_zone = rz.pos
	race_pillar = rz.pos + rz.dir.cross(Vector3.UP).normalized() * (Track.ROAD_WIDTH * 0.5 + 2.5)
	if not Gfx.has_track:
		race_zone = Vector3.INF
		race_pillar = Vector3.INF
	dealer_zone = city.dealer_pos
	stvo = StVO.new()
	stvo.city = city
	stvo.track = track
	stvo.car = car
	stvo.save = save
	stvo.fined.connect(_on_fined)
	stvo.license_revoked.connect(_on_license_revoked)
	add_child(stvo)

	nav = Navigation.new()
	crime = Crime.new()
	crime.main = self
	crime.city = city
	crime.nav = nav
	crime.message.connect(func(t, c): hud.show_toast(t, 4.0, c))
	nav.city = city
	nav.track = track
	nav.player = car
	add_child(nav)
	add_child(crime)
	traffic.wreck_handler = crime.add_wreck
	if Gfx.has_city:      # Seen und Flüsse gibt es nur auf den Karten mit Stadt
		boats = Boats.new()
		boats.main = self
		boats.crime = crime
		add_child(boats)
	if airport or harbor:
		fleet = AirFleet.new()
		fleet.main = self
		add_child(fleet)
	if airport:
		fleet.add_spots(airport.spots)
	if harbor:
		fleet.add_spots(harbor.spots)
	if boats:
		theft = BoatTheft.new()
		add_child(theft)
		theft.setup(self)
	if harbor:
		hangar.setup(self)
	bank = Bank.new()
	bank.save = save
	add_child(bank)

	# Seltene Reparaturpakete
	packs = RepairPacks.new()
	add_child(packs)
	packs.setup(city)
	packs.player = avatar
	packs.collected.connect(_on_pack_collected)
	hud.set_repair_packs(save.repair_packs)
	# Nitro-Flaschen in der Stadt
	nitros = Nitros.new()
	nitros.name = "Nitros"
	add_child(nitros)
	nitros.player = avatar
	nitros.count = save.nitros
	nitros.setup(city, track)
	nitros.collected.connect(_on_nitro_collected)
	nitros.full.connect(func(): hud.show_toast("Nitro ist voll (%d Flaschen)" % Nitros.MAX, 1.5, Nitros.COLOR.lightened(0.4)))
	# Orte für Karten und Navi
	markers = []
	if Gfx.has_track:
		markers.append({"pos": race_zone, "color": Color(0.3, 1, 0.4), "name": "Rennstrecke", "kind": "race"})
	if dealer_zone != Vector3.ZERO:
		markers.append({"pos": dealer_zone, "color": Color(0.3, 0.8, 1), "name": "Autohaus Sunset Motors", "kind": "dealer"})
	# Nur Gebäude mit Punkt auf der Karte zeigen beim Vorbeifahren ein Banner (on_map).
	# Alle Kasinos kommen auf die Karte, auch die ohne festen Ort.
	for b in city.buildings:
		var landmark: bool = City.LANDMARKS.any(func(l): return l[1] == b.name)
		if b.kind == "dealer":
			b["on_map"] = true
		elif (b.kind in ["bank", "garage", "police", "fence", "home", "clothes", "paint"] and landmark) or b.kind in ["casino", "stunt", "halfpipe", "loop", "airport", "harbor", "hangar"]:
			b["on_map"] = true
			var rc: Vector2 = b.rect.get_center()
			markers.append({"pos": Vector3(rc.x, 0, rc.y), "color": b.color, "name": b.name, "kind": b.kind})
	_build_beacons()
	# Anleger im Wasser vor dem Hangar (für Boote)
	if hangar:
		_add_beacon(Vector2(Hangar.DOCK.x, Hangar.DOCK.z), Hangar.COLOR, "hangar", {})
	if Gfx.has_mine:
		markers.append({"pos": Vector3(Terrain.MINE_C.x, 0, Terrain.MINE_C.y + 40), "color": Color(1, 0.7, 0.2), "name": "Bergwerk", "kind": "mine"})
	hud.add_minimap(track, city, car, markers, nav, race)
	hud.minimap.open_map.connect(_open_map)
	hud.minimap.crime = crime
	hud.minimap.boats = boats
	hud.minimap.fleet = fleet
	hud.minimap.nitros = nitros
	hud.set_money(save.money)
	taxi = TaxiService.new()
	taxi.name = "TaxiService"
	taxi.main = self
	add_child(taxi)
	hud.phone.taxi = taxi
	hud.phone.map_requested.connect(func():
		if not ui_blocked():
			_open_map())
	# Tagesaufgaben und Missionen
	if Gfx.online != "":
		online = OnlinePlay.new()
		online.name = "Online"
		online.main = self
		add_child(online)
		hud.add_online(online)
		hud.minimap.online = online
	missions = Missions.new()
	missions.name = "Missions"
	missions.main = self
	missions.save = save
	add_child(missions)
	var badge := MissionsBadge.new()
	badge.missions = missions
	hud.add_missions_badge(badge)
	badge.pressed.connect(_open_missions)
	if Events.available():
		events = Events.new()
		events.name = "Events"
		events.main = self
		events.save = save
		events.finished.connect(_open_events)
		add_child(events)
		hud.events = events
		hud.events_pressed.connect(_open_events)
	audio = GameAudio.new()
	audio.name = "Audio"
	audio.main = self
	add_child(audio)
	_update_lap_text()
	hud.apply_steer_mode()
	hud.pause_pressed.connect(_open_start_menu)
	hud.flashlight_pressed.connect(_toggle_flashlight)
	hud.unstuck_pressed.connect(_unstuck_car)
	if not SaveGame.disabled or StartMenu.force:
		_open_start_menu()
	_listen_for_admin()


## Erzeugt das Auto des Spielers (oder tauscht es aus).
## loan: geliehenes Auto ohne Tuning, sein Schaden kommt nicht in den Spielstand.
func _spawn_car(model_id: String, pos: Vector3, dir: Vector3, loan := false) -> void:
	if interior:
		_exit_interior()
	if on_foot:
		_leave_foot_mode()
	if car:
		car.queue_free()
	car = Car.new()
	car.name = "PlayerCar"
	car.model_id = model_id
	car.roads = self
	if not loan:
		car.tune = save.tuning.get(model_id, {})
		car.disguise = _disguises.get(model_id, Color(0, 0, 0, 0))
		car.damage = save.damage.get(model_id, 0.0)
		car.damaged.connect(_on_car_damaged)
	car.rammed.connect(_on_car_rammed)
	add_child(car)
	car.explode.connect(_on_car_exploded)
	car.place_at(pos, dir)
	_set_player_refs()


## Alle Teile auf das aktuelle Spielerauto zeigen lassen
func _set_player_refs() -> void:
	avatar = riding if riding else (walker if (on_foot and walker) else car)
	hud.boat = riding
	cam.target = avatar
	cam.snap()
	hud.car = car
	if car:
		# Du sitzt sichtbar am Steuer, wenn du fährst
		var drive := not on_foot and riding == null
		if drive and car.driver == null:
			car.set_driver(true, GameSettings.shirt_color(), 0)
		elif not drive and car.driver != null:
			car.set_driver(false)
	if car and Gfx.night and not car.lights_on:
		car.set_lights(true)
	if traffic:
		traffic.player = avatar
	if pedestrians:
		pedestrians.player = avatar
	if packs:
		packs.player = avatar
	if nitros:
		nitros.player = avatar
	if race:
		race.player = car
	if hud.minimap:
		hud.minimap.player = avatar
	if nav:
		nav.player = avatar
	if stvo:
		stvo.car = car


## Ins geklaute Auto wechseln. Das eigene Auto bleibt geparkt stehen.
func switch_to_stolen(target: Car) -> void:
	if on_foot:
		_leave_foot_mode()
	var own := car
	own.set_driver(false)
	own.is_player = false
	own.ai_gas = 0.0
	own.ai_brake = 1.0
	own.freeze = true
	target.freeze = false
	target.is_player = true
	target.roads = self
	target.contact_monitor = true
	target.max_contacts_reported = 4
	if not target.body_entered.is_connected(target._on_hit):
		target.body_entered.connect(target._on_hit)
	if not target.rammed.is_connected(_on_car_rammed):
		target.rammed.connect(_on_car_rammed)
	target.global_position += Vector3.UP * 0.4
	if not target.explode.is_connected(_on_car_exploded):
		target.explode.connect(_on_car_exploded)
	car = target
	_set_player_refs()


## Eigenes Auto zurückholen (nach Hehler oder Festnahme), geklautes Auto verschwindet
func restore_own_car(near: Vector3) -> void:
	var own: Car = crime.own_car
	if own == null or not is_instance_valid(own):
		return
	var id := own.model_id
	save.damage[id] = own.damage
	var pose := nearest_road_pose(near)
	crime.own_car = null
	# Das geklaute Auto verschwindet. Das eigene Auto wird frisch aufgebaut,
	# denn das eingefrorene alte bekam nach dem Auftauen kaputte Räder.
	own.queue_free()
	_spawn_car(id, pose.pos, pose.dir)


func pay_fine(text: String, amount: int, toast := true) -> void:
	save.money -= amount
	save.save_game()
	hud.set_money(save.money)
	if toast:
		hud.show_toast("%s -%s" % [text, SaveGame.fmt_money(amount)], 4.0, Color(1, 0.35, 0.3))


# ---------------------------------------------------------------- Straßen (für Auto und Reset)

func is_on_road(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	return track.is_on_road(p) or city.is_on_road(p) or (Gfx.has_airport and Airport.on_ground(v)) or (Gfx.has_harbor and Harbor.on_ground(v))


func nearest_road_pose(p: Vector3) -> Dictionary:
	if in_event():
		return events.reset_pose()
	var c := city.nearest_road_pose(p)
	if not Gfx.has_track:
		return c
	var off := track.offset_of(p)
	var t := track.sample(off)
	if p.distance_to(t.pos) < c.d:
		return t
	return c


## Startplatz außerhalb der Stadt (auch bei Fahrverbot): vor der Ziellinie der Rennstrecke,
## ohne Rennstrecke am Ende des Zubringers beim Stunt-Park
func _outside_pose() -> Dictionary:
	if city is OnlineMap:
		return city.spawn_pose()
	if Gfx.has_track or city.connector_edge < 0:
		return track.sample(track.length - 25.0)
	var e: Dictionary = city.edges[city.connector_edge]
	var ps := city.pose_at(city.connector_edge, e.len - 12.0)
	return {"pos": ps.pos - ps.right * City.LANE, "dir": -ps.dir}


# ---------------------------------------------------------------- Welt

func _build_environment() -> void:
	Gfx.build_environment(self)


func _build_ground() -> void:
	var t := Terrain.new()
	t.name = "Terrain"
	add_child(t)
	# Unsichtbare Wände am Rand der Welt, damit niemand ins Leere fällt
	var wall := StaticBody3D.new()
	wall.name = "WeltRand"
	var ex := Terrain.X1 - Terrain.X0
	var ez := Terrain.Z1 - Terrain.Z0
	var cx := (Terrain.X0 + Terrain.X1) * 0.5
	var cz := (Terrain.Z0 + Terrain.Z1) * 0.5
	for e in [[Vector3(ex + 40, 600, 4), Vector3(cx, 150, Terrain.Z0 + 2)], [Vector3(ex + 40, 600, 4), Vector3(cx, 150, Terrain.Z1 - 2)],
			[Vector3(4, 600, ez + 40), Vector3(Terrain.X0 + 2, 150, cz)], [Vector3(4, 600, ez + 40), Vector3(Terrain.X1 - 2, 150, cz)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = e[0]
		cs.shape = bs
		cs.position = e[1]
		wall.add_child(cs)
	add_child(wall)


## Lichtsäulen: eine zylindrische, leuchtende Säule vor jedem Ort, den man betreten oder
## benutzen kann (BEACON_KINDS), darin schwebt das Symbol des Ortes. Orte ohne Aktion
## (Stunt-Park, Halfpipe, Flughafen ...) haben nur das Banner und den Punkt auf der Karte.
## Die Säule steht auf dem Gehweg, das Banner kommt schon beim Vorbeifahren auf der Straße (BANNER_R).
func _build_beacons() -> void:
	_beacons.clear()
	if Gfx.has_track:
		_add_beacon(Vector2(race_pillar.x, race_pillar.z), Color(0.3, 1, 0.4), "race", {})
	for b in city.buildings:
		if not b.get("on_map", false):
			continue
		var spot: Vector2 = b.get("spot", Vector2.INF)
		if spot == Vector2.INF:
			# Abstand halten, damit sich zwei Säulen nicht im Weg stehen
			spot = city.entrance_spot(b, PackedVector2Array(_beacons.map(func(bc): return bc.pos)), 12.0)
		b["pillar"] = spot
		if b.kind in BEACON_KINDS:
			_add_beacon(spot, b.color, b.kind, b)
		else:
			_beacons.append({"pos": spot, "b": b, "node": null})


const BEACON_R := 1.3          # Radius der Säule (m), passt auf den Gehweg
const BANNER_R := 14.0         # so nah (m) erscheint das Banner: von beiden Fahrspuren aus
## Orte mit einer Aktion: betreten, Auto verkaufen, umlackieren
const BEACON_KINDS := ["dealer", "garage", "home", "bank", "casino", "clothes", "hangar", "fence", "paint"]
var _beacons: Array = []        # [{pos: Vector2, b: Gebäude, node: Säule oder null (nur Banner)}]
var _beacon_icons := {}         # "art|farbe" -> Textur


func _add_beacon(pos: Vector2, col: Color, icon: String, b: Dictionary) -> void:
	var y := Terrain.height(pos.x, pos.y)
	if y < Terrain.WATER_Y:
		y = Terrain.WATER_Y
	var root := Node3D.new()
	root.position = Vector3(pos.x, y, pos.y)
	add_child(root)
	_beacons.append({"pos": pos, "b": b, "node": root})
	# Ein dünner Lichtzylinder, nach oben ausblendend
	var cm := CylinderMesh.new()
	cm.top_radius = BEACON_R
	cm.bottom_radius = BEACON_R
	cm.height = 9.0
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, 0.5)
	m.albedo_texture = _beacon_fade()
	m.render_priority = -1
	cm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position.y = cm.height * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# Symbol des Ortes schwebt in der Säule und dreht sich zur Kamera
	var sp := Sprite3D.new()
	sp.texture = _beacon_icon(icon, col)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.pixel_size = 2.6 / 128.0
	sp.shaded = false
	sp.position.y = 3.0
	sp.render_priority = 1
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sp)


var _fade_tex: GradientTexture2D
func _beacon_fade() -> GradientTexture2D:
	# Unten kräftig, oben durchsichtig (UV.y läuft am Zylinder von oben nach unten)
	if _fade_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_color(1, Color(1, 1, 1, 1))
		_fade_tex = GradientTexture2D.new()
		_fade_tex.gradient = g
		_fade_tex.fill_from = Vector2(0, 0)
		_fade_tex.fill_to = Vector2(0, 1)
		_fade_tex.width = 4
		_fade_tex.height = 64
	return _fade_tex


## Symbol als Textur: ActionIcon einmal in einen kleinen SubViewport zeichnen
func _beacon_icon(icon: String, col: Color) -> Texture2D:
	var key := "%s|%s" % [icon, col.to_html()]
	if _beacon_icons.has(key):
		return _beacon_icons[key]
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ic := ActionIcon.new("", 128)
	ic.button.visible = false
	ic.kind = icon
	ic.accent = col
	vp.add_child(ic)
	add_child(vp)
	var tex := vp.get_texture()
	_beacon_icons[key] = tex
	return tex


## Ort, dessen Eingang am nächsten bei p liegt, mit oder ohne Lichtsäule (leer = keiner in Banner-Nähe)
func _beacon_building(p: Vector3) -> Dictionary:
	var q := Vector2(p.x, p.z)
	var best := {}
	var best_d := BANNER_R
	for bc in _beacons:
		var d: float = q.distance_to(bc.pos)
		if not bc.b.is_empty() and d < best_d:
			best_d = d
			best = bc.b
	return best


# ---------------------------------------------------------------- Spielablauf

func _process(_delta: float) -> void:
	_rescue_from_void()
	if car and car.driver:
		car.driver.visible = not cam.cockpit and start_menu == null
	if riding:
		riding.show_person(not cam.cockpit)
	elif walker:
		walker.show_person(not cam.cockpit)
	hud.set_stvo(save.stvo_on, stvo.limit_at(car.global_position), save.points, stvo.ban_time)
	stvo.not_road_legal = Tuning.total_levels(save.tuning.get(car.model_id, {})) > Tuning.TUV_LIMIT
	hud.set_wanted(crime.wanted, crime.busted_progress(), crime.attention)
	hud.set_nitro(save.nitros, car.nitro_left / Car.NITRO_TIME, avatar == car)
	_update_person_health(_delta)
	# Rundenzeiten nur im Rennen oder auf der Rennstrecke
	hud.laps_visible = racing() or track.distance_to_center(avatar.global_position) < 22.0
	if ui_blocked():
		return
	if Gfx.has_city and Input.is_action_just_pressed("stvo_toggle"):
		save.stvo_on = not save.stvo_on
		save.save_game()
		hud.show_toast("StVO-Modus an: Regeln beachten!" if save.stvo_on else "StVO-Modus aus: freie Fahrt", 2.5)
	# Fahrverbot: nicht in die Stadt
	if stvo.ban_time > 0.0 and not on_foot and city.bounds().has_point(Vector2(car.global_position.x, car.global_position.z)):
		hud.show_toast("Fahrverbot! Du darfst gerade nicht in die Stadt.", 3.0)
		var s0 := _outside_pose()
		car.place_at(s0.pos, s0.dir)
	if Input.is_action_just_pressed("nitro"):
		_use_nitro()
	if in_event():
		hud.set_banner("")
		hud.set_door(false)
		_show_door_marker({})
		return
	if Input.is_action_just_pressed("map"):
		_open_map()
		return
	if Input.is_action_just_pressed("missions"):
		_open_missions()
		return
	_update_car_water(_delta)
	_update_door()
	_zone = ""
	_near_building = {}
	if interior:
		_update_interior()
		return
	if riding is TaxiCab:
		taxi.update_banner(hud)
		if Input.is_action_just_pressed("interact"):
			taxi.skip()
		return
	if riding != null and hangar != null and _update_hangar_ride():
		return
	if riding is Aircraft:
		hud.set_banner("")
		return
	if online and Input.is_action_just_pressed("chat"):
		online.open_chat()
		return
	if not racing():
		var p := avatar.global_position
		if not on_foot and Vector2(p.x, p.z).distance_to(Vector2(race_pillar.x, race_pillar.z)) < BANNER_R:
			_zone = "race"
		else:
			_near_building = _beacon_building(p)
			var kind: String = _near_building.get("kind", "")
			var busy := crime.stolen_car != null or crime.wanted > 0
			if kind in ["dealer", "garage", "home", "bank", "casino", "clothes", "hangar"] and not busy:
				_zone = kind
			elif kind == "fence" and crime.stolen_car != null and crime.wanted == 0:
				_zone = "fence"
			elif kind == "paint" and can_respray() and Vector2(p.x, p.z).distance_to(_near_building.pillar) < RESPRAY_R:
				_respray()
			# Geparktes Auto knacken (nur im Stand, auch mit Fahndung). Im geklauten Auto
			# geht der Hehler vor.
			_steal_target = null
			if (on_foot or absf(car.speed_kmh) < 4.0) and (crime.stolen_car == null or _zone == ""):
				_steal_target = _best_parked(p, 7.5)
				if _steal_target:
					_zone = "steal"
			# Auftraggeber (goldene oder blaue Lichtsäule)
			_giver = missions.giver_near(p) if missions.can_accept() else {}
			# Was näher ist, gewinnt: sonst verdeckt der Auftrag Hehler oder Auto
			if not _giver.is_empty():
				var gd2 := Vector2(p.x, p.z).distance_to(Vector2(_giver.pos.x, _giver.pos.z))
				var other := 8.0 if _zone == "steal" else INF
				if not _near_building.is_empty() and _zone == _near_building.kind:
					other = Vector2(p.x, p.z).distance_to(_near_building.pillar)
				if gd2 < other:
					_zone = "mission"
	elif missed_gate() and not on_foot:
		_zone = "gate"
	var offer := {}
	if online and _zone in ["", "race"]:
		offer = online.race.banner(_zone == "race")
		_zone = "race" if offer.get("action", "") != "" else ""
	if not offer.is_empty():
		hud.set_banner(offer.title, offer.sub, Color(0.3, 1, 0.4), offer.action != "", offer.action, "", "race")
	elif _zone == "steal":
		var sid := _steal_target.model_id
		var bike := CarData.is_bike(sid)
		if Crime.is_hot(_steal_target):
			hud.set_banner(("Geklautes Motorrad: " if bike else "Geklauter ") + CarData.full_name(sid), "Schon geknackt  ·  einfach einsteigen", Color(1, 0.4, 0.3), true, "Einsteigen", CarModel.car_path(CarData.get_model(sid).mesh, false), "car")
		else:
			hud.set_banner(("Geparktes Motorrad: " if bike else "Geparkter ") + CarData.full_name(sid), "%s  ·  Wert %s  ·  " % [CarData.rarity_name(sid), SaveGame.fmt_money(Crime.car_value(sid))] + ("Schloss knacken" if bike else "Auto knacken"), Color(1, 0.4, 0.3), true, "Knacken", CarModel.car_path(CarData.get_model(sid).mesh, false), "steal")
	elif _zone == "mission":
		var gd: Dictionary = _giver.def
		var gcol := Missions.STORY_COLOR if String(gd.id).begins_with("s_") else Missions.JOB_COLOR
		hud.set_banner(String(gd.title), missions.giver_subtitle(_giver), gcol, true, "Annehmen", "", String(gd.icon))
	elif _zone == "gate":
		hud.set_banner("Checkpoint verpasst", "Fahr zurück über den Neonstreifen oder setz dich zurück", RaceGates.MISSED_COLOR, true, "Zurücksetzen", "", "race")
	elif _zone == "race":
		hud.set_banner("Rennstrecke", "1 bis 5 Sterne  ·  Startgeld ab %s" % SaveGame.fmt_money(Race.level(1).fee), Color(0.3, 1, 0.4), true, "Auswählen", "", "race")
	elif not _near_building.is_empty() and _near_building.get("on_map", false):
		var b := _near_building
		hud.set_banner(b.name, _building_subtitle(b), b.color, _zone != "", "Betreten", b.get("model", ""), _zone)
	else:
		hud.set_banner("")
	if Input.is_action_just_pressed("interact") and _zone != "":
		if _zone == "race" and online:
			online.race.press()
		elif _zone == "race":
			_open_race()
		elif _zone == "gate":
			car.reset_to_track()
		elif _zone == "garage":
			_open_garage()
		elif _zone == "home":
			_enter_interior("home")
		elif _zone == "bank":
			_open_bank()
		elif _zone == "clothes":
			_open_clothes()
		elif _zone == "casino":
			_enter_interior("casino")
		elif _zone == "hangar":
			_open_hangar()
		elif _zone == "steal":
			_take_parked(_steal_target)
		elif _zone == "mission":
			missions.accept(_giver)
			hud.set_banner("")
		elif _zone == "fence":
			var pay := crime.sell_to_fence()
			save.money += pay
			save.cars_stolen += 1
			save.save_game()
			hud.set_money(save.money)
		else:
			_open_dealer()


func _on_car_rammed(body: Node, kmh: float) -> void:
	crime.on_car_rammed(body, kmh)


func _on_car_damaged(_amount: float) -> void:
	save.damage[car.model_id] = car.damage
	save.save_game()


# ---------------------------------------------------------------- Lackiererei

const RESPRAY_KMH := 40.0      ## schneller rauscht man nur durch die Lichtsäule
const RESPRAY_R := 7.0         ## dicht an der Lichtsäule vorbei (nahe Fahrspur), nicht schon ab BANNER_R
const RESPRAY_TIME := 0.7      ## so lange steht die Farbwolke, bevor der neue Lack drauf ist
## Tarnlack: Auto-ID -> Farbe. Absichtlich nicht im Spielstand: nach dem Neuladen ist
## der eigene Lack wieder da. Beim Pausieren kommt er zurück, wenn die Jagd vorbei ist.
var _disguises := {}
var _disguised_stolen: Array = []     # geklaute Autos mit Tarnlack (auch später abgestellte)
var _respraying := false


## Nur bei Polizeijagd, mit dem eigenen oder einem geklauten Auto und genug Geld
func can_respray() -> bool:
	return crime.wanted > 0 and not on_foot and riding == null \
		and not _respraying and absf(car.speed_kmh) < RESPRAY_KMH \
		and save.money >= CarData.paint_price(car.model_id)


## Einfahren: Farbwolke, anderer Lack, die Polizei erkennt das Auto nicht mehr
func _respray() -> void:
	_respraying = true
	var c := car
	var now := c.disguise if c.disguise.a > 0.0 else c.own_paint()
	# Deutlich anderer Farbton als jetzt
	var col := Color.from_hsv(fposmod(now.h + randf_range(0.3, 0.7), 1.0), randf_range(0.7, 0.9), randf_range(0.7, 0.95))
	_paint_cloud(c, col)
	await get_tree().create_timer(RESPRAY_TIME, false).timeout
	_respraying = false
	# Inzwischen erwischt oder Auto weg?
	if not is_instance_valid(c) or c != car or crime.wanted == 0:
		return
	var price := CarData.paint_price(c.model_id)
	if save.money < price:
		return
	save.money -= price
	save.save_game()
	hud.set_money(save.money)
	hud.show_toast("Umlackiert  -%s" % SaveGame.fmt_money(price), 3.5, Color(0.5, 1, 0.55))
	c.set_disguise(col)
	crime.set_wanted(0)
	if c == crime.stolen_car:
		# Nicht unter der Auto-ID merken: dein eigenes Auto kann dasselbe Modell sein
		if not _disguised_stolen.has(c):
			_disguised_stolen.append(c)
		crime.route_to_fence()
	else:
		_disguises[c.model_id] = col


func _paint_cloud(c: Car, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.5
	p.amount = 30 if Gfx.low else 70
	p.lifetime = 1.3
	p.local_coords = true
	p.position = Vector3(0, 0.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 0.6, 2.4)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, 0.4, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.2, Color(1, 1, 1, 0.6))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.albedo_texture = Car._glow_texture()
	q.material = m
	p.mesh = q
	c.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Jagd vorbei: alter Lack wieder drauf (beim Pausieren)
func _restore_paint() -> void:
	if (_disguises.is_empty() and _disguised_stolen.is_empty()) or crime.wanted > 0 or _respraying:
		return
	_disguises.clear()
	for c in [car, crime.own_car] + _disguised_stolen:
		if is_instance_valid(c) and c.disguise.a > 0.0:
			c.set_disguise(Color(0, 0, 0, 0))
	_disguised_stolen.clear()


func _open_garage() -> void:
	# Wer sich in der Garage einen Lack kauft, soll ihn auch sehen
	_garage_paint = save.tune(save.current).get("color")
	car.controls_enabled = false
	hud.set_banner("")
	garage_ui = GarageUI.new()
	garage_ui.save = save
	garage_ui.closed.connect(_close_garage)
	garage_ui.changed.connect(func(): hud.set_money(save.money))
	add_child(garage_ui)
	hud.visible = false


func _close_garage() -> void:
	if garage_ui:
		garage_ui.queue_free()
		garage_ui = null
	if save.tune(save.current).get("color") != _garage_paint:
		_disguises.erase(save.current)
	hud.visible = true
	# Auto mit neuem Tuning an derselben Stelle neu aufbauen
	var pose := city.nearest_road_pose(car.global_position)
	_spawn_car(save.current, pose.pos, pose.dir)


func _on_fined(text: String, amount: int, points: int) -> void:
	save.money -= amount
	save.save_game()
	hud.set_money(save.money)
	if amount > 0:
		var extra := ("  +%d Punkt%s" % [points, "e" if points > 1 else ""]) if points > 0 else ""
		hud.show_toast("%s  -%s%s" % [text, SaveGame.fmt_money(amount), extra], 3.5, Color(1, 0.35, 0.3))
	else:
		hud.show_toast(text, 2.5, Color(0.5, 1, 0.55))


func _on_license_revoked() -> void:
	hud.show_toast("8 Punkte: Führerschein weg! 3 Minuten Fahrverbot in der Stadt.", 4.0, Color(1, 0.3, 0.3))
	var s0 := _outside_pose()
	car.place_at(s0.pos, s0.dir)


## Geparktes Auto nehmen: ein schon geklautes steht offen, bei anderen erst das Schloss knacken
func _take_parked(target: Car) -> void:
	_steal_target = target
	if Crime.is_hot(target):
		hud.set_banner("")
		crime.steal(target, false)
	else:
		_open_crack()


func _open_crack() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	crack_ui = CrackUI.new()
	crack_ui.car_name = CarData.full_name(_steal_target.model_id)
	var target := _steal_target
	crack_ui.finished.connect(func(ok, alarm):
		_hide_crack()
		car.controls_enabled = true
		if ok:
			crime.steal(target, alarm)
		elif alarm:
			crime.set_wanted(maxi(crime.wanted, 1)))
	_show_crack()


func _show_crack() -> void:
	# Damit der Balken auch auf Tablets flüssig läuft: Welt anhalten und die 3D-Szene nicht
	# mehr jedes Bild neu zeichnen. Ein Standbild der Szene bleibt als Hintergrund stehen.
	hud.visible = false
	crack_ui.backdrop = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	crack_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(crack_ui)
	get_tree().paused = true
	get_viewport().disable_3d = true


func _hide_crack() -> void:
	crack_ui.queue_free()
	crack_ui = null
	get_tree().paused = false
	get_viewport().disable_3d = false
	hud.visible = true


## Fremdes Boot knacken, danach sitzt man am Steuer
func _open_boat_crack(b: Boat) -> void:
	hud.set_banner("")
	crack_ui = CrackUI.new()
	crack_ui.car_name = Hangar.boat_name(b.kind)
	crack_ui.finished.connect(func(ok, alarm):
		_hide_crack()
		if ok and is_instance_valid(b):
			var loud := theft.steal(b, alarm)
			_enter_boat(b)
			if loud:
				hud.show_toast("Alarm! Polizei abhängen, dann zum Hangar." if hangar else "Alarm! Häng die Polizei ab.", 4.0, Color(1, 0.4, 0.3))
				crime.set_wanted(maxi(crime.wanted, 1))
			else:
				theft.route_to_hangar()
				hud.show_toast("Bring das Boot zu deinem Hangar am Hafen." if hangar else "Geklaut! Den Hangar zum Verkaufen gibt es auf der großen Karte.", 4.0, Color(0.5, 1, 0.55))
		elif alarm:
			crime.set_wanted(maxi(crime.wanted, 1)))
	_show_crack()


## Mit Boot oder Fluggerät am eigenen Hangar: Banner und Knopf. true = hier passiert etwas
func _update_hangar_ride() -> bool:
	if race.is_active():
		return false
	var sub := ""
	var action := ""
	var boat_here: bool = riding is Boat and riding.owner_state in ["hot", "mine"] and hangar.at_dock(riding)
	if boat_here and riding.owner_state == "hot":
		sub = "%s behalten oder für %s verkaufen" % [Hangar.boat_name(riding.kind), SaveGame.fmt_money(Hangar.sell_price(riding.kind))]
		action = "Anlegen"
	elif boat_here:
		sub = "%s zurück in den Hangar stellen" % Hangar.boat_name(riding.kind)
		action = "Einstellen"
	elif riding is Aircraft and hangar.can_park(riding):
		sub = "%s hier abstellen  ·  gehört dann dir" % Aircraft.KINDS[riding.kind].name
		action = "Abstellen"
		if hangar.crafts.get(riding.kind) == riding:
			if riding.global_position.distance_to(riding.home.origin) < 12.0:
				return false
			sub = "%s wieder auf seinen Platz stellen" % Aircraft.KINDS[riding.kind].name
	if action == "":
		return false
	var closed := crime.wanted > 0
	hud.set_banner("Mein Hangar", "Geschlossen, solange die Polizei dich sucht" if closed else sub, Hangar.COLOR, not closed, action, "", "hangar")
	if closed or not Input.is_action_just_pressed("interact"):
		return true
	if riding is Aircraft:
		var a := riding as Aircraft
		_leave_at_hangar()
		hangar.keep_craft(a)
		hud.show_toast("%s steht jetzt an deinem Hangar." % Aircraft.KINDS[a.kind].name, 3.0, Hangar.COLOR)
	elif riding.owner_state == "mine":
		_leave_at_hangar()
		hangar.put_back()
	else:
		_open_hangar()
	return true


## Aussteigen und vor dem Hangar stehen
func _leave_at_hangar() -> void:
	_exit_boat(true)
	walker.global_position = Vector3(Hangar.LAND_SPOT.x - 4.5, 0.3, Hangar.LAND_SPOT.y)
	walker.rotation.y = PI / 2
	walker.velocity = Vector3.ZERO
	cam.snap()


func _open_hangar() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	hangar_ui = HangarUI.new()
	hangar_ui.save = save
	hangar_ui.hangar = hangar
	if riding is Boat and riding.owner_state == "hot":
		hangar_ui.hot = riding
	hangar_ui.changed.connect(func(): hud.set_money(save.money))
	hangar_ui.closed.connect(_close_hangar)
	hangar_ui.keep_requested.connect(func():
		var b := riding as Boat
		if hangar.keep_boat(b):
			hangar_ui.hot = null
			_leave_at_hangar()
			theft.drop_hot()
			hangar_ui.selected = "b%d" % (save.hangar.boats.size() - 1)
			hangar_ui.refresh())
	hangar_ui.sell_hot_requested.connect(func():
		var pay := Hangar.sell_price(riding.kind)
		hangar_ui.hot = null
		_leave_at_hangar()
		theft.drop_hot()
		save.money += pay
		save.save_game()
		hud.set_money(save.money)
		hangar_ui.refresh())
	hangar_ui.launch_requested.connect(func(i: int):
		_close_hangar()
		_to_foot()
		_enter_boat(hangar.launch(i)))
	hangar_ui.craft_requested.connect(func(kind: String):
		_close_hangar()
		_to_foot()
		var a: Aircraft = hangar.crafts[kind]
		a.reset_home()
		_enter_boat(a))
	add_child(hangar_ui)
	hud.visible = false


func _close_hangar() -> void:
	if hangar_ui:
		hangar_ui.queue_free()
		hangar_ui = null
	hud.visible = true
	car.controls_enabled = true


## Erst aus Auto oder Boot aussteigen, bevor man ins nächste Gefährt wechselt
func _to_foot() -> void:
	if riding:
		_exit_boat(true)
	elif not on_foot:
		_exit_car()


func _building_subtitle(b: Dictionary) -> String:
	if b.kind == "paint":
		if on_foot:
			return "Nur mit einem Auto"
		var price := CarData.paint_price(car.model_id)
		if save.money < price:
			return "Zu wenig Geld: Lackieren kostet für dieses Auto %s" % SaveGame.fmt_money(price)
		if crime.wanted > 0 and absf(car.speed_kmh) >= RESPRAY_KMH:
			return "Fahr langsamer an der Säule vorbei"
		return "Bei Polizeijagd dicht an die Säule: neuer Lack für %s, Polizei verliert dich" % SaveGame.fmt_money(price)
	if crime.wanted > 0 and b.kind in ["dealer", "garage", "home", "bank", "casino", "clothes"]:
		return "Geschlossen, solange die Polizei dich sucht"
	if crime.stolen_car != null and b.kind in ["dealer", "garage", "home", "bank", "casino", "clothes"]:
		return "Erst das geklaute Auto zum Hehler bringen"
	match b.kind:
		"fence":
			if crime.stolen_car:
				return "%s  ·  Rusty Joe zahlt %s" % [CarData.full_name(crime.stolen_car.model_id), SaveGame.fmt_money(crime.fence_offer())]
			return "Hehler: bring geklaute Autos hierher"
		"home":
			return "Deine Sammlung  ·  %d/%d Stellplätze" % [save.owned.size(), save.garage_slots]
		"dealer":
			return "Neuwagen kaufen und ansehen"
		"bank":
			return "Bank  ·  Sparkonto mit Zinsen"
		"garage":
			return "Tuning, Lack und Reparatur"
		"police":
			return "Polizei von Las Vegas"
		"casino":
			return "Kasino  ·  Blackjack, Spielautomat, Poker"
		"hotel":
			return "Hotel"
		"parking":
			return "Öffentlicher Parkplatz  ·  hier stehen viele Autos"
		"park":
			return "Park mit Brunnen"
		"airport":
			return "Jets, Privatjets und Hubschrauber  ·  zu Fuß einsteigen"
		"harbor":
			return "Jetskis, Boote und Wasserflugzeuge an den Stegen"
		"hangar":
			return "Geschlossen, solange die Polizei dich sucht" if crime.wanted > 0 else "Deine Boote und Fluggeräte  ·  geklaute Boote hier behalten oder verkaufen"
		"stunt":
			return "Rampen zum Springen  ·  Anlauf nehmen!"
		"halfpipe":
			return "Mit Motorrad oder Monstertruck in der Luft: Gas = Backflip, Bremse = Frontflip, vor der Landung loslassen"
		"loop":
			return "Mit mindestens 100 km/h hineinfahren, dann gibt es %s" % SaveGame.fmt_money(Missions.LOOP_PAY)
		"clothes":
			return "Hemden  ·  Gesundheit, Ausdauer, Polizei verbessern"
	return "Bürogebäude"


func _open_map() -> void:
	if world_map or in_event():
		return
	car.controls_enabled = false
	world_map = WorldMap.new()
	world_map.track = track
	world_map.city = city
	world_map.player = car
	world_map.nav = nav
	world_map.crime = crime
	world_map.boats = boats
	world_map.fleet = fleet
	world_map.markers = markers
	world_map.online = online
	world_map.closed.connect(_close_map)
	add_child(world_map)
	hud.visible = false


## Liste der Tagesaufgaben und Missionen
func _open_missions() -> void:
	if ui_blocked() or in_event():
		return
	car.controls_enabled = false
	hud.set_banner("")
	missions_ui = MissionsUI.new()
	missions_ui.missions = missions
	missions_ui.nav = nav
	missions_ui.closed.connect(_close_missions)
	add_child(missions_ui)
	hud.visible = false


func _close_missions() -> void:
	if missions_ui:
		missions_ui.queue_free()
		missions_ui = null
	hud.visible = true
	car.controls_enabled = true


func _close_map() -> void:
	if world_map:
		world_map.queue_free()
		world_map = null
	hud.visible = true
	car.controls_enabled = true


## Auswahl vor dem Rennen: 1 bis 5 Sterne
func _open_race() -> void:
	if ui_blocked() or not _race_allowed():
		return
	car.controls_enabled = false
	hud.set_banner("")
	race_ui = RaceUI.new()
	race_ui.save = save
	race_ui.start_requested.connect(func(stars: int):
		_close_race()
		_start_race(stars))
	race_ui.closed.connect(_close_race)
	add_child(race_ui)
	hud.visible = false


func _close_race() -> void:
	if race_ui:
		race_ui.queue_free()
		race_ui = null
	hud.visible = true
	car.controls_enabled = true


## Pause im Rennen: alles steht still, weiterfahren oder abbrechen
func _open_race_pause() -> void:
	race_pause = RacePause.new()
	race_pause.race = race
	race_pause.events = events if in_event() else null
	race_pause.resumed.connect(_close_race_pause)
	race_pause.aborted.connect(func():
		_close_race_pause()
		if in_event():
			events.abort()
		else:
			race.abort())
	add_child(race_pause)
	hud.visible = false
	get_tree().paused = true


func _close_race_pause() -> void:
	if race_pause:
		race_pause.queue_free()
		race_pause = null
	get_tree().paused = false
	hud.visible = true


## Läuft gerade ein Rennen, gegen Bots oder online?
func racing() -> bool:
	return race.is_active() or (online != null and online.race.is_racing())


## Läuft gerade ein Event der Woche?
func in_event() -> bool:
	return events != null and events.active()


## Fenster mit den Events der Woche, nach einem Event mit dem Ergebnis
func _open_events(result := {}) -> void:
	if events == null or events_ui != null or in_event() or (start_menu == null and ui_blocked()):
		return
	car.controls_enabled = false
	hud.set_banner("")
	hud.visible = false
	events_ui = EventsUI.new()
	events_ui.events = events
	events_ui.result = result
	events_ui.closed.connect(_close_events)
	events_ui.start_requested.connect(func(id: String):
		_close_events()
		if start_menu:
			_start_normal(false)
		events.start(id))
	add_child(events_ui)


func _close_events() -> void:
	if events_ui:
		events_ui.queue_free()
		events_ui = null
	if start_menu == null:
		hud.visible = true
		car.controls_enabled = true


## Im Rennen an einem Checkpoint vorbeigefahren?
func missed_gate() -> bool:
	return race.gates != null and race.gates.visible and race.gates.run.missed


## Wohin das Auto beim Zurücksetzen kommt: im Rennen nie an einem verpassten Checkpoint vorbei
func reset_pose(p: Vector3) -> Dictionary:
	if not missed_gate():
		return nearest_road_pose(p)
	missions._air = 0.0      # mitten im Sprung zurückgesetzt: der Weg zählt nicht als Sprungweite
	return race.gates.retry_pose(race.gates.run)


func _race_allowed() -> bool:
	if crime.stolen_car != null or crime.wanted > 0:
		hud.show_toast("Mit geklautem Auto oder Fahndung kein Rennen!", 2.5)
		return false
	return true


func _start_race(stars := Race.DEFAULT_STARS) -> void:
	if not _race_allowed():
		return
	var fee: int = Race.level(stars).fee
	if save.money < fee:
		hud.show_toast("Zu wenig Geld für das Startgeld", 2.5)
		return
	save.money -= fee
	save.race_stars = stars
	save.save_game()
	hud.set_money(save.money)
	_lap_running = false
	race.start(stars)
	cam.snap_behind()      # sonst schwenkt die Kamera erst um das Auto herum
	hud.set_banner("")


func _on_race_finished(place: int, prize: int) -> void:
	save.money += prize
	if place == 1:
		save.races_won += 1
	save.save_game()
	hud.set_money(save.money)


func _open_dealer() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	dealer_ui = DealerUI.new()
	dealer_ui.save = save
	dealer_ui.buy_requested.connect(_on_buy)
	dealer_ui.select_requested.connect(_on_select)
	dealer_ui.closed.connect(_close_dealer)
	add_child(dealer_ui)
	hud.visible = false


func _close_dealer() -> void:
	if dealer_ui:
		dealer_ui.queue_free()
		dealer_ui = null
	hud.visible = true
	car.controls_enabled = true


func _on_buy(id: String) -> void:
	var price: int = Rewards.dealer_price(save, id)
	if save.money < price or save.owned.has(id) or save.owned.size() >= save.garage_slots:
		return
	save.money -= price
	Rewards.use_coupon(save, "dealer")
	save.owned.append(id)
	hud.set_money(save.money)
	_on_select(id)


func _on_select(id: String) -> void:
	save.current = id
	save.save_game()
	# Neues Auto vor dem Autohaus (oder deinem eigenen) auf die Straße stellen
	var near := dealer_zone
	if home_ui:
		near = _building_pos("home")
	var pose := city.nearest_road_pose(near)
	_spawn_car(id, pose.pos, pose.dir)
	car.controls_enabled = false
	if dealer_ui:
		dealer_ui.refresh()
	if home_ui:
		home_ui.refresh()


func _physics_process(delta: float) -> void:
	if _menu_pause_pending:
		_settle_for_menu(delta)
	if Gfx.has_track and not racing():
		_update_laps(delta)


func _update_laps(delta: float) -> void:
	if _lap_running:
		_lap_time += delta
	var off := track.offset_of(car.global_position)
	var frac := off / track.length
	var on_track := track.is_on_road(car.global_position)
	for i in 3:
		var mark := (i + 1) * 0.25
		if absf(frac - mark) < 0.03 and _lap_running and on_track:
			_checkpoints[i] = true
	# Ziellinie überquert: Abstand springt von "fast Ende" auf "fast Anfang"
	var crossed := _last_offset > track.length * 0.9 and off < track.length * 0.1
	if crossed and on_track:
		if _lap_running and not _checkpoints.has(false):
			_finish_lap()
		_lap_running = true
		_lap_time = 0.0
		_checkpoints = [false, false, false]
	if not on_track and track.distance_to_center(car.global_position) > 40.0:
		_lap_running = false
	_last_offset = off
	_update_lap_text()


func _finish_lap() -> void:
	_laps += 1
	_last_lap = _lap_time
	if online:
		# Andere Strecke als sonst: Die Bestzeit im Spielstand gehört der in Las Vegas
		if _online_best < 0.0 or _lap_time < _online_best:
			_online_best = _lap_time
		hud.show_toast("Runde " + _fmt(_lap_time), 2.5)
	elif save.best_lap < 0.0 or _lap_time < save.best_lap:
		save.best_lap = _lap_time
		save.money += NEW_BEST_BONUS
		hud.set_money(save.money)
		hud.show_toast("Neue Bestzeit!  %s  (+%s)" % [_fmt(_lap_time), SaveGame.fmt_money(NEW_BEST_BONUS)], 3.0)
		save.save_game()
	else:
		hud.show_toast("Runde " + _fmt(_lap_time), 2.5)


func _update_lap_text() -> void:
	var t := "Runde  %s\n" % (_fmt(_lap_time) if _lap_running else "--:--.--")
	t += "Letzte  %s\n" % (_fmt(_last_lap) if _last_lap >= 0.0 else "--:--.--")
	var best := _online_best if online else save.best_lap
	t += "Beste   %s\n" % (_fmt(best) if best >= 0.0 else "--:--.--")
	t += CarData.full_name(car.model_id)
	hud.set_lap_text(t)


func _fmt(t: float) -> String:
	var m := int(t) / 60
	var s := fmod(t, 60.0)
	return "%d:%05.2f" % [m, s]


# ---------------------------------------------------------------- Eigene Garage und Bank

func _building_pos(kind: String) -> Vector3:
	for b in city.buildings:
		if b.kind == kind:
			var rc: Vector2 = b.rect.get_center()
			return Vector3(rc.x, 0, rc.y)
	return Vector3.ZERO


func _open_home() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	home_ui = HomeUI.new()
	home_ui.save = save
	home_ui.select_requested.connect(_on_select)
	home_ui.changed.connect(func(): hud.set_money(save.money))
	home_ui.closed.connect(_close_home)
	add_child(home_ui)
	hud.visible = false


func _close_home() -> void:
	if home_ui:
		home_ui.queue_free()
		home_ui = null
	hud.visible = true
	car.controls_enabled = true


func _open_bank() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	bank_ui = BankUI.new()
	bank_ui.save = save
	bank_ui.bank = bank
	bank_ui.changed.connect(func(): hud.set_money(save.money))
	bank_ui.closed.connect(_close_bank)
	add_child(bank_ui)
	hud.visible = false


func _open_clothes() -> void:
	car.controls_enabled = false
	hud.set_banner("")
	clothes_ui = ClothesUI.new()
	clothes_ui.save = save
	clothes_ui.changed.connect(func(): hud.set_money(save.money))
	clothes_ui.shirt_changed.connect(func():
		if walker:
			walker.refresh_look()
		hud.show_toast("Neues Hemd: %s" % GameSettings.SHIRT_NAMES[GameSettings.shirt], 2.5, Color(1.0, 0.6, 0.85)))
	clothes_ui.closed.connect(_close_clothes)
	add_child(clothes_ui)
	hud.visible = false


func _close_clothes() -> void:
	if clothes_ui:
		clothes_ui.queue_free()
		clothes_ui = null
	hud.visible = true
	car.controls_enabled = true


func _close_bank() -> void:
	if bank_ui:
		bank_ui.queue_free()
		bank_ui = null
	hud.visible = true
	car.controls_enabled = true


func _open_casino(page := "bj") -> void:
	car.controls_enabled = false
	hud.set_banner("")
	casino_ui = CasinoUI.new()
	casino_ui.start_page = page
	casino_ui.save = save
	casino_ui.changed.connect(func(): hud.set_money(save.money))
	casino_ui.closed.connect(_close_casino)
	add_child(casino_ui)
	hud.visible = false


func _close_casino() -> void:
	if casino_ui:
		casino_ui.slot_settle()
		casino_ui.queue_free()
		casino_ui = null
	hud.visible = true
	car.controls_enabled = true


# ---------------------------------------------------------------- Totalschaden

func _open_start_menu() -> void:
	if start_menu != null or ui_blocked():
		return
	if race.state == Race.State.DONE:
		race.close()
	elif race.is_active() or in_event():
		_open_race_pause()
		return
	elif online and online.race.is_racing():
		online.race.give_up()      # die anderen fahren weiter, eine Pause gibt es online nicht
	_restore_paint()
	car.controls_enabled = false
	hud.visible = false
	start_menu = StartMenu.new()
	start_menu.save = save
	start_menu.play.connect(_start_normal.bind(false))
	start_menu.play_with_help.connect(_start_normal.bind(true))
	start_menu.play_practice.connect(_start_practice)
	start_menu.choose_map.connect(_choose_map)
	start_menu.show_events.connect(_open_events)
	start_menu.set_shirt_callback(_rebuild_menu_person)
	start_menu.set_nav_line_callback(func(): nav._build_ribbon())
	start_menu.set_headlight_callback(func():
		if car:
			car.apply_headlight_brightness())
	add_child(start_menu)
	# Läuft eine Mission oder ein Auftrag: fragen, ob pausieren oder abbrechen (Tagesaufgaben nicht)
	if missions and PauseQuestion.needed(missions):
		pause_question = PauseQuestion.new()
		pause_question.missions = missions
		pause_question.done.connect(_close_pause_question)
		add_child(pause_question)
	menu_cam = Camera3D.new()
	menu_cam.far = Gfx.view_distance(menu_cam.far)
	add_child(menu_cam)
	menu_cam.current = true
	start_menu.orbit_cam = menu_cam
	start_menu.orbit_center = _menu_center
	# Spiel anhalten (Polizei, Verkehr und Uhr stehen still), aber erst wenn das Auto
	# gelandet ist: es wird beim Platzieren etwas über dem Boden abgesetzt.
	_menu_settle_t = 0.0
	_menu_pause_pending = not _car_landed()
	if not _menu_pause_pending:
		get_tree().paused = true
	_rebuild_menu_person()


func _car_landed() -> bool:
	return on_foot or car.front_wheels.is_empty() or (car.front_wheels[0].is_in_contact() and car.rear_wheels[0].is_in_contact())


func _settle_for_menu(delta: float) -> void:
	if start_menu == null:
		_menu_pause_pending = false
		return
	_menu_settle_t += delta
	if (_car_landed() and _menu_settle_t > 0.3) or _menu_settle_t > 2.0:
		_menu_pause_pending = false
		get_tree().paused = true
		_rebuild_menu_person()


func _rebuild_menu_person() -> void:
	if menu_person:
		menu_person.queue_free()
		menu_person = null
	if on_foot:
		return
	menu_person = PersonModel.build(GameSettings.shirt_color(), Color(0.15, 0.15, 0.2))
	menu_person.process_mode = Node.PROCESS_MODE_ALWAYS     # atmet im Startmenü weiter
	add_child(menu_person)
	var side := car.global_basis.x
	menu_person.global_position = car.global_position + side * (car._hw + 1.1) + car.global_basis.z * 0.6
	menu_person.global_rotation.y = atan2(side.x, side.z) + PI * 0.75


func _menu_center() -> Vector3:
	return avatar.global_position + (avatar.global_basis.x * 1.0 if not on_foot else Vector3.ZERO) + Vector3(0, 0.9, 0)


## Normal "Spielen": ohne StVO-Modus (dafür gibt es "StVO Practice")
func _close_pause_question() -> void:
	if pause_question:
		pause_question.queue_free()
		pause_question = null


func _start_normal(show_help: bool) -> void:
	# Fahrschul-Mission läuft weiter: StVO-Modus bleibt dann an
	if save.stvo_on and missions.active.get("type", "") != "stvo":
		save.stvo_on = false
		save.save_game()
	_close_start_menu(show_help)
	_apply_time()


## Zur Startseite mit der Kartenauswahl: erst speichern, dann wechselt web/konto.js die Seite
func _choose_map() -> void:
	GameSettings.save_settings()
	save.save_game()
	var k := SaveGame.konto()
	if k != null:
		k.zurKartenwahl(_lost_on_map_change())


## Was nicht im Spielstand steht und beim Kartenwechsel verloren geht (leer = nichts)
func _lost_on_map_change() -> String:
	var lost: Array[String] = []
	if missions and not missions.active.is_empty():
		lost.append("Dein laufender Auftrag wird abgebrochen.")
	if crime.own_car != null:
		lost.append("Das geklaute Auto ist dann weg.")
	return " ".join(lost)


## Gewählte Tageszeit: Licht und Himmel, nachts Scheinwerfer an
func _apply_time() -> void:
	Gfx.apply_time(GameSettings.time_of_day)
	if car:
		car.set_lights(Gfx.night)


func _start_practice() -> void:
	save.stvo_on = true
	save.save_game()
	_close_start_menu(false)
	_apply_time()
	hud.show_toast("StVO Practice: Tempolimits, Ampeln und Blinker beachten!", 4.0, Color(1, 0.85, 0.3))


var _admin_callback: JavaScriptObject    ## muss gehalten werden, sonst kommt der Aufruf nicht an


## Änderungen vom Admin auch im laufenden Spiel übernehmen (web/konto.js fragt regelmäßig nach)
func _listen_for_admin() -> void:
	var k := SaveGame.konto()
	if k == null:
		return
	_show_admin_notes()
	_admin_callback = JavaScriptBridge.create_callback(func(_args: Array) -> void:
		if save.take_admin_changes():
			_on_admin_changes())
	k.beiAuftrag(_admin_callback)


func _on_admin_changes() -> void:
	hud.set_money(save.money)
	hud.set_repair_packs(save.repair_packs)
	nitros.count = save.nitros
	if save.admin_repair:
		save.admin_repair = false
		var own: Car = crime.own_car if crime.own_car else car
		own.damage = 0.0
		own._update_damage_look()
	if start_menu:
		start_menu.refresh()
		start_menu.profile_card.refresh()
	_show_admin_notes()


## Im Startmenü als Fenster, beim Fahren oben im Bild
func _show_admin_notes() -> void:
	if save.admin_notes.is_empty():
		return
	var text := " ".join(save.admin_notes)
	save.admin_notes.clear()
	var k := SaveGame.konto()
	if save.admin_restart and k != null:
		save.admin_restart = false
		k.neuStarten("Änderung vom Admin", text + " Das Spiel lädt dafür kurz neu.")
	elif start_menu and k != null:
		k.hinweis("Neues vom Admin", text)
	else:
		hud.show_toast(text, 10.0, Color(1, 0.8, 0.3))


## Einmaliger Hinweis nach dem Laden eines alten Spielstands mit Aktien oder größerem Tank
func _show_payouts() -> void:
	var lines: Array[String] = []
	if save.stock_payout > 0:
		lines.append("Die Börse hat geschlossen. Für deine Aktien bekommst du %s." % SaveGame.fmt_money(save.stock_payout))
	if save.tank_payout > 0:
		lines.append("Tanken musst du nicht mehr. Für deine größeren Tanks bekommst du %s zurück." % SaveGame.fmt_money(save.tank_payout))
	if not lines.is_empty():
		hud.show_toast("\n".join(lines), 8.0, Color(0.5, 1, 0.55))
	save.stock_payout = 0
	save.tank_payout = 0


func _close_start_menu(show_help: bool) -> void:
	_close_pause_question()
	get_tree().paused = false
	_menu_pause_pending = false
	GameSettings.save_settings()
	if start_menu:
		start_menu.queue_free()
		start_menu = null
	if menu_person:
		menu_person.queue_free()
		menu_person = null
	if menu_cam:
		menu_cam.queue_free()
		menu_cam = null
	cam.current = true
	cam.snap()
	hud.visible = true
	hud.apply_steer_mode()
	car.controls_enabled = true
	hud._help.visible = show_help
	_show_payouts()


func _on_pack_collected() -> void:
	save.repair_packs += 1
	save.save_game()
	hud.set_repair_packs(save.repair_packs)


func _on_nitro_collected() -> void:
	_set_nitros(save.nitros + 1)
	hud.show_toast("+1 Nitro", 1.2, Nitros.COLOR.lightened(0.4))


func _use_nitro() -> void:
	if avatar == car and save.nitros > 0 and car.use_nitro():
		_set_nitros(save.nitros - 1)


func _set_nitros(n: int) -> void:
	save.nitros = n
	nitros.count = n
	save.save_game()


func _on_car_exploded() -> void:
	if in_event() and events.def().has("loan"):
		# Geliehenes Auto: das Event ist vorbei, kostet aber nichts
		_explosion_fx(car.global_position)
		car.visible = false
		car.freeze = true
		car.controls_enabled = false
		var loaned := car
		await get_tree().create_timer(2.0).timeout
		if car == loaned:
			events.fail("Totalschaden")
		return
	if save.repair_packs > 0 and car.visible:
		# Reparaturpaket benutzen statt Totalschaden
		save.repair_packs -= 1
		car.damage = 0.0
		car.exploded = false
		car._update_damage_look()
		save.damage[car.model_id] = 0.0
		save.save_game()
		hud.set_repair_packs(save.repair_packs)
		return
	Stats.add(save, "wrecks")
	var dead := car
	var pos := dead.global_position
	_explosion_fx(pos)
	dead.visible = false
	dead.freeze = true
	dead.controls_enabled = false
	await get_tree().create_timer(2.5).timeout
	if car != dead:
		return
	if crime.stolen_car == dead:
		# Das geklaute Auto ist Schrott: eigenes Auto kommt zurück, keine Fahndung mehr
		crime.stolen_car = null
		crime.set_wanted(0)
		restore_own_car(pos)
		return
	var id := dead.model_id
	var cost := maxi(500, int(CarData.get_model(id).price * 0.1))
	save.money -= cost
	save.damage[id] = 40.0
	save.save_game()
	hud.set_money(save.money)
	# Im Rennen geht es an derselben Stelle der Strecke in Fahrtrichtung weiter
	var pose: Dictionary = track.sample(track.offset_of(pos)) if racing() and not missed_gate() else reset_pose(pos)
	_spawn_car(id, pose.pos, pose.dir)


func _explosion_fx(pos: Vector3) -> void:
	audio.explosion(pos)
	var fire := CPUParticles3D.new()
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Rauch wirft keinen dunklen Fleck
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = CarModel.puff_texture()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	fire.mesh = q
	fire.amount = 60
	fire.lifetime = 1.4
	fire.one_shot = true
	fire.explosiveness = 0.9
	fire.direction = Vector3.UP
	fire.spread = 70.0
	fire.initial_velocity_min = 4.0
	fire.initial_velocity_max = 12.0
	fire.gravity = Vector3(0, -2, 0)
	fire.damping_min = 2.0
	fire.damping_max = 4.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.85, 0.4, 1))
	ramp.set_color(1, Color(0.6, 0.1, 0.0, 0))
	fire.color_ramp = ramp
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.2))
	fire.scale_amount_curve = grow
	fire.position = pos + Vector3(0, 0.8, 0)
	add_child(fire)
	fire.emitting = true
	var smoke := fire.duplicate() as CPUParticles3D
	smoke.amount = 30
	smoke.lifetime = 3.5
	smoke.initial_velocity_max = 5.0
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_texture = CarModel.puff_texture()
	var sq := QuadMesh.new()
	sq.size = Vector2(3.0, 3.0)
	sq.material = sm
	smoke.mesh = sq
	var sr := Gradient.new()
	sr.set_color(0, Color(0.15, 0.15, 0.15, 0.7))
	sr.set_color(1, Color(0.3, 0.3, 0.3, 0))
	smoke.color_ramp = sr
	smoke.gravity = Vector3(0, 1.5, 0)
	add_child(smoke)
	smoke.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.6, 0.2)
	light.light_energy = 12.0
	light.omni_range = 40.0
	light.position = pos + Vector3(0, 2, 0)
	add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 1.2)
	tw.tween_callback(light.queue_free)
	get_tree().create_timer(5.0).timeout.connect(func():
		fire.queue_free()
		smoke.queue_free())


# ---------------------------------------------------------------- Aussteigen, Laufen, Einsteigen

func ui_blocked() -> bool:
	return start_menu != null or dealer_ui != null or world_map != null or garage_ui != null or crack_ui != null or home_ui != null or bank_ui != null or clothes_ui != null or casino_ui != null or poker_ui != null or missions_ui != null or race_ui != null or race_pause != null or hangar_ui != null or events_ui != null


## Welches Auto ist in Reichweite? {"type": "own"|"parked"|"traffic", "node": ...} oder leer
func _door_candidate() -> Dictionary:
	var p := avatar.global_position
	var busy := crime.wanted > 0
	# Alle Autos in Reichweite sammeln und das beste nehmen: das, dessen Karosserie am
	# nächsten ist und vor dem man steht (nicht einfach das erste in der Liste)
	var cands: Array = []
	if traffic:
		for tc in traffic.cars:
			if is_instance_valid(tc) and float(tc.get("speed")) * 3.6 <= CARJACK_KMH and tc.global_position.distance_to(p) < 4.8:
				cands.append({"type": "traffic", "node": tc})
	if on_foot:
		var cab := taxi.near(p) if taxi else null
		if cab:
			return {"type": "boat", "node": cab}
		if fleet:
			var craft := fleet.near(p)
			if craft:
				return {"type": "boat", "node": craft}
		if boats:
			var rb: Boat = boats.rental_near(p, 6.5, not busy)
			if rb:
				return {"type": "boat", "node": rb}
		if car.global_position.distance_to(p) < 5.0:
			cands.append({"type": "own", "node": car})
		var pc := _best_parked(p, 5.0)
		if pc:
			cands.append({"type": "parked", "node": pc})
	var best := {}
	var best_score := INF
	for c: Dictionary in cands:
		var sc := _door_score(c.node, p)
		if c.type == "own":
			sc -= 0.3   # bei Gleichstand lieber ins eigene Auto
		if sc < best_score:
			best_score = sc
			best = c
	return best


## Das geparkte Auto (bis max_d Meter), vor dem man am ehesten steht
func _best_parked(p: Vector3, max_d: float) -> Car:
	var best: Car = null
	var best_score := INF
	for pc: Car in crime.parked:
		if is_instance_valid(pc) and pc.global_position.distance_to(p) < max_d:
			var sc := _door_score(pc, p)
			if sc < best_score:
				best_score = sc
				best = pc
	return best


## Wie gut passt ein Auto zum Einsteigen: Abstand zur Karosserie (nicht zur Mitte, die bei
## langen Autos weit weg ist) plus ein Aufschlag, wenn es nicht vor der Figur steht
func _door_score(n: Node3D, p: Vector3) -> float:
	var l := n.global_transform.affine_inverse() * p
	var dx := maxf(absf(l.x) - 0.95, 0.0)
	var dz := maxf(absf(l.z) - 2.2, 0.0)
	var d := sqrt(dx * dx + dz * dz)
	if on_foot and walker != null:
		var to := n.global_position - p
		to.y = 0.0
		var fwd := walker.global_basis.z
		fwd.y = 0.0
		if to.length() > 0.01 and fwd.length() > 0.01:
			d += (1.0 - to.normalized().dot(fwd.normalized())) * 0.9
	return d


var _flashlight_on := false


## Aufklapp-Menü: Taschenlampe der Figur an/aus (bleibt beim Ein- und Aussteigen gemerkt)
func _toggle_flashlight() -> void:
	_flashlight_on = not _flashlight_on
	if walker:
		walker.set_flashlight(_flashlight_on)
	hud.set_flashlight(_flashlight_on)


## Aufklapp-Menü: Auto hängt fest oder liegt schief. Es wird an Ort und Stelle aufrecht auf
## den Boden gestellt (Blickrichtung bleibt). Steckt es in einem Haus oder ist dort kein
## Boden, kommt es auf die nächste Straße.
func _unstuck_car() -> void:
	if on_foot or car == null or riding:
		return
	if missed_gate():
		car.reset_to_track()
		return
	var p := car.global_position
	var fwd := car.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = Vector3(0, 0, 1)
	fwd = fwd.normalized()
	var ground := Terrain.height(p.x, p.z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(p.y, ground) + 6.0, p.z), Vector3(p.x, ground - 3.0, p.z))
	q.collision_mask = Terrain.SOLID
	q.exclude = [car.get_rid()]
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	var y := ground
	if not hit.is_empty():
		y = hit.position.y
	# Auf einem Dach oder in einem Haus: lieber auf die Straße (Brücken zählen nicht als Dach)
	var on_roof := y > maxf(ground, 0.0) + 3.5 and not city.building_near(p, 0.5).is_empty()
	var in_water := Terrain.depth(p.x, p.z) > 0.4 and y < Terrain.WATER_Y + 1.0
	if in_water and car.is_hover:
		y = Terrain.WATER_Y
		in_water = false
	if on_roof or in_water:
		var pose := nearest_road_pose(p)
		car.place_at(pose.pos, pose.dir)
		hud.show_toast("Auto auf die Straße gestellt.", 2.0)
		return
	car.place_at(Vector3(p.x, y, p.z), fwd)
	car.angular_velocity = Vector3.ZERO
	hud.show_toast("Auto wieder aufgestellt.", 2.0)


## Falls jemand doch durch die Welt fällt: zurück auf die nächste Straße
func _rescue_from_void() -> void:
	if avatar == null or not avatar.global_position.is_finite():
		return
	# Unter dem Boden? Im Tagebau liegt der Boden bis 48 m tief, dort ist man nicht durchgefallen
	var ap := avatar.global_position
	if ap.y > minf(-25.0, Terrain.height(ap.x, ap.z) - 20.0):
		return
	var pose := nearest_road_pose(Vector3(clampf(avatar.global_position.x, Terrain.X0, Terrain.X1), 0, clampf(avatar.global_position.z, Terrain.Z0, Terrain.Z1)))
	if riding:
		_exit_boat(true)
	if on_foot and walker:
		walker.global_position = pose.pos + Vector3(2, 0.6, 0)
		walker.velocity = Vector3.ZERO
	elif car:
		car.place_at(pose.pos, pose.dir)
	hud.show_toast("Zurück auf die Straße gesetzt.", 2.5)


func _update_car_water(delta: float) -> void:
	if on_foot or car == null:
		_water_time = 0.0
		return
	var d := Terrain.depth_at(car.global_position)
	if d > 0.4 and not car.is_hover:
		car.linear_damp = 2.5
		_water_time += delta
		# Im Wasser fliegt man aus dem Auto und schwimmt; das Auto bleibt im Wasser liegen
		if _water_time > 1.2:
			_water_time = 0.0
			_exit_car(true)
	else:
		_water_time = 0.0
		car.linear_damp = 0.0


var _door_marker: MeshInstance3D
var _marker_t := 0.0


## Zu Fuß: kleiner Pfeil über dem Auto, in das man mit dem Knopf einsteigt
func _show_door_marker(cand: Dictionary) -> void:
	var n: Node3D = cand.get("node") if on_foot else null
	if n == null or not is_instance_valid(n):
		if _door_marker:
			_door_marker.visible = false
		return
	if _door_marker == null:
		_door_marker = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.32
		cm.bottom_radius = 0.0
		cm.height = 0.55
		cm.radial_segments = 4
		cm.rings = 1
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.2)
		m.no_depth_test = true
		m.render_priority = 2
		cm.material = m
		_door_marker.mesh = cm
		_door_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_door_marker)
	_marker_t += get_process_delta_time()
	_door_marker.visible = true
	_door_marker.global_position = n.global_position + Vector3.UP * ((4.6 if n is Aircraft else 2.5) + sin(_marker_t * 4.0) * 0.12)
	_door_marker.rotation = Vector3(0.0, _marker_t * 2.0, 0.0)


var _other_tab_warned := false


## Im Browser in einem neueren Tab geöffnet: hier wird nicht mehr gespeichert, Bescheid sagen
func _check_other_tab() -> void:
	if SaveGame.other_tab and not _other_tab_warned:
		_other_tab_warned = true
		var where := "Du spielst mit deinem Konto auf einem anderen Gerät. Hier wird nicht mehr gespeichert. Lade die Seite neu, um hier weiterzuspielen." if SaveGame.other_device \
			else "Das Spiel ist in einem anderen Tab offen. Dieser Tab speichert nicht mehr, spiel im neuen Tab weiter."
		hud.show_toast(where, 10.0, Color(1, 0.5, 0.4))


func _update_door() -> void:
	_check_other_tab()
	if riding:
		if _door_marker:
			_door_marker.visible = false
		hud.set_door(not _crashing, riding.exit_label())
		if _crashing:
			return
		if Input.is_action_just_pressed("door"):
			if riding is TaxiCab:
				taxi.request_stop()
			else:
				_exit_boat()
		return
	hud.set_climb(on_foot and walker != null and walker.can_climb)
	if racing() or ui_blocked() or interior != null:
		hud.set_door(false)
		_show_door_marker({})
		return
	var cand := _door_candidate()
	_show_door_marker(cand)
	if not cand.is_empty():
		var label := "Einsteigen"
		if cand.type == "traffic":
			label = "Motorrad klauen (Fahrer runterwerfen)" if CarData.is_bike(String(cand.node.get("model_id"))) else "Auto klauen (Fahrer rauswerfen)"
		elif cand.type == "parked":
			if not Crime.is_hot(cand.node):
				label = "Schloss knacken" if CarData.is_bike(cand.node.model_id) else "Auto knacken"
		elif cand.type == "boat":
			label = cand.node.enter_label()
		hud.set_door(true, label)
	elif on_foot:
		hud.set_door(false)
	else:
		hud.set_door(true, "Aussteigen")
	if Input.is_action_just_pressed("door"):
		_door_pressed(cand)


func _door_pressed(cand: Dictionary) -> void:
	if not cand.is_empty():
		match cand.type:
			"traffic":
				_carjack(cand.node)
			"boat":
				if cand.node is Boat and cand.node.owner_state == "private":
					_open_boat_crack(cand.node)
				else:
					_enter_boat(cand.node)
			"own":
				_enter_own_car()
			"parked":
				_take_parked(cand.node)
		return
	if on_foot:
		return
	_exit_car()


## Aussteigen (_force: aus dem Auto geworfen, z. B. im Wasser)
func _exit_car(_force := false) -> void:
	# Aussteigen geht immer; wer in voller Fahrt rausspringt, verletzt sich beim Aufprall
	var exit_kmh := absf(car.speed_kmh)
	var in_water := Terrain.depth_at(car.global_position) > 0.4
	if crime.stolen_car != null:
		_abandon_stolen()
		_fall_injury(exit_kmh, in_water)
		return
	_spawn_walker_beside(car)
	car.is_player = false
	car.ai_gas = 0.0
	car.ai_brake = 0.0   # Bremse im Stand würde den Rückwärtsgang auslösen
	# In voller Fahrt rollt das leere Auto weiter aus
	car.ai_handbrake = exit_kmh < SAFE_EXIT_KMH
	on_foot = true
	cam.distance = 4.2
	cam.height = 1.9
	cam.cockpit = false
	hud.set_on_foot(true)
	_set_player_refs()
	_fall_injury(exit_kmh, in_water)


## Verletzung beim Abspringen: über 15 km/h kostet es Leben, ab gut 95 km/h ist es zu viel
func _fall_injury(kmh: float, in_water: bool) -> void:
	if in_water or kmh <= SAFE_EXIT_KMH:
		return
	hurt_person((kmh - SAFE_EXIT_KMH) * 1.25)


func hurt_person(amount: float) -> void:
	person_health = maxf(person_health - amount * Skills.injury_factor(save), 0.0)
	_hurt_cooldown = 6.0
	if person_health <= 0.0:
		_person_down()


## Leben erholt sich langsam, die Minikarte zeigt Auto (links) und Figur (rechts)
func _update_person_health(delta: float) -> void:
	_hurt_cooldown = maxf(_hurt_cooldown - delta, 0.0)
	if _hurt_cooldown <= 0.0 and person_health < 100.0:
		person_health = minf(person_health + PERSON_REGEN * delta, 100.0)
	if hud.minimap:
		hud.minimap.car_health = 1.0 - clampf(car.damage / 100.0, 0.0, 1.0) if car else 1.0
		hud.minimap.person_health = person_health / 100.0


## Leben auf 0: die Figur kommt wieder zu sich, am Straßenrand neben der Stelle, mit vollem Leben
func _person_down() -> void:
	person_health = 100.0
	_hurt_cooldown = 0.0
	if walker:
		var pose := nearest_road_pose(walker.global_position)
		walker.global_position = pose.pos + Vector3(2, 0.6, 0)
		walker.velocity = Vector3.ZERO


func _spawn_walker_beside(c: Car) -> void:
	walker = Walker.new()
	walker.main = self
	add_child(walker)
	walker.set_flashlight(_flashlight_on)
	var side := c.global_basis.x
	walker.global_transform = Transform3D(Basis(Vector3.UP, atan2(c.global_basis.z.x, c.global_basis.z.z)),
		c.global_position + side * (c._hw + 0.9) + Vector3.UP * 0.3)


## Aus dem geklauten Auto aussteigen, ohne es zum Hehler zu bringen: es bleibt stehen
## (man kann jederzeit ohne Knacken wieder einsteigen), dein eigenes Auto steht weiter dort, wo du es
## zurückgelassen hast. Eine laufende Fahndung bleibt bestehen.
func _abandon_stolen() -> void:
	var stolen: Car = crime.stolen_car
	var own: Car = crime.own_car
	crime.stolen_car = null
	crime.own_car = null
	_spawn_walker_beside(stolen)
	stolen.set_driver(false)
	stolen.is_player = false
	stolen.ai_gas = 0.0
	stolen.ai_brake = 0.0
	stolen.ai_handbrake = true
	crime.parked.append(stolen)
	if own != null and is_instance_valid(own):
		# Eigenes Auto frisch aufbauen (ein aufgetautes Auto bekam kaputte Räder)
		var id := own.model_id
		var oxf := own.global_transform
		save.damage[id] = own.damage
		own.queue_free()
		car = Car.new()
		car.name = "PlayerCar"
		car.model_id = id
		car.roads = self
		car.tune = save.tuning.get(id, {})
		car.damage = save.damage.get(id, 0.0)
		car.damaged.connect(_on_car_damaged)
		car.rammed.connect(_on_car_rammed)
		add_child(car)
		car.explode.connect(_on_car_exploded)
		car.place_at(oxf.origin, oxf.basis.z)
		car.is_player = false
		car.ai_handbrake = true
	on_foot = true
	cam.distance = 4.2
	cam.height = 1.9
	cam.cockpit = false
	hud.set_on_foot(true)
	_set_player_refs()


func _leave_foot_mode() -> void:
	if riding:
		_release_boat()
	if walker:
		walker.queue_free()
		walker = null
	on_foot = false
	cam.distance = 6.8
	cam.height = 2.3
	hud.set_on_foot(false)


func _enter_boat(b: Ride) -> void:
	if walker == null or riding != null or walker.parachute:
		return
	riding = b
	b.set_player(true)
	walker.riding = b
	walker.visible = false
	cam.distance = b.cam_distance
	cam.height = b.cam_height
	if b is Aircraft:
		hud.set_flying(true)
		hud.show_toast(b.hint(hud.touch_active()), 6.0)
	elif b is TaxiCab:
		hud.set_passenger(true)
		taxi.start_ride()
	else:
		hud.set_boat(true)
	_set_player_refs()


func _release_boat() -> void:
	if riding == null:
		return
	riding.set_player(false)
	if riding is TaxiCab:
		hud.set_passenger(false)
	riding = null
	hud.boat = null
	hud.set_flying(false)
	if walker:
		walker.riding = null
		walker.visible = true


func _exit_boat(_force := false) -> void:
	if riding == null:
		return
	var b := riding
	var side := b.global_basis.x * b.exit_side
	var pos := b.global_position + side
	var from := b.global_position
	var vel := b.linear_velocity
	var high: bool = b is Aircraft and b.altitude > 5.0
	var kmh := absf(b.speed_kmh)
	_release_boat()
	cam.distance = 4.2
	cam.height = 1.9
	hud.set_boat(false)
	hud.set_on_foot(true)
	if walker:
		walker.rotation.y = b.rotation.y
		if high:
			# In der Luft: mit dem Fallschirm raus, das Flugzeug wird zurückgebracht
			walker.global_position = from + Vector3.DOWN * 2.0 + side * 0.5
			walker.velocity = vel * 0.25
			walker.open_parachute()
			b.reset_home()
		else:
			walker.global_position = _exit_spot(from, pos)
			walker.velocity = Vector3.ZERO
	_set_player_refs()
	if b is Aircraft and not high:
		_fall_injury(kmh, Terrain.depth_at(walker.global_position) > 0.4)


## Wohin beim Aussteigen? Am Steg auf den Steg, sonst neben das Fahrzeug (Boden, Dach oder Wasser)
func _exit_spot(from: Vector3, beside: Vector3) -> Vector3:
	if from.y < Harbor.TOP + 1.0:
		var deck: Variant = Harbor.deck_spot(from, 6.5)
		if deck != null:
			return deck
	var y := maxf(Terrain.height(beside.x, beside.z), Terrain.WATER_Y - 0.9)
	var q := PhysicsRayQueryParameters3D.create(Vector3(beside.x, from.y + 2.5, beside.z), Vector3(beside.x, from.y - 6.0, beside.z))
	q.collision_mask = Terrain.SOLID
	var hit := walker.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.position.y > y:
		y = hit.position.y + 0.05
	return Vector3(beside.x, y, beside.z)


var _crashing := false


## Flugzeug zerschellt: Explosion zeigen, dann steht man am Straßenrand und das Flugzeug
## wieder auf seinem Platz
func on_aircraft_crash(a: Aircraft) -> void:
	_explosion_fx(a.global_position)
	_crashing = true
	await get_tree().create_timer(2.0).timeout
	_crashing = false
	if not is_instance_valid(a):
		return      # Event abgebrochen, das geliehene Flugzeug ist schon weg
	if in_event() and events.craft == a:
		events.fail("Abgestürzt")
		return
	if riding == a:
		_release_boat()
		cam.distance = 4.2
		cam.height = 1.9
		hud.set_boat(false)
		hud.set_on_foot(true)
		walker.global_position = a.global_position
		_set_player_refs()
		hurt_person(1000.0)
		cam.snap()
		hud.show_toast("Abgestürzt! Das nächste Flugzeug wartet am Flughafen.", 4.0, Color(1, 0.5, 0.35))
	a.reset_home()


## Flughafen und Hafen als Orte für Banner, Karten und Navigation eintragen
func _register_sites() -> void:
	if Gfx.has_airport:
		_register_airport()
	if Gfx.has_harbor:
		_register_harbor()


func _register_airport() -> void:
	var t := Airport.TERMINAL
	city.buildings.append({"name": "Flughafen Las Vegas", "kind": "airport", "rect": Rect2(t.x - 38, t.z - 8, 76, 16), "rot": 0.0,
		"color": Color(0.45, 0.8, 1.0), "model": "", "on_map": true})
	var rw := Airport.RUNWAY
	var mid := rw.get_center().y
	city.site_lines.append(PackedVector2Array([Vector2(rw.position.x, mid), Vector2(rw.end.x, mid)]))
	city.site_lines.append(PackedVector2Array([Vector2(rw.end.x - 7, mid), Vector2(rw.end.x - 7, City.AIRPORT_GATE.y)]))


func _register_harbor() -> void:
	city.buildings.append({"name": "Hafen am Ostsee", "kind": "harbor", "rect": Rect2(381, -288, 8, 12), "rot": 0.0,
		"color": Color(0.3, 0.75, 0.95), "model": "", "on_map": true})
	var hc := Hangar.CENTER
	city.buildings.append({"name": "Mein Hangar", "kind": "hangar", "rect": Rect2(hc.x - Hangar.SIZE.x * 0.5, hc.z - Hangar.SIZE.y * 0.5, Hangar.SIZE.x, Hangar.SIZE.y),
		"rot": 0.0, "color": Hangar.COLOR, "model": "", "on_map": true, "spot": Hangar.LAND_SPOT})
	for k in range(1, Harbor.DECKS.size()):
		var d: Rect2 = Harbor.DECKS[k]
		city.site_lines.append(PackedVector2Array([Vector2(d.position.x, d.get_center().y), Vector2(d.end.x, d.get_center().y)]))


## Von der Polizei erwischt: ein geklautes Boot ist dann weg
func force_exit_boat() -> void:
	_exit_boat(true)
	if theft:
		theft.drop_hot()


func _enter_own_car() -> void:
	_leave_foot_mode()
	car.is_player = true
	car.ai_brake = 0.0
	car.ai_handbrake = false
	_set_player_refs()


const CARJACK_KMH := 30.0        ## schnellere Verkehrsautos lassen sich nicht anhalten


## Auto mit Fahrer klauen: Fahrer wird rausgeworfen und rennt weg, Polizei ist sofort hinter dir
func _carjack(tc: Node3D) -> void:
	var speed: float = tc.get("speed") * 3.6
	if speed > CARJACK_KMH:
		return
	var xf := tc.global_transform
	var c := Car.new()
	c.model_id = tc.get("model_id")
	c.paint_override = tc.get("paint")
	c.is_player = false
	c.roads = self
	add_child(c)
	c.place_at(xf.origin, xf.basis.z)
	c.freeze = true
	_spawn_fleeing_driver(xf.origin + xf.basis.x * 1.6, xf.basis.x)
	traffic.cars.erase(tc)
	tc.queue_free()
	crime.parked.append(c)
	crime.steal(c, true)
	crime.set_wanted(maxi(crime.wanted, 2))


func _spawn_fleeing_driver(pos: Vector3, away: Vector3) -> void:
	var cols := [Color(0.8, 0.3, 0.3), Color(0.3, 0.7, 0.4), Color(0.9, 0.8, 0.3), Color(0.5, 0.4, 0.8)]
	var n := PersonModel.build(cols[randi() % cols.size()], Color(0.2, 0.2, 0.25), Color(), -1)
	add_child(n)
	n.global_position = pos
	n.look_at(pos + away * 10.0, Vector3.UP)
	n.rotate_y(PI)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(n, "global_position", pos + away * 40.0, 6.0)
	tw.tween_method(func(ph: float): PersonModel.animate(n, ph, 1.0), 0.0, 60.0, 6.0)
	tw.chain().tween_callback(n.queue_free)


# ---------------------------------------------------------------- Innenräume (zu Fuß)

## Kasino oder deine Garage betreten: zu Fuß hinein, mit dem Auto steigst du vorher aus
func _enter_interior(kind: String) -> void:
	if interior != null:
		return
	if not on_foot:
		if absf(car.speed_kmh) > 4.0:
			return
		_exit_car()
		if not on_foot:
			return
	_outside_pos = walker.global_position
	var center := _building_pos(kind)
	interior = Interior.build_casino() if kind == "casino" else Interior.build_home(save)
	add_child(interior)
	interior.global_position = Vector3(center.x, Interior.HEIGHT_ABOVE, center.z)
	walker.global_transform = interior.global_transform * interior.entry
	walker.velocity = Vector3.ZERO
	cam.room = interior.global_room()
	cam.distance = 3.4
	cam.height = 1.6
	cam.snap()
	hud.set_banner("")


func _exit_interior() -> void:
	if interior == null:
		return
	interior.queue_free()
	interior = null
	_interior_spot = {}
	cam.room = AABB()
	cam.distance = 4.2
	cam.height = 1.9
	if walker:
		walker.global_position = _outside_pos + Vector3.UP * 0.2
		walker.velocity = Vector3.ZERO
	cam.snap()
	hud.set_banner("")


func _update_interior() -> void:
	_interior_spot = interior.spot_near(avatar.global_position)
	var sp := _interior_spot
	if sp.is_empty():
		hud.set_banner("")
		return
	hud.set_banner(sp.title, sp.sub, sp.color, true, sp.action, "", String(sp.kind))
	if not Input.is_action_just_pressed("interact"):
		return
	match String(sp.kind):
		"exit":
			_exit_interior()
		"poker":
			_open_poker()
		"bj":
			_open_casino("bj")
		"slot":
			_open_casino("slot")
		"videopoker":
			_open_casino("poker")
		"manage":
			_open_home()
		"car":
			var id: String = sp.id
			_exit_interior()
			save.current = id
			save.save_game()
			var pose := city.nearest_road_pose(_building_pos("home"))
			_spawn_car(id, pose.pos, pose.dir)


func _open_poker() -> void:
	if interior == null or interior.poker_table == null:
		return
	hud.set_banner("")
	hud.visible = false
	if walker:
		walker.visible = false
	poker_ui = PokerUI.new()
	poker_ui.save = save
	poker_ui.table = interior.poker_table
	poker_ui.changed.connect(func(): hud.set_money(save.money))
	poker_ui.closed.connect(_close_poker)
	add_child(poker_ui)


func _close_poker() -> void:
	if poker_ui:
		poker_ui.queue_free()
		poker_ui = null
	if interior and interior.poker_table:
		interior.poker_table.clear_cards()
		interior.poker_table.seat_people(["", "Rosa", "Viktor", "Mia", "Carlos"])
		interior.poker_table.show_empty()
	if walker:
		walker.visible = true
	hud.visible = true
	hud.set_money(save.money)
