shader_type spatial;
// Autolack: ersetzt die Grundfarbe der Karosserie (key) durch die Lackfarbe (paint).
// Schattierungen der Grundfarbe bleiben erhalten. dirt macht das Auto schmutzig/verbeult.
uniform sampler2D tex : source_color, filter_nearest;
uniform vec3 key_hsv = vec3(0.0, 0.7, 0.9);
uniform vec4 paint : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform bool recolor = true;
uniform float dirt = 0.0;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	vec3 h = rgb2hsv(c);
	bool body = false;
	if (recolor) {
		if (key_hsv.y > 0.3) {
			float dh = abs(h.x - key_hsv.x);
			dh = min(dh, 1.0 - dh);
			body = dh < 0.07 && h.y > 0.3;
		} else {
			body = h.y < 0.25 && abs(h.z - key_hsv.z) < 0.09;
		}
	}
	float metal = 0.1;
	float rough = 0.65;
	if (body) {
		c = paint.rgb * clamp(h.z / max(key_hsv.z, 0.01), 0.5, 1.3);
		metal = 0.5;
		rough = 0.25;
	}
	c = mix(c, vec3(0.22, 0.19, 0.16), dirt * 0.6);
	ALBEDO = c;
	METALLIC = mix(metal, 0.1, dirt);
	ROUGHNESS = mix(rough, 0.85, dirt);
	SPECULAR = 0.6;
}
