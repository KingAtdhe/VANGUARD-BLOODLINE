class_name GraphicsQuality
extends RefCounted
## D-174p (owner: "a Low/Medium/High graphics setting, so weaker phones stay smooth"): one setting
## ("graphics_quality" in the save, Settings > Audio & Video) that scales every rendering cost the game has.
## Presentation only: combat runs on its fixed 60 Hz tick whatever this is (CLAUDE.md).
##
##                     Low            Medium (default)   High
##   anti-aliasing     off            MSAA 2x            MSAA 4x
##   texture filter    bilinear       anisotropic 4x     anisotropic 8x
##   3D render scale   0.8            1.0                1.0
##   shadows           off            2048, soft low     4096, soft medium
##   glow (bloom)      off            on                 on
##   fighter rim       x1.0           x1.15              x1.3      (fighter edge/rim light energy)
##   fire particles    x0.6           x1.0               x1.0      (flames per emitter)
## The baked ambient occlusion lives in the fighter textures (D-174p) and costs nothing at runtime, so it is on
## at every level.

enum Level { LOW, MEDIUM, HIGH }
const NAMES: Array[String] = ["Low", "Medium", "High"]
const DEFAULT: int = Level.MEDIUM


static func level() -> int:
	if OS.get_environment("GRAPHICS_QUALITY") != "":         # tools/renders: compare the levels
		return clampi(int(OS.get_environment("GRAPHICS_QUALITY")), 0, 2)
	return clampi(int(SaveManager.setting("graphics_quality")), 0, 2)


static func msaa(l: int = level()) -> Viewport.MSAA:
	return [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][l]


static func anisotropy(l: int = level()) -> Viewport.AnisotropicFiltering:
	return [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X][l]


static func render_scale(l: int = level()) -> float:
	return [0.8, 1.0, 1.0][l]


static func shadows(l: int = level()) -> bool:
	return l > Level.LOW


static func glow(l: int = level()) -> bool:
	return l > Level.LOW


static func rim_scale(l: int = level()) -> float:
	return [1.0, 1.15, 1.3][l]


static func particle_scale(l: int = level()) -> float:
	return [0.6, 1.0, 1.0][l]


## The window's viewport: anti-aliasing, texture filtering, render scale, the shadow atlas.
static func apply_viewport(vp: Viewport, l: int = level()) -> void:
	if vp == null:
		return
	vp.msaa_3d = msaa(l)
	vp.anisotropic_filtering_level = anisotropy(l)
	vp.scaling_3d_scale = render_scale(l)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	RenderingServer.directional_shadow_atlas_set_size(4096 if l == Level.HIGH else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if l == Level.HIGH else RenderingServer.SHADOW_QUALITY_SOFT_LOW)


## A scene's lights and environment: shadows on/off and tightened to the fight (crisper), glow on/off.
static func apply_scene(root_node: Node, l: int = level()) -> void:
	if root_node == null:
		return
	for n: Node in root_node.find_children("*", "DirectionalLight3D", true, false):
		var d := n as DirectionalLight3D
		if not d.has_meta("gq_shadow"):
			d.set_meta("gq_shadow", d.shadow_enabled)       # what the scene asked for
		d.shadow_enabled = bool(d.get_meta("gq_shadow")) and shadows(l)
		# D-174p lighting pass: the shadow map covered 40 m for a fight that lives inside ~8 m - the same texels
		# spread 5x thinner, so the fighters' shadows were soft and blocky; 14 m keeps them crisp
		d.directional_shadow_max_distance = minf(d.directional_shadow_max_distance, 14.0)
		d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if l == Level.LOW else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for n: Node in root_node.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (n as WorldEnvironment).environment
		if env == null:
			continue
		if not env.has_meta("gq_glow"):
			env.set_meta("gq_glow", env.glow_enabled)
		env.glow_enabled = bool(env.get_meta("gq_glow")) and glow(l)
