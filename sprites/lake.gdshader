shader_type spatial;
// Lakes, ponds and canals dug into the sculpted land. One flat plane at the water
// level over the whole land; the land drawn first hides it wherever the ground is
// higher, so only real water pixels are shaded. Depth comes from the height map:
// clear and sandy at the shore with a foam line, deep teal in the middle.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable, hint_default_black;
uniform vec2 terrain_origin = vec2(-16.5, -16.5);
uniform float terrain_res = 4.0;
uniform int terrain_side = 129;
uniform float terrain_base = -0.06;
uniform float water_level = -0.3;
uniform bool displaced = true;
uniform vec3 deep_color : source_color = vec3(0.17, 0.46, 0.52);
uniform vec3 shallow_color : source_color = vec3(0.42, 0.74, 0.70);
uniform vec3 sky_color : source_color = vec3(0.96, 0.88, 0.74);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ground(vec2 p) {
	vec2 uv = ((p - terrain_origin) * terrain_res + 0.5) / float(terrain_side);
	return texture(height_map, uv).r;
}

void fragment() {
	vec2 p = world_pos.xz;
	float depth = water_level - ground(p);
	if (depth <= -0.02) {
		discard;
	}
	float t = TIME;
	float wave = sin(p.x * 2.1 + t * 1.1 + sin(p.y * 1.3 + t * 0.6)) * sin(p.y * 1.7 - t * 0.9);
	float wave2 = sin((p.x + p.y) * 3.3 - t * 1.7);
	vec3 color = mix(shallow_color, deep_color, smoothstep(0.04, 0.7, depth));
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	color = mix(color, sky_color, fresnel * 0.5);
	float glint = smoothstep(0.75, 0.98, wave * 0.5 + 0.5) * smoothstep(0.2, 0.9, wave2 * 0.5 + 0.5);
	color += vec3(0.5, 0.48, 0.4) * glint * 0.3 * smoothstep(0.05, 0.3, depth);
	// Foam that breathes along the shore.
	float shore = 1.0 - smoothstep(0.0, 0.06 + 0.03 * sin(t * 1.6 + p.x * 3.0 + p.y * 2.0), depth);
	color = mix(color, vec3(0.93, 0.95, 0.90), shore * 0.75);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(wave * 0.06, 0.0, wave2 * 0.06), 0.0)).xyz);
	ALBEDO = color;
	ALPHA = clamp(0.55 + depth * 1.4 + shore * 0.3, 0.0, 0.94);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
