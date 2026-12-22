shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Einfache Grafik: Boden, Straßen und Gehwege nur mit ihrer Grundfarbe, ohne Texturen.
uniform bool use_vertex_color = true;
uniform vec4 albedo : source_color = vec4(1.0);

void fragment() {
	ALBEDO = use_vertex_color ? COLOR.rgb : albedo.rgb;
	ROUGHNESS = 1.0;
	// Immer von oben beleuchten, egal wie herum die Dreiecke liegen (wie gfx_surface)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
