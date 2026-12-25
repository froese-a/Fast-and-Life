shader_type spatial;
// Neonstreifen eines Checkpoints: heller Streifen auf der Straße (UV2.x = 0) und darüber ein
// niedriger Lichtschleier (UV2.x = 1). UV.x: quer über die Straße, UV.y: längs bzw. nach oben (0..1)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec3 color : source_color = vec3(1.0, 0.2, 0.8);
uniform float energy = 1.0;

void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.06, 0.12, d);
	float tube = 1.0 - smoothstep(0.30, 0.36, d);
	float glow = pow(1.0 - d, 1.8) * 0.9;
	float veil = pow(1.0 - UV.y, 1.6) * 0.75;
	ALBEDO = mix(color, vec3(1.0), core * 0.75 * (1.0 - UV2.x));
	ALPHA = clamp(mix(max(tube, glow), veil, UV2.x) * energy, 0.0, 1.0);
}
