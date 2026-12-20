shader_type spatial;
// Landmark miniatures: the city's toy look (flat vertex colours, sRGB) with the same
// glow kinds as models/modern/toy.gdshader, plus floodlighting.
//   UV.x  glow kind: 0 none, 1 home window, 2 shop window, 3 always-on lamp/sign,
//         4 floodlit stone: a warm wash that is strongest near the ground
//   UV.y  window seed (kinds 1-2) or floodlight strength 0..1 (kind 4)
// Night comes from the shared `city_night` global (0 day, 1 full night).

global uniform float city_night;

varying vec3 v_albedo;
varying vec3 v_glow;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	vec2 lot = floor(MODEL_MATRIX[3].xz + 0.5);
	v_albedo = to_linear(COLOR.rgb);
	float kind = UV.x;
	vec3 glow = vec3(0.0);
	if (kind > 0.5) {
		float roll = hash(vec2(UV.y * 91.7 + lot.x * 0.37, lot.y * 0.53 + UV.y * 17.3));
		if (kind < 1.5) {
			glow = vec3(1.0, 0.55, 0.2) * step(0.48, roll) * (0.55 + 0.45 * roll);
		} else if (kind < 2.5) {
			glow = vec3(1.0, 0.7, 0.36) * step(0.08, roll) * 1.4;
		} else if (kind < 3.5) {
			glow = v_albedo * 1.8;
		} else {
			// Floodlights stand on the plaza and shine up: warm, fading with height.
			float fade = mix(1.0, 0.45, clamp(VERTEX.y / 2.4, 0.0, 1.0));
			glow = v_albedo * vec3(1.0, 0.78, 0.52) * UV.y * fade;
		}
	}
	v_glow = glow;
}

void fragment() {
	ALBEDO = v_albedo;
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	EMISSION = v_glow * city_night;
}
