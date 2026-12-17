extends Camera3D
## A short shot along the line of sight that exposed the runner.
const Watchtower := preload("res://levels/modes/escape_watchtower.gd")
const APPROACH := .82
const HOLD := .50
const RETURN := .45

var detector: CollisionObject3D
var terminal := false
var elapsed := 0.0
var origin := Transform3D.IDENTITY
var original_fov := 77.0

func begin(eyes: Camera3D, source: CollisionObject3D, ends_mission: bool) -> void:
	detector = source
	terminal = ends_mission
	elapsed = 0.0
	origin = eyes.global_transform
	original_fov = eyes.fov
	global_transform = origin
	fov = original_fov
	make_current()

func subject() -> Vector3:
	if detector is Tank:
		return (detector as Tank).turret.global_position
	return (detector as Watchtower).lamp.global_position - Vector3.UP*.35

## Returns true once the result can appear or first-person control can resume.
func advance(delta: float) -> bool:
	elapsed += delta
	var t := smoothstep(0,APPROACH,elapsed)
	if not terminal and elapsed > APPROACH+HOLD:
		t = 1.0-smoothstep(APPROACH+HOLD,APPROACH+HOLD+RETURN,elapsed)
	var focus := subject()
	var outward := origin.origin-focus
	outward.y = 0
	if outward.length_squared() < .01:
		outward = origin.basis.z.slide(Vector3.UP)
	outward = outward.normalized()
	var tank_shot := detector is Tank
	var stand_off := 6.5 if tank_shot else 8.3
	var close_up := focus + outward*stand_off + Vector3.UP*(2.15 if tank_shot else 1.5)
	var at := origin.origin.lerp(close_up,t) + Vector3.UP*sin(PI*t)*1.25
	# Sight was clear at discovery. Limit the raised path if a lintel or wall crosses it.
	var ray := PhysicsRayQueryParameters3D.create(focus,at,Tank.LAYER_WORLD | Tank.LAYER_TANK,[detector.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		at = hit.position + (focus-hit.position).normalized()*.24
	global_position = at
	var framed := Basis.looking_at(at.direction_to(focus),Vector3.UP)
	global_basis = origin.basis.slerp(framed,smoothstep(0,.63,t))
	fov = lerpf(original_fov,56.0,t)
	return elapsed >= APPROACH+HOLD+(0.0 if terminal else RETURN)
