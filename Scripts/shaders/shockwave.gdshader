shader_type canvas_item;
render_mode unshaded;


uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ring_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
uniform float thickness : hint_range(0.01, 0.5) = 0.14;

void fragment() {
	float radius = length(UV - 0.5) * 2.0;
	float ring = 1.0 - smoothstep(0.0, thickness, abs(radius - progress));
	float fade = 1.0 - progress;
	COLOR = vec4(ring_color.rgb, ring * fade * ring_color.a);
}
