shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// Fake volumetric beam (searchlight, stage-light shaft): an open cone that
// fades towards its far end and towards its silhouette edges. Cheap on phones.
uniform vec4 color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float strength = 0.08;
// UV.y runs along the cone; which end is the source:
uniform bool source_at_top = true;

void fragment() {
	float along = source_at_top ? UV.y : 1.0 - UV.y;
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.5);
	// D-174r (owner, v7: "the whole image is hazy/washed out ... grey blacks, faded colours"): the fighters stand
	// inside these beams, so the camera looks through them across the whole middle of the screen. The
	// Compatibility renderer (every video before v6) drew them at ~1/35 of what the Mobile renderer (the phone)
	// draws - measured on the same fight-start still: +0.5 vs +17 on the 0-255 scale, averaged. Scaled to
	// match the look she approved; `strength` keeps its meaning relative to the other arenas.
	const float MOBILE_SCALE = 0.03;
	ALBEDO = color.rgb * strength * MOBILE_SCALE * (1.0 - along) * edge;
}
