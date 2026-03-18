shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 fire_color_inner : source_color = vec4(1.0, 0.6, 0.0, 0.9);
uniform vec4 fire_color_outer : source_color = vec4(0.8, 0.15, 0.0, 0.5);
uniform float time_scale : hint_range(0.5, 5.0) = 2.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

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
	vec2 uv = UV * 2.0 - 1.0;
	float dist = length(uv);

	float t = TIME * time_scale;
	float n = noise(uv * 3.0 + vec2(t * 0.7, t * 1.1));
	n += noise(uv * 6.0 - vec2(t * 1.3, t * 0.5)) * 0.5;
	n *= 0.667;

	float edge = smoothstep(1.0, 0.3, dist);
	float flicker = n * edge * intensity;

	vec4 col = mix(fire_color_outer, fire_color_inner, flicker);
	ALBEDO = col.rgb;
	ALPHA = col.a * edge * intensity;
}
