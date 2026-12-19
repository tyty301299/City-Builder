shader_type spatial;
// Kenney city-kit grass and park tiles, recoloured from the kit's mint/teal greens to
// the warm lawn palette of the countryside. Non-green texels (paths, trunks, stone)
// keep their kit colour. Visual only.
render_mode diffuse_lambert;

uniform sampler2D colormap : source_color, filter_linear_mipmap;
uniform float target_hue = 0.285;
uniform float saturation_scale = 1.0;
uniform float value_scale = 0.76;

vec3 rgb2hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec3 color = texture(colormap, UV).rgb;
	// Work in a perceptual-ish space so hue and value behave like the texture.
	vec3 hsv = rgb2hsv(sqrt(color));
	float green = smoothstep(0.24, 0.32, hsv.x) * (1.0 - smoothstep(0.5, 0.56, hsv.x)) * smoothstep(0.15, 0.3, hsv.y);
	// Lighter kit greens become lawn, darker teal becomes deep foliage.
	vec3 shifted = vec3(target_hue + (0.62 - hsv.z) * 0.08, hsv.y * saturation_scale, hsv.z * value_scale);
	vec3 result = hsv2rgb(mix(hsv, shifted, green));
	ALBEDO = result * result;
	ROUGHNESS = 0.9;
}
