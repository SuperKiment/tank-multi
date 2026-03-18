shader_type spatial;
render_mode cull_back;

// Cel-shaded base material for tank body and turret.
// Quantizes lighting into 3 bands: shadow, mid, highlight.

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 team_color_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.15, 0.15, 0.2, 1.0);
uniform vec4 mid_color : source_color = vec4(0.4, 0.4, 0.45, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.9, 0.9, 0.95, 1.0);

// Used by damage_flash and stealth systems
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha : hint_range(0.0, 1.0) = 1.0;
uniform float emp_active : hint_range(0.0, 1.0) = 0.0;
uniform float blink_intensity : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Approximate sun direction (matches DirectionalLight at 45 deg)
	vec3 light_dir = normalize(vec3(0.0, 0.707, -0.707));
	float NdotL = dot(world_normal, light_dir);

	// Quantize into 3 bands
	vec3 cel;
	if (NdotL < 0.2) {
		cel = shadow_color.rgb;
	} else if (NdotL < 0.6) {
		cel = mid_color.rgb;
	} else {
		cel = highlight_color.rgb;
	}

	// Apply base color and team tint
	vec3 color = cel * base_color.rgb * team_color_tint.rgb;

	// EMP blue tint
	color = mix(color, vec3(0.2, 0.4, 1.0), emp_active * 0.6);

	// Damage / spawn flash
	float total_flash = clamp(flash_intensity + blink_intensity, 0.0, 1.0);
	color = mix(color, flash_color.rgb, total_flash);

	ALBEDO = color;
	ALPHA = alpha;
}
