shader_type spatial;
// Lack für das realistische Automodell: Metallic-Lack mit Glanz, dazu Schmutz,
// leichte Flecken und Kratzer bei Schaden (gleiche Parameter wie car_paint).
uniform vec4 paint : source_color = vec4(0.8, 0.0, 0.0, 1.0);
uniform float dirt = 0.0;
uniform float damage = 0.0;
// Rennwagen: zwei Streifen über das ganze Auto und die Startnummer 7 auf den Türen
uniform bool race = false;
const vec2 DOOR = vec2(0.22, 0.65);   // Mitte der Startnummer (z, y) in Modell-Koordinaten
const float ROUND = 0.18;             // Radius des weißen Kreises

varying vec3 opos;
varying vec3 onormal;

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
	onormal = NORMAL;
}

// Abstand zu einem Balken von a nach b
float bar(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

vec3 race_look(vec3 base) {
	// Auf hellem Lack sind die Streifen schwarz
	vec3 mark = dot(base, vec3(0.3, 0.6, 0.1)) > 0.5 ? vec3(0.02) : vec3(0.92);
	float ax = abs(opos.x);
	float e = fwidth(ax) + 0.0005;
	vec3 c = mix(base, mark, smoothstep(0.07 - e, 0.07 + e, ax) * (1.0 - smoothstep(0.25 - e, 0.25 + e, ax)));
	if (abs(onormal.x) > 0.5 && ax > 0.6) {
		// Von außen gesehen läuft z links am Auto nach links, rechts nach rechts
		vec2 p = vec2((opos.z - DOOR.x) * -sign(opos.x), opos.y - DOOR.y);
		float f = fwidth(length(p)) + 0.0005;
		c = mix(c, vec3(0.92), 1.0 - smoothstep(ROUND - f, ROUND + f, length(p)));
		float d = min(bar(p, vec2(-0.07, 0.09), vec2(0.07, 0.09)), bar(p, vec2(0.07, 0.09), vec2(-0.02, -0.10)));
		c = mix(c, vec3(0.02), 1.0 - smoothstep(0.022 - f, 0.022 + f, d));
	}
	return c;
}

void fragment() {
	vec3 c = race ? race_look(paint.rgb) : paint.rgb;
	float metal = 0.45;
	float rough = 0.14;
	c = mix(c, vec3(0.22, 0.19, 0.16), dirt);
	if (damage > 0.02) {
		float st = vnoise(opos * 4.5 + 5.0) * 0.65 + vnoise(opos * 11.0) * 0.35;
		float stain = smoothstep(0.76 - damage * 0.08, 0.86 - damage * 0.08, st) * smoothstep(0.25, 0.8, damage);
		c = mix(c, vec3(0.08, 0.07, 0.06), stain * 0.45);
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
