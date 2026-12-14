shader_type spatial;

varying vec3 world;


void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	float stripe = step(0.5, fract((world.x + world.z) * 4.0));
	vec3 col = mix(vec3(0.3, 0.27, 0.16), vec3(0.25, 0.22, 0.13), stripe);
	col *= 1.0 - 0.45 * smoothstep(1.6, 0.0, world.y);
	vec3 wood = vec3(0.22, 0.11, 0.08) * (0.92 + 0.08 * sin((world.x + world.z) * 70.0));
	col = mix(col, wood, step(world.y, 0.95));
	col = mix(col, vec3(0.12, 0.07, 0.05), step(abs(world.y - 0.95), 0.03));
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
