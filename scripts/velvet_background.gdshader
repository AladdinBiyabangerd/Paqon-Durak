shader_type canvas_item;
render_mode unshaded;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D settings_mask : filter_linear, repeat_disable;
uniform vec2 panel_size;
uniform bool animate_light = true;
uniform vec4 water = vec4(0.0);

// Only the default Baku art has this rim, cloth, tea and baklava layout.
// Shop backgrounds use their original framing and reflection coordinates.
uniform bool baku = false;
uniform vec4 felt_center : source_color;
uniform vec4 felt_edge : source_color;
uniform vec2 cup_anchor;
const vec2 SOURCE_SIZE = vec2(1024.0, 1536.0);

vec3 felt(vec2 point, float luminance) {
	float radius = length((point - vec2(0.5, 0.585)) * vec2(1.42, 1.92));
	vec3 base = mix(felt_center.rgb, felt_edge.rgb, smoothstep(0.0, 0.77, radius));
	float grain = fract(52.982 * fract(dot(floor(point * panel_size), vec2(0.06711056, 0.00583715))));
	return (base + (grain - 0.5) * 0.017) * luminance;
}

// Project the two place settings separately so the clock fits between them.
vec3 settings_on_felt(vec2 point, float v, vec3 surface) {
	bool left_side = point.x < 0.5;
	float target = left_side ? cup_anchor.x : 1.0 - cup_anchor.x;
	float offset = (point.x - target) * 1.815 * panel_size.x / panel_size.y;
	vec2 uv = vec2((left_side ? 0.2637 : 0.717) + offset, v);
	vec2 p = uv * SOURCE_SIZE;
	// RG and BA store mask and shadow for each place setting at 2x density.
	vec2 local = p - vec2(left_side ? 110.0 : 574.0, 430.0);
	if (local.x < 0.0 || local.x >= 320.0) {
		return surface;
	}
	vec4 masks = textureLod(settings_mask, local / vec2(320.0, 192.0), 0.0);
	float mask = left_side ? masks.r : masks.b;
	surface *= mix(0.35, 1.0, left_side ? masks.g : masks.a);
	return mix(surface, textureLod(artwork, uv, 0.0).rgb, mask);
}

vec3 terrace(vec2 point, vec2 uv, vec3 surface) {
	if (uv.y < 0.0) {
		return textureLod(artwork, vec2(uv.x, min(0.009, -uv.y * 0.15)), 0.0).rgb * (1.0 + uv.y * 3.0);
	}
	vec2 p = uv * SOURCE_SIZE;
	if (p.y < 430.0 || p.y > 1301.0) {
		return surface;
	}
	// Sample the opposite rim underneath the original glass lip.
	if (abs(p.x - 270.0) < 48.0 && p.y < 465.0) {
		surface = textureLod(artwork, vec2(1.0 - uv.x, uv.y), 0.0).rgb;
	}
	float x = abs(uv.x * 2.0 - 1.0);
	float top = 433.0 + 63.0*x*x + 33.0*x*x*x*x;
	float bottom = 1298.0 - 74.0*x*x - 11.0*x*x*x*x;
	float mask = smoothstep(top - 2.0, top + 2.0, p.y) * (1.0 - smoothstep(bottom - 2.0, bottom + 2.0, p.y));
	float pattern = clamp((surface.g - 0.795) * 1.75 + 0.995, 0.29, 1.17);
	float light = mix(0.992, pattern, smoothstep(596.0, 661.0, p.y));
	surface = mix(surface, felt(point, light), mask);
	if (p.y < 620.0) {
		surface = settings_on_felt(point, uv.y, surface);
	}
	return surface;
}

void fragment() {
	vec2 ratio = panel_size / SOURCE_SIZE;
	vec2 extent = ratio / max(ratio.x, ratio.y);
	vec2 uv = UV * extent + (1.0 - extent) * vec2(0.36, 0.35);
	if (baku) {
		uv = vec2(0.5 + (UV.x - 0.5) * 0.94, UV.y * 1.04 - 0.058);
	}
	vec3 surface = texture(artwork, uv).rgb;
	if (baku) {
		surface = terrace(UV, uv, surface);
	}
	if (animate_light && uv.y < max(0.42, water.y + water.w)) {
		float glow = smoothstep(0.4, 1.0, uv.x) * (1.0 - smoothstep(0.12, 0.42, uv.y));
		vec3 sunlight = vec3(1.0, 0.78, 0.55);
		if (glow > 0.0) { surface += sunlight * glow * (0.012 + 0.012 * sin(TIME * 0.65)); }
		if (water.z > 0.0 && abs(uv.x - water.x) < water.z && abs(uv.y - water.y) < water.w) {
			vec2 p = (uv - water.xy) / water.zw;
			float mask = 1.0 - smoothstep(0.16, 1.0, dot(p,p));
			float wave = sin(p.y * 45.0 + TIME * 2.5 + sin(p.x * 7.0 + TIME));
			float flash = sin(p.x * 19.0 + p.y * 14.0 - TIME * 1.9);
			surface += sunlight * mask * smoothstep(0.73, 1.0, wave) * (0.085 + 0.08 * flash);
		}
	}
	COLOR = vec4(surface, 1.0);
}
