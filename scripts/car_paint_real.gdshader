shader_type spatial;
// Lack für das realistische Automodell: Metallic-Lack mit Glanz, dazu Schmutz,
// Beulen, dunkle Flecken und Kratzer bei Schaden (gleiche Parameter wie car_paint).
uniform vec4 paint : source_color = vec4(0.8, 0.0, 0.0, 1.0);
uniform float dirt = 0.0;
uniform float damage = 0.0;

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

void fragment() {
	vec3 c = paint.rgb;
	float metal = 0.45;
	float rough = 0.14;
	c = mix(c, vec3(0.22, 0.19, 0.16), dirt);
	if (damage > 0.02) {
		float st = vnoise(opos * 4.5 + 5.0) * 0.65 + vnoise(opos * 11.0) * 0.35;
		float stain = smoothstep(0.66 - damage * 0.14, 0.8 - damage * 0.14, st) * smoothstep(0.12, 0.55, damage);
		c = mix(c, vec3(0.05, 0.045, 0.04), stain * 0.85);
		float scr = smoothstep(0.86, 0.92, vnoise(opos * 22.0 + 2.0)) * damage;
		c = mix(c, vec3(0.75, 0.72, 0.68), scr * 0.5);
		metal = mix(metal, 0.05, stain);
		rough = mix(rough, 0.95, stain);
	}
	ALBEDO = c;
	METALLIC = mix(metal, 0.1, dirt * 3.0);
	ROUGHNESS = mix(rough, 0.8, dirt * 3.0);
	SPECULAR = 0.7;
	// Klarlack: zusätzlicher heller Glanz am flachen Blickwinkel
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	ROUGHNESS = mix(ROUGHNESS, 0.03, fr * (1.0 - damage));
}
