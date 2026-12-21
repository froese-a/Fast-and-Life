shader_type spatial;
// Gebäude (Kenney-Farbpalette): Fenster werden spiegelndes Glas, helle Fassaden
// bekommen je Gebäude einen eigenen Stein-/Putzton, dazu Schmutz und Regenspuren.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	vec3 h = rgb2hsv(c);
	float seed = fract(sin(dot(floor(NODE_POSITION_WORLD.xz), vec2(12.9898, 78.233))) * 43758.5453);
	bool glass = h.x > 0.53 && h.x < 0.7 && h.y > 0.1 && h.z > 0.5;
	// Wandkoordinaten: horizontal entlang der Fassade, vertikal die Höhe
	vec2 wall = vec2(wpos.x * abs(wnrm.z) + wpos.z * abs(wnrm.x), wpos.y);
	float up = clamp(wnrm.y, 0.0, 1.0);
	vec2 q = mix(wall, wpos.xz, up);
	float fine = texture(noise_tex, q * 0.5).r;
	float mid = texture(noise_tex, q * 0.07 + seed).r;
	float streak = texture(noise_tex, vec2(wall.x * 0.35 + seed, wall.y * 0.012)).r;
	if (glass) {
		// Getöntes Glas, fast schwarz: die Farbe kommt aus der Spiegelung
		vec3 tint = mix(vec3(0.05, 0.08, 0.1), vec3(0.08, 0.09, 0.07), seed);
		ALBEDO = tint + c * 0.04;
		METALLIC = 0.85;
		ROUGHNESS = 0.06 + fine * 0.05;
		SPECULAR = 0.8;
	} else {
		if (h.y < 0.18 && h.z > 0.55) {
			// Helle neutrale Flächen: Sandstein, Beton, Putz, Terrakotta
			vec3 tone;
			if (seed < 0.3) tone = vec3(0.86, 0.78, 0.66);
			else if (seed < 0.55) tone = vec3(0.74, 0.73, 0.71);
			else if (seed < 0.75) tone = vec3(0.9, 0.84, 0.76);
			else if (seed < 0.9) tone = vec3(0.7, 0.55, 0.45);
			else tone = vec3(0.62, 0.64, 0.68);
			c = tone * (0.45 + 0.37 * h.z);
		}
		c *= mix(0.88, 1.05, fine) * mix(0.9, 1.04, mid);
		// Regenspuren und dunklerer Sockel
		c *= 1.0 - smoothstep(0.55, 0.85, streak) * 0.18 * (1.0 - up);
		c *= mix(0.78, 1.0, smoothstep(0.0, 3.0, wpos.y));
		ALBEDO = c;
		METALLIC = 0.0;
		ROUGHNESS = 0.82 + fine * 0.12;
		SPECULAR = 0.4;
	}
}
