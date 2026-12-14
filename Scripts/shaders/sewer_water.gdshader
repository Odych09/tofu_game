shader_type canvas_item;


uniform vec4 shallow_color : source_color = vec4(0.07, 0.30, 0.27, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.13, 0.15, 1.0);
uniform vec4 foam_color : source_color = vec4(0.55, 0.86, 0.30, 1.0);
uniform float depth_px = 140.0;
uniform float wave_height = 2.5;
uniform float flow_speed = 0.18;
uniform float bubble_density : hint_range(0.0, 1.0) = 0.55;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.6;

varying vec2 wpos;
varying float ly;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	ly = VERTEX.y;
}

void fragment() {
	float t = TIME;
	float wave = sin(wpos.x * 0.045 + t * 1.6) * wave_height + sin(wpos.x * 0.113 - t * 2.3) * wave_height * 0.5;
	float surf = 8.0 + wave;
	float below = ly - surf;
	if (below < 0.0) discard;

	float d = clamp(below / depth_px, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 1.0, d));

	float n = vnoise(vec2(wpos.x * 0.012 + t * flow_speed, ly * 0.16));
	float n2 = vnoise(vec2(wpos.x * 0.03 - t * flow_speed * 1.7, ly * 0.45 + 3.0));
	float stroke = smoothstep(0.62, 0.74, n * 0.7 + n2 * 0.5) * (1.0 - d * 0.7);
	col += vec3(0.10, 0.28, 0.22) * stroke * 0.55;

	float foam = smoothstep(3.2, 0.0, below) * 0.8 + smoothstep(7.0, 3.0, below) * 0.15;
	col = mix(col, foam_color.rgb, clamp(foam, 0.0, 1.0) * 0.55);

	float cell = 240.0;
	float id = floor(wpos.x / cell);
	float h1 = hash(vec2(id, 1.0));
	float h2 = hash(vec2(id, 2.0));
	float ph = fract(t * (0.22 + h2 * 0.25) + h1);
	float cx = (id + 0.2 + 0.6 * h1) * cell;
	float dist = length(vec2(wpos.x - cx, (below - 4.0) * 3.2));
	float ring = smoothstep(1.6, 0.0, abs(dist - ph * 34.0)) * (1.0 - ph) * ripple_strength;
	col += vec3(0.45, 0.8, 0.5) * ring * 0.5;

	float bcell = 110.0;
	float bid = floor(wpos.x / bcell);
	float b1 = hash(vec2(bid, 7.0));
	float b2 = hash(vec2(bid, 9.0));
	float b3 = hash(vec2(bid, 11.0));
	if (b3 < bubble_density) {
		float rise = fract(t * (0.12 + b2 * 0.14) + b1);
		float by = depth_px * (1.0 - rise) + surf;
		float bx = (bid + 0.25 + 0.5 * b1) * bcell + sin(t * 2.0 + b1 * 6.28) * 3.0;
		float r = 2.0 + b2 * 2.6;
		float bd = length(vec2(wpos.x - bx, ly - by));
		float ringb = smoothstep(r, r - 1.0, bd) - smoothstep(r - 1.4, r - 2.4, bd);
		col += vec3(0.6, 0.9, 0.7) * ringb * 0.55 * smoothstep(0.0, 0.1, rise) * smoothstep(1.0, 0.85, rise);
	}

	COLOR = vec4(col, 0.97);
}
