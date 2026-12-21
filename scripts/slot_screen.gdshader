shader_type spatial;
render_mode unshaded;
// Bildschirm eines Spielautomaten: drei Walzen mit Symbolen oder fünf Video-Poker-Karten
uniform float seed = 0.0;
uniform bool poker = false;

float h(float n) { return fract(sin(n * 91.3458 + seed * 17.0) * 47453.5453); }

void fragment() {
	vec2 uv = UV;
	vec3 c = vec3(0.02, 0.03, 0.08);
	if (poker) {
		float col = floor(uv.x * 5.0);
		vec2 lc = vec2(fract(uv.x * 5.0), uv.y);
		float card = step(0.08, lc.x) * step(lc.x, 0.92) * step(0.25, lc.y) * step(lc.y, 0.8);
		float red = step(0.5, h(col + floor(TIME * 0.1)));
		vec3 sym = mix(vec3(0.05), vec3(0.85, 0.1, 0.12), red);
		float pip = 1.0 - step(0.12, length((lc - vec2(0.5, 0.52)) * vec2(1.0, 1.5)));
		c = mix(c, mix(vec3(0.97), sym, pip), card);
		c = mix(c, vec3(0.1, 0.25, 0.7), step(uv.y, 0.15));
	} else {
		float col = floor(uv.x * 3.0);
		vec2 lc = vec2(fract(uv.x * 3.0), uv.y);
		float reel = step(0.06, lc.x) * step(lc.x, 0.94) * step(0.1, lc.y) * step(lc.y, 0.9);
		float spin = uv.y * 3.0 + TIME * (0.25 + col * 0.07) + h(col) * 5.0;
		float sym_i = floor(h(floor(spin) + col * 7.0) * 4.0);
		vec2 sp = vec2(lc.x, fract(spin)) - 0.5;
		vec3 symc = sym_i < 1.0 ? vec3(0.9, 0.1, 0.1) : sym_i < 2.0 ? vec3(1.0, 0.75, 0.1) : sym_i < 3.0 ? vec3(0.2, 0.8, 0.3) : vec3(0.3, 0.5, 1.0);
		float sym = 1.0 - step(0.2, length(sp * vec2(1.0, 1.3)));
		vec3 reel_c = mix(vec3(0.96, 0.95, 0.9), symc, sym);
		c = mix(c, reel_c, reel);
		c = mix(c, vec3(1.0, 0.2, 0.2), (1.0 - step(0.01, abs(uv.y - 0.5))) * 0.8);
	}
	ALBEDO = c;
	EMISSION = c * 1.4;
}
