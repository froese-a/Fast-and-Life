shader_type spatial;
// Pokerfilz: sattes Grün mit feiner Faser, leicht dunklerer Rand, eingedruckte Setzlinie
uniform float half_len = 0.62;
uniform float radius = 0.62;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float stadium(vec2 p) {
	return length(vec2(max(abs(p.x) - half_len, 0.0), p.y)) - radius;
}

void fragment() {
	vec2 p = UV;
	float d = stadium(p);
	float fiber = texture(noise_tex, p * 9.0).r;
	float fine = texture(noise_tex, p * 37.0 + 0.3).r;
	vec3 base = vec3(0.04, 0.27, 0.15);
	vec3 c = base * mix(0.82, 1.1, fiber) * mix(0.92, 1.06, fine);
	// Rand dunkler (Licht fällt von oben), Mitte etwas heller
	c *= mix(1.08, 0.78, smoothstep(-0.5, 0.0, d));
	// Setzlinie: dünne helle Linie 18 cm innerhalb der Bande
	float line = 1.0 - smoothstep(0.0015, 0.004, abs(d + 0.2));
	c = mix(c, vec3(0.62, 0.55, 0.3), line * 0.75);
	// Ovaler Schriftzug-Bereich in der Mitte angedeutet (Kasino-Logo als Ring)
	float logo = 1.0 - smoothstep(0.002, 0.005, abs(length(p * vec2(0.55, 1.0)) - 0.16));
	c = mix(c, vec3(0.55, 0.48, 0.25), logo * 0.45);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// Filz hat einen weichen Glanz am Rand des Lichts
	SSS_STRENGTH = 0.0;
}
