shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D screen_tex : source_color, filter_linear;
uniform float bulge = 0.035;
uniform float scan_strength = 0.2;
uniform float aberration = 0.0014;
uniform float brightness = 1.2;
uniform float static_amount = 0.0;


void vertex() {
	vec2 c = UV - 0.5;
	VERTEX.z += bulge * (1.0 - dot(c, c) * 2.0);
}


void fragment() {
	vec2 uv = UV;
	vec3 col = vec3(
		texture(screen_tex, uv + vec2(aberration, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(aberration, 0.0)).b
	);
	float noise = fract(sin(dot(uv * 900.0 + TIME, vec2(12.9898, 78.233))) * 43758.5453);
	col = mix(col, vec3(noise), static_amount);
	float scan = 1.0 - scan_strength * (0.5 + 0.5 * sin(uv.y * 768.0 * 3.14159));
	float vignette = 1.0 - smoothstep(0.35, 0.95, length((uv - 0.5) * vec2(1.0, 1.15)));
	float roll = smoothstep(0.0, 0.08, fract(uv.y - TIME * 0.07)) * 0.05;
	float sheen = (1.0 - smoothstep(0.0, 1.0, length(uv - vec2(0.22, 0.12)) * 1.7)) * 0.07;
	ALBEDO = col * scan * mix(0.6, 1.0, vignette) * brightness + vec3(roll + sheen);
}
