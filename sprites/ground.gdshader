shader_type spatial;
// Land and countryside ground. One shader for two meshes:
// - the city terrain (edit_overlay = false), always visible, owned by CityScenery;
// - the Ground plane (edit_overlay = true), shown only while editing: same colours
//   plus the cell grid, the locked-land dimming and the expansion preview ring.
render_mode diffuse_lambert, specular_disabled;

uniform float owned_half = 16.0;
uniform float preview_half = 16.0;
uniform bool edit_overlay = true;
// R: tarmac road, G: field variant (or, on a road, the signed offset from its centre
// line, 0.5 = centre, +-1 m over 0..1), B: crop fields, A: gravel lanes, farmyards and
// town footpaths. Painted once by CityScenery; on the land only the unowned meadow
// shows the roads that arrive at it.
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
// Rain soaks the ground: darker, with a faint sky sheen (CityDaylight sets it, 0..1).
uniform float wetness = 0.0;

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

// Patchwork farmland: rectangular fields of pasture, wheat, canola, fresh ploughing
// and mown hay, each edged by a dark hedgerow. `turned` rotates the layout 90 degrees
// so neighbouring areas differ.
vec3 fields(vec2 p, float broad, float turned) {
	p = mix(p, vec2(p.y, -p.x), turned);
	float row_height = 6.5 + hash(vec2(floor(p.y / 30.0), 5.0)) * 4.0;
	float row = floor(p.y / row_height);
	float row_width = 7.0 + hash(vec2(row, 7.0)) * 8.0;
	float shifted = p.x + hash(vec2(row, 3.0)) * 13.0;
	float column = floor(shifted / row_width);
	vec2 local = vec2(fract(shifted / row_width) * row_width, fract(p.y / row_height) * row_height);
	float state = hash(vec2(column, row));
	vec3 pasture = lin(vec3(0.50, 0.68, 0.33));
	vec3 deep = lin(vec3(0.38, 0.57, 0.27));
	vec3 wheat = lin(vec3(0.90, 0.76, 0.40));
	vec3 canola = lin(vec3(0.98, 0.86, 0.26));
	vec3 ploughed = lin(vec3(0.62, 0.48, 0.34));
	vec3 hay = lin(vec3(0.78, 0.80, 0.46));
	vec3 color = state < 0.3 ? pasture : (state < 0.48 ? deep : (state < 0.66 ? wheat : (state < 0.78 ? canola : (state < 0.88 ? hay : ploughed))));
	color *= 0.93 + 0.1 * hash(vec2(row, column) + 2.0);
	// Drill rows in crops, mower stripes in hay, furrows in the ploughing.
	float rows = sin(local.y * (state < 0.48 ? 2.0 : 9.0)) * 0.5 + 0.5;
	color *= 0.95 + (state < 0.48 ? 0.04 : 0.1) * rows;
	color *= 0.92 + 0.12 * broad + 0.05 * (local.x / row_width);
	float edge = min(min(local.x, row_width - local.x), min(local.y, row_height - local.y));
	if (edge > 0.5) {
		return color;
	}
	// Hedgerow: a lumpy dark green band with a pale verge inside it (one noise sample,
	// and only near a field edge).
	float lump = noise(p * 2.2);
	float hedge = 1.0 - smoothstep(0.2 + lump * 0.12, 0.3 + lump * 0.12, edge);
	float verge = (1.0 - smoothstep(0.38, 0.5, edge)) * (1.0 - hedge);
	color = mix(color, lin(vec3(0.62, 0.70, 0.40)), verge * 0.6);
	return mix(color, lin(vec3(0.20, 0.38, 0.17)) * (0.86 + 0.28 * lump), hedge);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 cell = p + 0.5;
	float ring = max(abs(cell.x), abs(cell.y));
	// Derivatives and the mask sample stay outside the branches below.
	float pixel = max(fwidth(ring), 0.002);
	vec2 width = max(fwidth(cell), vec2(0.001));
	// Height change per pixel, for the contour patterns on sculpted land.
	float height_px = fwidth(land_height);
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
			color = mix(color, fields(p, broad, step(0.5, mask.g)), smoothstep(0.35, 0.65, mask.b));
		}
		// Hills: deeper rough pasture up high, a little dry gold on the open tops.
		float height = world_pos.y;
		if (height > 0.4) {
			vec3 slope = mix(lin(vec3(0.40, 0.57, 0.29)), lin(vec3(0.33, 0.50, 0.30)), smoothstep(4.0, 14.0, height));
			float dry = smoothstep(0.5, 0.8, noise(p * 0.035 + 4.0)) * smoothstep(3.0, 8.0, height);
			slope = mix(slope, lin(vec3(0.66, 0.64, 0.40)), dry * 0.45);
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
			// Sculpted land, read from the default camera: hills stay grassy (a touch
			// deeper green up high, slopes faintly shaded), tea grows in contour rows on
			// high gentle hills, only real banks show earth or rock, and sand rings the
			// water - wet and dark at the waterline, pale just above.
			vec3 n = normalize(land_normal);
			float slope = 1.0 - clamp(n.y, 0.0, 1.0);
			float hill = smoothstep(0.5, 4.5, land_height);
			vec3 hill_grass = mix(lin(vec3(0.38, 0.59, 0.29)), lin(vec3(0.32, 0.52, 0.30)), smoothstep(2.0, 6.5, land_height));
			inside = mix(inside, hill_grass * (0.95 + 0.08 * fine), hill * 0.55);
			inside *= 1.0 - smoothstep(0.06, 0.34, slope) * 0.07;
			if (land_height > 1.0) {
				// Contour rows: about four per metre of height, so they sit 0.5-1 m apart on
				// a hillside. They fade out where they would get finer than a few pixels
				// (no shimmer) and on flat tops or steep sides (no wide bands).
				float u = land_height * 4.0 + broad * 1.5;
				float fw = height_px * 4.0;
				float gentle = smoothstep(0.02, 0.06, slope) * (1.0 - smoothstep(0.2, 0.3, slope));
				float tea_patch = smoothstep(0.42, 0.58, noise(p * 0.16 + 21.0)) * smoothstep(1.0, 2.0, land_height);
				float amount = gentle * tea_patch * (1.0 - smoothstep(0.22, 0.5, fw));
				if (amount > 0.001) {
					float s = fract(u);
					float soft = fw + 0.06;
					float bush = smoothstep(0.08, 0.08 + soft, s) * (1.0 - smoothstep(0.7 - soft, 0.7, s));
					vec3 tea = mix(lin(vec3(0.56, 0.62, 0.36)), lin(vec3(0.27, 0.50, 0.22)) * (0.88 + 0.22 * noise(p * 6.0)), bush);
					inside = mix(inside, tea, amount * 0.85);
				}
			}
			// Earth only on real banks (steeper than about 50 degrees), ragged at the edge.
			float cliff = smoothstep(0.36, 0.5, slope + (fine - 0.5) * 0.12);
			if (cliff > 0.001) {
				float strata_u = land_height * 7.0 + broad * 6.0 + fine * 1.5;
				float strata = mix(0.5, sin(strata_u) * 0.5 + 0.5, 1.0 - smoothstep(0.6, 1.6, height_px * 7.0));
				vec3 earth = mix(lin(vec3(0.67, 0.52, 0.36)), lin(vec3(0.60, 0.46, 0.32)), strata) * (0.93 + 0.1 * fine);
				vec3 rock = mix(earth, lin(vec3(0.60, 0.58, 0.52)) * (0.9 + 0.15 * fine), smoothstep(0.55, 0.75, slope) * hill);
				inside = mix(inside, rock, cliff);
			}
			// Shore: only where water is really near (a ring of height probes), so a
			// raised water level never turns a dry plain into beach.
			float above = land_height - water_level;
			if (above < 0.32) {
				float r = 0.45;
				vec2 at = (p - terrain_origin) * terrain_res + 0.5;
				float side = float(terrain_side);
				float lowest = min(min(textureLod(height_map, (at + vec2(r, 0.0) * terrain_res) / side, 0.0).r, textureLod(height_map, (at - vec2(r, 0.0) * terrain_res) / side, 0.0).r),
					min(textureLod(height_map, (at + vec2(0.0, r) * terrain_res) / side, 0.0).r, textureLod(height_map, (at - vec2(0.0, r) * terrain_res) / side, 0.0).r));
				float near = 1.0 - smoothstep(water_level - 0.02, water_level + 0.04, min(lowest, land_height));
				float ragged = (fine - 0.5) * 0.05;
				vec3 dry = mix(lin(vec3(0.87, 0.79, 0.61)), lin(vec3(0.80, 0.72, 0.54)), fine);
				vec3 damp = mix(lin(vec3(0.70, 0.60, 0.43)), lin(vec3(0.64, 0.55, 0.40)), fine);
				vec3 sand = mix(damp, dry, smoothstep(0.02, 0.12, above + ragged));
				float beach = (1.0 - smoothstep(0.14, 0.28, above + ragged)) * near;
				inside = mix(inside, sand, beach);
				// The bed under the water: sandy in the clear shallows, olive and dark deeper.
				float under = smoothstep(0.0, -0.04, above);
				vec3 bed = mix(damp * 0.92, lin(vec3(0.36, 0.42, 0.33)), smoothstep(-0.08, -0.6, above));
				inside = mix(inside, bed, under);
			}
		}
		// Soft mown edge between owned lawn and meadow.
		inside = mix(inside, lin(vec3(0.82, 0.80, 0.58)), owned_edge * 0.5 * step(owned_half, 15.9));
		float land = 1.0 - smoothstep(16.0 - pixel, 16.0 + pixel, ring);
		color = mix(color, inside, land);
	}
	// A faint worn line marks where the buildable land ends.
	float land_edge = 1.0 - smoothstep(pixel, pixel * 2.0 + 0.1, abs(ring - 16.0));
	color = mix(color, lin(vec3(0.50, 0.60, 0.32)), land_edge * 0.5);

	// Roads and lanes from the countryside. On the land they show only on meadow that
	// is not yet owned: there the player builds the city's own roads.
	float unowned = 1.0 - owned * (1.0 - step(16.0, ring));
	if (mask.a > 0.01) {
		vec3 gravel = mix(lin(vec3(0.78, 0.75, 0.66)), lin(vec3(0.69, 0.66, 0.58)), fine);
		color = mix(color, gravel, smoothstep(0.3, 0.62, mask.a) * unowned);
	}
	if (mask.r > 0.01) {
		vec3 tarmac = mix(lin(vec3(0.33, 0.34, 0.37)), lin(vec3(0.29, 0.30, 0.33)), fine);
		// Coverage is linear in the distance to the edge inside the soft border, so the
		// edge line sits at a fixed coverage band; the centre dashes use the signed offset.
		float edge_line = smoothstep(0.58, 0.62, mask.r) * (1.0 - smoothstep(0.68, 0.72, mask.r));
		float offset = abs(mask.g - 0.5) * 2.0;
		float centre = (1.0 - smoothstep(0.018, 0.03, offset)) * step(0.45, fract(p.x * 0.7 + p.y * 0.1)) * smoothstep(0.75, 0.8, mask.r);
		tarmac = mix(tarmac, lin(vec3(0.95, 0.94, 0.88)), max(edge_line * 0.85, centre * 0.9));
		vec3 shoulder = lin(vec3(0.66, 0.63, 0.52));
		vec3 road = mix(shoulder, tarmac, smoothstep(0.5, 0.58, mask.r));
		color = mix(color, road, smoothstep(0.3, 0.45, mask.r) * unowned);
	}
	if (wetness > 0.001) {
		// Wet ground: darker and a touch more saturated, with a soft grey sheen at grazing angles.
		float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		color = mix(color, color * color * 2.2, 0.18 * wetness);
		color *= 1.0 - 0.3 * wetness;
		color += lin(vec3(0.60, 0.66, 0.72)) * grazing * 0.12 * wetness;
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
	ROUGHNESS = mix(1.0, 0.4, wetness);
}
