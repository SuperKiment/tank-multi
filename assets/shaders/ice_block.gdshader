shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 ice_color : source_color = vec4(0.6, 0.85, 0.95, 0.5);
uniform vec4 inner_color : source_color = vec4(0.3, 0.6, 0.9, 0.3);
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.02;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.0;
uniform float crack_density : hint_range(0.0, 10.0) = 4.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// Fresnel edge glow
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), fresnel_power);

	// Interior crack pattern
	float crack = noise(UV * crack_density);
	crack = smoothstep(0.4, 0.6, crack);

	vec4 col = mix(inner_color, ice_color, fresnel);
	col.rgb += crack * 0.15;

	ALBEDO = col.rgb;
	ALPHA = col.a + fresnel * 0.3;
	METALLIC = 0.2;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
	EMISSION = ice_color.rgb * fresnel * 0.3;
}
