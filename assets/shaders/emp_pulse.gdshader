shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float emp_active : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emp_color : source_color = vec4(0.2, 0.4, 1.0, 1.0);
uniform float blink_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 col = base_color.rgb;

	// EMP pulse overlay
	if (emp_active > 0.0) {
		float pulse = sin(TIME * 12.0) * 0.5 + 0.5;
		col = mix(col, emp_color.rgb, emp_active * pulse * 0.7);
		// Electrical crackle pattern
		float crack = fract(sin(dot(UV * 50.0, vec2(12.9898, 78.233)) + TIME * 20.0) * 43758.5453);
		if (crack > 0.92) {
			col = emp_color.rgb * 2.0;
		}
	}

	// Spawn blink
	col = mix(col, col * 0.3, blink_intensity);

	ALBEDO = col;
	ALPHA = alpha;
}
