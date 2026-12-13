shader_type spatial;
render_mode cull_disabled;

uniform bool falling = false;

void fragment() {
	vec2 p = UV;
	float t = TIME;
	if (falling) {
		float stream = sin(p.x * 153.0 + sin(p.y * 22.0 + t * 3.0) * 1.7);
		float shimmer = sin(p.y * 31.0 + t * 13.0 + p.x * 4.0) * 0.5 + 0.5;
		ALBEDO = mix(vec3(0.10, 0.27, 0.28), vec3(0.67, 0.83, 0.80), smoothstep(0.0, 0.98, stream) * shimmer);
		ROUGHNESS = 0.48;
	} else {
		float w1 = sin(dot(p, vec2(45.0, 23.0)) + t * 1.8);
		float w2 = sin(dot(p, vec2(-37.0, 61.0)) - t * 2.1);
		float ring = sin(length((p - vec2(0.5, 0.84)) * vec2(1.2, 1.0)) * 94.0 - t * 6.0);
		float crest = smoothstep(1.38, 2.25, w1 * 0.67 + w2 * 0.57 + ring * 1.04);
		ALBEDO = mix(vec3(0.05, 0.19, 0.17), vec3(0.34, 0.56, 0.49), crest);
		NORMAL_MAP = vec3(0.5 + w1 * 0.14, 0.5 + w2 * 0.14, 1.0);
		ROUGHNESS = 0.22;
	}
	SPECULAR = 0.64;
}
