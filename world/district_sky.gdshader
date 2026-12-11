shader_type sky;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise21(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	vec3 sun_direction = normalize(vec3(0.46, 0.13, -1.0));
	float sun_dot = max(0.0, dot(ray, sun_direction));
	float horizon = pow(1.0 - clamp(abs(ray.y), 0.0, 1.0), 4.0);
	float altitude = smoothstep(-0.08, 0.63, ray.y);
	vec3 indigo = vec3(0.095, 0.180, 0.270);
	vec3 dusk = vec3(0.45, 0.50, 0.54);
	vec3 light = mix(dusk, indigo, altitude);
	light += vec3(0.46, 0.21, 0.09) * pow(sun_dot, 7.0) * horizon;
	light += vec3(1.0, 0.64, 0.35) * pow(sun_dot, 95.0) * 0.30;
	light += vec3(1.0, 0.67, 0.32) * smoothstep(0.99963, 0.99989, sun_dot) * 6.0;
	if (ray.y > 0.03) {
		vec2 p = ray.xz / (ray.y + 0.22) * vec2(1.65, 3.1);
		p += vec2(TIME * 0.006, TIME * 0.002);
		float n = noise21(p) * 0.60 + noise21(p * 2.17) * 0.26 + noise21(p * 4.23) * 0.14;
		float clouds = smoothstep(0.50, 0.73, n) * smoothstep(0.04, 0.22, ray.y);
		vec3 cloud = mix(vec3(0.20, 0.26, 0.34), vec3(0.79, 0.48, 0.34), pow(sun_dot, 6.0));
		light = mix(light, cloud, clouds * 0.64);
	}
	COLOR = light;
}

