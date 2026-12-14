shader_type canvas_item;
render_mode unshaded;


uniform vec4 fill_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float spikes = 11.0;
uniform float spike_depth : hint_range(0.0, 0.6) = 0.22;
uniform float radius : hint_range(0.1, 0.5) = 0.42;
uniform float outline_width : hint_range(0.0, 0.1) = 0.04;
uniform float wobble : hint_range(0.0, 0.1) = 0.02;
uniform float spin = 0.0;

void fragment() {
	vec2 centered = UV - 0.5;
	float distance_from_center = length(centered);
	float angle = atan(centered.y, centered.x) + TIME * spin;

	float wave = abs(fract(angle / 6.28318 * spikes) - 0.5) * 2.0;
	float shape_radius = radius * (1.0 - spike_depth * wave);
	shape_radius += sin(TIME * 18.0 + angle * 3.0) * wobble * radius;

	float outside_edge = distance_from_center - shape_radius;
	float outer = 1.0 - smoothstep(-0.004, 0.004, outside_edge);
	float inner = 1.0 - smoothstep(-0.004, 0.004, outside_edge + outline_width);

	vec4 color = vec4(outline_color.rgb, outer);
	color = mix(color, vec4(fill_color.rgb, 1.0), inner);
	COLOR = color;
}
