shader_type canvas_item;
render_mode unshaded;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 felt : source_color;
uniform vec2 panel_size = vec2(392.0, 506.0);
uniform bool animate_light = true;
uniform vec2 table_center;
uniform vec2 table_radii;
uniform vec4 wood : source_color;
uniform vec4 rim : source_color;
uniform vec4 velvet : source_color;

float oval(vec2 point, vec2 radii) {
	return length(point / radii);
}

vec3 draw_table(vec3 backdrop, vec2 local, float weave_fade) {
	float shadow = oval(local - vec2(0.0, 24.0), table_radii + vec2(8.0, 11.0));
	backdrop *= 1.0 - 0.68 * (1.0 - smoothstep(0.72, 1.07, shadow));

	float side = oval(local - vec2(0.0, 8.0), table_radii);
	float apron_light = clamp(0.77 - local.x / 650.0, 0.42, 1.06);
	vec3 apron = wood.rgb * apron_light;
	float lower_bead = smoothstep(0.95, 0.982, side) * (1.0 - smoothstep(0.982, 1.0, side));
	apron = mix(apron, rim.rgb * 0.57, lower_bead * 0.58);
	backdrop = mix(backdrop, apron, 1.0 - smoothstep(0.983, 1.0, side));

	float top = oval(local, table_radii);
	if (top >= 1.007) {
		return backdrop;
	}
	float woodgrain = sin(local.y * 1.9 + sin(local.x * 0.021) * 2.0) * 0.035;
	float warm_edge = clamp(0.47 - local.y / 265.0 - local.x / 530.0 + woodgrain, 0.17, 0.95);
	vec3 surface = mix(wood.rgb, rim.rgb, warm_edge);
	float reflection = exp(-pow((local.x + 74.0) / 125.0, 2.0)) *
		smoothstep(0.85, 0.98, top) * (1.0 - smoothstep(0.98, 1.002, top));
	surface += 0.20 * rim.rgb * reflection;
	float outside_bead = smoothstep(0.958, 0.981, top) * (1.0 - smoothstep(0.981, 0.997, top));
	surface = mix(surface, rim.rgb, outside_bead * 0.8);

	float cloth = oval(local, table_radii - vec2(14.0, 11.0));
	float weave = sin(local.x * 1.55) * sin(local.y * 1.72) * 0.037 * weave_fade;
	weave += sin((local.x + local.y * 0.56) * 0.38) * 0.008;
	float shade = 0.81 + 0.35 * max(0.0, 1.0 - oval(local + vec2(58.0, 29.0), table_radii)) + weave;
	vec3 felt_surface = velvet.rgb * shade;
	float stitching = smoothstep(0.921, 0.938, cloth) * (1.0 - smoothstep(0.941, 0.954, cloth));
	felt_surface = mix(felt_surface, rim.rgb * 0.62, stitching * 0.56);
	surface = mix(surface, felt_surface, 1.0 - smoothstep(0.983, 0.998, cloth));
	return mix(backdrop, surface, 1.0 - smoothstep(0.995, 1.007, top));
}

void fragment() {
	vec2 point = UV * panel_size;
	const float corner_radius = 36.0;
	vec2 inset = abs(point - panel_size * 0.5) - panel_size * 0.5 + vec2(corner_radius);
	float corner = length(max(inset, vec2(0.0))) + min(max(inset.x, inset.y), 0.0) - corner_radius;
	float silhouette = 1.0 - smoothstep(-1.0, 0.0, corner);

	vec3 scene = texture(artwork, UV).rgb;
	// Preserve the label contrast near the two profiles.
	float top = 1.0 - smoothstep(0.12, 0.32, UV.y);
	float bottom = smoothstep(0.74, 0.98, UV.y);
	vec3 table_color = mix(scene, felt.rgb, 0.26 + 0.35 * max(top, bottom));

	if (animate_light) {
		vec2 lantern_offset = (UV - vec2(0.21, 0.44)) * vec2(1.6, 1.0);
		vec2 stone_offset = (UV - vec2(0.81, 0.40)) * vec2(1.6, 1.0);
		float lantern = max(0.0, 1.0 - 28.0 * dot(lantern_offset, lantern_offset));
		float stone = max(0.0, 1.0 - 12.0 * dot(stone_offset, stone_offset));
		float breathe = 0.5 + 0.5 * sin(TIME * 0.84);
		float light = lantern * lantern * breathe + stone * stone * (1.0 - breathe) * 0.48;
		table_color += vec3(0.115, 0.056, 0.016) * light;
	}
	vec2 table_local = point - table_center;
	vec2 weave_footprint = fwidth(table_local) * vec2(1.55, 1.72);
	float weave_fade = 1.0 - smoothstep(1.2, 3.14, max(weave_footprint.x, weave_footprint.y));
	if (table_local.y > -table_radii.y && table_local.y < table_radii.y + 72.0) {
		table_color = draw_table(table_color, table_local, weave_fade);
	}
	COLOR = vec4(table_color, silhouette);
}
