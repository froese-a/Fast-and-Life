shader_type spatial;
render_mode cull_disabled;
// Spielkarte: Bild aus dem Karten-Atlas (13 x 5 Felder), Rückseite aus dem Feld back_cell
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec2 cell = vec2(0.0);
uniform vec2 back_cell = vec2(0.0, 4.0);

void fragment() {
	vec2 uv = UV;
	vec2 cl = cell;
	if (!FRONT_FACING) {
		cl = back_cell;
		uv.x = 1.0 - uv.x;
	}
	// kleiner Rand, damit die Nachbarkarte im Atlas nicht durchscheint
	vec2 inner = (cl * vec2(128.0, 180.0) + vec2(2.0) + uv * vec2(124.0, 176.0)) / vec2(1664.0, 900.0);
	vec3 c = texture(atlas, inner).rgb;
	// abgerundete Ecken: außerhalb dunkel transparent wirkt wie Schatten auf dem Filz
	vec2 q = abs(uv - 0.5) - vec2(0.5) + vec2(0.06, 0.045);
	float corner = length(max(q, 0.0));
	if (corner > 0.05) discard;
	ALBEDO = c;
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
}
