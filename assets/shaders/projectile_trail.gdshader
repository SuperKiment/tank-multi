shader_type particles;

// Projectile trail particle shader.
// Fades color from trail_color to transparent and shrinks over lifetime.

uniform vec4 trail_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);

void start() {
	// Random initial scale variation
	float base_scale = mix(0.05, 0.15, float(INDEX % uint(7)) / 6.0);
	TRANSFORM = mat4(
		vec4(base_scale, 0.0, 0.0, 0.0),
		vec4(0.0, base_scale, 0.0, 0.0),
		vec4(0.0, 0.0, base_scale, 0.0),
		TRANSFORM[3]
	);

	// Slight random velocity spread behind projectile
	float angle = float(INDEX) * 1.618 * 6.283;
	float spread = 0.3;
	VELOCITY = vec3(sin(angle) * spread, cos(angle) * spread, 1.0) * mix(0.5, 1.0, float(INDEX % uint(5)) / 4.0);
}

void process() {
	// CUSTOM.x stores lifetime ratio (0 → 1 as particle ages)
	float life_ratio = CUSTOM.x;

	// Fade alpha from trail_color.a to 0
	COLOR = vec4(trail_color.rgb, trail_color.a * (1.0 - life_ratio));

	// Shrink scale over lifetime
	float scale = mix(1.0, 0.1, life_ratio);
	TRANSFORM[0].x *= scale;
	TRANSFORM[1].y *= scale;
	TRANSFORM[2].z *= scale;
}
