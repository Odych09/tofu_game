shader_type canvas_item;

uniform float speed = 0.5;
uniform float band_scale = 1.2;
uniform float saturation = 0.8;

vec3 hsv_to_rgb(vec3 color) {
	vec4 constants = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 point = abs(fract(color.xxx + constants.xyz) * 6.0 - constants.www);
	return color.z * mix(constants.xxx, clamp(point - constants.xxx, 0.0, 1.0), color.y);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float brightness = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	float hue = fract(TIME * speed + UV.y * band_scale + UV.x * 0.4);
	vec3 rainbow = hsv_to_rgb(vec3(hue, saturation, clamp(brightness * 1.1 + 0.12, 0.0, 1.0)));
	float amount = smoothstep(0.2, 0.5, brightness);
	COLOR = vec4(mix(base.rgb, rainbow, amount), base.a) * COLOR;
}
