shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Schein der Unterbodenbeleuchtung auf dem Boden. Das Netz schmiegt sich an den Boden (heights,
// siehe scripts/underglow.gd), das Licht läuft nach außen weich aus und endet vor dem Rand.
const int NX = 3;
const int NZ = 5;
uniform vec3 color : source_color = vec3(0.2, 0.6, 1.0);
uniform float energy = 1.0;
uniform vec2 size = vec2(3.6, 6.0);      // ganzes Netz (m)
uniform vec2 body = vec2(0.8, 2.0);      // halbe Breite und Länge, unter der die Leuchten sitzen
uniform float reach = 0.6;               // so weit reicht der Schein über das Fahrzeug hinaus
uniform float pads = 0.0;                // Schwebe-Bike: Abstand der Schweber von der Mitte
uniform float heights[15];               // Höhe des Bodens im Raster (Fahrzeug-Koordinaten)
uniform float rest = 0.0;                // Höhe des Bodens, wenn das Fahrzeug normal steht

varying vec2 pos;
varying float drop;                      // so weit ist der Boden weiter weg als im Stand (m)

void vertex() {
	vec2 g = clamp(UV, 0.0, 1.0) * vec2(float(NX - 1), float(NZ - 1));
	ivec2 i = ivec2(min(floor(g), vec2(float(NX - 2), float(NZ - 2))));
	vec2 f = g - vec2(i);
	int k = i.y * NX + i.x;
	float h = mix(mix(heights[k], heights[k + 1], f.x), mix(heights[k + NX], heights[k + NX + 1], f.x), f.y);
	pos = (UV - 0.5) * size;
	drop = max(rest - h, 0.0);
	vec3 v = (MODELVIEW_MATRIX * vec4(pos.x, h + 0.06, pos.y, 1.0)).xyz;
	// Ein Stück zur Kamera hin: steckt nie in Bordsteinen und kleinen Buckeln
	VERTEX = v * (1.0 - min(0.06 / max(length(v), 0.001), 0.2));
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float pool(vec2 p, float r) {
	return exp(-dot(p, p) / (r * r));
}

void fragment() {
	float l;
	// Je höher das Fahrzeug springt, desto weicher und schwächer wird der Schein
	float far = smoothstep(0.1, 0.9, drop);
	if (pads > 0.0) {
		// Ein länglicher, weicher Schein ohne Rand, keine einzelnen Scheiben
		vec2 p = vec2(pos.x, max(abs(pos.y) - pads * 0.5, 0.0));
		l = 0.6 * pool(p, reach * (1.0 + 0.3 * far));
	} else {
		// Leuchtstäbe rundum unter dem Rand: dort am hellsten, nach außen wird es schnell dunkler
		vec2 b = body * (1.0 - 0.75 * far);
		float r = min(0.45, min(b.x, b.y));
		vec2 q = abs(pos) - b + r;
		float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
		float o = max(d, 0.0) / (reach * (1.0 + 0.6 * far));
		float inner = mix(mix(0.55, 1.0, exp(min(d, 0.0) * 3.0)), 1.0, far);
		l = inner * exp(-1.6 * o * o - 0.7 * o * (1.0 - far));
	}
	l *= 1.0 - smoothstep(0.1, 1.6, drop);
	vec2 e = abs(pos) / (size * 0.5);
	l *= (1.0 - smoothstep(0.6, 1.0, e.x)) * (1.0 - smoothstep(0.75, 1.0, e.y));
	ALBEDO = color * l * energy;
	ALPHA = 1.0;
}
