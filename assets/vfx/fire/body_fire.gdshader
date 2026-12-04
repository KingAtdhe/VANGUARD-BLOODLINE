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
uniform float lick = 0.08;               // metres the tongues flicker out along the normals
uniform float speed = 0.5;              // D-174j: noise tiles per second (~1.5 m/s up his body)
uniform vec3 head_pos = vec3(0.0, -100.0, 0.0);   // world position of the face (no fire there)
uniform float face_radius = 0.2;

varying vec3 v_world;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// D-174j: flame_noise.png (large soft blobs, full contrast); world metres -> tiles: ~0.23 m wide, ~0.4 m tall
	vec2 p = vec2((wp.x + wp.z) * 0.55, wp.y * 0.32 - TIME * speed);
	float n = texture(noise_tex, p).r;
	float face = smoothstep(face_radius, face_radius + 0.12, distance(wp, head_pos));
	VERTEX += NORMAL * (grow + lick * smoothstep(0.4, 1.0, n) * strength) * face;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wp = v_world;
	float t = TIME * speed;
	// world space (no UV seams); tongues travel up his body and are bent sideways by a slower layer
	vec2 p = vec2((wp.x + wp.z) * 0.55, wp.y * 0.32);
	float bend = texture(noise_tex, p * vec2(0.5, 0.6) + vec2(0.31, -t * 0.4)).g - 0.5;
	float n1 = texture(noise_tex, p + vec2(bend * 0.25, -t)).r;                      // the flames
	float n2 = texture(noise_tex, p * vec2(2.0, 1.8) + vec2(0.57, -t * 1.8)).g;       // small fast licks
	float fres = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// D-174j: the fire burns mainly round his outline (it wraps him); across the front only the hottest small
	// patches show - solid coverage there read as paint. Detail noise breaks every flame up inside.
	float detail = 0.45 + 0.55 * n2;
	float flame = smoothstep(0.5, 0.92, n1) * detail;
	float rim = smoothstep(0.35, 0.85, fres);
	float heat = flame * (0.35 + 1.15 * rim) + rim * 0.22 * n2 - 0.06;
	heat = clamp(heat * 1.35, 0.0, 1.0);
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
	ALPHA = smoothstep(0.04, 0.7, heat) * 0.85;
}
