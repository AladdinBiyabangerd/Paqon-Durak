shader_type canvas_item;
render_mode unshaded;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 panel_size;
uniform bool animate_light = true;
uniform vec4 water = vec4(0.0);

void fragment() {
	vec2 ratio = panel_size / vec2(1024.0, 1536.0);
	vec2 extent = ratio / max(ratio.x, ratio.y);
	vec2 uv = UV * extent + (1.0 - extent) * vec2(0.36, 0.35);
	vec3 surface = texture(artwork, uv).rgb;
	if (animate_light) {
		float glow = smoothstep(0.4, 1.0, uv.x) * (1.0 - smoothstep(0.12, 0.42, uv.y));
		vec3 sunlight = vec3(1.0, 0.78, 0.55);
		surface += sunlight * glow * (0.012 + 0.012 * sin(TIME * 0.65));
		if (water.z > 0.0 && abs(uv.y - water.y) < water.w) {
			vec2 p = (uv - water.xy) / water.zw;
			float mask = 1.0 - smoothstep(0.16, 1.0, dot(p,p));
			float wave = sin(p.y * 45.0 + TIME * 2.5 + sin(p.x * 7.0 + TIME));
			float flash = sin(p.x * 19.0 + p.y * 14.0 - TIME * 1.9);
			surface += sunlight * mask * smoothstep(0.73, 1.0, wave) * (0.085 + 0.08 * flash);
		}
	}
	COLOR = vec4(surface, 1.0);
}
