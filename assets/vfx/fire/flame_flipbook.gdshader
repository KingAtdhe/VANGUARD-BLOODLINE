shader_type spatial;
// D-174l (owner: "the fire still does not look alive, it looks like an image/gif, it needs to be a professional
// animation fire"; chose the simulated flipbook): one flame particle. Plays fire_flipbook.png (64 frames of a
// baked fluid simulation, tools/vfx/gen_fire_flipbook.py) on a camera-facing quad, blending each frame into the
// next so the motion is smooth. Every particle has its own start frame, speed, rotation, size and fade
// (CPUParticles3D: INSTANCE_CUSTOM.x = angle, .z = animation phase, COLOR = colour ramp), and rises and drifts
// on its own, so the fire never repeats as one picture. `depth_push` moves it away from the camera (the column
// burns behind his body; body flames 0). Translucent, not additive: the reds stay red.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float depth_push = 0.0;
uniform float frames_h = 8.0;
uniform float frames_v = 8.0;
uniform float glow = 1.15;               // the hottest cores go a little over 1 so the arena glow catches them

varying float v_frame;

void vertex() {
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	float a = INSTANCE_CUSTOM.x * 0.35;                // a gentle lean, never upside-down flames
	vec2 p = VERTEX.xy * sc;
	p = vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y);
	vec4 origin = MODEL_MATRIX[3] - vec4(INV_VIEW_MATRIX[2].xyz * depth_push, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], origin);
	VERTEX = vec3(p, 0.0);
	v_frame = fract(INSTANCE_CUSTOM.z) * frames_h * frames_v;
}

vec4 frame_at(float f, vec2 uv) {
	float h = mod(f, frames_h);
	float v = floor(f / frames_h);
	return texture(atlas, (uv + vec2(h, v)) / vec2(frames_h, frames_v));
}

void fragment() {
	float total = frames_h * frames_v;
	float f0 = floor(v_frame);
	float f1 = mod(f0 + 1.0, total);
	vec4 c = mix(frame_at(f0, UV), frame_at(f1, UV), fract(v_frame));
	ALBEDO = c.rgb * COLOR.rgb * mix(1.0, glow, smoothstep(0.75, 1.0, c.g));
	ALPHA = c.a * COLOR.a;
}
