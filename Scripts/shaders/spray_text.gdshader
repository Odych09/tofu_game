shader_type canvas_item;
render_mode unshaded;


uniform float breakup : hint_range(0.0, 1.0) = 0.3;
uniform float chunk_size = 9.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y);
}

void fragment() {
	vec4 color = COLOR;

	float chunks = value_noise(FRAGCOORD.xy / chunk_size);
	float speckle = hash21(floor(FRAGCOORD.xy * 0.5));
	float erosion = chunks * 0.65 + speckle * 0.35;

	color.a *= 1.0 - smoothstep(1.0 - breakup * 0.45, 1.0, erosion);
	color.rgb *= 0.92 + 0.08 * speckle;
	COLOR = color;
}
