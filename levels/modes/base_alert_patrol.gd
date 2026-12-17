extends RefCounted
## Foot-phase lookout. The visible turret orientation governs acquisition.
var lamp := preload("res://levels/modes/patrol_lamp.gd").new()
const ACQUIRE := .92
const BURST := .48
const REST := 1.10

var route := PackedVector2Array()
var waypoint := 0
var tank: Tank
var scan_phase: float
var exposure := 0.0
var burst_left := 0.0
var rest_left := 0.0
var shot_due := 0.0
var shots := 0
var just_spotted := false
var announced := false
var unseen := 0.0
var firing := AudioStreamPlayer3D.new()

func _init(vehicle: Tank, offset: float, start: Vector2) -> void:
	tank = vehicle
	scan_phase = offset
	var side := 1.0 if start.x < 0 else -1.0
	route = PackedVector2Array([Vector2(side*17,start.y),Vector2(side*20,start.y-4),
		Vector2(side*16,start.y-7),Vector2(-side*17,start.y-7),
		Vector2(-side*20,start.y-3.5),Vector2(-side*16,start.y)])
	firing.stream = Sfx.AA_FIRE
	firing.bus = AudioSetup.SFX
	firing.unit_size = 12
	firing.max_distance = 65
	firing.volume_db = -8
	tank.turret.add_child(firing)
	tank.turret.add_child(lamp)
	lamp.spot_range = 23.0
	_hull_lights()
	tank.destroyed.connect(func(_vehicle: Tank, _killer: Node) -> void:
		stop()
		lamp.hide()
		lamp.set_physics_process(false))

## Fixed driving lamps and red tail lights show which way the chassis is actually travelling.
func _hull_lights() -> void:
	var lens := SphereMesh.new()
	lens.radius = .086
	lens.height = .14
	lens.radial_segments = 8
	lens.rings = 4
	for end: int in [-1,1]:
		var color := Color("#ffe4ac") if end<0 else Color("#dc5130")
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.8
		for side: int in [-1,1]:
			var light := MeshInstance3D.new()
			light.mesh = lens
			light.material_override = mat
			light.position = Vector3(tank.footprint.x*.39*side,tank.turret.position.y*.67,tank.footprint.y*.50*end)
			tank.chassis.add_child(light)

## Drive the real movement component around a closed lane, turning the hull at each end.
func drive() -> void:
	var at := Vector2(tank.position.x,tank.position.z)
	if at.distance_to(route[waypoint]) < 2.0:
		waypoint = (waypoint+1)%route.size()
	var direction := route[waypoint]-at
	var turn := angle_difference(tank.rotation.y,atan2(-direction.x,-direction.y))
	tank.drive_input.x = -clampf(turn*1.8,-1,1)
	tank.drive_input.y = clampf(5.3/tank.stats.max_speed,0,1)*clampf(cos(turn),0,1)

func sees(point: Vector3) -> bool:
	return lamp.lights_point(point,[tank.get_rid()])

func clear_line(origin: Vector3, target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin,target,Tank.LAYER_WORLD | Tank.LAYER_TANK | Terrain.LAYER,[tank.get_rid()])
	return tank.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## One wound per burst after the initial tracers. Breaking sight interrupts fire immediately.
func tick(delta: float, point: Vector3) -> bool:
	just_spotted = false
	drive()
	scan_phase += delta*.78
	var inside := Vector3(tank.position.x*.48+sin(scan_phase)*10,1.3,route[0].y+10+sin(scan_phase*.7)*5)
	var tracking_arc := (inside-tank.turret.global_position).angle_to(point-tank.turret.global_position)
	if tracking_arc > deg_to_rad(28) or not sees(point):
		unseen += delta
		if unseen >= 1.25:
			announced = false
		stop()
		tank.turret_controller.aim_at(inside)
		return false
	unseen = 0.0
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
		just_spotted = not announced
		announced = true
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
