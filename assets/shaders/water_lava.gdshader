shader_type spatial;
render_mode unshaded;

// Scrolling lava / fire floor shader with two UV layers,
// sin/cos turbulence, and pulsed emission.

uniform vec4 color_hot : source_color = vec4(1.0, 0.6, 0.0, 1.0);
uniform vec4 color_cool : source_color = vec4(0.8, 0.15, 0.0, 1.0);
uniform vec4 color_dark : source_color = vec4(0.2, 0.02, 0.0, 1.0);
uniform float scroll_speed_1 : hint_range(0.0, 2.0) = 0.3;
uniform float scroll_speed_2 : hint_range(0.0, 2.0) = 0.15;
uniform vec2 scroll_dir_1 = vec2(1.0, 0.5);
uniform vec2 scroll_dir_2 = vec2(-0.7, 1.0);
uniform float turbulence_scale : hint_range(1.0, 20.0) = 6.0;
uniform float turbulence_strength : hint_range(0.0, 1.0) = 0.4;
uniform float pulse_speed : hint_range(0.0, 5.0) = 1.5;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.2;
uniform float intensity : hint_range(0.0, 2.0) = 1.0;

// Simple hash-based noise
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
	// Two scrolling UV layers
	vec2 uv1 = UV + normalize(scroll_dir_1) * TIME * scroll_speed_1;
	vec2 uv2 = UV + normalize(scroll_dir_2) * TIME * scroll_speed_2;

	// Turbulence distortion
	float turb1 = noise(uv1 * turbulence_scale + vec2(sin(TIME * 0.7), cos(TIME * 0.5)));
	float turb2 = noise(uv2 * turbulence_scale * 1.3 + vec2(cos(TIME * 0.4), sin(TIME * 0.8)));

	// Blend two layers
	float n = mix(turb1, turb2, 0.5);
	n += turbulence_strength * sin(uv1.x * turbulence_scale + TIME) * cos(uv1.y * turbulence_scale + TIME * 0.6);
	n = clamp(n, 0.0, 1.0);

	// Map noise to color bands: dark (crust) → cool (edges) → hot (bright)
	vec3 color;
	if (n < 0.35) {
		color = mix(color_dark.rgb, color_cool.rgb, n / 0.35);
	} else if (n < 0.65) {
		color = mix(color_cool.rgb, color_hot.rgb, (n - 0.35) / 0.3);
	} else {
		color = color_hot.rgb;
	}

	// Pulsed emission
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed);

	ALBEDO = color * intensity * pulse;
	EMISSION = color * intensity * pulse * 0.5;
	ALPHA = 1.0;
}
