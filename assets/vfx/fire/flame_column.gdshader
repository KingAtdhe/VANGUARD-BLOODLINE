shader_type spatial;
// D-174g (owner: "review the fire effect"; the power-up column read as a flat yellow-white wall that washed
// him out): the power-up column's own flame. Same moving-tongue shape as flame_shader.gdshader, but
// - blended normally (alpha), not added: ten overlapping column flames build up a deep red-orange fire with
//   dark gaps instead of summing to white;
// - pushed `depth_push` metres away from the camera, so his body stays in front of the column (it burns
//   behind and around him, not over him);
// - red-orange by heat, yellow only at the hottest cores (her picture); the narrower base keeps the flame
//   off the quad's edges (no hard vertical line).
// Cheap on mobile: two texture reads, a few mixes.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float speed = 1.1;
uniform float depth_push = 0.55;
uniform float opacity = 0.9;
uniform float hot_boost = 1.12;          // the hottest cores go a little over 1 so the arena glow catches them
instance uniform float seed = 0.0;
instance uniform float strength = 0.0;
instance uniform float roll = 0.0;
instance uniform float speed_k = 1.0;   // D-174i: big slow and small fast flames mixed (research: vary scale and speed)

varying vec2 v_uv_bend;
varying vec2 v_uv_erode;
varying vec2 v_uv_gap;

void vertex() {
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 p = VERTEX.xy * sc;
	float c = cos(roll);
	float s = sin(roll);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	// face the camera, and sit depth_push metres further from it than the node (behind his body)
	vec4 origin = MODEL_MATRIX[3] - vec4(INV_VIEW_MATRIX[2].xyz * depth_push, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], origin);
	VERTEX = vec3(p, 0.0);
	float t = TIME * speed * speed_k + seed * 13.0;
	v_uv_bend = UV * vec2(0.7, 0.55) + vec2(seed * 0.37, t * 0.55);
	v_uv_erode = UV * vec2(1.3, 1.0) + vec2(seed * 0.71 + 0.5, t);
	v_uv_gap = UV * vec2(1.0, 0.75) + vec2(seed * 0.23 + 0.1, t * 0.9);
}

void fragment() {
	float h = 1.0 - UV.y;                                       // 0 at the base, 1 at the top
	float bend = (texture(noise_tex, v_uv_bend).r - 0.47) * 2.2;
	float erode = clamp((texture(noise_tex, v_uv_erode).g - 0.3) * 1.9, 0.0, 1.0);
	float gap = texture(noise_tex, v_uv_gap).r;
	float x = abs((UV.x - 0.5) * 2.0 + bend * 0.40 * h);
	float width = mix(0.72, 0.14, h * h);                          // stays well inside the quad: no cut edge
	float body = clamp(1.0 - x / width, 0.0, 1.0);
	body *= smoothstep(0.0, 0.18, h);
	float heat = body * (1.25 - h) - erode * (0.2 + 0.85 * h);
	heat -= smoothstep(0.45, 0.75, gap) * 0.35 * (0.4 + h);         // dark gaps between the tongues
	heat = clamp(heat * 1.5, 0.0, 1.0) * min(strength, 1.3);
	vec3 deep = vec3(0.32, 0.02, 0.0);
	vec3 red = vec3(0.78, 0.10, 0.02);
	vec3 orange = vec3(0.95, 0.32, 0.04);
	vec3 core = vec3(1.0, 0.72, 0.28);
	vec3 col = mix(deep, red, smoothstep(0.0, 0.35, heat));
	col = mix(col, orange, smoothstep(0.45, 0.8, heat));
	col = mix(col, core * hot_boost, smoothstep(0.9, 1.0, heat));
	ALBEDO = col;
	// soft edges: the outer tongues fade out instead of ending on a cut line
	ALPHA = clamp(smoothstep(0.0, 0.75, heat) * opacity, 0.0, 1.0);
}
