shader_type spatial;
render_mode cull_disabled;
// Boden, Straßen, Gehwege, Rennstrecke: Grundfarbe (Vertexfarbe oder albedo) mit
// Struktur aus einer Rausch-Textur in Weltkoordinaten. Asphalt bekommt Körnung,
// Flicken und Ölflecken, Markierungen sind abgefahren, Sand hat Rippel und Kies.
// Billig genug für Handys: 4 Textur-Abfragen, keine Tangenten nötig.
uniform bool use_vertex_color = true;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool sand = false;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_nrm : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = use_vertex_color ? COLOR.rgb : albedo.rgb;
	vec2 p = wpos.xz;
	// Leicht gedrehte Koordinaten je Ebene, damit sich das Muster nicht sichtbar wiederholt
	vec2 pr = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float fine = texture(noise_tex, p * 1.37).r;
	float mid = texture(noise_tex, pr * 0.071).r;
	float big = texture(noise_tex, p.yx * 0.0083 + vec2(0.37, 0.11)).r;
	vec2 g = texture(noise_nrm, pr * 0.53).rg * 2.0 - 1.0;
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	float sat = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
	vec3 c = base;
	float rough = 0.9;
	float bump = 0.25;
	if (sand) {
		// Wüste: zwei Sandtöne, dunklere Kiesflächen, feine Windrippel
		float rip = texture(noise_tex, vec2(pr.x * 1.1, pr.y * 0.13)).r;
		c = mix(c * vec3(0.84, 0.78, 0.74), c * vec3(1.02, 1.0, 0.97), smoothstep(0.3, 0.7, big));
		c = mix(c, c * vec3(0.78, 0.74, 0.7), smoothstep(0.55, 0.75, mid) * 0.5);
		c *= mix(0.93, 1.05, fine) * mix(0.96, 1.03, rip);
		g += vec2(rip - 0.5, 0.0) * 0.6;
		rough = 0.97;
		bump = 0.35;
	} else if (lum < 0.4 && sat < 0.07) {
		// Asphalt: feine Körnung, Flicken, dunkle Ölflecken in der Spurmitte
		c *= 0.82 * mix(0.88, 1.1, fine);
		c = mix(c, c * 1.12, smoothstep(0.6, 0.64, mid) * 0.5);
		c = mix(c, c * 0.7, smoothstep(0.72, 0.84, texture(noise_tex, pr * 0.19 + 0.5).r) * 0.5);
		c *= mix(0.92, 1.05, big);
		rough = mix(0.72, 0.95, fine);
		bump = 0.3;
	} else if (lum > 0.6) {
		// Markierungen: abgefahren, Asphalt schaut durch
		c = mix(c, vec3(0.25), smoothstep(0.55, 0.8, fine) * 0.45);
		rough = 0.7;
	} else {
		// Gehweg, Rasen, Wege: leichte Flecken und Fugen
		c *= mix(0.86, 1.08, fine) * mix(0.92, 1.05, mid);
		if (sat < 0.08) {
			vec2 tile = abs(fract(p / 1.5) - 0.5);
			c *= 1.0 - (1.0 - smoothstep(0.0, 0.03, 0.5 - max(tile.x, tile.y))) * 0.25;
		}
		rough = 0.92;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	vec3 nw = normalize(vec3(-g.x * bump, 1.0, -g.y * bump));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
