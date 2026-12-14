shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float speed = 2.2;
uniform float amount = 0.18;

void fragment() {
	vec2 uv = UV;
	uv.x += sin(uv.y * 26.0 + TIME * speed) * amount * uv.y;
	vec4 c = texture(TEXTURE, uv);
	float flick = 0.85 + 0.15 * sin(TIME * 3.1 + uv.y * 9.0);
	COLOR = vec4(c.rgb, c.a * flick * 0.7) * COLOR;
}
