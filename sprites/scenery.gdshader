shader_type spatial;
// Flat-shaded low-poly countryside. The base colour (linear) is stored in UV.xy and
// UV2.x; UV2.y marks parts a MultiMesh instance may tint with its instance colour
// (COLOR, white for plain meshes): 0 keeps the colour, 1 tints. Two more codes light
// up at night with the shared `city_night` global: 2 = a window (about one in four
// houses keeps its lights off), 3 = a lamp (always lit). Works the same on Mobile and
// Compatibility.
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float city_night;
// Gentle wind on foliage; 0 when the player asks for reduced motion.
uniform float sway = 0.0;
// Rotors (wind turbines, windpump fans) turn about their local Z axis; 0 rests them.
uniform float spin = 0.0;

varying vec3 base_color;
varying float lit;

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

void vertex() {
	float code = UV2.y;
	float tint = code > 1.5 ? 0.0 : code;
	base_color = vec3(UV.x, UV.y, UV2.x) * mix(vec3(1.0), COLOR.rgb, tint);
	vec3 origin = MODEL_MATRIX[3].xyz;
	lit = 0.0;
	if (code > 2.5) {
		lit = 1.0;
	} else if (code > 1.5) {
		lit = step(0.25, hash(origin.xz * 0.37 + 0.5));
	}
	if (sway > 0.0) {
		float height = max(VERTEX.y - 0.35, 0.0);
		float phase = TIME * 1.1 + origin.x * 0.37 + origin.z * 0.23;
		VERTEX.x += sin(phase) * sway * height * 0.035;
		VERTEX.z += cos(phase * 0.8) * sway * height * 0.025;
	}
	if (spin > 0.0) {
		float angle = TIME * spin + hash(origin.xz) * 6.2831;
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.xy = turn * VERTEX.xy;
		NORMAL.xy = turn * NORMAL.xy;
	}
}

void fragment() {
	ALBEDO = base_color;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	if (lit > 0.0) {
		// Warm lamplight behind glass: a little brighter than 1 so it blooms at night.
		EMISSION = vec3(1.0, 0.68, 0.32) * 2.4 * lit * city_night;
	}
}
