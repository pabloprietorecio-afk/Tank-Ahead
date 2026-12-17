extends RefCounted
## Foot-phase lookout. The visible turret orientation governs acquisition.
const VIEW_DISTANCE := 30.0
const VIEW_COS := 0.8660254 # 60-degree field of view.
const ACQUIRE := .62
const BURST := .48
const REST := .85

var tank: Tank
var scan_phase: float
var exposure := 0.0
var burst_left := 0.0
var rest_left := 0.0
var shot_due := 0.0
var shots := 0
var firing := AudioStreamPlayer3D.new()

func _init(vehicle: Tank, offset: float) -> void:
	tank = vehicle
	scan_phase = offset
	firing.stream = Sfx.AA_FIRE
	firing.bus = AudioSetup.SFX
	firing.unit_size = 12
	firing.max_distance = 65
	firing.volume_db = -8
	tank.turret.add_child(firing)

func sees(point: Vector3) -> bool:
	var observer := tank.turret.global_position + Vector3.UP*.38
	var offset := point - observer
	if offset.length_squared() > VIEW_DISTANCE*VIEW_DISTANCE:
		return false
	var facing := -tank.turret.global_basis.z
	if Vector2(facing.x,facing.z).normalized().dot(Vector2(offset.x,offset.z).normalized()) < VIEW_COS:
		return false
	return clear_line(observer,point)

func clear_line(origin: Vector3, target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin,target,Tank.LAYER_WORLD | Tank.LAYER_TANK | Terrain.LAYER,[tank.get_rid()])
	return tank.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## One wound per burst after the initial tracers. Breaking sight interrupts fire immediately.
func tick(delta: float, point: Vector3) -> bool:
	scan_phase += delta*.78
	if not sees(point):
		stop()
		tank.turret_controller.aim_local(sin(scan_phase)*1.2)
		return false
	exposure += delta
	tank.turret_controller.aim_at(point)
	rest_left = maxf(0,rest_left-delta)
	if not tank.turret_controller.is_aligned(.13):
		if burst_left > 0:
			firing.stop()
			burst_left = 0
			rest_left = REST
		return false
	if exposure < ACQUIRE or rest_left > 0:
		return false
	var origin := tank.turret.global_position - tank.turret.global_basis.z * .7 + tank.turret.global_basis.x*.32
	if not clear_line(origin, point):
		stop()
		return false
	if burst_left <= 0:
		burst_left = BURST
		shot_due = 0
		shots = 0
		firing.play()
	burst_left -= delta
	shot_due -= delta
	var wounded := false
	if shot_due <= 0:
		shot_due += .09
		shots += 1
		var end := point
		if shots < 4:
			end += tank.turret.global_basis.x * (.18 * (4-shots))
		var fx := Fx.on(tank)
		fx.strafe_tracer(origin,end,115,SkyWar.TRACER_AXIS)
		fx.light(origin,Color("#ffc779"),1.2,2,.05)
		wounded = shots == 4
	if burst_left <= 0:
		firing.stop()
		rest_left = REST
	return wounded

func stop() -> void:
	if firing.playing:
		firing.stop()
	exposure = 0
	burst_left = 0
	rest_left = 0
