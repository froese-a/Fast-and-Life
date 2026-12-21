shader_type spatial;
// Pokerchip: Grundfarbe pro Chip (Instanzfarbe), weiße Kantenstreifen, Ring und Mitte oben
uniform float radius = 0.0195;
varying vec3 lp;
varying vec3 ln;
varying vec3 base_col;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	base_col = COLOR.rgb;
}

void fragment() {
	float ang = atan(lp.z, lp.x);
	float seg = fract(ang / 6.2831853 * 6.0);
	vec3 white = vec3(0.93, 0.92, 0.88);
	vec3 c = base_col;
	if (abs(ln.y) < 0.5) {
		// Kante: sechs weiße Streifen
		float stripe = step(seg, 0.2);
		c = mix(c, white, stripe);
	} else {
		float r = length(lp.xz) / radius;
		// Außenring mit Streifen, innerer Ring, Mittelfeld
		float outer = step(0.72, r) * step(seg, 0.2);
		float ring = 1.0 - smoothstep(0.0, 0.03, abs(r - 0.62));
		float inner = step(r, 0.55);
		c = mix(c, white, outer);
		c = mix(c, white * 0.95, ring * 0.9);
		c = mix(c, mix(base_col, white, 0.35), inner * 0.5);
	}
	ALBEDO = c;
	ROUGHNESS = 0.42;
	SPECULAR = 0.45;
}
