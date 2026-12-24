shader_type spatial;
// Autohaus Sunset Motors: alles Feste in einem Netz (ein Zeichenaufruf).
// Vertexfarbe = Farbe, Alpha = wie stark es selbst leuchtet, UV = Rauheit und Metall.
uniform float lift = 0.0;     // Grundhelligkeit für Autos im Scheinwerferlicht der Ausstellung

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * (1.0 - COLOR.a * 0.85);
	EMISSION = c * (COLOR.a * 1.25 + lift);
	ROUGHNESS = UV.x;
	METALLIC = UV.y;
}
