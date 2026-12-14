shader_type canvas_item;
render_mode unshaded;


uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.2, 0.8, 1.0);
uniform float width : hint_range(0.02, 0.4) = 0.14;
uniform float pulse_speed = 6.0;

void fragment() {
	float edge_distance = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float glow = 1.0 - smoothstep(0.0, width, edge_distance);
	glow *= glow;

	float pulse = 0.85 + 0.15 * sin(TIME * pulse_speed);
	COLOR = vec4(glow_color.rgb, glow * intensity * pulse * glow_color.a);
}
