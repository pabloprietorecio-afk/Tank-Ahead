class_name Sfx
## Efectos de sonido de un solo disparo. Cada sonido crea un reproductor que se borra al terminar.

const CANNON := preload("res://assets/audio/cannon.ogg")
const EXPLOSION := preload("res://assets/audio/explosion.ogg")
## Cañones lejanos, grabados de lejos de verdad (casi todo graves): el duelo de artillería de
## más allá del horizonte sortea uno por disparo.
const DISTANT_GUNS: Array[AudioStream] = [
	preload("res://assets/audio/distant_gun_1.ogg"),
	preload("res://assets/audio/distant_gun_2.ogg"),
	preload("res://assets/audio/distant_gun_3.ogg"),
	preload("res://assets/audio/distant_gun_4.ogg"),
]
## Grabación real (prueba): la detonación de una bomba de aviación de 250 kg. Sustituye a la de
## arriba mientras GameSettings.real_explosions esté activo; ver `_pick`.
const EXPLOSION_REAL := preload("res://assets/audio/explosion_real.ogg")
const HIT := preload("res://assets/audio/hit.ogg")
const HIT_TANK := preload("res://assets/audio/hit_tank.ogg")
const PICKUP := preload("res://assets/audio/pickup.ogg")
const BELL := preload("res://assets/audio/bell.ogg")
## Bucles de motor (sintetizados con tools/sound_gen): tanque medio, tanque pesado, orugas,
## bombardero, caza y helicóptero.
const ENGINE_TANK := preload("res://assets/audio/engine_tank.wav")
const ENGINE_HEAVY := preload("res://assets/audio/engine_heavy.wav")
## Tanque del jugador: ralentí y motor en marcha (grabados a bordo de tanques reales).
const ENGINE_IDLE := preload("res://assets/audio/engine_idle.wav")
const ENGINE_DRIVE := preload("res://assets/audio/engine_drive.wav")
const PLANE_BOMBER := preload("res://assets/audio/plane_bomber.wav")
const PLANE_FIGHTER := preload("res://assets/audio/plane_fighter.wav")
const MISSILE := preload("res://assets/audio/missile.ogg")
const THUNDER := preload("res://assets/audio/thunder.wav")
## Estampido de la antiaérea: disparo real de un cañón de 25 libras.
const FLAK := preload("res://assets/audio/flak.ogg")
## Chapuzón de un proyectil en el agua (una piedra grande cayendo a un río, grabación real).
const SPLASH := preload("res://assets/audio/splash.ogg")
## Cañón automático antiaéreo (grabación real de un ejercicio de tiro antiaéreo): una ráfaga entera, el
## bucle del fuego sostenido y la cola al soltar el gatillo.
const AA_BURST := preload("res://assets/audio/aa_burst.ogg")
const AA_FIRE := preload("res://assets/audio/aa_fire.wav")
const AA_TAIL := preload("res://assets/audio/aa_tail.ogg")
## La misma ráfaga oída de lejos (los antiaéreos ligeros del cielo de fondo), con el cuerpo
## realzado para que se oiga en el altavoz de un móvil (tools/sound_gen/distant_guns_phone.py).
const AA_BURST_FAR := preload("res://assets/audio/aa_burst_far.ogg")
## Silbido de una bomba que cae (baja de 2,5 kHz a 840 Hz en 2,6 s; acaba justo al estallar).
const BOMB_WHISTLE := preload("res://assets/audio/bomb_whistle.ogg")


## La explosión tiene dos versiones; el ajuste del jugador elige cuál suena.
static func _pick(stream: AudioStream) -> AudioStream:
	if stream == EXPLOSION and GameSettings.real_explosions:
		return EXPLOSION_REAL
	return stream

static func in_quiet_night(host: Node) -> bool:
	while host != null:
		if host.is_in_group(&"quiet_night_arena"):
			return true
		host = host.get_parent()
	return false

static func play_at(host: Node, stream: AudioStream, point: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if in_quiet_night(host):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = _pick(stream)
	player.bus = AudioSetup.SFX
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.92, 1.08)
	# Atenuación suave: las explosiones cercanas suenan fuertes y las lejanas aún se oyen.
	player.unit_size = 22.0
	player.max_distance = 500.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_root(host).add_child(player)
	player.global_position = point
	player.finished.connect(player.queue_free)
	player.play()


static func play_2d(host: Node, stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if in_quiet_night(host):
		return
	var player := AudioStreamPlayer.new()
	player.stream = _pick(stream)
	player.bus = AudioSetup.SFX
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	_root(host).add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## Reproductor de un bucle de motor que suena en el lugar del nodo al que se añada y se
## apaga con la distancia. Empieza en un punto al azar del bucle para que dos motores iguales
## no suenen acompasados.
static func loop_player(stream: AudioStream, unit_size: float = 10.0, max_distance: float = 180.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = AudioSetup.SFX
	player.unit_size = unit_size
	player.max_distance = max_distance
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	# Los archivos ya se importan en bucle; esto lo garantiza si alguno no lo estuviera.
	player.finished.connect(player.play)
	player.ready.connect(func() -> void: player.play(randf() * maxf(stream.get_length() - 0.1, 0.0)))
	return player


static func _root(host: Node) -> Node:
	var tree: SceneTree = host.get_tree()
	return tree.current_scene if tree.current_scene != null else tree.root


## Hace sonar la explosión tal como esté elegida en los ajustes. Suena también con el juego en
## pausa: es la muestra del interruptor del menú.
static func preview_explosion(host: Node) -> void:
	if in_quiet_night(host):
		return
	var player := AudioStreamPlayer.new()
	player.stream = _pick(EXPLOSION)
	player.bus = AudioSetup.SFX
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	host.get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
