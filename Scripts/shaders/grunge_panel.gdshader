shader_type canvas_item;
render_mode unshaded;


uniform vec4 base_color : source_color = vec4(0.10, 0.03, 0.07, 1.0);
uniform vec4 grime_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.82, 0.12, 1.0);
uniform float edge_width = 8.0;
uniform float edge_roughness = 3.0;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float grime : hint_range(0.0, 1.0) = 0.5;
uniform float noise_scale = 28.0;
uniform vec2 rect_size = vec2(300.0, 100.0);
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash11(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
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

float fbm(vec2 p) {
	float total = 0.0;
	float strength = 0.5;
	for (int i = 0; i < 4; i++) {
		total += strength * value_noise(p);
		p *= 2.0;
		strength *= 0.5;
	}
	return total;
}

void fragment() {
	vec2 pixel = UV * rect_size;

	vec2 side_distance = min(pixel, rect_size - pixel);
	float edge_distance = min(side_distance.x, side_distance.y);

	float tear = (fbm(pixel / 5.0 + seed) - 0.5) * 2.0 * edge_roughness;
	float inside = edge_distance + tear;
	float alpha = clamp(inside, 0.0, 1.0);

	vec3 color = base_color.rgb;

	float blotch = fbm(pixel / noise_scale + seed * 3.1);
	color = mix(color, grime_color.rgb, smoothstep(0.45, 0.8, blotch) * grime * 0.75);

	float grain = hash21(floor(pixel) + seed) - 0.5;
	color += grain * 0.07 * wear;
	float chip = step(0.996 - wear * 0.004, hash21(floor(pixel / 2.0) + seed + 7.0));
	color += chip * 0.3 * wear;

	float row = floor(pixel.y / 3.0);
	float row_random = hash11(row + seed);
	float scratch_phase = fract(pixel.x / (60.0 + row_random * 140.0) + row_random * 5.0);
	float scratch = step(row_random, 0.1 * wear) * smoothstep(0.0, 0.02, scratch_phase) * (1.0 - smoothstep(0.1, 0.3, scratch_phase));
	color += scratch * 0.18;

	float border = 1.0 - smoothstep(edge_width - 1.0, edge_width, inside);
	float chipped = step(0.78, fbm(pixel / 4.0 + seed * 1.7)) * wear * 0.85;
	border *= (1.0 - chipped) * step(0.5, edge_width);
	color = mix(color, edge_color.rgb, border * edge_color.a);

	COLOR = vec4(color, alpha * base_color.a);
}
