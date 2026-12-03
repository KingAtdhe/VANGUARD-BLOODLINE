shader_type spatial;
// D-173c (owner: "flat photo sprites on cards ... white blow-out where they overlap"): flames from the
// procedural atlas (tools/art/make_flame_atlas.py: 4 variants x 8 looping frames, soft edges, transparent
// borders). Each particle picks its own variant (instance id) and start frame; its colour runs over its life
// white-yellow core -> orange -> deep red -> dark smoke. Premultiplied alpha with a capped brightness, so
// overlapping flames saturate to orange-yellow instead of blowing out to white.
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform int cols = 8;
uniform int rows = 4;
uniform float fps = 16.0;
uniform float intensity = 1.0;
uniform float smoke = 0.0;        // 1 = the smoke layer (dark, no glow)

varying float v_life;
varying float v_variant;
varying float v_start;

void vertex() {
	mat4 mat_world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mat_world = mat_world * mat4(vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	float h = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	v_variant = floor(h * float(rows));
	v_start = floor(fract(h * 7.31) * float(cols));
	v_life = INSTANCE_CUSTOM.y;
	// a flame grows over its first moments, shrinks as it burns out (also the mesh's scale curve)
	VERTEX *= mix(0.55, 1.0, smoothstep(0.0, 0.2, v_life)) * mix(1.0, 0.5, smoothstep(0.6, 1.0, v_life));
}

vec4 cell(float f, vec2 uv) {
	float fr = mod(f, float(cols));
	return texture(atlas, vec2((fr + uv.x) / float(cols), (v_variant + uv.y) / float(rows)));
}

void fragment() {
	float t = v_start + v_life * fps * 0.6 + TIME * fps * 0.4;
	float f0 = floor(t);
	float heat = mix(cell(f0, UV).a, cell(f0 + 1.0, UV).a, smoothstep(0.0, 1.0, fract(t)));
	float life = v_life;
	vec3 col;
	if (smoke > 0.5) {
		col = vec3(0.07, 0.05, 0.05);
	} else {
		vec3 core = vec3(1.0, 0.92, 0.62);
		vec3 orange = vec3(1.0, 0.45, 0.08);
		vec3 red = vec3(0.55, 0.05, 0.02);
		vec3 dark = vec3(0.12, 0.05, 0.04);
		col = mix(core, orange, smoothstep(0.0, 0.35, life));
		col = mix(col, red, smoothstep(0.35, 0.7, life));
		col = mix(col, dark, smoothstep(0.7, 1.0, life));
		col = mix(col, core, smoothstep(0.75, 1.0, heat) * (1.0 - life) * 0.6);   // the hot heart stays bright
	}
	float fade = (1.0 - smoothstep(0.55, 1.0, life)) * smoothstep(0.0, 0.08, life);
	float a = clamp(heat * fade * COLOR.a, 0.0, 1.0);
	if (smoke > 0.5) {
		a *= 0.45;
		ALBEDO = col * a;
		ALPHA = a;
	} else {
		// premultiplied: emitted light (capped) and a lower coverage, so overlaps stay fire-coloured
		ALBEDO = min(col * intensity, vec3(0.95)) * a;
		ALPHA = a * 0.35;
	}
}
