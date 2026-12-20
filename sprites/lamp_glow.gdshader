shader_type spatial;
// Street-lamp glow, one MultiMesh for every lamp. `mode` 0: a soft halo billboard at
// the lamp head; 1: a warm pool of light lying on the road. Additive and unshaded, so
// no real lights are needed; brightens with the shared `city_night` global.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float city_night;
uniform int mode = 0;
uniform vec3 warm : source_color = vec3(1.0, 0.78, 0.46);
uniform float strength = 1.0;

void vertex() {
	if (mode == 0) {
		// Billboard around the instance origin, keeping the instance scale.
		float size = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	}
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float glow = mode == 0 ? pow(clamp(1.0 - d, 0.0, 1.0), 2.2) * 1.6 + (1.0 - smoothstep(0.0, 0.18, d)) * 1.4 : pow(clamp(1.0 - d, 0.0, 1.0), 1.6) * 0.5;
	ALBEDO = warm * glow * city_night * strength;
}
