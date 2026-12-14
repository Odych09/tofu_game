shader_type canvas_item;
render_mode unshaded;


uniform vec4 screen_color : source_color = vec4(0.16, 0.05, 0.09, 1.0);
uniform float static_amount : hint_range(0.0, 1.0) = 0.08;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float noise = hash21(FRAGCOORD.xy + floor(TIME * 24.0) * vec2(17.0, 31.0));
	float scanlines = 0.88 + 0.12 * sin(FRAGCOORD.y * 2.0);
	vec3 color = mix(screen_color.rgb, vec3(noise), static_amount);
	COLOR = vec4(color * scanlines, 1.0);
}
