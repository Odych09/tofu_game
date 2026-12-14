shader_type canvas_item;
render_mode unshaded;


uniform vec4 fill_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform vec4 ring_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float radius : hint_range(0.1, 0.5) = 0.44;
uniform float outline_width : hint_range(0.0, 0.1) = 0.035;
uniform float ring_width : hint_range(0.0, 0.2) = 0.07;

void fragment() {
	float d = length(UV - 0.5) - radius;

	float outer = 1.0 - smoothstep(-0.004, 0.004, d);
	float ring = 1.0 - smoothstep(-0.004, 0.004, d + outline_width);
	float inner = 1.0 - smoothstep(-0.004, 0.004, d + outline_width + ring_width);

	vec4 color = vec4(outline_color.rgb, outer);
	color = mix(color, vec4(ring_color.rgb, 1.0), ring);
	color = mix(color, vec4(fill_color.rgb, 1.0), inner);
	COLOR = color;
}
