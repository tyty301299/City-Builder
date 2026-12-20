shader_type spatial;
// River water: opaque (cheap on mobile), teal body, lighter banks, sky sheen and
// slow ripples. UV.x runs across the river (0..1), UV.y along it in world units.
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.24, 0.55, 0.57);
uniform vec3 shallow_color : source_color = vec3(0.46, 0.72, 0.68);
uniform vec3 sky_color : source_color = vec3(0.96, 0.87, 0.72);
uniform float flow = 1.0;
// Rain on the river (CityDaylight, 0..1): duller water and little rings where drops land.
uniform float rain = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

// Expanding rings from drops on a 0.5 m grid, each on its own clock.
float drops(vec2 p, float t) {
	vec2 cell = floor(p * 2.0);
	vec2 local = fract(p * 2.0) - 0.5;
	float h = hash(cell);
	float age = fract(t * 0.8 + h);
	vec2 centre = vec2(hash(cell + 3.7), hash(cell + 8.1)) * 0.5 - 0.25;
	float ring = 1.0 - smoothstep(0.0, 0.04, abs(length(local - centre) - age * 0.3));
	return ring * (1.0 - age);
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float t = TIME * flow;
	float wave = sin(UV.y * 1.7 - t * 1.2 + sin(UV.x * 9.0) * 0.8) * 0.5 + 0.5;
	float wave2 = sin(UV.y * 3.1 + UV.x * 5.0 - t * 1.9) * 0.5 + 0.5;
	vec3 color = mix(deep_color, shallow_color, smoothstep(0.45, 1.0, across));
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	color = mix(color, sky_color, fresnel * 0.55);
	float glint = smoothstep(0.86, 0.98, wave * wave2) * (1.0 - across);
	color += vec3(0.55, 0.5, 0.4) * glint * 0.35;
	// Foam line where water meets the bank.
	color = mix(color, vec3(0.86, 0.9, 0.84), smoothstep(0.9, 0.99, across) * 0.6);
	if (rain > 0.001) {
		vec2 surface = vec2(UV.x * 6.0, UV.y);
		color = mix(color, color * 0.82 + vec3(0.04, 0.05, 0.06), rain * 0.6);
		color += vec3(0.5, 0.55, 0.6) * drops(surface, t) * rain * 0.3;
	}
	ALBEDO = color;
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
}
