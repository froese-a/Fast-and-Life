class_name Gfx
extends RefCounted
## Realistischere Grafik: Licht, Himmel, Farbabstimmung und Materialien.
## Alles bleibt im "GL Compatibility"-Renderer, damit es im Browser auf iPhone
## und iPad flüssig läuft: keine Echtzeit-GI, kein SSAO, nur billige Shader.

const SURFACE_SHADER := preload("res://scripts/gfx_surface.gdshader")
const BUILDING_SHADER := preload("res://scripts/gfx_building.gdshader")
const SURFACE_SHADER_LOW := preload("res://scripts/gfx_surface_low.gdshader")
const BUILDING_SHADER_LOW := preload("res://scripts/gfx_building_low.gdshader")
const CITY_COLORMAP := "res://assets/models/city/Textures/colormap.png"

static var _noise: ImageTexture
static var _noise_nrm: ImageTexture
static var _building_mats := {}
static var env: Environment
static var sun: DirectionalLight3D
static var sky_mat: ProceduralSkyMaterial
static var night := false

const TIME_NAMES := ["Morgens", "Mittags", "Nachts"]

## Einfache Grafik für schwächere Geräte. Gewählt wird sie auf der Startseite (web/index.html):
## spiel.html?grafik=einfach. Ohne Browser: godot -- --grafik=einfach
static var low := _read_low()
const LOW_VIEW_DIST := 320.0      ## Sichtweite in Metern bei einfacher Grafik


static func _read_low() -> bool:
	if OS.has_feature("web"):
		var choice: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('grafik') || ''", true)
		return str(choice) == "einfach"
	return OS.get_cmdline_user_args().has("--grafik=einfach")


## Kleine Karte: nur die Innenstadt, dafür mit normaler Grafik flüssiger.
## Startseite: spiel.html?karte=klein. Ohne Browser: godot -- --karte=klein
static var small_map := _read_small_map()


static func _read_small_map() -> bool:
	if OS.has_feature("web"):
		var choice: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('karte') || ''", true)
		return str(choice) == "klein"
	return OS.get_cmdline_user_args().has("--karte=klein")


## Online-Karte mit anderen Spielern: "rennbahn", "stunt" oder "stadt", sonst leer.
## Startseite: spiel.html?karte=online-stunt. Ohne Browser: godot -- --karte=online-stunt
static var online := _read_map().trim_prefix("online-") if _read_map().begins_with("online-") else ""
## Eigene kleine Welt aus OnlineMap: "rennbahn", "stunt" oder "stadt", sonst leer. Den Stuntpark
## gibt es auch ohne andere Spieler: spiel.html?karte=stunt, dann ist online leer.
static var site := read_site()


## Karte nur mit der Rennstrecke: keine Stadt, kein Verkehr (siehe RacePark).
## Startseite: spiel.html?karte=strecke. Ohne Browser: godot -- --karte=strecke
## Die Karten aus OnlineMap sind genauso eine kleine Welt ohne Las Vegas, deshalb
## gilt der Schalter auch für sie.
static var track_only := _read_map() == "strecke" or site != ""
## Was es auf der gewählten Karte gibt. Die kleine Karte hat nur Stadt, Stunt-Park und Hügel.
static var has_city := not track_only
static var has_track := not small_map and site in ["", "rennbahn"]       ## Rennstrecke und Rennen
static var has_harbor := not track_only and not small_map      ## Hafen, Hangar und Bootsdiebstahl
static var has_airport := not track_only and not small_map      ## Flughafen, Flugzeuge und Hubschrauber
static var has_mine := not track_only and not small_map      ## Bergwerk mit Tagebau


static func read_site() -> String:
	var m := _read_map()
	return "stunt" if m == "stunt" else (m.trim_prefix("online-") if m.begins_with("online-") else "")


static func _read_map() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('karte') || ''", true))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--karte="):
			return a.trim_prefix("--karte=")
	return ""


## Sichtweite einer Kamera in der Spielwelt
static func view_distance(normal: float) -> float:
	return minf(normal, LOW_VIEW_DIST) if low else normal


## Rausch-Textur (kachelbar) und passende Normalen, einmal pro Spiel erzeugt
static func noise_textures() -> Array:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.03
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		var img: Image = n.get_seamless_image(256, 256)
		img.convert(Image.FORMAT_RGBA8)
		var nrm := img.duplicate() as Image
		nrm.bump_map_to_normal_map(6.0)
		img.generate_mipmaps()
		nrm.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
		_noise_nrm = ImageTexture.create_from_image(nrm)
	return [_noise, _noise_nrm]


## Material für Boden, Straßen und Wege (Vertexfarbe oder feste Farbe)
static func surface_material(vertex_color: bool, col := Color.WHITE, sand := false) -> ShaderMaterial:
	var tx := noise_textures()
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER_LOW if low else SURFACE_SHADER
	m.set_shader_parameter("use_vertex_color", vertex_color)
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("sand", sand)
	m.set_shader_parameter("noise_tex", tx[0])
	m.set_shader_parameter("noise_nrm", tx[1])
	return m


static func _building_material(tex: Texture2D) -> ShaderMaterial:
	if not _building_mats.has(tex):
		var m := ShaderMaterial.new()
		m.shader = BUILDING_SHADER_LOW if low else BUILDING_SHADER
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("noise_tex", noise_textures()[0])
		m.set_shader_parameter("night", 1.0 if night else 0.0)
		_building_mats[tex] = m
	return _building_mats[tex]


## Himmel, Sonne, Umgebungslicht, Dunst und Farbabstimmung
static func build_environment(parent: Node) -> void:
	# Später Nachmittag über der Wüste: klarer blauer Himmel, warmer Dunst am Horizont
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.17, 0.33, 0.62)
	sky_mat.sky_horizon_color = Color(0.86, 0.72, 0.6)
	sky_mat.sky_curve = 0.09
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_horizon_color = Color(0.78, 0.66, 0.54)
	sky_mat.ground_bottom_color = Color(0.36, 0.3, 0.25)
	sky_mat.ground_curve = 0.04
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Umgebungslicht kommt aus dem Himmel: oben blauer, unten wärmer, Spiegelungen vom Himmel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.9
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Luftperspektive: Ferne verblasst in die Farbe des Horizonts
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.8, 0.72, 0.64)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	Gfx.env = env
	Gfx.sky_mat = sky_mat

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-34), deg_to_rad(-140), 0)
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.light_energy = 1.8
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.15
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_fade_start = 0.85
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	parent.add_child(sun)
	Gfx.sun = sun
	apply_time(GameSettings.time_of_day)
	if low:
		_low_quality(parent, env, sun)
	elif is_mobile():
		_mobile_quality(parent, env, sun)


## Läuft das Spiel auf einem Handy oder Tablet (auch im Browser)?
static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## Sparsamere Grafik fürs Handy: 3D-Bild in etwas geringerer Auflösung (die Anzeigen bleiben scharf),
## Schatten nur in der Nähe und in einer Stufe, kleinere Schattenkarte, kein Nachleuchten.
static func _mobile_quality(parent: Node, env: Environment, sun: DirectionalLight3D) -> void:
	var vp := parent.get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 0.7
		vp.msaa_3d = Viewport.MSAA_DISABLED
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	env.glow_enabled = false


## Einfache Grafik: halbe Auflösung für das 3D-Bild (Anzeigen bleiben scharf), keine Schatten,
## kein Nachleuchten, gröbere Modelle in der Ferne und kürzere Sicht, die im Dunst endet.
static func _low_quality(parent: Node, env: Environment, sun: DirectionalLight3D) -> void:
	var vp := parent.get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 0.5
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.mesh_lod_threshold = 4.0
	sun.shadow_enabled = false
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = LOW_VIEW_DIST * 0.4
	env.fog_depth_end = LOW_VIEW_DIST * 0.95
	env.fog_depth_curve = 1.0


## Tageszeit: 0 = morgens (tief stehende Sonne, warmes Licht), 1 = mittags (hoch, hell),
## 2 = nachts (Mondlicht, dunkler Himmel, leuchtende Fenster und Neon)
static func apply_time(mode: int) -> void:
	if env == null or sun == null or sky_mat == null:
		return
	night = mode == 2
	match mode:
		0:
			sun.rotation = Vector3(deg_to_rad(-13), deg_to_rad(65), 0)
			sun.light_color = Color(1.0, 0.74, 0.52)
			sun.light_energy = 1.5
			sky_mat.sky_top_color = Color(0.3, 0.45, 0.72)
			sky_mat.sky_horizon_color = Color(1.0, 0.72, 0.52)
			sky_mat.ground_horizon_color = Color(0.85, 0.66, 0.52)
			sky_mat.ground_bottom_color = Color(0.36, 0.29, 0.24)
			sky_mat.sky_energy_multiplier = 1.0
			env.ambient_light_energy = 0.65
			env.fog_light_color = Color(0.95, 0.76, 0.62)
			env.tonemap_exposure = 1.05
			env.glow_intensity = 0.35
		2:
			sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-120), 0)
			sun.light_color = Color(0.6, 0.7, 1.0)
			sun.light_energy = 0.5
			sky_mat.sky_top_color = Color(0.015, 0.03, 0.08)
			sky_mat.sky_horizon_color = Color(0.13, 0.13, 0.22)
			sky_mat.ground_horizon_color = Color(0.08, 0.08, 0.12)
			sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.05)
			sky_mat.sky_energy_multiplier = 1.0
			env.ambient_light_energy = 0.9
			env.fog_light_color = Color(0.1, 0.11, 0.18)
			env.tonemap_exposure = 1.5
			env.glow_intensity = 0.6
		_:
			sun.rotation = Vector3(deg_to_rad(-62), deg_to_rad(-140), 0)
			sun.light_color = Color(1.0, 0.95, 0.88)
			sun.light_energy = 2.0
			sky_mat.sky_top_color = Color(0.14, 0.34, 0.7)
			sky_mat.sky_horizon_color = Color(0.7, 0.78, 0.86)
			sky_mat.ground_horizon_color = Color(0.78, 0.7, 0.6)
			sky_mat.ground_bottom_color = Color(0.36, 0.3, 0.25)
			sky_mat.sky_energy_multiplier = 1.0
			env.ambient_light_energy = 0.8
			env.fog_light_color = Color(0.78, 0.8, 0.84)
			env.tonemap_exposure = 1.0
			env.glow_intensity = 0.35
	for m in _building_mats.values():
		(m as ShaderMaterial).set_shader_parameter("night", 1.0 if night else 0.0)


## Geht einmal durch die fertige Welt und tauscht Materialien gegen realistischere
static func upgrade(root: Node) -> void:
	for c in root.get_children():
		if c is MeshInstance3D:
			_upgrade_mesh(c)
		elif c is MultiMeshInstance3D:
			_upgrade_multimesh(c)
		upgrade(c)


static func _upgrade_mesh(mi: MeshInstance3D) -> void:
	var ov := mi.material_override as StandardMaterial3D
	if ov:
		if ov.vertex_color_use_as_albedo and ov.albedo_texture == null:
			mi.material_override = surface_material(true)
		return
	if mi.mesh == null:
		return
	for si in mi.mesh.get_surface_count():
		var m := mi.get_active_material(si) as StandardMaterial3D
		var nm := _replacement(m)
		if nm:
			mi.set_surface_override_material(si, nm)


static func _upgrade_multimesh(mmi: MultiMeshInstance3D) -> void:
	if mmi.multimesh == null or mmi.multimesh.mesh == null:
		return
	var mesh := mmi.multimesh.mesh
	for si in mesh.get_surface_count():
		var nm := _replacement(mesh.surface_get_material(si) as StandardMaterial3D)
		if nm:
			mesh.surface_set_material(si, nm)


static func _replacement(m: StandardMaterial3D) -> Material:
	if m == null or m.albedo_texture == null:
		return null
	if m.albedo_texture.resource_path == CITY_COLORMAP:
		return _building_material(m.albedo_texture)
	return null
