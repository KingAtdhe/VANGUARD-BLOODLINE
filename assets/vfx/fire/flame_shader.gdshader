shader_type spatial;
// D-173f (owner: "stop using sprite cards for the flames - build the fire as a shader"): a flame drawn
// entirely by the shader on a small camera-facing quad. Two noise layers scroll upward (UVs computed in the
// vertex shader); one bends the flame sideways, the other eats into a soft vertical gradient mask, so the
// flame breaks into moving tongues with soft edges that never repeat. Colour by heat: white-yellow at the hot
// base -> orange -> deep red -> nothing at the tips. Additive, brightness capped per flame. The fragment does
// two texture reads and a few mixes: cheap on mobile.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float speed = 1.5;
uniform float intensity = 0.62;
// per flame: a random seed, its strength (0 = out, 1 = burning, >1 = the flare on impact), a turn of the
// flame in the screen plane (0 = tips up; the fireball points its tips backward)
instance uniform float seed = 0.0;
instance uniform float strength = 0.0;
instance uniform float roll = 0.0;

varying vec2 v_uv_bend;
varying vec2 v_uv_erode;

void vertex() {
	// face the camera, keep the node's scale, turn by roll
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 p = VERTEX.xy * sc;
	float c = cos(roll);
	float s = sin(roll);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(p, 0.0);
	float t = TIME * speed + seed * 13.0;
	// UV.y = 0 at the top: adding time to y moves the pattern toward the top (the flame rises)
	v_uv_bend = UV * vec2(0.7, 0.55) + vec2(seed * 0.37, t * 0.55);
	v_uv_erode = UV * vec2(1.3, 1.0) + vec2(seed * 0.71 + 0.5, t);
}

void fragment() {
	float h = 1.0 - UV.y;                                       // 0 at the base, 1 at the top
	float bend = (texture(noise_tex, v_uv_bend).r - 0.47) * 2.2;
	float erode = clamp((texture(noise_tex, v_uv_erode).g - 0.3) * 1.9, 0.0, 1.0);
	float x = abs((UV.x - 0.5) * 2.0 + bend * 0.45 * h);      // the tongues lean and sway more toward the top
	float width = mix(0.95, 0.18, h * h);                           // wide at the base, a point at the top
	float body = clamp(1.0 - x / width, 0.0, 1.0);
	body *= smoothstep(0.0, 0.14, h);                           // soft base, no hard bottom edge
	float heat = body * (1.3 - h) - erode * (0.15 + 0.8 * h); // the noise eats the flame from the tips down
	heat = clamp(heat * 2.4, 0.0, 1.0) * strength;
	vec3 red = vec3(0.55, 0.05, 0.01);
	vec3 orange = vec3(1.0, 0.40, 0.05);
	vec3 core = vec3(1.0, 0.82, 0.48);
	vec3 col = mix(red, orange, smoothstep(0.08, 0.45, heat));
	col = mix(col, core, smoothstep(0.62, 1.0, heat));
	ALBEDO = min(col * intensity, vec3(0.92));
	ALPHA = clamp(heat, 0.0, 1.0);
}
