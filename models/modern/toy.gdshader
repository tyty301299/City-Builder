shader_type spatial;
// One shared material for the city's own look: buildings, vehicles and residents.
// Flat colours come from the vertex colour (sRGB). Buildings also carry:
//   UV.x  glow kind: 0 none, 1 home window, 2 shop window, 3 always-on lamp/sign
//   UV.y  per-window seed (which windows are lit at night)
//   UV2.x paint group: 0 keeps the vertex colour, 1..7 pick one of four colours by a
//         hash of the lot, so one MultiMesh still shows varied houses.
// Props (vehicles, people) have no UVs; vertex alpha below 1 marks lights that glow.
// Night comes from the shared `city_night` global (0 day, 1 full night).

global uniform float city_night;

varying vec3 v_albedo;
varying vec3 v_glow;

const vec3 PALETTE[28] = {
	// 1 weatherboard: cream, pale blue, sage, white
	vec3(0.953, 0.902, 0.769), vec3(0.737, 0.839, 0.878), vec3(0.773, 0.831, 0.690), vec3(0.969, 0.957, 0.925),
	// 2 brick: red, buff, brown, painted cream
	vec3(0.710, 0.325, 0.235), vec3(0.851, 0.690, 0.478), vec3(0.561, 0.290, 0.208), vec3(0.937, 0.886, 0.784),
	// 3 render: white, warm grey, terracotta, charcoal
	vec3(0.957, 0.945, 0.918), vec3(0.847, 0.812, 0.761), vec3(0.788, 0.435, 0.290), vec3(0.337, 0.376, 0.420),
	// 4 Australian roof: terracotta tile, charcoal, heritage red, green
	vec3(0.769, 0.392, 0.247), vec3(0.290, 0.314, 0.345), vec3(0.620, 0.231, 0.196), vec3(0.365, 0.478, 0.357),
	// 5 front door: red, navy, green, yellow
	vec3(0.784, 0.333, 0.239), vec3(0.184, 0.310, 0.498), vec3(0.184, 0.541, 0.341), vec3(0.929, 0.780, 0.416),
	// 6 UK roof: slate, dark tile, grey
	vec3(0.357, 0.392, 0.439), vec3(0.427, 0.290, 0.243), vec3(0.478, 0.498, 0.525), vec3(0.290, 0.310, 0.345),
	// 7 apartment accent: teal, terracotta, mustard, navy
	vec3(0.310, 0.651, 0.659), vec3(0.816, 0.463, 0.310), vec3(0.878, 0.690, 0.290), vec3(0.243, 0.325, 0.439)
};

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	vec2 lot = floor(MODEL_MATRIX[3].xz + 0.5);
	vec3 color = COLOR.rgb;
	int group = int(UV2.x + 0.5);
	if (group > 0) {
		int pick = int(floor(hash(lot + vec2(float(group) * 13.17, float(group) * 7.31)) * 3.999));
		color = PALETTE[(group - 1) * 4 + pick];
	}
	v_albedo = to_linear(color);
	float kind = UV.x;
	vec3 glow = vec3(0.0);
	if (kind > 0.5) {
		float roll = hash(vec2(UV.y * 91.7 + lot.x * 0.37, lot.y * 0.53 + UV.y * 17.3));
		if (kind < 1.5) {
			// Homes: about half the windows lit, warm.
			glow = vec3(1.0, 0.55, 0.2) * step(0.48, roll) * (0.55 + 0.45 * roll);
		} else if (kind < 2.5) {
			// Shops: nearly all lit and brighter.
			glow = vec3(1.0, 0.7, 0.36) * step(0.08, roll) * 1.4;
		} else {
			glow = to_linear(color) * 1.8;
		}
	}
	// Vehicle head and tail lights.
	glow += to_linear(color) * (1.0 - COLOR.a) * 2.4;
	v_glow = glow;
}

void fragment() {
	ALBEDO = v_albedo;
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	EMISSION = v_glow * city_night;
}
