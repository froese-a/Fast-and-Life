shader_type spatial;
// Navi-Linie auf der Straße: halbtransparentes Band mit Pfeilen, die zum Ziel laufen.
// UV.x: quer über das Band (0..1), UV.y: Meter bis zum Ziel, UV2.x: Meter ab dem Auto
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 band_color : source_color = vec4(0.15, 0.95, 0.45, 1.0);
uniform vec4 arrow_color : source_color = vec4(0.85, 1.0, 0.9, 1.0);
uniform float arrow_spacing = 4.5;
uniform float speed = 6.0;
uniform float view_len = 260.0;
uniform float base_alpha = 0.3;   // auf hellem Wasser kräftiger

void fragment() {
	float du = abs(UV.x - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.82, 1.0, du);
	float rim = smoothstep(0.62, 0.78, du) * edge;
	float g = fract((UV.y - du * 1.3 + TIME * speed) / arrow_spacing);
	float arrow = smoothstep(0.0, 0.06, g) * (1.0 - smoothstep(0.30, 0.36, g)) * (1.0 - smoothstep(0.7, 0.8, du));
	float fade = smoothstep(1.5, 9.0, UV2.x) * (1.0 - smoothstep(view_len * 0.75, view_len, UV2.x));
	fade *= smoothstep(0.0, 5.0, UV.y);
	vec3 c = mix(band_color.rgb, arrow_color.rgb, arrow);
	ALBEDO = c;
	ALPHA = edge * fade * clamp(base_alpha + 0.55 * rim + 0.7 * arrow, 0.0, 0.95);
}
