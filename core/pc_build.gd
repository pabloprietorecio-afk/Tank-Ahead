class_name PcBuild
extends RefCounted
## Versión de PC (Windows y Linux, rama «pc»).
##
## Las exportaciones de escritorio llevan la etiqueta propia «desktop_build» (export_presets.cfg).
## No basta con la etiqueta «pc» de Godot, porque también la tienen las pruebas y capturas que
## se hacen en Linux en GitHub, y esas deben seguir viendo el juego de móvil. Para probar la
## versión de PC desde el editor o en esas máquinas: `godot -- --desktop`.

## Número de A Tank Story en Steam (Steamworks → App ID). Mientras sea 0 no hay página a la que
## mandar desde la demo.
const STEAM_APP_ID: int = 0

static var _cached: int = -1
static var _graphics: int = -1


## Teclado y ratón: en la versión de PC y, en la web, en ordenadores sin pantalla táctil (en el
## navegador del móvil, los controles táctiles de siempre).
static func active() -> bool:
	if _cached < 0:
		var desktop: bool = OS.has_feature("desktop_build") or "--desktop" in OS.get_cmdline_user_args()
		if web() and not DisplayServer.is_touchscreen_available():
			desktop = true
		_cached = 1 if desktop else 0
	return _cached == 1


## Versión para navegador (exportación «Web», renderizador Compatibility).
static func web() -> bool:
	return OS.has_feature("web") or "--web" in OS.get_cmdline_user_args()


## Demo web publicitaria (etiqueta «web_demo»): solo el tutorial y una misión (la primera de
## Normandía, con los Aliados); lo demás lleva a Google Play.
static func web_demo() -> bool:
	return OS.has_feature("web_demo") or "--web-demo" in OS.get_cmdline_user_args()


## Ficha del juego en Google Play (la demo web lleva aquí). Mientras el juego esté en prueba
## cerrada, la ficha no es pública.
const PLAY_URL: String = "https://play.google.com/store/apps/details?id=com.pabloprieto.tankahead"


static func open_play() -> void:
	OS.shell_open(PLAY_URL)


## Demo gratuita de PC (exportación «Windows Demo»/«Linux Demo», etiqueta «demo_build»): las tres
## primeras misiones de cada frente, como el nivel gratis del móvil, y sin anuncios.
static func is_demo() -> bool:
	return active() and (OS.has_feature("demo_build") or "--demo" in OS.get_cmdline_user_args())


## Versión para Alemania (y Austria) (exportaciones «… Alemania», etiqueta «germany_build»): sin los
## cuatro extractos de discursos de Hitler de la radio del menú (radio_de_4 a radio_de_7, que
## además no se meten en el paquete). Los distintivos del juego (la Balkenkreuz de los carros y
## la bandera, estrellas, escarapelas) no son símbolos prohibidos y se quedan.
static func germany() -> bool:
	return OS.has_feature("germany_build") or "--germany" in OS.get_cmdline_user_args()


## Abre la página del juego completo en Steam (en el cliente de Steam si está instalado).
static func open_store() -> void:
	if STEAM_APP_ID > 0:
		OS.shell_open("https://store.steampowered.com/app/%d/" % STEAM_APP_ID)


## ¿Se usa el perfil gráfico de PC? En la versión de PC siempre; además, con
## `-- --pc-graphics` (capturas de comparación en GitHub, sin cambiar los controles).
static func graphics() -> bool:
	if _graphics < 0:
		# En la web, el perfil del móvil (el de PC está pensado para Forward+ y Mobile).
		_graphics = 1 if (active() and not web()) or "--pc-graphics" in OS.get_cmdline_user_args() else 0
	return _graphics == 1


## Al arrancar: elige la calidad la primera vez (MÍNIMA con gráficos integrados, MEDIA con tarjeta
## gráfica) y, si el renderizador de ahora no es el que pide la calidad, lo deja escrito en
## override.cfg y vuelve a abrir el juego (una sola vez). Devuelve true si se está reabriendo.
static func ensure_renderer(tree: SceneTree) -> bool:
	if not active() or web() or DisplayServer.get_name() == "headless":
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


## Aplica la pantalla completa o la ventana guardadas. «En ventana» es la ventana maximizada:
## antes se le daba un tamaño a mano con DisplayServer y, si Windows la dejaba más pequeña, la
## interfaz creía que medía otra cosa y los clics de la mitad derecha caían fuera de su sitio.
static func apply_window(tree: SceneTree = null) -> void:
	if not active() or web() or DisplayServer.get_name() == "headless":
		return
	GameSettings.ensure_loaded()
	var window: Window = tree.root if tree != null else (Engine.get_main_loop() as SceneTree).root
	var mode: int = Window.MODE_FULLSCREEN if GameSettings.fullscreen else Window.MODE_MAXIMIZED
	if window.mode != mode:
		window.mode = mode


static func toggle_fullscreen() -> void:
	GameSettings.fullscreen = not GameSettings.fullscreen
	GameSettings.save()
	apply_window()
