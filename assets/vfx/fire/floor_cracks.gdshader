shader_type spatial;
// D-173h (owner's power-up picture: the floor cracks glow under him): glowing lava cracks on a floor quad
// around a fighter powering up. Contour lines of two noise layers make the cracks, pulsing, brightest near
// his feet and fading out to the edge. Additive.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
instance uniform float strength = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n1 = texture(noise_tex, UV * 1.6).r;
	float n2 = texture(noise_tex, UV * 3.3 + vec2(0.37, 0.71)).g;
	float c1 = 1.0 - smoothstep(0.0, 0.018, abs(n1 - 0.47));
	float c2 = (1.0 - smoothstep(0.0, 0.014, abs(n2 - 0.47))) * 0.7;
	float crack = max(c1, c2);
	float fall = 1.0 - smoothstep(0.25, 1.0, r);
	float pulse = 0.8 + 0.2 * sin(TIME * 7.0 + r * 9.0);
	// D-174g: the cracks brighter and the even glow between them weaker, so they read as lines of lava
	// (they were lost under the column's light); their cores reach just over 1 for the arena glow
	float glow = (crack * 1.7 + 0.10 * (1.0 - r)) * fall * strength * pulse;
	vec3 col = mix(vec3(0.6, 0.06, 0.0), vec3(1.15, 0.6, 0.15), crack);
	ALBEDO = col;
	ALPHA = clamp(glow, 0.0, 1.0);
}
