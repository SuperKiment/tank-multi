shader_type spatial;

// Standalone damage flash shader for non-cel-shaded objects.
// Mixes the original surface color with flash_color based on flash_intensity.

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 color = mix(base_color.rgb, flash_color.rgb, flash_intensity);
	ALBEDO = color;
	ALPHA = base_color.a;
}
