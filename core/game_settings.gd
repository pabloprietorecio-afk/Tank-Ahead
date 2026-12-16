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


## Estima una categoría inicial sin hacer pruebas intrusivas. El regulador de Fx afina el
## resultado durante la partida según los FPS reales. AUTO no modifica los valores manuales.
static func apply_graphics_profile() -> void:
	active_effects = effects
	active_scenery = scenery
	active_shadows = shadows
	if graphics_auto:
		var cores: int = OS.get_processor_count()
		var compatibility: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
		if compatibility or cores <= 4:
			# Perfil de rescate: los móviles modestos deben arrancar ya con una carga
			# gráfica realmente contenida, no esperar a que caigan los FPS.
			active_effects = 0
			active_scenery = 0
			active_shadows = false
		elif cores <= 6:
			active_effects = 1
			active_scenery = 1
			active_shadows = false
		else:
			active_effects = 2
			active_scenery = 2
			active_shadows = true
	Fx.quality = active_effects
	Fx.governor = graphics_auto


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
