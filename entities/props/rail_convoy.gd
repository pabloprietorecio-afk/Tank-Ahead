class_name RailConvoy
extends AnimatableBody3D
## El origen es la locomotora. Los vagones la siguen hacia el sur (+Z).
const RAIL_X := 12.0
const START_Z := 125.0
const END_Z := -160.0
const CAR_GAP := 10.4
const CAR_COUNT := 5
const PROTECTED_Z := 3 * CAR_GAP
const ESCORT_LIMIT := 300.0
const DECK_WIDTH := 3.0
const DECK_TOP := 1.72
const SPEED := 4.0
const IRON := Color(0.20, 0.22, 0.22)
const RIM := Color(0.40, 0.39, 0.36)
const RED := Color(0.34, 0.13, 0.085)
const OAK := Color(0.43, 0.32, 0.22)

var battery: AaBattery
const ARMOR_POINTS := 650.0
var integrity := 100.0
var moving := false
## Multiplicador de velocidad (el convoy de Puerto va más deprisa que el de escolta).
var speed_scale := 1.0
var _speed := 0.0
var _wheel_angle := 0.0
var _rods: Array[MeshInstance3D] = []
var _material: ShaderMaterial
var _drivers := MultiMesh.new()
const DRIVER_Z := [-3.4, -1.5, 0.4, 2.3]
var _segments: int


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	var marker := Marker3D.new()
	marker.name = "ProtectedFlatcar"
	marker.position.z = PROTECTED_Z
	marker.add_to_group(&"radar_marks")
	marker.set_meta("radar_color", Color(0.3, 0.85, 1.0))
	marker.set_meta("radar_shape", "diamond")
	add_child(marker)
	var stats := Fronts.player_stats(GameSession.front, GameSession.faction)
	var scheme := Fronts.paint(GameSession.front, GameSession.faction, stats.nation)
	_material = VectorMaterials.armor(TankModel.plain_paint(Color.WHITE), 1.0, Fronts.ground_colors(GameSession.front)[2])
	_material.set_shader_parameter("paint_base", Color.WHITE)
	_segments = [10, 16, 24][clampi(GameSettings.active_scenery, 0, 2)]
	var frame := MeshKit.new()
	_locomotive(frame)
	_shape(Vector3(3.0, 3.5, 9.6), Vector3(0, 2.2, 0))
	for index in CAR_COUNT:
		var z := (index + 1) * CAR_GAP
		var loaded_tank := index % 2 == 0
		_flatcar(frame, z, loaded_tank)
		_shape(Vector3(DECK_WIDTH, 1.15, 9.8), Vector3(0, DECK_TOP - 0.575, z))
		if loaded_tank:
			var cargo := Node3D.new()
			cargo.name = stats.id + str(index + 1)
			cargo.position = Vector3(0, DECK_TOP, z)
			add_child(cargo)
			TankModel.build(cargo, stats, scheme, false)
			_shape(Vector3(2.42, 2.1, 5.2), Vector3(0, DECK_TOP + 1.05, z))
		elif index == 1:
			battery = AaBattery.make(stats.nation, true)
			battery.position = Vector3(0, DECK_TOP, z)
			add_child(battery)
		else:
			_supplies(frame, z)
	_mesh(frame)
	var chimney := FxVent.new()
	chimney.position = Vector3(0, 4.35, -3.1)
	chimney.rate = 1.0 + GameSettings.active_scenery
	chimney.rise = 2.2
	chimney.life = 3.0
	add_child(chimney)


func _locomotive(g: MeshKit) -> void:
	g.paint(RED, MeshKit.STEEL).box(Vector3(2.6, 0.35, 9.7), Vector3(0, 1.47, 0))
	g.paint(IRON, MeshKit.STEEL).at(Vector3(0, 2.7, -1.05), Vector3(PI/2, 0, 0)).tube(1.02, 1.02, 6.6, _segments)
	for z: float in [-4.3, -2.7, -0.8, 1.1]:
		g.paint(RIM, MeshKit.STEEL).at(Vector3(0, 2.7, z), Vector3(PI/2, 0, 0)).tube(1.045, 1.045, 0.09, _segments)
	g.paint(IRON, MeshKit.STEEL).at(Vector3(0, 3.91, -3.1)).tube(0.3, 0.41, 0.9, _segments)
	g.at(Vector3(0, 3.69, -0.55)).blob(Vector3(0.49, 0.52, 0.49))
	g.at(Vector3.ZERO).box(Vector3(2.86, 1.14, 2.45), Vector3(0, 2.18, 3.27))
	for side: float in [-1, 1]:
		for z: float in [2.12, 4.39]:
			g.box(Vector3(0.15, 1.32, 0.16), Vector3(side * 1.33, 3.35, z))
		g.box(Vector3(0.28, 0.13, 6.65), Vector3(side * 1.36, 1.87, -1.02))
		g.paint(IRON.lightened(0.06), MeshKit.STEEL)
		g.box(Vector3(0.095, 0.75, 2.4), Vector3(side * 1.37, 2.69, 3.27))
		g.box(Vector3(0.11, 0.78, 0.10), Vector3(side * 1.37, 3.43, 3.56))
		g.box(Vector3(0.12, 0.09, 2.48), Vector3(side * 1.38, 3.07, 3.27))
		for step in 3:
			g.box(Vector3(0.30, 0.07, 0.55), Vector3(side * (1.45 - step * 0.045), 0.88 + step * 0.24, 3.88))
		for clamp_z: float in [-3.75, -2.0, -0.3, 1.15]:
			g.box(Vector3(0.17, 0.08, 0.08), Vector3(side * 0.98, 3.15, clamp_z))
		g.at(Vector3(side * 1.07, 3.15, -1.32), Vector3(PI/2, 0, 0)).tube(0.035, 0.035, 5.32)
		g.at(Vector3.ZERO)
	g.paint(IRON, MeshKit.STEEL)
	g.box(Vector3(2.78, 0.29, 0.16), Vector3(0, 3.84, 2.10))
	g.box(Vector3(0.85, 0.86, 0.12), Vector3(0, 3.31, 2.10))
	g.box(Vector3(3.15, 0.19, 2.88), Vector3(0, 4.11, 3.25))
	g.paint(Color(0.98, 0.85, 0.55), MeshKit.LIGHT).at(Vector3(0, 3.25, -4.43), Vector3(PI/2, 0, 0)).tube(0.2, 0.2, 0.18)
	for z: float in DRIVER_Z:
		_axle(g, z, 0.84)
	_build_drivers()
	for side: float in [-1, 1]:
		var kit := MeshKit.new()
		kit.paint(RIM, MeshKit.STEEL).box(Vector3(0.12, 0.16, 5.85))
		var rod := _mesh(kit)
		rod.position = Vector3(side * 0.96, 1.18, -0.26)
		_rods.append(rod)


func _build_drivers() -> void:
	var kit := MeshKit.new()
	for i in 6:
		kit.paint(RED, MeshKit.STEEL).at(Vector3.ZERO, Vector3(i * PI / 6, 0, 0)).box(Vector3(0.06, 1.48, 0.09))
	_drivers.transform_format = MultiMesh.TRANSFORM_3D
	_drivers.mesh = kit.commit()
	_drivers.instance_count = 2 * DRIVER_Z.size()
	var spokes := MultiMeshInstance3D.new()
	spokes.multimesh = _drivers
	spokes.material_override = _material
	add_child(spokes)
	_pose_wheels()


func _pose_wheels() -> void:
	var spin := Basis(Vector3.RIGHT, -_wheel_angle)
	var index := 0
	for side: float in [-1, 1]:
		for z: float in DRIVER_Z:
			_drivers.set_instance_transform(index, Transform3D(spin, Vector3(side * 0.88, 1.18, z)))
			index += 1


func _flatcar(g: MeshKit, z: float, loaded_tank: bool) -> void:
	g.at(Vector3.ZERO).paint(RED, MeshKit.STEEL)
	for side: float in [-1, 1]:
		g.box(Vector3(0.19, 0.35, 9.8), Vector3(side * 1.36, 1.35, z))
	g.box(Vector3(0.48, 0.25, CAR_GAP), Vector3(0, 1.18, z))
	var boards := 24 if GameSettings.active_scenery > 0 else 8
	var pitch := 9.8 / boards
	for i in boards:
		g.paint(OAK.lightened(0.035 * (i % 3)), MeshKit.WOOD).box(Vector3(DECK_WIDTH, 0.22, pitch - 0.015), Vector3(0, DECK_TOP - 0.11, z - 4.9 + (i + 0.5) * pitch))
	for offset: float in [-3.8, -2.45, 2.45, 3.8]:
		_axle(g, z + offset, 0.45)
	for side: float in [-1, 1]:
		for end: float in [-1, 1]:
			var bogie_z := z + end * 3.125
			g.at(Vector3.ZERO).paint(IRON, MeshKit.STEEL)
			g.box(Vector3(0.16, 0.17, 1.84), Vector3(side * 0.99, 0.95, bogie_z))
			g.box(Vector3(0.18, 0.14, 1.28), Vector3(side * 0.99, 0.69, bogie_z))
			for offset: float in [-0.675, 0.675]:
				g.box(Vector3(0.27, 0.31, 0.32), Vector3(side * 1.01, 0.79, bogie_z + offset))
			for leaf in 3:
				g.box(Vector3(0.19, 0.042, 0.88 - leaf * 0.17), Vector3(side * 1.07, 0.81 + leaf * 0.046, bogie_z))
			if not loaded_tank:
				continue
			g.paint(OAK, MeshKit.WOOD).box(Vector3(0.52, 0.23, 0.34), Vector3(side * 0.91, DECK_TOP + 0.115, z + end * 2.16))
			var anchor := Vector3(side * 1.44, DECK_TOP, z + end * 3.28)
			var hook := Vector3(side * 0.89, DECK_TOP + 0.54, z + end * 2.49)
			g.paint(RIM, MeshKit.STEEL).box(Vector3(0.12, 0.14, 0.22), anchor)
			var span := hook - anchor
			g.xf = Transform3D(Basis(Quaternion(Vector3.UP, span.normalized())), (anchor + hook) * 0.5)
			g.tube(0.031, 0.031, span.length(), 8)
			g.tube(0.06, 0.06, 0.28, 8)
	g.at(Vector3.ZERO)


func _supplies(g: MeshKit, z: float) -> void:
	for offset: float in [-3.0, 0.0, 3.0]:
		var center := Vector3(0, DECK_TOP + 0.75, z + offset)
		g.at(Vector3.ZERO).paint(OAK.lightened(0.12), MeshKit.WOOD).box(Vector3(2.45, 1.5, 2.65), center)
		for edge: float in [-0.86, 0.86]:
			g.paint(IRON, MeshKit.STEEL).box(Vector3(2.49, 1.54, 0.075), center + Vector3.BACK * edge)
		_shape(Vector3(2.49, 1.54, 2.65), center)


func _axle(g: MeshKit, z: float, radius: float) -> void:
	for side: float in [-1, 1]:
		g.paint(IRON, MeshKit.STEEL).at(Vector3(side * 0.75, 0.34 + radius, z), Vector3(0, 0, PI/2)).tube(radius, radius, 0.21, _segments)
		g.paint(RIM, MeshKit.STEEL).at(Vector3(side * 0.87, 0.34 + radius, z), Vector3(0, 0, PI/2)).tube(radius * 0.38, radius * 0.38, 0.08, _segments)
	g.at(Vector3.ZERO)


func _mesh(kit: MeshKit) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = kit.commit()
	part.material_override = _material
	add_child(part)
	return part


func _shape(size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = at
	add_child(collider)


func take_hit(damage: float, source: Node = null, _point := Vector3.ZERO) -> void:
	if source is Tank and source.team == GameMode.PLAYER_TEAM:
		return
	integrity = maxf(0.0, integrity - damage * 100.0 / ARMOR_POINTS)


func shot_target(car_offset: float, distance: float, shell_speed: float) -> Vector3:
	var z := car_offset - minf(_speed * distance / shell_speed, position.z - END_Z)
	var height := 2.4 if is_zero_approx(car_offset) else DECK_TOP - 0.35
	return global_position + Vector3(0, height, z)


func protected_offset(at: Vector3) -> Vector2:
	return Vector2(at.x - position.x, at.z - position.z - PROTECTED_Z)


func escort_distance(at: Vector3) -> float:
	var nearest := Vector2(position.x, clampf(at.z, position.z - 4.8, position.z + CAR_COUNT * CAR_GAP + 4.9))
	return nearest.distance_to(Vector2(at.x, at.z))


func _physics_process(delta: float) -> void:
	_speed = move_toward(_speed, SPEED * speed_scale if moving and integrity > 0 else 0.0, 2.5 * delta)
	var travel := minf(_speed * delta, position.z - END_Z)
	if travel <= 0.0:
		return
	position.z -= travel
	_wheel_angle = fmod(_wheel_angle + travel / 0.84, TAU)
	_pose_wheels()
	for rod in _rods:
		rod.position.y = 1.18 + 0.29 * sin(_wheel_angle)
		rod.position.z = -0.55 + 0.29 * cos(_wheel_angle)
