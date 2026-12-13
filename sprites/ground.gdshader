shader_type spatial;
render_mode diffuse_burley;
varying vec2 world_xz;
uniform float owned_half = 16.0;
uniform float preview_half = 16.0;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 cell = world_xz + 0.5;
	vec2 edge = abs(fract(cell) - 0.5);
	vec2 width = max(fwidth(cell), vec2(0.001));
	float line = max(smoothstep(0.5 - width.x * 1.2, 0.5, edge.x), smoothstep(0.5 - width.y * 1.2, 0.5, edge.y));
	float checker = mod(floor(cell.x) + floor(cell.y), 2.0);
	ALBEDO = mix(vec3(0.30, 0.49, 0.35), vec3(0.32, 0.52, 0.37), checker);
	ALBEDO = mix(ALBEDO, vec3(0.39, 0.59, 0.43), line * 0.6);
	float distance_to_center = max(abs(cell.x), abs(cell.y));
	float owned = 1.0 - step(owned_half, distance_to_center);
	float preview = 1.0 - step(preview_half, distance_to_center);
	vec3 locked = mix(vec3(0.20, 0.24, 0.24), vec3(0.29, 0.32, 0.31), line * 0.3);
	ALBEDO = mix(locked, ALBEDO, owned);
	ALBEDO = mix(ALBEDO, vec3(0.65, 0.49, 0.20), (1.0 - owned) * preview);
	float border_width = max(fwidth(distance_to_center) * 1.5, 0.025);
	float border = 1.0 - smoothstep(border_width, border_width * 2.0, abs(distance_to_center - preview_half));
	ALBEDO = mix(ALBEDO, vec3(0.88, 0.76, 0.43), border);
	ROUGHNESS = 1.0;
}
