class_name Ambience
extends Node
## Sonido de ambiente del campo, todo grabaciones reales (ver assets/audio/CREDITS.md):
## - Un fondo propio de cada frente: pájaros y brisa en el bocage normando, viento en el
##   desierto, grillos y pájaros en la estepa de Kursk. Con lluvia o nieve no hay pájaros ni
##   grillos (el viento del desierto sí sigue).
## - En las misiones con mar, el rumor del mar de fondo y, en cada ola, su golpe al romper en
##   la orilla (más fuerte cuanto más grande la ola y más cerca se está), al compás de la espuma
##   que se ve (Ambience lleva el reloj de las olas, `surf_clock`, que usan sea y surf.gdshader);
##   y de tarde en tarde una gaviota sobre el agua (patiamarilla en el Mediterráneo, argéntea en
##   el Canal).
## Va bajo: es el fondo sobre el que suenan motores y cañonazos.

const BEDS: Array[String] = ["res://assets/audio/amb_normandy.wav", "res://assets/audio/amb_africa.wav", "res://assets/audio/amb_kursk.wav"]
const BED_DB: Array[float] = [-2.0, -1.0, -2.0]
const SEA := "res://assets/audio/amb_sea_far.ogg"
## Golpes de ola sueltos (cortados de amb_sea.wav): el golpe suena a SURF_HIT s del principio.
const SURFS: Array[String] = ["res://assets/audio/surf_1.ogg", "res://assets/audio/surf_2.ogg", "res://assets/audio/surf_3.ogg", "res://assets/audio/surf_4.ogg"]
const SURF_HIT: float = 0.9
## Una ola cada SURF_PERIOD s; rompe en la orilla al SURF_ARRIVE del ciclo (ver surf.gdshader).
const SURF_PERIOD: float = 7.0
const SURF_ARRIVE: float = 0.55
const GULLS: Array[String] = ["res://assets/audio/gull_herring.ogg", "res://assets/audio/gull_med.ogg", ""]
const GULL_GAP := Vector2(11.0, 30.0)

var player: Node3D
var front: int = 0
var weather: int = Weather.Kind.SUNNY
var sea_side: Vector2 = Vector2.ZERO

var _sea: AudioStreamPlayer3D
var _surfs: Array[AudioStream] = []
var _surf_player: AudioStreamPlayer3D
var _clock: float = 0.0
var _cycle: int = -1
var _surf_size: float = 0.8
var _surf_played: bool = false
var _gull: AudioStream
var _gull_wait: float = 6.0


func _ready() -> void:
	add_to_group(&"ambience")
	var dry: bool = weather != Weather.Kind.RAIN and weather != Weather.Kind.SNOW
	_make_bed(dry)
	if sea_side == Vector2.ZERO:
		return
	if ResourceLoader.exists(SEA):
		_sea = AudioStreamPlayer3D.new()
		_sea.name = "Sea"
		_sea.stream = load(SEA)
		_sea.bus = AudioSetup.SFX
		_sea.volume_db = 2.0
		_sea.unit_size = 34.0
		_sea.max_distance = 520.0
		_sea.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(_sea)
		_sea.play(randf() * _sea.stream.get_length())
	for path in SURFS:
		if ResourceLoader.exists(path):
			_surfs.append(load(path))
	if not _surfs.is_empty():
		_surf_player = AudioStreamPlayer3D.new()
		_surf_player.name = "Surf"
		_surf_player.bus = AudioSetup.SFX
		_surf_player.unit_size = 30.0
		_surf_player.max_distance = 480.0
		_surf_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(_surf_player)
	if dry and GULLS[front] != "" and ResourceLoader.exists(GULLS[front]):
		_gull = load(GULLS[front])


## El fondo sonoro del frente (pájaros, viento, grillos): con lluvia o nieve no suena, salvo en
## el desierto.
func _make_bed(dry: bool) -> void:
	if (dry or front == Fronts.Id.AFRICA) and ResourceLoader.exists(BEDS[front]):
		var bed := AudioStreamPlayer.new()
		bed.name = "Bed"
		bed.stream = load(BEDS[front])
		bed.bus = AudioSetup.SFX
		bed.volume_db = BED_DB[front]
		add_child(bed)
		bed.play(randf() * bed.stream.get_length())


## El clima cambia en plena partida: el fondo sonoro y las gaviotas se ajustan al nuevo.
func set_weather(kind: int) -> void:
	weather = kind
	var dry: bool = weather != Weather.Kind.RAIN and weather != Weather.Kind.SNOW
	var old: Node = get_node_or_null("Bed")
	if old != null:
		remove_child(old)
		old.queue_free()
	_make_bed(dry)
	_gull = load(GULLS[front]) if dry and GULLS[front] != "" and ResourceLoader.exists(GULLS[front]) and sea_side != Vector2.ZERO else null


func _process(delta: float) -> void:
	if sea_side == Vector2.ZERO or not is_instance_valid(player):
		return
	var here: Vector3 = player.global_position
	var along := Vector2(absf(sea_side.y), absf(sea_side.x))
	var slide: float = clampf(Vector2(here.x, here.z).dot(along), -260.0, 260.0)
	var shore: Vector2 = sea_side * (Backdrop.SHORE + 6.0) + along * slide
	if _sea != null:
		# El rumor del mar suena desde el punto de la orilla más cercano al jugador.
		_sea.global_position = Vector3(shore.x, 1.0, shore.y)
	_surf(delta, shore)
	if _gull == null:
		return
	_gull_wait -= delta
	if _gull_wait <= 0.0:
		_gull_wait = randf_range(GULL_GAP.x, GULL_GAP.y)
		var spot: Vector2 = sea_side * (Backdrop.SHORE + randf_range(10.0, 90.0)) + along * (slide + randf_range(-140.0, 140.0))
		Sfx.play_at(self, _gull, Vector3(spot.x, randf_range(12.0, 30.0), spot.y), 3.0, 1.0)


## Reloj de las olas: cada ola, un tamaño al azar (las hay pequeñas, que apenas suben por la
## arena, y grandes); su golpe suena justo cuando la espuma llega a la orilla.
func _surf(delta: float, shore: Vector2) -> void:
	_clock += delta
	var cycle: int = int(floor(_clock / SURF_PERIOD))
	if cycle != _cycle:
		_cycle = cycle
		_surf_size = randf_range(0.35, 1.0)
		_surf_played = false
		RenderingServer.global_shader_parameter_set(&"surf_size", _surf_size)
	RenderingServer.global_shader_parameter_set(&"surf_clock", _clock)
	var phase: float = fmod(_clock, SURF_PERIOD) / SURF_PERIOD
	if _surf_player != null and not _surf_played and phase >= SURF_ARRIVE - SURF_HIT / SURF_PERIOD:
		_surf_played = true
		_surf_player.global_position = Vector3(shore.x, 0.8, shore.y)
		_surf_player.stream = _surfs[randi() % _surfs.size()]
		_surf_player.volume_db = lerpf(-4.0, 6.0, _surf_size)
		_surf_player.pitch_scale = randf_range(0.94, 1.04)
		_surf_player.play()
