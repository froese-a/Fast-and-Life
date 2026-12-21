class_name Gfx
extends RefCounted
## Realistischere Grafik: Licht, Himmel, Farbabstimmung und Materialien.
## Alles bleibt im "GL Compatibility"-Renderer, damit es im Browser auf iPhone
## und iPad flüssig läuft: keine Echtzeit-GI, kein SSAO, nur billige Shader.

const SURFACE_SHADER := preload("res://scripts/gfx_surface.gdshader")
const BUILDING_SHADER := preload("res://scripts/gfx_building.gdshader")
const CITY_COLORMAP := "res://assets/models/city/Textures/colormap.png"

static var _noise: ImageTexture
static var _noise_nrm: ImageTexture
static var _building_mats := {}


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
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("use_vertex_color", vertex_color)
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("sand", sand)
	m.set_shader_parameter("noise_tex", tx[0])
	m.set_shader_parameter("noise_nrm", tx[1])
	return m


static func _building_material(tex: Texture2D) -> ShaderMaterial:
	if not _building_mats.has(tex):
		var m := ShaderMaterial.new()
		m.shader = BUILDING_SHADER
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("noise_tex", noise_textures()[0])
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
