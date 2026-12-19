shader_type spatial;
// Flat-shaded low-poly countryside. The base colour (linear) is stored in UV.xy and
// UV2.x; UV2.y marks parts a MultiMesh instance may tint with its instance colour
// (COLOR, white for plain meshes). Works the same on Mobile and Compatibility.
render_mode diffuse_lambert, specular_schlick_ggx;

// Gentle wind on foliage; 0 when the player asks for reduced motion.
uniform float sway = 0.0;

varying vec3 base_color;

void vertex() {
	base_color = vec3(UV.x, UV.y, UV2.x) * mix(vec3(1.0), COLOR.rgb, UV2.y);
	if (sway > 0.0) {
		vec3 origin = MODEL_MATRIX[3].xyz;
		float height = max(VERTEX.y - 0.35, 0.0);
		float phase = TIME * 1.1 + origin.x * 0.37 + origin.z * 0.23;
		VERTEX.x += sin(phase) * sway * height * 0.035;
		VERTEX.z += cos(phase * 0.8) * sway * height * 0.025;
	}
}

void fragment() {
	ALBEDO = base_color;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
