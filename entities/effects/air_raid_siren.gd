class_name AirRaidSiren
extends AudioStreamPlayer3D
## Sirena antiaérea de un pueblo cercano: avisa de que llegan bombarderos (un bombardeo enemigo
## sobre el jugador o una formación que viene a soltar sus bombas). Suena lejos, desde un rumbo
## fijo, dos ciclos de subir y bajar (`air_raid_siren.ogg`, unos 30 s) y se para.
##
## Solo una a la vez. Las de ambiente (formaciones del cielo de fondo) respetan además un descanso
## desde que acabó la anterior, para que avise y apremie sin volverse un ruido de fondo.

const STREAM := preload("res://assets/audio/air_raid_siren.ogg")
## Descanso mínimo (s) entre el final de una sirena de ambiente y la siguiente.
const AMBIENT_REST_S: float = 60.0
## Distancia a la que suena (m): un pueblo de alrededor.
const DISTANCE: float = 230.0

static var _playing: AirRaidSiren = null
static var _ended_ms: int = -1000000


## Hace sonar la sirena si no está sonando ya. `urgent` (bombardeo sobre el jugador) no espera el
## descanso. Devuelve si ha empezado a sonar.
static func sound(host: Node, urgent: bool) -> bool:
	if is_instance_valid(_playing):
		return false
	if not urgent and Time.get_ticks_msec() - _ended_ms < AMBIENT_REST_S * 1000.0:
		return false
	var viewport := host.get_viewport()
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	if camera == null:
		return false
	var siren := AirRaidSiren.new()
	siren.stream = STREAM
	siren.bus = AudioSetup.SFX
	siren.unit_size = 70.0
	siren.max_distance = 1400.0
	siren.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	siren.volume_db = 4.0
	siren.pitch_scale = randf_range(0.96, 1.04)
	var heading: float = randf() * TAU
	host.get_tree().current_scene.add_child(siren)
	siren.global_position = camera.global_position * Vector3(1.0, 0.0, 1.0) + Vector3(sin(heading), 0.0, cos(heading)) * DISTANCE + Vector3.UP * 12.0
	siren.finished.connect(siren._done)
	siren.play()
	_playing = siren
	return true


func _done() -> void:
	_ended_ms = Time.get_ticks_msec()
	queue_free()


func _exit_tree() -> void:
	if _playing == self:
		_playing = null
		_ended_ms = Time.get_ticks_msec()
