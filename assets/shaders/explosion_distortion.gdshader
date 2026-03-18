shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded;

// Explosion shockwave distortion on a billboard quad.
// Radial UV distortion fading over lifetime.

uniform float distortion_strength : hint_range(0.0, 0.2) = 0.08;
uniform float lifetime_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float radius : hint_range(0.1, 10.0) = 2.0;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

void vertex() {
	// Billboard: always face camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(VIEW_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(radius, 0.0, 0.0, 0.0),
		vec4(0.0, radius, 0.0, 0.0),
		vec4(0.0, 0.0, radius, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	// Radial distance from center of quad
	vec2 center_uv = UV - vec2(0.5);
	float dist = length(center_uv) * 2.0; // 0 at center, 1 at edge

	// Ring shape that expands with lifetime
	float ring_pos = lifetime_ratio;
	float ring_width = 0.3;
	float ring = smoothstep(ring_pos - ring_width, ring_pos, dist)
	           * (1.0 - smoothstep(ring_pos, ring_pos + ring_width, dist));

	// Fade out over lifetime
	float fade = 1.0 - lifetime_ratio;

	// Radial distortion offset
	vec2 dir = normalize(center_uv + vec2(0.001));
	float strength = ring * fade * distortion_strength;
	vec2 offset = dir * strength;

	vec3 screen_color = texture(SCREEN_TEXTURE, SCREEN_UV + offset).rgb;

	ALBEDO = screen_color;
	// Fully transparent where no distortion, to not occlude anything
	ALPHA = step(0.001, strength);
}
