shader_type spatial;
// D-174i (research: heat distortion is what sells fire as hot air, keep it subtle): a camera-facing quad behind
// the power-up column that redraws the scene behind it slightly wobbled by upward-scrolling noise. Pushed away
// from the camera like the column, so the fighter (opaque) stays in front of it. Soft edges, weak offset.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float depth_push = 0.9;
uniform float amount = 0.006;            // screen-space offset at full strength
instance uniform float strength = 0.0;

void vertex() {
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 origin = MODEL_MATRIX[3] - vec4(INV_VIEW_MATRIX[2].xyz * depth_push, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], origin);
	VERTEX = vec3(VERTEX.xy * sc, 0.0);
}

void fragment() {
	float n1 = texture(noise_tex, UV * vec2(2.0, 1.2) + vec2(0.0, TIME * 0.9)).r - 0.5;
	float n2 = texture(noise_tex, UV * vec2(3.7, 2.1) + vec2(0.4, TIME * 1.6)).g - 0.5;
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x) * smoothstep(0.0, 0.2, 1.0 - UV.y)
			* smoothstep(1.0, 0.6, 1.0 - UV.y);
	float s = clamp(strength, 0.0, 1.0) * edge;
	vec2 off = vec2(n1, n2 + n1 * 0.5) * amount * s;
	ALBEDO = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	ALPHA = s;
}
