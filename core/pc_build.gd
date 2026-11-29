class_name PcBuild
extends RefCounted
## Versión de PC (Windows y Linux, rama «pc»).
##
## Las exportaciones de escritorio llevan la etiqueta propia «desktop_build» (export_presets.cfg).
## No basta con la etiqueta «pc» de Godot, porque también la tienen las pruebas y capturas que
## se hacen en Linux en GitHub, y esas deben seguir viendo el juego de móvil. Para probar la
## versión de PC desde el editor o en esas máquinas: `godot -- --desktop`.

static var _cached: int = -1
static var _graphics: int = -1


static func active() -> bool:
	if _cached < 0:
		_cached = 1 if OS.has_feature("desktop_build") or "--desktop" in OS.get_cmdline_user_args() else 0
	return _cached == 1


## ¿Se usa el perfil gráfico de PC? En la versión de PC siempre; además, con
## `-- --pc-graphics` (capturas de comparación en GitHub, sin cambiar los controles).
static func graphics() -> bool:
	if _graphics < 0:
		_graphics = 1 if active() or "--pc-graphics" in OS.get_cmdline_user_args() else 0
	return _graphics == 1


## Al arrancar: elige la calidad la primera vez (MÍNIMA con gráficos integrados, MEDIA con tarjeta
## gráfica) y, si el renderizador de ahora no es el que pide la calidad, lo deja escrito en
## override.cfg y vuelve a abrir el juego (una sola vez). Devuelve true si se está reabriendo.
static func ensure_renderer(tree: SceneTree) -> bool:
	if not active() or DisplayServer.get_name() == "headless":
		return false
	GameSettings.ensure_loaded()
	if not GameSettings.pc_quality_set:
		var kind: int = RenderingServer.get_video_adapter_type()
		var weak: bool = kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or kind == RenderingDevice.DEVICE_TYPE_CPU or kind == RenderingDevice.DEVICE_TYPE_OTHER
		GameSettings.pc_quality = 0 if weak else 2
		GameSettings.pc_quality_set = true
		GameSettings.save()
		print("PC: tarjeta gráfica %s (%s): calidad %s" % [RenderingServer.get_video_adapter_name(), kind, PcGraphics.NAMES[GameSettings.pc_quality]])
	var wanted: String = PcGraphics.renderer_for(GameSettings.pc_quality)
	if wanted == RenderingServer.get_current_rendering_method():
		return false
	if not write_renderer(wanted):
		return false
	# Para no reabrirlo en bucle si override.cfg no hiciera efecto: como mucho una vez por minuto.
	var cfg := ConfigFile.new()
	cfg.load(RELAUNCH_PATH)
	var last: int = int(cfg.get_value("pc", "relaunched_at", 0))
	var now: int = int(Time.get_unix_time_from_system())
	if now - last < 60:
		return false
	cfg.set_value("pc", "relaunched_at", now)
	cfg.save(RELAUNCH_PATH)
	# Se abre como si se hiciera doble clic (con OS.create_process la ventana nueva salía oculta
	# en Windows). override.cfg ya dice qué renderizador usar.
	if OS.shell_open(OS.get_executable_path()) != OK:
		return false
	tree.quit()
	return true


const RELAUNCH_PATH: String = "user://pc_relaunch.cfg"


## Deja escrito el renderizador para el próximo arranque (override.cfg junto al ejecutable).
static func write_renderer(method: String) -> bool:
	if OS.has_feature("editor"):
		return false
	var path: String = OS.get_executable_path().get_base_dir().path_join("override.cfg")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("; Lo escribe A Tank Story al cambiar la CALIDAD PC (mínima y baja usan el renderizador\n; del móvil, más ligero). Se puede borrar: el juego lo vuelve a crear.\n[rendering]\n\nrenderer/rendering_method=\"%s\"\nrenderer/rendering_method.desktop_build=\"%s\"\n" % [method, method])
	return true


## Aplica la pantalla completa o la ventana guardadas.
static func apply_window() -> void:
	if not active() or DisplayServer.get_name() == "headless":
		return
	GameSettings.ensure_loaded()
	var mode: int = DisplayServer.WINDOW_MODE_FULLSCREEN if GameSettings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
		if mode == DisplayServer.WINDOW_MODE_WINDOWED:
			# Ventana de 1600x900 (o lo que quepa) centrada en la pantalla.
			var screen: Rect2i = DisplayServer.screen_get_usable_rect()
			var size := Vector2i(mini(1600, screen.size.x - 80), mini(900, screen.size.y - 80))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


static func toggle_fullscreen() -> void:
	GameSettings.fullscreen = not GameSettings.fullscreen
	GameSettings.save()
	apply_window()
