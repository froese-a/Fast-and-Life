shader_type spatial;
render_mode vertex_lighting, specular_disabled;
// Einfache Grafik: Gebäude mit ihrer Farbpalette, ohne Spiegelung und Schmutz.
// Nachts leuchtet wie in der normalen Grafik ein Teil der Fenster.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float night = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	// Fenster sind die hellblauen Felder der Palette
	float glass = step(c.r * 1.1, c.b) * step(c.r, c.g) * step(0.5, c.b);
	c = mix(c, vec3(0.5), 0.18 * (1.0 - glass));     // sehr dunkle Sockel etwas aufhellen
	ALBEDO = mix(c * vec3(0.8, 0.76, 0.7), c * vec3(0.3, 0.36, 0.42), glass);
	ROUGHNESS = 1.0;
	if (night > 0.5) {
		vec2 cell = floor(vec2((wpos.x * abs(wnrm.z) + wpos.z * abs(wnrm.x)) * 0.5, wpos.y * 0.34));
		float r = fract(sin(dot(cell, vec2(41.3, 289.1))) * 43758.5453);
		EMISSION = vec3(0.4, 0.29, 0.17) * glass * step(0.6, r) * (1.0 - clamp(wnrm.y, 0.0, 1.0));
		// Etwas Stadtlicht, damit Wände im Schatten nicht ganz schwarz sind
		EMISSION += c * vec3(0.014, 0.016, 0.028);
	}
}
