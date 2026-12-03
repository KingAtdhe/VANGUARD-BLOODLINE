shader_type spatial;
// D-173f: the fire trail behind a burning fist or foot in a fast strike (a ribbon mesh, StrikeTrail).
// UV.x runs across the ribbon, UV.y from the old end (0) to the limb (1); COLOR.a fades with age. Scrolling
// noise eats the ribbon into flame tongues; colour white-yellow at the limb -> orange -> deep red at the tail.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float intensity = 0.8;

varying vec2 v_uv;

void vertex() {
	v_uv = UV * vec2(1.0, 1.6) + vec2(0.0, -TIME * 2.4);
}

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float n = texture(noise_tex, v_uv).g;
	float heat = clamp((across * 1.4 - (1.0 - n) * 0.9) * COLOR.a * 1.8, 0.0, 1.0);
	vec3 col = mix(vec3(0.55, 0.05, 0.01), vec3(1.0, 0.40, 0.05), smoothstep(0.1, 0.5, heat));
	col = mix(col, vec3(1.0, 0.82, 0.48), smoothstep(0.65, 1.0, heat) * UV.y);
	ALBEDO = min(col * intensity, vec3(0.92));
	ALPHA = heat;
}
