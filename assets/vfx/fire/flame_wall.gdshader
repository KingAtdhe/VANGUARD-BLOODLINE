shader_type spatial;
// D-174j (owner: "the flames look like separate images and have no animation, they should not be separate"):
// the power-up column as ONE continuous wall of fire behind him, replacing D-173h's ten separate flame cards.
// A single camera-facing surface (a ring was tried: seen edge-on its sides squeezed every tongue into a thin
// vertical streak), pushed behind his body:
// - ~12 tongues across it (flame_noise.png: large soft blobs), each broken up inside by a finer, faster layer,
//   rising visibly (~1.6 m/s) and eaten away toward the top, so flames travel up and break off;
// - the column's outline narrows toward the top and its sides fade softly (no cut edges);
// - translucent red-orange (research: additive washes the reds out to white).
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float speed = 0.55;              // noise tiles per second
uniform float depth_push = 0.45;         // metres behind the node (his body stays in front)
uniform float opacity = 0.85;
instance uniform float strength = 0.0;
instance uniform float seed = 0.0;

void vertex() {
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 origin = MODEL_MATRIX[3] - vec4(INV_VIEW_MATRIX[2].xyz * depth_push, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], origin);
	VERTEX = vec3(VERTEX.xy * sc, 0.0);
}

void fragment() {
	float h = 1.0 - UV.y;                                            // 0 at the floor, 1 at the top
	float t = TIME * speed + seed;
	float bend = texture(noise_tex, vec2(UV.x * 0.8, UV.y * 0.35 + t * 0.4)).g - 0.5;
	float tall = texture(noise_tex, vec2(UV.x * 1.5 + bend * 0.2, UV.y * 0.75 + t)).r;
	float detail = texture(noise_tex, vec2(UV.x * 3.2 + 0.37, UV.y * 1.8 + t * 1.7)).g;
	// the column: wide at the floor, narrower at the top, soft sides
	float half_w = mix(0.92, 0.5, h);
	float env = 1.0 - smoothstep(half_w - 0.25, half_w, abs(UV.x - 0.5) * 2.0);
	float heat = smoothstep(0.3, 0.8, tall) * (1.2 - h) * (0.55 + 0.45 * detail) + (detail - 0.5) * 0.2 - 0.1;
	heat *= env * smoothstep(0.0, 0.08, h);
	heat = clamp(heat * 1.3, 0.0, 1.0) * clamp(strength, 0.0, 1.3);
	vec3 deep = vec3(0.32, 0.02, 0.0);
	vec3 red = vec3(0.8, 0.1, 0.02);
	vec3 orange = vec3(0.98, 0.36, 0.05);
	vec3 core = vec3(1.08, 0.72, 0.28);
	vec3 col = mix(deep, red, smoothstep(0.0, 0.3, heat));
	col = mix(col, orange, smoothstep(0.42, 0.78, heat));
	col = mix(col, core, smoothstep(0.88, 1.0, heat));
	ALBEDO = col;
	ALPHA = smoothstep(0.04, 0.6, heat) * opacity;
}
