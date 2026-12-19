shader_type spatial;
// Rain streaks around the camera's focus: one MultiMesh of thin quads, each falling
// on its own phase (instance colour r), speed (g) and length (b). Faces the camera
// sideways, fades near the top and bottom of the box and close to the lens. One draw
// call; the same on Mobile and Compatibility. `fall` 0 freezes it.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float amount = 0.0;
uniform float fall = 1.0;
uniform float height = 16.0;
uniform vec3 tint : source_color = vec3(0.82, 0.87, 0.94);

varying float fade;

void vertex() {
	vec3 seed = COLOR.rgb;
	float size = length(MODEL_MATRIX[0].xyz);
	float speed = 10.0 + 5.0 * seed.g;
	float y = height - mod(seed.r * height + TIME * speed * fall, height);
	vec3 base = (MODEL_MATRIX * vec4(0.0, y, 0.0, 1.0)).xyz;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 slant = normalize(vec3(0.1, 1.0, 0.04));
	float len = (0.45 + 0.35 * seed.b) * size;
	vec3 world = base + right * (VERTEX.x * 0.02 * size) + slant * (VERTEX.y * len);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
	float near = distance(world, CAMERA_POSITION_WORLD);
	fade = smoothstep(0.0, 1.5, y) * (1.0 - smoothstep(height - 2.5, height, y)) * smoothstep(5.0 * size, 11.0 * size, near);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = tint;
	ALPHA = clamp(amount * fade * across * 0.42, 0.0, 1.0);
}
