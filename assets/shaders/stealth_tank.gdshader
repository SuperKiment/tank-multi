shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.2, 0.25, 0.2, 1.0);
uniform float reveal_radius : hint_range(0.0, 20.0) = 6.0;
uniform float edge_softness : hint_range(0.1, 3.0) = 1.5;
uniform float min_alpha : hint_range(0.0, 1.0) = 0.05;
uniform float max_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float blink_intensity : hint_range(0.0, 1.0) = 0.0;

// Set per-frame by Tank.gd to the nearest enemy position in world space
uniform vec3 nearest_enemy_pos = vec3(0.0, 0.0, 0.0);
uniform float nearest_enemy_distance = 100.0;

// Owner visibility — always fully visible to owning player's screen
uniform bool owner_view = false;

void fragment() {
	ALBEDO = base_color.rgb;

	float alpha;
	if (owner_view) {
		// Owner always sees their own tank with a slight translucency hint
		alpha = mix(0.6, max_alpha, 0.8);
	} else {
		// Enemies: visible only within reveal_radius, fades at edge
		float dist = nearest_enemy_distance;
		float fade = 1.0 - smoothstep(reveal_radius - edge_softness, reveal_radius, dist);
		alpha = mix(min_alpha, max_alpha, fade);
	}

	// Spawn invincibility blink overlay
	alpha = mix(alpha, alpha * 0.3, blink_intensity);

	ALPHA = clamp(alpha, min_alpha, max_alpha);
}
