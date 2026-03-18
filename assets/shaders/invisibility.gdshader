shader_type spatial;
render_mode cull_back;

// Invisibility / stealth refraction shader.
// Samples the screen behind the object and offsets UVs with the fragment normal
// to create a heat-haze cloaking effect.

uniform float visibility_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 team_color_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.15, 0.15, 0.2, 1.0);
uniform vec4 mid_color : source_color = vec4(0.4, 0.4, 0.45, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.9, 0.9, 0.95, 1.0);
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float emp_active : hint_range(0.0, 1.0) = 0.0;
uniform float blink_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.04;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Cel shading (same as tank_cel_base)
	vec3 light_dir = normalize(vec3(0.0, 0.707, -0.707));
	float NdotL = dot(world_normal, light_dir);

	vec3 cel;
	if (NdotL < 0.2) {
		cel = shadow_color.rgb;
	} else if (NdotL < 0.6) {
		cel = mid_color.rgb;
	} else {
		cel = highlight_color.rgb;
	}

	vec3 surface_color = cel * base_color.rgb * team_color_tint.rgb;

	// EMP blue tint
	surface_color = mix(surface_color, vec3(0.2, 0.4, 1.0), emp_active * 0.6);

	// Flash
	float total_flash = clamp(flash_intensity + blink_intensity, 0.0, 1.0);
	surface_color = mix(surface_color, flash_color.rgb, total_flash);

	// Refraction: offset screen UVs by normal when cloaked
	float cloak = 1.0 - visibility_amount;
	vec2 offset = NORMAL.xy * refraction_strength * cloak;
	vec3 screen_color = texture(SCREEN_TEXTURE, SCREEN_UV + offset).rgb;

	// Blend between surface and refracted screen based on cloak amount
	ALBEDO = mix(surface_color, screen_color, cloak * 0.85);
	ALPHA = mix(1.0, 0.15, cloak);
}
