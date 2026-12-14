shader_type canvas_item;
render_mode unshaded;


uniform vec4 color_a : source_color = vec4(1.0, 0.78, 0.1, 1.0);
uniform vec4 color_b : source_color = vec4(0.07, 0.07, 0.09, 1.0);
uniform float stripe_count : hint_range(2.0, 80.0) = 28.0;
uniform float slant : hint_range(-2.0, 2.0) = 0.12;
uniform float scroll_speed = 0.0;

void fragment() {
	float stripe_position = (UV.x + UV.y * slant) * stripe_count - TIME * scroll_speed;
	float stripe = step(0.5, fract(stripe_position));
	COLOR = mix(color_a, color_b, stripe);
}
