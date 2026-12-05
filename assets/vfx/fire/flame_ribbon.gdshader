shader_type spatial;
// D-173f: the fire trail behind a burning fist or foot in a fast strike (a ribbon mesh, StrikeTrail).
// UV.x runs across the ribbon, UV.y from the old end (0) to the limb (1); COLOR.a fades with age (the mesh also
// thins toward the old end).
// D-174q (owner, batch 1 v6: "the kick flame trail: a ribbon/trail with soft edges that thins out toward the end,
// not separate jagged cards"): soft everywhere - the edges fall off smoothly across the ribbon (no cut line),
// the tail fades out over its first 60 %, the noise only thins the flame (never cuts it); blended, not added,
// so the reds stay red; white-yellow only right at the limb.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;

varying vec2 v_uv;

void vertex() {
	v_uv = UV * vec2(1.0, 1.6) + vec2(0.0, -TIME * 2.4);
}

void fragment() {
	// D-174q v6b: the v6 ribbon still saturated to a solid bar with a thin fade at its edges (heat was gained
	// x1.6 and alpha hit 1 a third of the way in). Now the opacity falls off from the centre line all the way
	// to the edge (no flat plateau, no visible boundary), the tail fades over 70 %, and the noise breaks the
	// body into licks without ever cutting it.
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;                  // 1 on the centre line, 0 at the mesh edge
	float edge = across * across * (3.0 - 2.0 * across);          // smooth all the way out, 0 slope at the edge
	edge *= edge;
	float tail = smoothstep(0.0, 0.7, UV.y);                      // thins out toward the old end
	float n = texture(noise_tex, v_uv).g;
	float body = edge * tail * COLOR.a;
	float heat = clamp(body * (0.55 + 0.75 * n), 0.0, 1.0);
	vec3 col = mix(vec3(0.55, 0.05, 0.0), vec3(1.0, 0.4, 0.06), smoothstep(0.05, 0.45, heat));
	col = mix(col, vec3(1.0, 0.75, 0.35), smoothstep(0.55, 0.9, heat) * UV.y);
	ALBEDO = col;
	ALPHA = clamp(heat * 1.15, 0.0, 0.9);
}
