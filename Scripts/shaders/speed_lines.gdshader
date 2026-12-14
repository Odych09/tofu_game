shader_type canvas_item;
render_mode unshaded;


uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float direction = 1.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rows : hint_range(10.0, 120.0) = 46.0;
uniform float line_speed : hint_range(0.0, 8.0) = 2.6;
uniform float clear_zone : hint_range(0.0, 0.5) = 0.26;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float row = floor(UV.y * rows);
	float random_a = hash(row);
	float random_b = hash(row + 17.0);

	float has_streak = step(0.55, random_a);

	float speed = line_speed * mix(0.7, 1.6, random_b);
	float x = fract(UV.x * mix(1.0, 2.5, random_a) + TIME * speed * direction + random_b * 10.0);

	float streak_length = mix(0.04, 0.16, random_b);
	float streak = smoothstep(0.0, 0.01, x) * (1.0 - smoothstep(streak_length * 0.5, streak_length, x));

	float row_position = fract(UV.y * rows);
	float thin = smoothstep(0.0, 0.2, row_position) * (1.0 - smoothstep(0.35, 0.55, row_position));

	float edge = smoothstep(clear_zone, 0.5, abs(UV.y - 0.5));

	float alpha = streak * thin * has_streak * edge * intensity * line_color.a * 0.6;
	COLOR = vec4(line_color.rgb, alpha);
}
