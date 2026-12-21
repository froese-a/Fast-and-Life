shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Wasser: durchsichtig, bewegte Wellen, mehr Spiegelung bei flachem Blick.
uniform sampler2D noise_nrm : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.07, 0.30, 0.42);
uniform vec3 sky_color : source_color = vec3(0.55, 0.7, 0.85);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz;
	vec2 n1 = texture(noise_nrm, uv * 0.021 + TIME * vec2(0.020, 0.011)).rg * 2.0 - 1.0;
	vec2 n2 = texture(noise_nrm, uv * 0.067 - TIME * vec2(0.017, 0.031)).rg * 2.0 - 1.0;
	vec2 n = n1 * 0.6 + n2 * 0.4;
	vec3 wn = normalize(vec3(n.x * 0.5, 4.0, n.y * 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_color, sky_color, fres * 0.7);
	ALPHA = clamp(0.78 + fres * 0.2, 0.0, 1.0);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.9;
}
