shader_type spatial;
// Lakes, ponds and canals dug into the sculpted land. One flat plane at the water
// level over the whole land; the land drawn first hides it wherever the ground is
// higher, so only real water pixels are shaded. Same water as the river
// (sprites/water.gdshader): its teal body and sky sheen, plus what a still pond has.
// - Depth colour from the height map: clear over the sandy shallows, the river's teal
//   in the body, a deeper teal in the middle.
// - Soft foam that breathes along the shore, with a thin ripple line lapping in. Its
//   width is measured in metres from the waterline (depth / bed slope), so it is the
//   same on a steep bank and a gentle beach.
// - Gentle ripples bend the normal; a subtle sky gradient and drifting cloud are
//   "reflected" analytically (no screen or reflection texture reads).
// Cheap on the iPhone Mobile renderer and the same on gl_compatibility: five height
// texture reads, a few sines and two value noises per water pixel.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable, hint_default_black;
uniform vec2 terrain_origin = vec2(-16.5, -16.5);
uniform float terrain_res = 4.0;
uniform int terrain_side = 129;
uniform float terrain_base = -0.06;
uniform float water_level = -0.3;
uniform bool displaced = true;
uniform vec3 deep_color : source_color = vec3(0.19, 0.48, 0.53);
uniform vec3 shallow_color : source_color = vec3(0.46, 0.75, 0.70);
uniform vec3 sky_color : source_color = vec3(0.96, 0.87, 0.72);
// The river's deep_color: the body of the lake reads as the same water.
uniform vec3 body_color : source_color = vec3(0.24, 0.55, 0.57);
uniform vec3 zenith_color : source_color = vec3(0.70, 0.86, 0.93);
uniform vec3 foam_color : source_color = vec3(0.93, 0.95, 0.90);
// 0 when the player asks for reduced motion (set with the river's flow).
uniform float flow = 1.0;
// Rain on the water (CityDaylight, 0..1): duller water and rings where drops land.
uniform float rain = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ground(vec2 p) {
	vec2 uv = ((p - terrain_origin) * terrain_res + 0.5) / float(terrain_side);
	return texture(height_map, uv).r;
}

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = world_pos.xz;
	float depth = water_level - ground(p);
	// Metres to the waterline: depth over the slope of the bed (one texel each way).
	// Measured, with its pixel footprint, before any pixel can be discarded.
	float e = 1.0 / terrain_res;
	vec2 bed = vec2(ground(p + vec2(e, 0.0)) - ground(p - vec2(e, 0.0)), ground(p + vec2(0.0, e)) - ground(p - vec2(0.0, e))) / (2.0 * e);
	float to_shore = max(depth, 0.0) / max(length(bed), 0.12);
	float aa = max(fwidth(to_shore), 0.004);
	if (depth <= -0.02) {
		discard;
	}
	float t = TIME * flow;

	// Gentle ripples: three slow sines, analytic slope -> world normal.
	vec2 d1 = vec2(0.82, 0.57);
	vec2 d2 = vec2(-0.45, 0.89);
	vec2 d3 = vec2(0.31, -0.95);
	float k1 = dot(p, d1) * 3.1 + t * 1.10;
	float k2 = dot(p, d2) * 4.3 - t * 1.45;
	float k3 = dot(p, d3) * 6.7 + t * 1.90 + sin(dot(p, d1) * 1.3 + t * 0.4);
	vec2 slope = d1 * cos(k1) * 3.1 * 0.010 + d2 * cos(k2) * 4.3 * 0.007 + d3 * cos(k3) * 6.7 * 0.004;
	// Calm right at the shore so the foam line stays clean.
	slope *= smoothstep(0.0, 0.25, to_shore);
	vec3 n_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 v_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);

	// Depth colour: clear sandy shallows, the river's teal body, deeper in the middle.
	vec3 color = mix(shallow_color, body_color, smoothstep(0.04, 0.42, depth));
	color = mix(color, deep_color, smoothstep(0.45, 1.1, depth));

	// Sky: a warm-horizon-to-blue gradient and soft drifting clouds, seen at a glance.
	vec3 r = reflect(-v_world, n_world);
	vec3 sky = mix(sky_color, zenith_color, smoothstep(0.15, 0.85, r.y));
	vec2 cloud_uv = r.xz / max(r.y, 0.3) * 0.45 + p * 0.03 + vec2(t * 0.015, t * 0.009);
	sky = mix(sky, vec3(1.0, 0.99, 0.96), smoothstep(0.35, 0.95, noise(cloud_uv)) * 0.22);
	float fresnel = pow(1.0 - clamp(dot(n_world, v_world), 0.0, 1.0), 3.0);
	color = mix(color, sky, clamp(0.08 + fresnel * 0.55, 0.0, 0.7) * smoothstep(0.0, 0.2, depth));

	// Sun sparkle on the crests, like the river's glint (none in the shallows).
	// Small and scattered: three crests must line up.
	float crest = (sin(k1) * 0.5 + 0.5) * (sin(k2) * 0.5 + 0.5) * (sin(k3) * 0.5 + 0.5);
	color += vec3(0.55, 0.5, 0.4) * smoothstep(0.8, 0.97, crest) * 0.22 * smoothstep(0.08, 0.35, depth);

	// Shore foam: a soft breathing band at the waterline...
	float breathe = 0.07 + 0.025 * sin(t * 1.6 + p.x * 2.3 + p.y * 1.7);
	float band = 1.0 - smoothstep(breathe * 0.35, breathe + aa, to_shore);
	// ...and a thin ripple line lapping in from about 35 cm out, fading as it arrives.
	float lap = fract(t * 0.16 + noise(p * 0.7) * 0.6);
	float line = 1.0 - smoothstep(0.0, 0.018 + aa, abs(to_shore - 0.06 - (1.0 - lap) * 0.3));
	float foam = max(band * 0.85, line * 0.4 * smoothstep(0.0, 0.25, lap) * (1.0 - lap));
	foam *= 0.72 + 0.28 * noise(p * 7.0 + vec2(t * 0.25, -t * 0.18));
	color = mix(color, foam_color, foam);

	if (rain > 0.001) {
		vec2 cell = floor(p * 2.0);
		vec2 local = fract(p * 2.0) - 0.5;
		float age = fract(t * 0.8 + hash(cell));
		vec2 centre = vec2(hash(cell + 3.7), hash(cell + 8.1)) * 0.5 - 0.25;
		float ring = (1.0 - smoothstep(0.0, 0.04, abs(length(local - centre) - age * 0.3))) * (1.0 - age);
		color = mix(color, color * 0.82 + vec3(0.04, 0.05, 0.06), rain * 0.6);
		color += vec3(0.5, 0.55, 0.6) * ring * rain * 0.3 * smoothstep(0.02, 0.12, depth);
	}
	ALBEDO = color;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	// Clear over the shallows (the wet sand shows through), opaque like the river in the body.
	ALPHA = clamp(mix(0.5, 0.93, smoothstep(0.02, 0.4, depth)) + foam * 0.4, 0.0, 0.95);
	ROUGHNESS = 0.14;
	SPECULAR = 0.6;
}
