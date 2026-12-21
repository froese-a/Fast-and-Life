shader_type spatial;
// Autolack: ersetzt die Grundfarbe der Karosserie (key) durch die Lackfarbe (paint).
// Schattierungen der Grundfarbe bleiben erhalten. dirt macht das Auto schmutzig/verbeult.
uniform sampler2D tex : source_color, filter_nearest;
uniform vec3 key_hsv = vec3(0.0, 0.7, 0.9);
uniform vec4 paint : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform bool recolor = true;
uniform float dirt = 0.0;
uniform float damage = 0.0;   // 0..1: Beulen und dunkle Flecken

varying vec3 opos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0, 0, 0)), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	opos = VERTEX;
	if (damage > 0.02) {
		// Beulen: einzelne Stellen werden nach innen gedrückt, bei viel Schaden stark
		float n = vnoise(VERTEX * 2.6);
		float dent = smoothstep(0.45, 0.8, n) * damage;
		VERTEX -= NORMAL * dent * 0.16;
		// zerknautschte Kanten
		vec3 j = vec3(hash3(VERTEX * 11.0), hash3(VERTEX * 13.0 + 3.0), hash3(VERTEX * 17.0 + 7.0)) - 0.5;
		VERTEX += j * damage * damage * 0.07;
	}
}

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
	float metal = 0.05;
	float rough = 0.7;
	float spec = 0.4;
	// Scheiben: die hellblauen Felder der Kenney-Palette
	bool glass = !body && h.x > 0.5 && h.x < 0.68 && h.y > 0.08 && h.y < 0.55 && h.z > 0.7;
	if (body) {
		// Klarlack: glatte, leicht metallische Oberfläche, die den Himmel spiegelt
		c = paint.rgb * clamp(h.z / max(key_hsv.z, 0.01), 0.5, 1.3);
		metal = 0.35;
		rough = 0.12;
		spec = 0.75;
	} else if (glass) {
		c = vec3(0.04, 0.05, 0.06) + c * 0.05;
		metal = 0.9;
		rough = 0.04;
		spec = 0.9;
	} else if (h.z < 0.3) {
		// Reifen und Gummi
		rough = 0.9;
		spec = 0.2;
	}
	c = mix(c, vec3(0.22, 0.19, 0.16), dirt);
	if (damage > 0.02) {
		// dunkle Flecken (Ruß und Öl) und helle Kratzer
		float st = vnoise(opos * 4.5 + 5.0) * 0.65 + vnoise(opos * 11.0) * 0.35;
		float stain = smoothstep(0.66 - damage * 0.14, 0.8 - damage * 0.14, st) * smoothstep(0.12, 0.55, damage);
		c = mix(c, vec3(0.05, 0.045, 0.04), stain * 0.85);
		float scr = smoothstep(0.86, 0.92, vnoise(opos * 22.0 + 2.0)) * damage * (body ? 1.0 : 0.0);
		c = mix(c, vec3(0.75, 0.72, 0.68), scr * 0.5);
		metal = mix(metal, 0.05, stain);
		rough = mix(rough, 0.95, stain);
	}
	ALBEDO = c;
	METALLIC = mix(metal, 0.1, dirt);
	ROUGHNESS = mix(rough, 0.85, dirt);
	SPECULAR = mix(spec, 0.3, dirt);
	// Leichter Glanzrand an Kanten (Fresnel) für den Lack
	if (body || glass) {
		float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		ALBEDO = mix(ALBEDO, ALBEDO * 0.6, fr * (1.0 - dirt));
	}
}
