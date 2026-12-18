class_name HarborScenery
extends RefCounted
## Working campaign harbor. Local -Z opens to the backdrop ocean; +Z is the land approach.
## Both sabotage missions share the playable quay and its three separate shore-side objectives.

const HALF_BASIN := 52.0
const QUAY_FACE := -10.0
const DECK := 0.19
const WATERLINE := 0.42
const BERTH := Vector3(0, WATERLINE, -20)
const STONE := Color(0.50, 0.48, 0.42)
const CAP := Color(0.64, 0.60, 0.51)
const PAVING := Color(0.49, 0.46, 0.39)
const HARDWARE := Color(0.18, 0.20, 0.19)
const WOOD := Color(0.36, 0.28, 0.19)
const CARGO := Color(0.52, 0.40, 0.26)
const PAINT := Color(0.82, 0.70, 0.40)
const CRANE := Color(0.56, 0.36, 0.18)
const GIRDER := Color(0.30, 0.23, 0.17)
const WAREHOUSE_WALL := Color(0.49, 0.43, 0.34)
const ROOF := Color(0.30, 0.31, 0.29)


static func basin(center: Vector3) -> Rect2:
	return Rect2(center.x - HALF_BASIN, -Backdrop.SHORE - 1.0,
		HALF_BASIN * 2.0, Backdrop.SHORE + 1.0 + center.z + QUAY_FACE)


static func paved_area(center: Vector3) -> Rect2:
	return Rect2(center.x - HALF_BASIN - 10.0, center.z + QUAY_FACE,
		(HALF_BASIN + 10.0) * 2.0, 62.0)


static func build(root: Node3D, front: int) -> void:
	var water_bounds := basin(root.position)
	Water.add_basin(water_bounds)
	var water := MeshInstance3D.new()
	water.name = "AguaDarsena"
	var surface := PlaneMesh.new()
	surface.size = water_bounds.size
	water.mesh = surface
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sea.gdshader")
	mat.set_shader_parameter("noise_tex", VectorMaterials.noise())
	mat.set_shader_parameter("working_basin", true)
	mat.set_shader_parameter("basin_mouth_z", -Backdrop.SHORE)
	mat.set_shader_parameter("deep_color", Color(0.04, 0.2, 0.42) if front == Fronts.Id.AFRICA else Color(0.12, 0.22, 0.27))
	mat.set_shader_parameter("shore_color", Color(0.2, 0.62, 0.62) if front == Fronts.Id.AFRICA else Color(0.34, 0.42, 0.38))
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(0, WATERLINE, water_bounds.get_center().y - root.position.z)
	water.add_to_group(&"water_surfaces")
	root.add_child(water)
	# Tank locomotion and NavGrid respect depth; shells still reach the ship above the water.
	var barrier := StaticBody3D.new()
	barrier.name = "DarsenaNoNavegable"
	barrier.collision_layer = Tank.LAYER_WATER
	barrier.collision_mask = 0
	StructureFactory._shape(barrier, Vector3(water_bounds.size.x, 3.8, water_bounds.size.y),
		water.position + Vector3(0, 0.48, 0))
	root.add_child(barrier)

	var quay := Blocks.new()
	var concrete: Color = PAVING if front == Fronts.Id.AFRICA else PAVING.lerp(Color(0.39, 0.41, 0.38), 0.55)
	StructureFactory._box(root, Vector3(124, DECK, 62), Vector3(0, DECK * 0.5 + 0.01, 21), concrete, 0, 1.65)
	# Coping, individual caisson/stone courses, apron joints and painted safety line.
	quay.box(CAP, Vector3(104, 0.59, 1.3), Vector3(0, -0.02, QUAY_FACE + 0.42))
	quay.box(PAINT, Vector3(99, 0.025, 0.14), Vector3(0, DECK + 0.018, QUAY_FACE + 2.25))
	for i in 12:
		var x := -47.7 + float(i) * 8.67
		quay.box(STONE, Vector3(8.58, 1.22, 1.36), Vector3(x, -0.84, QUAY_FACE + 0.23))
		quay.box(STONE.darkened(0.16), Vector3(0.05, 0.018, 48), Vector3(x, DECK + 0.012, 16))
		if i % 2 == 0:
			quay.tube(HARDWARE, 0.27, 0.55, Vector3(x, DECK, QUAY_FACE + 1.0))
			quay.tube(HARDWARE, 0.40, 0.12, Vector3(x, DECK + 0.55, QUAY_FACE + 1.0))
			quay.box(WOOD.darkened(0.2), Vector3(0.62, 1.6, 0.44), Vector3(x, -0.92, QUAY_FACE - 0.45))
	# Steel loading tracks run the length of the wharf; the approaches remain on dry land.
	for z: float in [-5.0, 0.6]:
		quay.box(HARDWARE, Vector3(95, 0.045, 0.14), Vector3(0, DECK + 0.016, z))
	for i in 36:
		quay.box(WOOD, Vector3(0.23, 0.021, 0.92), Vector3(-46.5 + float(i) * 2.65, DECK + 0.014, -5))
		quay.box(WOOD, Vector3(0.23, 0.021, 0.92), Vector3(-46.5 + float(i) * 2.65, DECK + 0.014, 0.6))
	# Only on the dry margins, leaving a broad lane between both cranes and the shed.
	for side: float in [-1, 1]:
		for i in 7:
			var x := side * (36.0 + float(i % 3) * 2.5)
			var z := 12.0 + floorf(float(i) / 3.0) * 2.75
			_crate(quay, Vector3(x, DECK, z), i % 2 == 0)
		_crate(quay, Vector3(side * 41, DECK + 1.23, 12.0), false)
		for j in 3:
			var at := Vector3(side * (45.0 + j * 1.0), DECK, 11.6 + j * 0.5)
			quay.tube(GIRDER, 0.4, 0.9, at)
			quay.tube(HARDWARE, 0.416, 0.07, at + Vector3.UP * 0.25)
			quay.tube(HARDWARE, 0.416, 0.07, at + Vector3.UP * 0.62)
		quay.tube(HARDWARE, 0.17, 7.5, Vector3(side * 43, DECK, -1.7))
		quay.box(HARDWARE, Vector3(1.7, 0.14, 0.22), Vector3(side * 43, 7.55, -1.75))
		quay.box(PAINT, Vector3(0.40, 0.18, 0.35), Vector3(side * 43 - 0.73, 7.37, -1.75))
		quay.box(PAINT, Vector3(0.40, 0.18, 0.35), Vector3(side * 43 + 0.73, 7.37, -1.75))
		# Land-backed side walls, each ending in a breakwater with a harbor light.
		var wharf := HALF_BASIN + 2.6
		for i in 11:
			var z := QUAY_FACE - 7.0 - i * 14.0
			quay.box(STONE, Vector3(5.6, 1.72, 13.93), Vector3(side * wharf, -0.69, z))
			quay.box(CAP, Vector3(5.9, 0.18, 13.95), Vector3(side * wharf, 1.02, z))
		var tip := Vector3(side * wharf, 0.5, QUAY_FACE - 158.0)
		quay.box(STONE, Vector3(8, 1.48, 10.2), tip - Vector3.UP)
		quay.tube(CAP, 0.8, 3.2, tip + Vector3.UP * 0.45)
		quay.tube(Color(0.52, 0.17, 0.15) if side < 0 else Color(0.18, 0.42, 0.27), 0.85, 0.38, tip + Vector3.UP * 3.5)
	quay.commit(root)


static func _crate(b: Blocks, at: Vector3, dark: bool) -> void:
	b.box(WOOD, Vector3(2.2, 0.12, 1.9), at)
	b.box(WOOD if dark else CARGO, Vector3(2.05, 1.11, 1.72), at + Vector3.UP * 0.12)
	for x: float in [-0.74, 0.74]:
		b.box(WOOD.darkened(0.18), Vector3(0.16, 1.13, 1.76), at + Vector3(x, 0.12, 0))
	b.box(CAP, Vector3(0.42, 0.28, 0.022), at + Vector3(-0.2, 0.67, 0.872))


static func _beam(b: Blocks, color: Color, from: Vector3, to: Vector3, thickness: float) -> void:
	var axis := to - from
	# Blocks uses local X as the long axis. Nearly vertical members use the tilt.
	var yaw := -atan2(axis.z, axis.x)
	var tilt := atan2(axis.y, Vector2(axis.x, axis.z).length())
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
	b.box(color, Vector3(axis.length(), thickness, thickness),
		(from + to) * 0.5 - basis.y * thickness * 0.5, yaw, tilt)


static func crane(parent: Node3D) -> void:
	var b := Blocks.new()
	# Four-legged portal with braced legs, travelling wheels and a real trussed jib.
	for x: float in [-2.4, 2.4]:
		for z: float in [-2.8, 2.8]:
			b.box(HARDWARE, Vector3(0.9, 0.62, 1.15), Vector3(x, DECK, z))
			_beam(b, CRANE, Vector3(x, 0.5, z), Vector3(x * 0.60, 9.2, z * 0.67), 0.29)
		for j in 3:
			var y := 0.98 + j * 2.72
			var x0 := lerpf(x, x * 0.60, (y - 0.5) / 8.7)
			var x1 := lerpf(x, x * 0.60, (y + 2.7 - 0.5) / 8.7)
			var z0 := lerpf(2.8, 2.8 * 0.67, (y - 0.5) / 8.7)
			var z1 := lerpf(2.8, 2.8 * 0.67, (y + 2.7 - 0.5) / 8.7)
			_beam(b, GIRDER, Vector3(x0, y, -z0), Vector3(x1, y + 2.7, z1), 0.15)
			_beam(b, CRANE, Vector3(x0, y, z0), Vector3(x1, y + 2.7, -z1), 0.15)
	b.box(CRANE, Vector3(4.0, 0.82, 4.65), Vector3(0, 8.85, 0))
	b.tube(GIRDER, 1.12, 0.62, Vector3(0, 9.67, 0))
	b.box(CRANE, Vector3(2.55, 1.85, 3.05), Vector3(0, 10.27, 0.6))
	b.box(HARDWARE, Vector3(1.89, 0.96, 0.04), Vector3(0, 10.83, -0.95))
	b.box(GIRDER, Vector3(2.36, 1.24, 2.75), Vector3(0, 11.03, 3.15))
	for x: float in [-0.72, 0.72]:
		_beam(b, CRANE, Vector3(x, 12.0, -0.9), Vector3(x, 15.1, -22.0), 0.19)
		_beam(b, CRANE, Vector3(x, 13.66, -0.9), Vector3(x, 15.34, -22.0), 0.17)
		for j in 7:
			var z0 := -0.9 - j * 3.0
			var t0 := float(j) / 7.0
			var t1 := float(j + 1) / 7.0
			_beam(b, GIRDER, Vector3(x, lerpf(12.0,15.10,t0), z0), Vector3(x,lerpf(13.66,15.34,t1), z0 - 3.0), 0.10)
	_beam(b, HARDWARE, Vector3(0, 15.2, -21.8), Vector3(0, 6.7, -21.8), 0.065)
	b.box(GIRDER, Vector3(0.4, 0.38, 0.32), Vector3(0, 6.5, -21.8))
	b.commit(parent)
	_enable_shadows(parent)
	StructureFactory._shape(parent, Vector3(5.4, 9.0, 6.0), Vector3(0, 4.55, 0))
	StructureFactory._shape(parent, Vector3(3.0, 2.5, 5.0), Vector3(0, 11.04, 1.05))
	# The sloped jib is hittable without the former invisible rectangular tower above it.
	var jib: Vector3 = Vector3(0, 2.54, -21.1)
	StructureFactory._shape(parent, Vector3(1.7, 1.12, jib.length()), Vector3(0, 13.78, -11.45))
	var body := parent.get_child(parent.get_child_count() - 1) as CollisionShape3D
	body.rotation.x = atan2(jib.y, -jib.z)


static func warehouse(parent: Node3D, front: int) -> void:
	var b := Blocks.new()
	b.box(CAP, Vector3(28.6, 0.50, 13.1), Vector3(0, 0.04, 0))
	var wall: Color = WAREHOUSE_WALL if front == Fronts.Id.AFRICA else Color(0.44, 0.38, 0.32)
	StructureFactory._box(parent, Vector3(28.0, 5.20, 12.4), Vector3(0, 3.14, 0), wall,
		9 if front == Fronts.Id.AFRICA else 1, 0.85)
	# Two bays, ridge roofs, grey corrugated sheets, loading doors and an outside canopy.
	for x: float in [-7, 7]:
		b.roof(ROOF, Vector3(14.55, 2.55, 13.2), Vector3(x, 5.71, 0))
		b.box(GIRDER, Vector3(6.7, 4.05, 0.18), Vector3(x, 0.56, 6.25))
		b.box(HARDWARE, Vector3(6.2, 3.81, 0.19), Vector3(x, 0.56, 6.31))
		for y: float in [1.01, 1.54, 2.07, 2.60, 3.13, 3.66, 4.19]:
			b.box(ROOF, Vector3(6.15, 0.043, 0.055), Vector3(x, y, 6.43))
		for z: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
			b.box(ROOF.lightened(0.08), Vector3(0.08, 0.075, 0.19), Vector3(x, 8.18, z))
	for x: float in [-12, -9, -6, -3, 0, 3, 6, 9, 12]:
		b.box(CAP, Vector3(1.45, 0.68, 0.16), Vector3(x, 4.23, -6.25))
		b.box(HARDWARE, Vector3(1.22, 0.49, 0.20), Vector3(x, 4.33, -6.30))
	b.box(ROOF, Vector3(25.0, 0.18, 2.7), Vector3(0, 4.82, 7.32))
	for x: float in [-11.5, -0.0, 11.5]:
		b.box(GIRDER, Vector3(0.18, 4.82, 0.18), Vector3(x, DECK, 8.50))
	b.commit(parent)
	_enable_shadows(parent)
	StructureFactory._shape(parent, Vector3(28.5, 6.1, 13.1), Vector3(0, 3.09, 0))


static func _enable_shadows(parent: Node3D) -> void:
	for child in parent.get_children():
		if child is MeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
