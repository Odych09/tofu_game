shader_type spatial;

varying vec3 world;


void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	float plank = floor(world.z * 2.5);
	float shade = fract(sin(plank * 12.9898) * 43758.5453);
	float seam = smoothstep(0.0, 0.04, fract(world.z * 2.5));
	ALBEDO = mix(vec3(0.15, 0.08, 0.05), vec3(0.25, 0.14, 0.09), shade) * (0.7 + 0.3 * seam);
	ROUGHNESS = 0.5;
}
