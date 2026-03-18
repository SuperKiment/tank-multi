shader_type spatial;
render_mode cull_front, unshaded;

// Outline pass: renders back-faces inflated along normals.
// Apply this as the NEXT pass material, or on a second mesh overlay.
// For the cel-shaded base, use a separate material with cull_back.

uniform float outline_width : hint_range(0.0, 0.1) = 0.03;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void vertex() {
	// Inflate vertices along normals for back-face outline
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
