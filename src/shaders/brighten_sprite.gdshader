shader_type canvas_item;

uniform float brightness : hint_range(-0.5, 0.5, 0.01) = 0.14;
uniform float gain : hint_range(0.5, 2.0, 0.02) = 1.18;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 lifted = clamp(tex.rgb * gain + vec3(brightness), 0.0, 1.0);
	COLOR = vec4(lifted, tex.a);
}
