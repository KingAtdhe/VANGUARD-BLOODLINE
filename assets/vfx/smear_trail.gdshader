shader_type spatial;
// D-174s: the plain (not burning) strike smear (StrikeTrail, D-141). It was a StandardMaterial with vertex
// alpha only along its length, so its sides were hard straight edges - in the Mobile renderer they read as
// pale paper shards around the fists and feet (the owner's word for the old flame cards). Now soft across
// its width like the flame ribbon: opaque only on the centre line, nothing at the mesh edge.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float edge = across * across * (3.0 - 2.0 * across);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * edge * edge * smoothstep(0.0, 0.5, UV.y);
}
