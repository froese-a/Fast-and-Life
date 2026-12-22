shader_type canvas_item;
// Fester Teil der Minikarte (Wasser, Gebäude, Straßen, Rennstrecke): ein einziges Mesh in
// Weltkoordinaten (x, z). Drehen, Verschieben und der runde Rand passieren hier auf der
// Grafikkarte statt jedes Bild Linie für Linie im Skript.
uniform vec2 player = vec2(0.0);      // Position des Spielers (x, z)
uniform vec2 right = vec2(1.0, 0.0);  // Richtung, die auf der Karte nach rechts zeigt
uniform vec2 ahead = vec2(0.0, 1.0);  // Blickrichtung, zeigt auf der Karte nach oben
uniform float px_per_m = 0.4;
uniform vec2 center = vec2(100.0);
uniform float radius = 100.0;

varying vec2 rel;

void vertex() {
	vec2 d = VERTEX - player;
	rel = vec2(dot(d, right), -dot(d, ahead)) * px_per_m;
	// UV = halbe Linienbreite in Pixeln quer zur Linie (0 bei Flächen)
	rel += vec2(dot(UV, right), -dot(UV, ahead));
	VERTEX = center + rel;
}

void fragment() {
	if (dot(rel, rel) > radius * radius) {
		discard;
	}
}
