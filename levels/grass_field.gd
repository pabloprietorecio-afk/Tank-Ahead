class_name GrassField
extends MultiMeshInstance3D
## Hierba en 3D alrededor de la cámara (paisaje ALTO; sin nieve): una
## rejilla de matas que acompaña a la cámara a saltos de una celda (grass.gdshader). Al montarse
## mira, cada 2 m del campo, si ahí puede crecer (no en ríos y orillas, caminos, calles, playa
## ni trigales) y a qué altura está el suelo, y lo pasa al shader en una textura.

const SPACING: float = 0.75
const HALF_CELLS: int = 23
const RADIUS: float = 17.0
const MAP_STEP: float = 2.0

var arena_half: float = 200.0
var beach_dir: Vector2 = Vector2.ZERO
var beach_from: float = 128.0
var front: int = 0

var paved_areas: Array[Rect2] = []

var _spacing: float = SPACING
var _material: ShaderMaterial


func build() -> void:
	name = "Hierba"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _tuft_mesh()
	var half_cells := HALF_CELLS
	if front == Fronts.Id.AFRICA:
		_spacing = SPACING * 2.0
		half_cells = ceili(RADIUS / _spacing)
	var side: int = half_cells * 2 + 1
	multimesh.instance_count = side * side
	var i: int = 0
	for x in range(-half_cells, half_cells + 1):
		await Loading.breathe()
		for z in range(-half_cells, half_cells + 1):
			multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(x * _spacing, 0.0, z * _spacing)))
			i += 1
	self.multimesh = multimesh
	# Que no la recorte la cámara por estar el nodo «en otro sitio».
	custom_aabb = AABB(Vector3(-RADIUS - 2.0, -2.0, -RADIUS - 2.0), Vector3(RADIUS * 2.0 + 4.0, 30.0, RADIUS * 2.0 + 4.0))
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/grass.gdshader")
	_material.set_shader_parameter("atlas", Scenery.texture("grass_atlas.png"))
	_material.set_shader_parameter("radius", RADIUS)
	_material.set_shader_parameter("spacing", _spacing)
	# En la estepa, más alta y pajiza; en el prado normando, verde y más baja.
	_material.set_shader_parameter("biome", front)
	_material.set_shader_parameter("meadow", true)
	if front == Fronts.Id.AFRICA:
		_material.set_shader_parameter("tint", Color(0.95, 0.82, 0.59))
		_material.set_shader_parameter("tall_min", 0.12)
		_material.set_shader_parameter("tall_max", 0.42)
	elif front == Fronts.Id.KURSK:
		_material.set_shader_parameter("tint", Color(0.96, 0.91, 0.69))
		_material.set_shader_parameter("tall_max", 0.75)
	else:
		_material.set_shader_parameter("tint", Color(0.86, 0.89, 0.74))
		_material.set_shader_parameter("tall_min", 0.12)
		_material.set_shader_parameter("tall_max", 0.43)
	material_override = _material
	await _build_map()


## Cada mata reúne dos abanicos curvados. Los extremos de las hojas se separan
## en profundidad y reciben distinta luz al mirar la mata de lado.
static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn in [0.0, PI * 0.5]:
		var axis := Vector3(cos(turn), 0.0, sin(turn))
		var across := axis.cross(Vector3.UP)
		for half in 2:
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var u: float = (half + corner.x) * 0.5
				var y: float = corner.y
				var bend := absf(u - 0.5) * 0.46 * y
				st.set_normal((Vector3.UP + axis * (u - 0.5) * 0.8 + across * bend).normalized())
				st.set_uv(Vector2(u, 1.0 - y))
				st.add_vertex(axis * (u - 0.5) + Vector3.UP * y + across * bend)
	return st.commit()


## La textura del suelo: R = puede crecer (1) o no (0), G = altura del suelo.
func _build_map() -> void:
	var half: float = arena_half + 12.0
	var cells: int = int(ceil(half * 2.0 / MAP_STEP))
	var image := Image.create(cells, cells, false, Image.FORMAT_RGF)
	var flat: bool = Terrain.is_flat()
	for j in cells:
		await Loading.breathe()
		for i in cells:
			var x: float = -half + (i + 0.5) * MAP_STEP
			var z: float = -half + (j + 0.5) * MAP_STEP
			var grow: float = 1.0
			if Water.deep_at(x, z, 2.5) or Water.drag_at(x, z) < 1.0:
				grow = 0.0
			elif beach_dir != Vector2.ZERO and Vector2(x, z).dot(beach_dir) > beach_from - 14.0:
				grow = 0.0
			for area in paved_areas:
				if area.has_point(Vector2(x,z)):
					grow = 0.0
					break
			image.set_pixel(i, j, Color(grow, 0.0 if flat else Terrain.height(x, z), 0.0))
	# Caminos, calles, plazas, orillas, trincheras... (cintas de suelo) y trigales.
	for node in get_tree().get_nodes_in_group(&"ground_strips"):
		if not node.has_meta(&"ribbon"):
			continue
		var data: Array = node.get_meta(&"ribbon")
		var points: PackedVector2Array = data[0]
		var reach: float = data[1] + 0.8
		var shift: Vector3 = (node as Node3D).global_position
		for k in range(1, points.size()):
			await Loading.breathe()
			var a: Vector2 = points[k - 1] + Vector2(shift.x, shift.z)
			var b: Vector2 = points[k] + Vector2(shift.x, shift.z)
			var steps: int = maxi(int(a.distance_to(b) / MAP_STEP), 1)
			for s in steps + 1:
				_clear_disc(image, a.lerp(b, float(s) / steps), reach, half, cells)
	for node in get_tree().get_nodes_in_group(&"crop_fields"):
		var size: Vector2 = node.get_meta(&"size", Vector2.ZERO)
		var at: Vector3 = (node as Node3D).global_position
		var from := Vector2i(int((at.x - size.x * 0.5 + half) / MAP_STEP), int((at.z - size.y * 0.5 + half) / MAP_STEP))
		var to := Vector2i(int((at.x + size.x * 0.5 + half) / MAP_STEP), int((at.z + size.y * 0.5 + half) / MAP_STEP))
		for j in range(maxi(from.y, 0), mini(to.y + 1, cells)):
			await Loading.breathe()
			for i in range(maxi(from.x, 0), mini(to.x + 1, cells)):
				var c: Color = image.get_pixel(i, j)
				image.set_pixel(i, j, Color(0.0, c.g, 0.0))
	_material.set_shader_parameter("ground_map", ImageTexture.create_from_image(image))
	_material.set_shader_parameter("map_origin", Vector2(-half, -half))
	_material.set_shader_parameter("map_size", cells * MAP_STEP)


func _clear_disc(image: Image, center: Vector2, reach: float, half: float, cells: int) -> void:
	var r: int = int(ceil(reach / MAP_STEP))
	var ci: int = int((center.x + half) / MAP_STEP)
	var cj: int = int((center.y + half) / MAP_STEP)
	for j in range(maxi(cj - r, 0), mini(cj + r + 1, cells)):
		for i in range(maxi(ci - r, 0), mini(ci + r + 1, cells)):
			var cell := Vector2(-half + (i + 0.5) * MAP_STEP, -half + (j + 0.5) * MAP_STEP)
			if cell.distance_to(center) <= reach:
				var c: Color = image.get_pixel(i, j)
				image.set_pixel(i, j, Color(0.0, c.g, 0.0))


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at: Vector3 = camera.global_position
	global_position = Vector3(snappedf(at.x, _spacing), 0.0, snappedf(at.z, _spacing))
	# Los tanques cercanos la aplastan.
	var list := PackedVector4Array()
	for node in get_tree().get_nodes_in_group(&"tanks"):
		var tank := node as Node3D
		if tank == null or list.size() >= 8:
			continue
		var p: Vector3 = tank.global_position
		if Vector2(p.x - at.x, p.z - at.z).length() < RADIUS + 6.0:
			list.append(Vector4(p.x, p.z, 3.4, 0.0))
	_material.set_shader_parameter("tanks", list)
	_material.set_shader_parameter("tank_count", list.size())
