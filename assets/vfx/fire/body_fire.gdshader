shader_type spatial;
// D-174i (owner: "let the fire fully engulf his body ... only wear out after the ultimate is done"; research:
// fire on a character is drawn ON the mesh - world-space noise scrolling up the body, strongest at the
// silhouette (fresnel), translucent rather than additive so the reds stay red): an overlay pass on the
// fighter's own skinned mesh (GeometryInstance3D.material_overlay). The shell is pushed out a little along the
// normals and flickers, so tongues lick past the outline; the face is masked out (head_pos / face_radius).
// Cheap: one extra pass, three texture reads.
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float strength = 0.0;            // 0 = out, 1 = fully engulfed
uniform float grow = 0.012;              // metres the shell sits outside the skin
uniform float lick = 0.06;               // metres the tongues flicker out along the normals
uniform float speed = 1.4;
uniform vec3 head_pos = vec3(0.0, -100.0, 0.0);   // world position of the face (no fire there)
uniform float face_radius = 0.2;

varying vec3 v_world;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = texture(noise_tex, vec2(wp.x + wp.z, wp.y * 0.8 - TIME * speed * 0.35) * 1.7).r;
	float face = smoothstep(face_radius, face_radius + 0.12, distance(wp, head_pos));
	VERTEX += NORMAL * (grow + lick * n * n * strength) * face;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wp = v_world;
	float t = TIME * speed;
	// two upward-scrolling layers in world space (no UV seams), one bending the other
	vec2 p = vec2(wp.x * 0.8 + wp.z * 0.8, wp.y);
	float bend = texture(noise_tex, p * vec2(1.1, 0.7) + vec2(0.31, -t * 0.45)).g - 0.5;
	float n1 = texture(noise_tex, p * vec2(2.4, 1.3) + vec2(bend * 0.35, -t)).r;
	float n2 = texture(noise_tex, p * vec2(4.6, 2.6) + vec2(0.57, -t * 1.7)).g;
	float fres = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// strong at the outline (the fire wraps him), patchy flames across the front
	// the outline is broken up by the same rising noise, so it reads as tongues, not as a glowing stroke
	float heat = fres * fres * 1.3 * (0.35 + n1 * 1.1) + n1 * 0.8 + n2 * 0.4 - 0.62;
	heat = clamp(heat * 1.8, 0.0, 1.0);
	float face = smoothstep(face_radius, face_radius + 0.12, distance(wp, head_pos));
	heat *= face * strength;
	vec3 deep = vec3(0.35, 0.02, 0.0);
	vec3 red = vec3(0.85, 0.12, 0.02);
	vec3 orange = vec3(1.0, 0.42, 0.06);
	vec3 core = vec3(1.1, 0.78, 0.32);
	vec3 col = mix(deep, red, smoothstep(0.0, 0.3, heat));
	col = mix(col, orange, smoothstep(0.4, 0.75, heat));
	col = mix(col, core, smoothstep(0.88, 1.0, heat));
	ALBEDO = col;
	ALPHA = smoothstep(0.02, 0.6, heat) * 0.85;
}
