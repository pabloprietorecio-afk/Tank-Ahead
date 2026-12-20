class_name NavalStrike
extends Node3D
## Bombardeo naval de Supervivencia Puerto: el buque marca una zona en el suelo, da unos
## segundos para salir y suelta una salva que llega en arco desde el mar.

const SHELLS: int = 8
const FLIGHT_TIME: float = 1.6

## Zona rectangular alargada (eje largo este-oeste, como la andanada de un buque):
## 46 x 24 m, para diferenciarla del cerco circular del bombardeo aéreo.
var size: Vector2 = Vector2(46.0, 24.0)
var warning_time: float = 5.0
var damage: float = 45.0
var caller: Node = null
var from_point: Vector3 = Vector3.ZERO

var _time: float = 0.0
var _zone_material: ShaderMaterial
var _offsets: Array[Vector2] = []
var _shells: Array[MeshInstance3D] = []
var _fired: bool = false
var _done_at: float = -1.0


static func launch(host: Node, center: Vector3, from_ship: Vector3, by: Node = null) -> NavalStrike:
	var strike := NavalStrike.new()
	strike.from_point = from_ship
	strike.caller = by
	host.add_child(strike)
	strike.global_position = Terrain.on_ground(center, 0.05)
	return strike


func _ready() -> void:
	add_to_group(&"naval_strikes")
	add_to_group(&"radar_marks")
	set_meta("radar_color", Color(1.0, 0.15, 0.05))
	set_meta("radar_shape", "zone")
	set_meta("radar_radius", size.x * 0.5)
	var quad := QuadMesh.new()
	quad.size = size
	quad.orientation = PlaneMesh.FACE_Y
	_zone_material = ShaderMaterial.new()
	_zone_material.shader = load("res://shaders/naval_zone.gdshader")
	_zone_material.set_shader_parameter("color", Color(1.0, 0.15, 0.05))
	_zone_material.render_priority = 1
	var zone := MeshInstance3D.new()
	zone.mesh = quad
	zone.material_override = _zone_material
	zone.position.y = 0.07
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(zone)
	# Columna roja: la marca se ve aunque la zona quede tras un edificio.
	var beacon := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 1.1
	column.bottom_radius = 2.2
	column.height = 34.0
	column.radial_segments = 12
	beacon.mesh = column
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.18, 0.06, 0.30)
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.no_depth_test = true
	beacon.material_override = beacon_mat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.position.y = 17.0
	add_child(beacon)
	var label := Label3D.new()
	label.text = "¡SALVA NAVAL!"
	label.font_size = 128
	label.pixel_size = 0.02
	label.modulate = Color(1.0, 0.35, 0.2)
	label.outline_size = 16
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 9.0
	add_child(label)
	for i in SHELLS:
		_offsets.append(Vector2(randf_range(-0.46, 0.46) * size.x, randf_range(-0.42, 0.42) * size.y))
		var shell := MeshInstance3D.new()
		var body := CapsuleMesh.new()
		body.radius = 0.30
		body.height = 1.9
		body.radial_segments = 8
		shell.mesh = body
		shell.material_override = VectorMaterials.paint(Color(0.12, 0.12, 0.13))
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		add_child(shell)
		_shells.append(shell)


func time_left() -> float:
	return maxf(warning_time - _time, 0.0)


func contains(point: Vector3) -> bool:
	var local := Vector2(point.x - global_position.x, point.z - global_position.z)
	return absf(local.x) <= size.x * 0.5 and absf(local.y) <= size.y * 0.5


func _process(delta: float) -> void:
	_time += delta
	if not _fired:
		_zone_material.set_shader_parameter("progress", clampf(_time / warning_time, 0.0, 1.0))
		_zone_material.set_shader_parameter("alert", 1.0 if fmod(_time, 0.5) < 0.35 else 0.0)
		if _time >= warning_time - FLIGHT_TIME:
			_fired = true
			Sfx.play_at(self, Sfx.EXPLOSION, from_point, 4.0, 0.6)
			if caller != null and is_instance_valid(caller) and caller.has_method("salvo_flash"):
				caller.salvo_flash(global_position)
			for shell in _shells:
				shell.visible = true
		return
	var k: float = clampf((_time - (warning_time - FLIGHT_TIME)) / FLIGHT_TIME, 0.0, 1.0)
	for i in _shells.size():
		var target: Vector3 = global_position + Vector3(_offsets[i].x, 0.3, _offsets[i].y)
		var pos: Vector3 = from_point.lerp(target, k)
		pos.y += sin(k * PI) * 55.0
		_shells[i].global_position = pos
		var ahead: Vector3 = from_point.lerp(target, minf(k + 0.03, 1.0))
		ahead.y += sin(minf(k + 0.03, 1.0) * PI) * 55.0
		if pos.distance_to(ahead) > 0.1:
			_shells[i].look_at(ahead, Vector3.UP)
			_shells[i].rotate_object_local(Vector3.RIGHT, PI * 0.5)
	if k >= 1.0 and _done_at < 0.0:
		_done_at = _time
		_impact()
	if _done_at >= 0.0 and _time >= _done_at + 0.8:
		queue_free()


func _impact() -> void:
	for offset in _offsets:
		Explosion.spawn(self, Terrain.on_ground(global_position + Vector3(offset.x, 0.0, offset.y), 0.5), 1.7)
	for node in get_tree().get_nodes_in_group(&"tanks"):
		var tank := node as Tank
		if tank == null or tank.is_destroyed or not contains(tank.global_position):
			continue
		var local := Vector2(tank.global_position.x - global_position.x, tank.global_position.z - global_position.z)
		var edge: float = maxf(absf(local.x) / (size.x * 0.5), absf(local.y) / (size.y * 0.5))
		var amount: float = damage * lerpf(1.0, 0.35, clampf(edge, 0.0, 1.0))
		tank.health.apply_damage(amount, caller)
	var sphere := BoxShape3D.new()
	sphere.size = Vector3(size.x, 6.0, size.y)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis(), global_position)
	query.collision_mask = 1
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 48):
		var collider: Object = hit["collider"]
		if collider is Destructible and not collider.protected_area and collider != caller:
			collider.take_hit(damage * 0.7, caller, (collider as Node3D).global_position + Vector3.UP)
