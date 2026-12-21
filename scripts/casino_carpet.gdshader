shader_type spatial;
// Kasino-Teppich: dunkelroter Grund, goldene Rauten und Ornamente, feiner Flor
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 0.9;
	vec2 g = fract(p) - 0.5;
	vec2 cell = floor(p);
	float diamond = abs(g.x) + abs(g.y);
	float ring = 1.0 - smoothstep(0.02, 0.05, abs(diamond - 0.36));
	float dot_ = 1.0 - smoothstep(0.05, 0.08, length(g));
	vec2 g2 = fract(p * 0.5 + 0.25) - 0.5;
	float flower = 1.0 - smoothstep(0.03, 0.06, abs(length(g2) - 0.18 - 0.04 * sin(atan(g2.y, g2.x) * 6.0)));
	vec3 base = vec3(0.32, 0.03, 0.05);
	vec3 gold = vec3(0.7, 0.48, 0.14);
	vec3 blue = vec3(0.04, 0.07, 0.2);
	vec3 c = base;
	c = mix(c, blue, step(diamond, 0.3) * 0.7);
	c = mix(c, gold, ring * 0.9);
	c = mix(c, gold, dot_);
	c = mix(c, gold * 0.8, flower * 0.6);
	float pile = texture(noise_tex, wpos.xz * 3.0).r;
	c *= mix(0.8, 1.1, pile);
	ALBEDO = c;
	ROUGHNESS = 0.98;
	SPECULAR = 0.1;
}
