shader_type spatial;
// D-174s: the fireball's heart - a camera-facing soft ball of heat (white-yellow centre, orange, deep red rim,
// fully transparent well inside the quad's edges: no straight edge anywhere) that the flipbook flames burn around.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float glow = 1.2;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;                                   // 0 centre, 1 at the inscribed circle
	float n = texture(noise_tex, UV * 1.3 + vec2(TIME * 0.9, -TIME * 1.7)).g;
	float rr = r * (0.85 + 0.3 * n);                             // a ragged, living rim
	float heat = 1.0 - smoothstep(0.0, 0.85, rr);
	vec3 col = mix(vec3(0.6, 0.06, 0.0), vec3(1.0, 0.45, 0.06), smoothstep(0.05, 0.45, heat));
	col = mix(col, vec3(1.0, 0.9, 0.65), smoothstep(0.55, 0.95, heat));
	ALBEDO = col * mix(1.0, glow, smoothstep(0.7, 1.0, heat));
	ALPHA = smoothstep(0.0, 0.5, heat) * 0.95;
}
