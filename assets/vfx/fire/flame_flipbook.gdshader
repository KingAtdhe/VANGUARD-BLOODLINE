shader_type spatial;
// D-174l (owner: "the fire still does not look alive, it looks like an image/gif, it needs to be a professional
// animation fire"; chose the simulated flipbook): one flame particle. Plays fire_flipbook.png (64 frames of a
// baked fluid simulation, tools/vfx/gen_fire_flipbook.py) on a camera-facing quad, blending each frame into the
// next so the motion is smooth. Every particle has its own start frame, speed, rotation, size and fade
// (CPUParticles3D: INSTANCE_CUSTOM.x = angle, .z = animation phase, COLOR = colour ramp). `depth_push` moves it
// away from the camera. Translucent, not additive: the reds stay red.
// D-174q (owner, batch 1 v6: "sharp straight edges and triangle shapes where the flame cards are cut off,
// especially where they cross his arm/leg - like paper shards"):
// - no alpha clip anywhere: real alpha with a soft radial falloff, so every card is fully transparent well
//   before its edges (the flame image alone reached the card edge after a turn);
// - soft particles: the flame fades out over `soft_dist` m as it nears the surface behind it (his arm or leg),
//   instead of being sliced by it.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform float depth_push = 0.0;
uniform float frames_h = 8.0;
uniform float frames_v = 8.0;
uniform float glow = 1.15;               // the hottest cores go a little over 1 so the arena glow catches them
uniform float soft_dist = 0.2;           // metres over which a flame fades into the surface behind it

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
	// soft radial falloff (an ellipse a little taller than wide): zero well inside the card's edges
	vec2 q = (UV - vec2(0.5, 0.55)) * vec2(2.0, 1.8);
	float radial = 1.0 - smoothstep(0.45, 0.95, length(q));
	// soft particles: scene depth behind this fragment vs the fragment's own depth (view space, metres)
	float scene_z = texture(depth_tex, SCREEN_UV).r;
	vec4 sv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_z, 1.0);
	float scene_d = -sv.z / sv.w;
	float soft = clamp((scene_d - (-VERTEX.z)) / soft_dist, 0.0, 1.0);
	ALBEDO = c.rgb * COLOR.rgb * mix(1.0, glow, smoothstep(0.75, 1.0, c.g));
	ALPHA = c.a * COLOR.a * radial * soft;
}
