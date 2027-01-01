class_name GameSettings
extends RefCounted
## Ajustes del jugador, guardados en user://settings.cfg.

const PATH: String = "user://settings.cfg"

## Fija la torreta sobre el enemigo una vez que la mira lo ha encontrado. Activado de entrada.
static var aim_assist: bool = true
## La torreta gira 360º siempre. Si está activo, vuelve sola al frente al dejar de moverla.
static var auto_recenter: bool = false

## Movimiento fácil: el cañón se apunta libre en el mundo y el casco se alinea con él al avanzar.
static var easy_drive: bool = true

## Vista inicial exterior. El valor 2 de versiones anteriores se migra al cargar.
static var camera_view: int = 1
## Picado de la vista exterior (0 = rasante, 1 = lo más picado); lo mueve la flecha de encima de
## FIRE. 0,35 equivale a la antigua vista «trasera lejana».
static var camera_tilt: float = 0.0
const FAR_VIEW_TILT: float = 0.35

## Sombras en tiempo real (desactivar en móviles lentos).
static var shadows: bool = true

## Detalle de los efectos (explosiones, humo, polvo, fuego): 0 bajos, 1 medios, 2 altos.
const EFFECTS_NAMES: Array[String] = ["BAJOS", "MEDIOS", "ALTOS"]
static var effects: int = 2

## Detalle del paisaje (Scenery): 0 bajo, 1 medio, 2 alto. Ajuste manual.
static var scenery: int = 2
## AUTO analiza la capacidad aproximada del móvil y adapta efectos, paisaje y sombras.
static var graphics_auto: bool = true
## Valores efectivos para la partida; no pisan las preferencias manuales guardadas.
static var active_effects: int = 2
static var active_scenery: int = 2
static var active_shadows: bool = true
static var performance_tier: int = PerformanceProfile.HIGH
static var performance_stage: int = 0
static var performance_recovery_earned := false
static var _performance_dirty := false
static var _last_game_fps := 0.0
static var _last_game_worst_ms := 0.0
static var _last_game_slow_frames := 0
static var _game_worst_ms := 0.0
static var _game_slow_frames := 0
static var _last_game_draw_calls := 0
static var _last_game_objects := 0
static var thermal_status: int = -1
static var memory_pressure: bool = false
static var device_ram_mb: int = 0
static var device_gpu: String = ""
static var _hardware_checked: bool = false
static var _refresh_rate: float = 60.0
const PERFORMANCE_PATH := "user://performance_v2.cfg"

## Volúmenes (0..1). La música va bajita por defecto.
static var music_volume: float = 0.3
static var sfx_volume: float = 1.0
static var voice_volume: float = 0.9
## Volumen general: sube o baja todo a la vez.
static var master_volume: float = 1.0

## Dificultad: 0 fácil, 1 normal, 2 difícil, 3 inferno.
const DIFFICULTY_NAMES: Array[String] = ["FÁCIL", "NORMAL", "DIFÍCIL", "INFERNO"]
const DIFFICULTY_HINTS: Array[String] = [
	"Pocos enemigos; apuntan mal y tardan en reaccionar",
	"Los enemigos de siempre",
	"Un enemigo más por tanda; apuntan y recargan mejor",
	"Dos enemigos más por tanda; puntería y reflejos de veterano",
]
## Pericia de las tripulaciones enemigas por dificultad: error de puntería, tiempo de recarga,
## alcance de visión y segundos entre correcciones de puntería (reflejos).
const SKILL_AIM_ERROR: Array[float] = [1.7, 1.0, 0.7, 0.45]
const SKILL_RELOAD: Array[float] = [1.3, 1.0, 0.9, 0.8]
const SKILL_SIGHT: Array[float] = [0.85, 1.0, 1.1, 1.2]
const SKILL_AIM_INTERVAL: Array[float] = [1.0, 0.6, 0.45, 0.3]
static var difficulty: int = 1

## Dibuja un borde amarillo alrededor de los tanques enemigos para verlos mejor. Activado de entrada.
static var highlight_enemies: bool = true
## Dibuja un borde azul alrededor de los objetivos de la misión (edificios, comandante, bandera).
## Activado de entrada.
static var highlight_objectives: bool = true

## Versión de los valores de entrada. Al subirla, las instalaciones que ya tenían ajustes
## guardados reciben una vez los valores nuevos (ver `ensure_loaded`).
## 2: apuntado automático y resaltado de enemigos y objetivos, activados (como el movimiento fácil).
const DEFAULTS_VERSION: int = 2

## Micrófono de órdenes siempre abierto: escucha toda la partida sin pulsarlo y sin tocar el
## sonido (pensado para jugar con auriculares). Apagado, se pulsa antes de cada orden.
static var voice_always_open: bool = false

## Clima elegido por el jugador (Weather.Kind) o -1 para sortearlo en cada partida.
static var weather: int = -1

## Explosiones con una grabación real (prueba). Apagado, suena la de siempre.
static var real_explosions: bool = true

## Idioma del juego: "es" (por defecto) o "en".
static var language: String = "es"

static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		aim_assist = cfg.get_value("controls", "aim_assist", aim_assist)
		camera_view = int(cfg.get_value("controls", "camera_view", camera_view))
		camera_tilt = clampf(float(cfg.get_value("controls", "camera_tilt", camera_tilt)), 0.0, 1.0)
		# Ajustes de cuando había tres vistas: la «trasera lejana» (2) es ahora la exterior con
		# su picado.
		if camera_view >= 2:
			camera_view = 1
			if not cfg.has_section_key("controls", "camera_tilt"):
				camera_tilt = FAR_VIEW_TILT
		shadows = cfg.get_value("graphics", "shadows", shadows)
		graphics_auto = bool(cfg.get_value("graphics", "auto", graphics_auto))
		effects = clampi(cfg.get_value("graphics", "effects", effects), 0, 2)
		scenery = clampi(int(cfg.get_value("graphics", "scenery", scenery)), 0, 2)
		music_volume = cfg.get_value("audio", "music", music_volume)
		sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
		voice_volume = cfg.get_value("audio", "voice", voice_volume)
		master_volume = cfg.get_value("audio", "master", master_volume)
		real_explosions = bool(cfg.get_value("audio", "real_explosions", real_explosions))
		difficulty = clampi(cfg.get_value("game", "difficulty", difficulty), 0, 3)
		highlight_enemies = cfg.get_value("game", "highlight_enemies", highlight_enemies)
		highlight_objectives = cfg.get_value("game", "highlight_objectives", highlight_objectives)
		weather = clampi(cfg.get_value("game", "weather", weather), -1, Weather.Kind.size() - 1)
		easy_drive = cfg.get_value("controls", "easy_drive", easy_drive)
		auto_recenter = cfg.get_value("controls", "auto_recenter", auto_recenter)
		language = str(cfg.get_value("game", "language", language))
		voice_always_open = bool(cfg.get_value("controls", "voice_always_open", voice_always_open))
		# Ajustes guardados con los valores de entrada antiguos: se ponen una vez las ayudas que
		# ahora vienen activadas; quien las quite después, las conserva quitadas.
		if int(cfg.get_value("game", "defaults_version", 1)) < 2:
			aim_assist = true
			easy_drive = true
			highlight_enemies = true
			highlight_objectives = true
			save()
	Loc.apply(language)
	apply_graphics_profile()


## AUTO learns the device budget separately from the player's manual preferences.
static func _detect_hardware() -> void:
	if _hardware_checked:
		return
	_hardware_checked = true
	device_gpu = RenderingServer.get_video_adapter_name()
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var android := OS.get_name() == "Android"
	var low_ram := false
	var memory := OS.get_memory_info()
	device_ram_mb = int(int(memory.get("physical", 0)) / 1048576.0)
	if android:
		var plugin := _hardware_plugin()
		if plugin != null:
			if plugin.has_method("deviceRamMb"):
				var native_ram := int(plugin.call("deviceRamMb"))
				if native_ram > 0:
					device_ram_mb = native_ram
			if plugin.has_method("isLowRamDevice"):
				low_ram = bool(plugin.call("isLowRamDevice"))
		_refresh_rate = DisplayServer.screen_get_refresh_rate()
	performance_tier = PerformanceProfile.classify(device_gpu, device_ram_mb, OS.get_processor_count(), compatibility, android, low_ram)
	if android:
		var cfg := ConfigFile.new()
		if cfg.load(PERFORMANCE_PATH) == OK and str(cfg.get_value("device", "gpu", "")) == device_gpu and int(cfg.get_value("device", "tier", -1)) == performance_tier:
			performance_stage = clampi(int(cfg.get_value("device", "stage", 0)), 0, PerformanceProfile.MAX_STAGE)
		poll_hardware()


static func _hardware_plugin() -> Object:
	if OS.get_name() == "Android" and Engine.has_singleton("TankGames"):
		return Engine.get_singleton("TankGames")
	return null


static func poll_hardware() -> void:
	var plugin := _hardware_plugin()
	if plugin == null:
		return
	if plugin.has_method("thermalStatus"):
		thermal_status = int(plugin.call("thermalStatus"))
	if plugin.has_method("isMemoryPressure"):
		memory_pressure = bool(plugin.call("isMemoryPressure"))


static func set_performance_stage(value: int, persist: bool = true) -> void:
	value = clampi(value, 0, PerformanceProfile.MAX_STAGE)
	if value != performance_stage:
		performance_stage = value
		performance_recovery_earned = false
		_performance_dirty = true
	if persist:
		flush_performance_stage()


## Gameplay changes stay in memory; save when a loading/scene boundary is reached.
static func flush_performance_stage() -> void:
	if not _performance_dirty or OS.get_name() != "Android" or not graphics_auto:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("device", "gpu", device_gpu)
	cfg.set_value("device", "tier", performance_tier)
	cfg.set_value("device", "stage", performance_stage)
	if cfg.save(PERFORMANCE_PATH) == OK:
		_performance_dirty = false


## A recovered budget must never reallocate rendering resources mid-mission.
static func begin_performance_boundary() -> void:
	if OS.get_name() != "Android":
		return
	if graphics_auto and performance_recovery_earned:
		poll_hardware()
		set_performance_stage(PerformanceProfile.boundary_stage(performance_stage, true, thermal_status, memory_pressure), false)
	performance_recovery_earned = false
	flush_performance_stage()


static func reset_performance_diagnostics() -> void:
	_last_game_fps = 0.0
	_last_game_worst_ms = 0.0
	_last_game_slow_frames = 0
	_game_worst_ms = 0.0
	_game_slow_frames = 0
	_last_game_draw_calls = 0
	_last_game_objects = 0


static func record_performance_sample(fps: float, worst_ms: float, slow_frames: int, viewport: Viewport) -> void:
	_last_game_fps = fps
	_last_game_worst_ms = worst_ms
	_last_game_slow_frames = slow_frames
	_game_worst_ms = maxf(_game_worst_ms, worst_ms)
	_game_slow_frames += slow_frames
	if viewport != null:
		_last_game_draw_calls = viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		_last_game_objects = viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)


static func apply_graphics_profile() -> void:
	_detect_hardware()
	active_effects = effects
	active_scenery = scenery
	active_shadows = shadows
	if graphics_auto:
		var stage := performance_stage
		if OS.get_name() == "Android":
			poll_hardware()
			if memory_pressure or thermal_status >= 3:
				stage = maxi(stage, PerformanceProfile.MAX_STAGE if memory_pressure else (3 if thermal_status >= 4 else 2))
				set_performance_stage(stage)
		active_effects = PerformanceProfile.effects(performance_tier, stage)
		active_scenery = PerformanceProfile.scenery(performance_tier, stage)
		active_shadows = PerformanceProfile.shadows(performance_tier, stage)
	Fx.quality = active_effects
	Fx.governor = graphics_auto and OS.get_name() == "Android"


static func target_fps(menu: bool = false) -> int:
	if menu:
		return 30
	if not graphics_auto:
		return 60
	return PerformanceProfile.target_fps(performance_tier, performance_stage, _refresh_rate)


static func render_scale() -> float:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return 1.0
	if graphics_auto:
		return PerformanceProfile.render_scale(performance_tier, performance_stage)
	# Un ajuste manual bajo también debe reducir el coste de llenar la pantalla.
	return 0.75 if OS.get_name() == "Android" and scenery == 0 else 1.0


static func apply_frame_budget(viewport: Viewport, menu: bool = false) -> void:
	if OS.get_name() != "Android":
		return
	var cap := target_fps(menu)
	if Engine.max_fps != cap:
		Engine.max_fps = cap
	if viewport == null:
		return
	# Compatibility does not support all 3D scaling features; keep it on its safe path.
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		var scale := render_scale()
		if not is_equal_approx(viewport.scaling_3d_scale, scale):
			viewport.scaling_3d_scale = scale
	var low_cost := active_scenery == 0 or active_effects == 0
	var msaa := Viewport.MSAA_DISABLED if low_cost or (graphics_auto and (performance_tier < PerformanceProfile.HIGH or performance_stage > 0)) else Viewport.MSAA_2X
	if viewport.msaa_3d != msaa:
		viewport.msaa_3d = msaa


static func performance_diagnostics() -> String:
	var report := "GPU: %s | RAM: %d MiB | tier: %d | stage: %d | target: %d FPS | scale: %.2f | thermal: %d | low memory: %s" % [device_gpu, device_ram_mb, performance_tier, performance_stage, target_fps(), render_scale(), thermal_status, memory_pressure]
	if _last_game_fps > 0.0:
		report += " | Last gameplay: %.1f FPS | sample max %.1f ms | slow frames: %d | mission max %.1f ms | mission slow frames: %d | draws: %d | objects: %d" % [_last_game_fps, _last_game_worst_ms, _last_game_slow_frames, _game_worst_ms, _game_slow_frames, _last_game_draw_calls, _last_game_objects]
	return report


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "aim_assist", aim_assist)
	cfg.set_value("controls", "camera_view", camera_view)
	cfg.set_value("controls", "camera_tilt", camera_tilt)
	cfg.set_value("graphics", "shadows", shadows)
	cfg.set_value("graphics", "auto", graphics_auto)
	cfg.set_value("graphics", "effects", effects)
	cfg.set_value("graphics", "scenery", scenery)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "voice", voice_volume)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "real_explosions", real_explosions)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("game", "highlight_enemies", highlight_enemies)
	cfg.set_value("game", "highlight_objectives", highlight_objectives)
	cfg.set_value("game", "weather", weather)
	cfg.set_value("controls", "easy_drive", easy_drive)
	cfg.set_value("controls", "auto_recenter", auto_recenter)
	cfg.set_value("game", "language", language)
	cfg.set_value("controls", "voice_always_open", voice_always_open)
	cfg.set_value("game", "defaults_version", DEFAULTS_VERSION)
	cfg.save(PATH)


## Cambia el idioma y lo guarda.
static func set_language(code: String) -> void:
	ensure_loaded()
	language = code if code in Loc.LANGUAGES else "es"
	Loc.apply(language)
	save()


## Enemigos de más (o de menos) en cada tanda de refuerzos: -1, 0, +1 o +2.
static func batch_extra() -> int:
	return effective_difficulty() - 1


static func effective_difficulty() -> int:
	ensure_loaded()
	return 2 if ServiceRecord.challenge > 0 else difficulty


## Tamaño de una tanda de `base` enemigos con la dificultad actual (nunca menos de uno).
static func batch(base: int) -> int:
	return maxi(base + batch_extra(), 1)


## Factor para el total de enemigos de una misión y, en fácil, para espaciar los refuerzos.
static func total_factor() -> float:
	ensure_loaded()
	return [0.6, 1.0, 1.25, 1.5][difficulty]

