shader_type canvas_item;
render_mode unshaded;


uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.1, 0.03, 0.07, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
uniform float slant : hint_range(0.0, 1.0) = 0.35;
uniform float edge_width : hint_range(0.0, 0.2) = 0.04;

float hash11(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float diagonal = UV.x + UV.y * slant;
	diagonal += (hash11(floor(UV.y * 36.0)) - 0.5) * 0.04;

	float span = 1.0 + slant + 0.2;
	float lead = progress * span - 0.1;
	float trail = reveal * span - 0.1;

	float covered = step(diagonal, lead) * step(trail, diagonal);
	float lead_band = step(lead - edge_width, diagonal) * step(diagonal, lead);
	float trail_band = step(trail, diagonal) * step(diagonal, trail + edge_width);
	float band = clamp(lead_band + trail_band, 0.0, 1.0);

	COLOR = vec4(mix(fill_color.rgb, edge_color.rgb, band), covered);
}
