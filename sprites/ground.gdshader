shader_type spatial;
render_mode diffuse_burley;
varying vec2 world_xz;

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
	ROUGHNESS = 1.0;
}
