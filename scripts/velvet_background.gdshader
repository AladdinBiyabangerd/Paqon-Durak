shader_type canvas_item;
render_mode unshaded;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 panel_size;
uniform bool animate_light = true;

void fragment() {
	vec2 ratio = panel_size / vec2(1024.0, 1536.0);
	vec2 extent = ratio / max(ratio.x, ratio.y);
	vec2 uv = UV * extent + (1.0 - extent) * vec2(0.36, 0.35);
	vec3 surface = texture(artwork, uv).rgb;
	if (animate_light) {
		float glow = smoothstep(0.4, 1.0, uv.x) * (1.0 - smoothstep(0.12, 0.42, uv.y));
		surface += vec3(1.0, 0.78, 0.55) * glow * (0.012 + 0.012 * sin(TIME * 0.65));
	}
	COLOR = vec4(surface, 1.0);
}
