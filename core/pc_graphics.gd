class_name PcGraphics
extends RefCounted
## Perfil gráfico de la versión de PC. En el móvil no hace nada.
##
## MÍNIMA y BAJA usan el renderizador del móvil («mobile»), que es el que mejor va en ordenadores
## sin tarjeta gráfica (gráficos integrados): MÍNIMA dibuja a 6/10 de resolución y BAJA a 85 %
## (reescalado bilineal: FSR solo va con Forward+). MEDIA y ALTA usan el de PC (Forward+): oclusión ambiental (SSAO), sombras
## más finas y lejanas y suavizado; ALTA añade luz rebotada (SSIL), 4 tramos de sombra y MSAA 4x.
##
## El renderizador solo se puede elegir al arrancar: se guarda en override.cfg, junto al
## ejecutable (Godot lo lee antes de abrir la ventana), y si al arrancar no coincide con la calidad
## elegida el juego se vuelve a abrir solo, una vez (PcBuild.ensure_renderer).

const NAMES: Array[String] = ["MÍNIMA", "BAJA", "MEDIA", "ALTA"]
const RENDERER: Array[String] = ["mobile", "mobile", "forward_plus", "forward_plus"]
const SCALE: Array[float] = [0.6, 0.85, 1.0, 1.0]
const SHADOW_SIZE: Array[int] = [2048, 2048, 4096, 4096]
const SHADOW_DISTANCE: Array[float] = [100.0, 130.0, 190.0, 260.0]
const LEVELS: int = 4


static func quality() -> int:
	GameSettings.ensure_loaded()
	# Capturas de comparación: `-- --pc-graphics --pc-quality=3`.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pc-quality="):
			return clampi(int(arg.get_slice("=", 1)), 0, LEVELS - 1)
	return GameSettings.pc_quality


## Renderizador que pide la calidad `q` («mobile» o «forward_plus»).
static func renderer_for(q: int) -> String:
	return RENDERER[clampi(q, 0, LEVELS - 1)]


## ¿La calidad elegida necesita otro renderizador que el de ahora (hay que reiniciar)?
static func needs_restart() -> bool:
	return PcBuild.active() and renderer_for(quality()) != RenderingServer.get_current_rendering_method()


static func _forward() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## Ajustes de la ventana y del servidor de render (resolución, suavizado, sombras).
static func apply_viewport(viewport: Viewport) -> void:
	if not PcBuild.graphics() or viewport == null:
		return
	var q: int = quality()
	# FSR solo existe con el renderizador de PC; con el del móvil, reescalado bilineal.
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if SCALE[q] < 1.0 and _forward() else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = SCALE[q]
	viewport.msaa_3d = Viewport.MSAA_4X if q == 3 else Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	if _forward():
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	else:
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	# Con potencia de sobra, menos saltos de detalle con la distancia.
	viewport.mesh_lod_threshold = 0.5 if q >= 2 else 1.0
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if q >= 2 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q >= 2 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)


## Efectos de pantalla del entorno de la batalla (solo con el renderizador de PC).
static func apply_environment(env: Environment) -> void:
	if not PcBuild.graphics() or env == null or not _forward():
		return
	var q: int = quality()
	env.ssao_enabled = q >= 2
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_enabled = q == 3
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if q == 3 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)


## El sol: sombras en más tramos y más lejos.
static func apply_sun(sun: DirectionalLight3D) -> void:
	if not PcBuild.graphics() or sun == null:
		return
	var q: int = quality()
	sun.directional_shadow_max_distance = SHADOW_DISTANCE[q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q == 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.0 if q == 3 else 1.2


## Lo aplica todo a la escena actual (al cambiar la calidad desde el menú de pausa).
static func apply_scene(tree: SceneTree) -> void:
	apply_viewport(tree.root)
	var scene: Node = tree.current_scene
	if scene == null:
		return
	apply_sun(scene.get_node_or_null("Sun") as DirectionalLight3D)
	for node in scene.find_children("*", "WorldEnvironment", false, false):
		apply_environment((node as WorldEnvironment).environment)
