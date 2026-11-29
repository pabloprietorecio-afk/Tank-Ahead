class_name PcGraphics
extends RefCounted
## Perfil gráfico de la versión de PC (renderizador Forward+). En el móvil no hace nada.
##
## BAJA: como el móvil, a 3/4 de resolución reescalada con FSR (ordenadores sin tarjeta gráfica).
## MEDIA: resolución completa, sombras más finas y lejanas, oclusión ambiental y suavizado SMAA.
## ALTA: además, luz rebotada (SSIL), sombras de 4096 en 4 tramos hasta 260 m y MSAA 4x.

## Por calidad: escala 3D, tamaño del mapa de sombras, distancia de sombras, tramos.
const SCALE: Array[float] = [0.75, 1.0, 1.0]
const SHADOW_SIZE: Array[int] = [2048, 4096, 4096]
const SHADOW_DISTANCE: Array[float] = [130.0, 190.0, 260.0]


static func quality() -> int:
	GameSettings.ensure_loaded()
	# Capturas de comparación: `-- --pc-graphics --pc-quality=2`.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pc-quality="):
			return clampi(int(arg.get_slice("=", 1)), 0, 2)
	return GameSettings.pc_quality


## Ajustes de la ventana y del servidor de render (resolución, suavizado, sombras).
static func apply_viewport(viewport: Viewport) -> void:
	if not PcBuild.graphics() or viewport == null:
		return
	var q: int = quality()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if SCALE[q] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = SCALE[q]
	viewport.msaa_3d = Viewport.MSAA_4X if q == 2 else Viewport.MSAA_2X if q == 1 else Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q >= 1 else Viewport.SCREEN_SPACE_AA_FXAA
	# Menos saltos de detalle con la distancia: en PC sobra potencia para los modelos completos.
	viewport.mesh_lod_threshold = 1.0 if q == 0 else 0.5
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if q == 0 else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if q == 0 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)


## Efectos de pantalla del entorno de la batalla.
static func apply_environment(env: Environment) -> void:
	if not PcBuild.graphics() or env == null:
		return
	var q: int = quality()
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_enabled = q == 2
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if q == 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)


## El sol: sombras en más tramos y más lejos.
static func apply_sun(sun: DirectionalLight3D) -> void:
	if not PcBuild.graphics() or sun == null:
		return
	var q: int = quality()
	sun.directional_shadow_max_distance = SHADOW_DISTANCE[q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.0 if q == 2 else 1.2


## Lo aplica todo a la escena actual (al cambiar la calidad desde el menú de pausa).
static func apply_scene(tree: SceneTree) -> void:
	apply_viewport(tree.root)
	var scene: Node = tree.current_scene
	if scene == null:
		return
	apply_sun(scene.get_node_or_null("Sun") as DirectionalLight3D)
	for node in scene.find_children("*", "WorldEnvironment", false, false):
		apply_environment((node as WorldEnvironment).environment)
