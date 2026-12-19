shader_type spatial;
// Land and countryside ground. One shader for two meshes:
// - the city terrain (edit_overlay = false), always visible, owned by CityScenery;
// - the Ground plane (edit_overlay = true), shown only while editing: same colours
//   plus the cell grid, the locked-land dimming and the expansion preview ring.
render_mode diffuse_lambert, specular_disabled;

uniform float owned_half = 16.0;
uniform float preview_half = 16.0;
uniform bool edit_overlay = true;
// R: dirt track, B: rice paddies, A: village yard. Painted once by CityScenery.
uniform sampler2D world_mask : filter_linear, repeat_disable, hint_default_black;
uniform float mask_extent = 96.0;
// Must match CityScenery.river_x().
uniform float river_center = 25.0;
// Sculpted land (CityTerrain): one texel per vertex of its grid mesh, heights in metres.
uniform bool displaced = false;
uniform sampler2D height_map : filter_linear, repeat_disable, hint_default_black;
uniform vec2 terrain_origin = vec2(-16.5, -16.5);
uniform float terrain_res = 4.0;
uniform int terrain_side = 129;
uniform float terrain_base = -0.06;
uniform float water_level = -0.3;
// Sculpt brush ring (xz centre, radius; radius <= 0 hides it).
uniform vec3 brush = vec3(0.0, 0.0, 0.0);
uniform vec3 brush_color : source_color = vec3(1.0, 0.95, 0.75);

varying vec3 world_pos;
varying float land_height;
varying vec3 land_normal;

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

vec3 lin(vec3 c) {
	return c * c * (c * 0.2 + 0.8);
}

float river_x(float z) {
	return river_center + 3.5 * sin(z * 0.045 + 0.6) + 1.4 * sin(z * 0.13 + 1.7);
}

float texel_height(ivec2 at) {
	return texelFetch(height_map, clamp(at, ivec2(0), ivec2(terrain_side - 1)), 0).r;
}

void vertex() {
	land_height = 0.0;
	land_normal = vec3(0.0, 1.0, 0.0);
	if (displaced) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		ivec2 at = ivec2(round((world.xz - terrain_origin) * terrain_res));
		float h = texel_height(at);
		float e = 2.0 / terrain_res;
		float dx = texel_height(at + ivec2(1, 0)) - texel_height(at - ivec2(1, 0));
		float dz = texel_height(at + ivec2(0, 1)) - texel_height(at - ivec2(0, 1));
		land_normal = normalize(vec3(-dx, e, -dz));
		land_height = h;
		VERTEX.y += h + terrain_base;
		NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(land_normal, 0.0)).xyz);
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 paddy(vec2 p, float broad, float turned) {
	p = mix(p, vec2(p.y, -p.x), turned);
	float row_height = 2.9 + hash(vec2(floor(p.y / 12.0), 5.0)) * 1.4;
	float row = floor(p.y / row_height);
	float row_width = 2.8 + hash(vec2(row, 7.0)) * 3.6;
	float shifted = p.x + hash(vec2(row, 3.0)) * 9.0;
	float column = floor(shifted / row_width);
	vec2 local = vec2(fract(shifted / row_width) * row_width, fract(p.y / row_height) * row_height);
	float state = hash(vec2(column, row));
	vec3 young = lin(vec3(0.60, 0.77, 0.30));
	vec3 lush = lin(vec3(0.33, 0.55, 0.25));
	vec3 jade = lin(vec3(0.40, 0.63, 0.43));
	vec3 ripe = lin(vec3(0.85, 0.71, 0.33));
	vec3 flooded = lin(vec3(0.50, 0.70, 0.70));
	vec3 color = state < 0.3 ? young : (state < 0.6 ? lush : (state < 0.75 ? jade : (state < 0.92 ? ripe : flooded)));
	color *= 0.92 + 0.12 * hash(vec2(row, column) + 2.0);
	// Planted rows along each field and a soft gradient across it.
	float rows = sin(local.y * 14.0) * 0.5 + 0.5;
	color *= 0.93 + 0.1 * rows * step(state, 0.92);
	color *= 0.9 + 0.14 * broad + 0.06 * (local.x / row_width);
	float edge = min(min(local.x, row_width - local.x), min(local.y, row_height - local.y));
	float bund = 1.0 - smoothstep(0.08, 0.17, edge);
	return mix(color, lin(vec3(0.66, 0.62, 0.42)), bund);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 cell = p + 0.5;
	float ring = max(abs(cell.x), abs(cell.y));
	// Derivatives and the mask sample stay outside the branches below.
	float pixel = max(fwidth(ring), 0.002);
	vec2 width = max(fwidth(cell), vec2(0.001));
	vec4 mask = texture(world_mask, p / (mask_extent * 2.0) + 0.5);
	float broad = noise(p * 0.09);
	float fine = noise(p * 1.7);
	vec3 color = vec3(0.0);
	float owned = 1.0 - smoothstep(owned_half - pixel, owned_half + pixel, ring);
	float owned_edge = 1.0 - smoothstep(pixel, pixel * 3.0 + 0.04, abs(ring - owned_half));

	// Countryside beyond the land. Branches are spatially coherent, so mobile GPUs
	// only pay for the features on screen.
	if (ring > 15.5) {
		color = mix(lin(vec3(0.49, 0.65, 0.33)), lin(vec3(0.40, 0.57, 0.29)), broad);
		color *= 0.95 + 0.1 * fine;
		if (mask.b > 0.01) {
			color = mix(color, paddy(p, broad, step(0.5, mask.g)), smoothstep(0.35, 0.65, mask.b));
		}
		if (mask.a > 0.01) {
			vec3 yard = mix(lin(vec3(0.80, 0.70, 0.52)), lin(vec3(0.70, 0.62, 0.46)), fine);
			color = mix(color, yard, smoothstep(0.3, 0.7, mask.a) * 0.85);
		}
		// Hills: darker greens and contour rows of tea on some slopes.
		float height = world_pos.y;
		if (height > 0.4) {
			vec3 slope = mix(lin(vec3(0.33, 0.51, 0.26)), lin(vec3(0.30, 0.47, 0.34)), smoothstep(4.0, 14.0, height));
			float tea = step(0.55, noise(p * 0.03 + 4.0)) * (sin(height * 5.5 + broad * 4.0) * 0.5 + 0.5);
			slope = mix(slope, lin(vec3(0.53, 0.70, 0.30)), tea * 0.55);
			color = mix(color, slope * (0.94 + 0.1 * fine), smoothstep(0.4, 4.0, height));
		}
		float to_river = abs(p.x - river_x(p.y));
		if (to_river < 4.6) {
			color = mix(color, lin(vec3(0.66, 0.70, 0.40)), 1.0 - smoothstep(3.6, 4.6, to_river));
			color = mix(color, lin(vec3(0.76, 0.66, 0.47)) * (0.92 + 0.1 * fine), 1.0 - smoothstep(2.8, 3.4, to_river));
		}
	}
	// The buildable land: owned lawn and natural meadow still waiting to be bought.
	if (ring < 16.5) {
		vec3 inside = vec3(0.0);
		if (ring < owned_half + 0.5) {
			inside = mix(lin(vec3(0.40, 0.61, 0.31)), lin(vec3(0.34, 0.54, 0.27)), broad);
			float clover = smoothstep(0.45, 0.8, noise(p * 0.45 + 11.0));
			inside = mix(inside, lin(vec3(0.31, 0.50, 0.25)), clover * 0.4);
			inside *= 0.96 + 0.07 * fine;
		}
		if (ring > owned_half - 0.5) {
			vec3 wild = mix(lin(vec3(0.68, 0.73, 0.45)), lin(vec3(0.60, 0.67, 0.40)), broad);
			wild *= 0.9 + 0.16 * noise(p * 0.9 + 7.0);
			vec2 speck_cell = floor(p * 2.5);
			float speck = step(0.93, hash(speck_cell)) * (1.0 - smoothstep(0.08, 0.16, length(fract(p * 2.5) - 0.5)));
			vec3 flower = hash(speck_cell + 3.1) < 0.5 ? lin(vec3(0.98, 0.95, 0.80)) : lin(vec3(0.97, 0.76, 0.42));
			wild = mix(wild, flower, speck * 0.8);
			inside = ring < owned_half - 0.5 ? inside : (ring > owned_half + 0.5 ? wild : mix(wild, inside, owned));
		}
		if (displaced) {
			// Sculpted land: hills darken, steep banks show earth, lake beds turn to sand.
			float slope = 1.0 - clamp(land_normal.y, 0.0, 1.0);
			float hill = smoothstep(0.6, 4.5, land_height);
			inside = mix(inside, inside * vec3(0.82, 0.92, 0.86), hill * 0.6);
			float strata = sin(land_height * 7.0 + broad * 6.0 + fine * 1.5) * 0.5 + 0.5;
			vec3 earth = mix(lin(vec3(0.67, 0.52, 0.36)), lin(vec3(0.61, 0.47, 0.32)), strata) * (0.93 + 0.1 * fine);
			// Grass holds on gentle slopes; only real banks show earth, ragged at the edge.
			float cliff = smoothstep(0.5, 0.68, slope + (fine - 0.5) * 0.12);
			vec3 rock = mix(earth, lin(vec3(0.60, 0.58, 0.52)) * (0.9 + 0.15 * fine), smoothstep(0.62, 0.8, slope) * hill);
			inside = mix(inside, rock, cliff);
			float wet = 1.0 - smoothstep(water_level + 0.02, water_level + 0.16, land_height);
			vec3 sand = mix(lin(vec3(0.83, 0.74, 0.55)), lin(vec3(0.72, 0.63, 0.45)), fine);
			inside = mix(inside, sand, wet);
			float bed = smoothstep(water_level, water_level - 0.6, land_height);
			inside = mix(inside, lin(vec3(0.42, 0.44, 0.33)), bed * 0.7);
		}
		// Soft mown edge between owned lawn and meadow.
		inside = mix(inside, lin(vec3(0.82, 0.80, 0.58)), owned_edge * 0.5 * step(owned_half, 15.9));
		float land = 1.0 - smoothstep(16.0 - pixel, 16.0 + pixel, ring);
		color = mix(color, inside, land);
	}
	// A faint worn line marks where the buildable land ends.
	float land_edge = 1.0 - smoothstep(pixel, pixel * 2.0 + 0.1, abs(ring - 16.0));
	color = mix(color, lin(vec3(0.50, 0.60, 0.32)), land_edge * 0.5);

	// Dirt track from the village into the entrance road.
	if (mask.r > 0.01) {
		vec3 dirt = mix(lin(vec3(0.79, 0.64, 0.42)), lin(vec3(0.70, 0.55, 0.35)), fine);
		dirt = mix(dirt, lin(vec3(0.62, 0.50, 0.34)), (1.0 - smoothstep(0.5, 0.85, mask.r)) * 0.5);
		color = mix(color, dirt, smoothstep(0.3, 0.62, mask.r));
	}

	if (edit_overlay) {
		vec2 edge = abs(fract(cell) - 0.5);
		float line = max(smoothstep(0.5 - width.x * 1.3, 0.5, edge.x), smoothstep(0.5 - width.y * 1.3, 0.5, edge.y));
		color *= 1.0 - line * (0.07 + 0.07 * owned);
		float preview = 1.0 - smoothstep(preview_half - pixel, preview_half + pixel, ring);
		float ring_area = (1.0 - owned) * preview;
		color *= 1.0 - (1.0 - owned) * (1.0 - ring_area) * 0.12;
		float stripes = step(0.5, fract((p.x + p.y) * 0.35));
		color = mix(color, lin(vec3(0.98, 0.80, 0.42)), ring_area * (0.42 + 0.08 * stripes));
		float border = 1.0 - smoothstep(pixel * 1.5, pixel * 3.0 + 0.03, abs(ring - preview_half));
		color = mix(color, lin(vec3(1.0, 0.93, 0.70)), border * step(owned_half + 0.5, preview_half));
		color = mix(color, lin(vec3(0.96, 0.97, 0.86)), owned_edge * 0.6);
	}
	if (brush.z > 0.0) {
		float d = length(p - brush.xy);
		float rim = 1.0 - smoothstep(0.0, max(fwidth(d) * 1.5, 0.03) + 0.05, abs(d - brush.z));
		float fill = (1.0 - smoothstep(brush.z * 0.2, brush.z, d)) * 0.16;
		color = mix(color, lin(brush_color), clamp(rim * 0.85 + fill, 0.0, 1.0));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
