shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 uv = UV;
	float left = (1.0 - smoothstep(0.00, 0.68, uv.x)) * 0.87;
	float base = smoothstep(0.68, 1.0, uv.y) * 0.64;
	float upper = (1.0 - smoothstep(0.0, 0.18, uv.y)) * 0.39;
	float rim = max(0.0, length((uv - 0.5) * vec2(0.84, 1.0)) - 0.36) * 0.72;
	COLOR = vec4(vec3(0.026, 0.041, 0.049), 1.0 - (1.0 - left) * (1.0 - base) * (1.0 - upper) * (1.0 - rim));
}

