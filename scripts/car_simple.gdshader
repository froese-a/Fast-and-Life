shader_type spatial;
// Auto in der Ferne: Farbe aus den Vertexfarben, Alpha 0 = Lack in der Farbe des Autos
uniform vec4 paint : source_color = vec4(0.8, 0.8, 0.8, 1.0);

void fragment() {
	ALBEDO = mix(paint.rgb, COLOR.rgb, step(0.5, COLOR.a));
	METALLIC = 0.2;
	ROUGHNESS = 0.4;
}
