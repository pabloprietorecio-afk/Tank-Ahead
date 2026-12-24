class_name Water
extends RefCounted
## Agua del campo: ríos (hondos: los tanques solo los cruzan por los puentes y los vados),
## arroyos (se vadean por cualquier sitio, más despacio) y ramblas secas del desierto.
##
## Como el relieve (Terrain), cada cauce es una línea conocida: no hace falta preguntar a la
## física dónde hay agua. `deep_at()` dice si un punto cae en agua honda (ahí no aparece ni se
## coloca nada) y `drag_at()` cuánto frena el agua a un tanque. Para que los tanques no entren
## en el río, cada tramo lleva una barrera invisible en una capa propia (Tank.LAYER_WATER) que
## solo tocan ellos: los disparos y la vista pasan por encima del agua. La máquina la ve en su
## mapa de rutas (NavGrid) y con sus rayos, y cruza por donde hay paso.

enum Kind { RIVER, STREAM, WADI }

## Anchura media (m) de cada tipo de cauce, de orilla a orilla.
const HALF_WIDTH: Array[float] = [8.0, 3.2, 5.0]
## Lo que frena a un tanque: vado de un río, arroyo y rambla.
const FORD_DRAG: float = 0.55
const STREAM_DRAG: float = 0.7
const WADI_DRAG: float = 0.9
## Media anchura del paso de un puente y de un vado (a lo largo del río).
const BRIDGE_HALF: float = 7.0
const FORD_HALF: float = 10.0
## El río corre hundido en su cauce: el agua, tanto bajo el llano (m), y las orillas en talud de
## tantos metros de ancho desde el borde del agua.
const RIVER_SINK: float = 0.95
const BANK_SLOPE: float = 2.4
## Por dónde se recorta el suelo (desde el centro del río, además de su media anchura): dentro de
## los taludes, para que su borde de arriba tape el corte.
const CUT_MARGIN: float = 1.0

static var _courses: Array[Course] = []
static var _basins: Array[Rect2] = []


## Un cauce: la línea por la que corre y sus pasos.
class Course:
	var kind: int = Kind.RIVER
	var points: PackedVector2Array
	var half_width: float = 8.0
	## Pasos: {"at": centro, "dir": dirección del río ahí, "half": media anchura del paso,
	## "bridge": bool, "distance": metros desde el comienzo del cauce}.
	var crossings: Array[Dictionary] = []
	## Rectángulo que contiene el cauce entero (con su anchura): fuera de él no hay que mirar más.
	var bounds := Rect2()

	func measure() -> void:
		bounds = Rect2(points[0], Vector2.ZERO)
		for point in points:
			bounds = bounds.expand(point)
		bounds = bounds.grow(half_width + 1.0)

	## Añade un paso a `distance` metros del comienzo del cauce.
	func add_crossing(distance: float, bridge: bool) -> Dictionary:
		var crossing: Dictionary = {
			"at": Ribbon.point_at(points, distance), "dir": Ribbon.direction_at(points, distance),
			"half": Water.BRIDGE_HALF if bridge else Water.FORD_HALF, "bridge": bridge, "distance": distance,
		}
		crossings.append(crossing)
		return crossing

	## El paso en el que cae `point` (vacío si no cae en ninguno). `slack` ensancha el paso.
	func crossing_at(point: Vector2, slack: float = 0.0) -> Dictionary:
		for crossing in crossings:
			var offset: Vector2 = point - (crossing["at"] as Vector2)
			var dir: Vector2 = crossing["dir"]
			if absf(offset.dot(dir)) <= crossing["half"] + slack and absf(offset.dot(Vector2(-dir.y, dir.x))) <= half_width + 8.0:
				return crossing
		return {}


static func clear() -> void:
	_courses.clear()
	_basins.clear()


static func courses() -> Array[Course]:
	return _courses


static func add(course: Course) -> void:
	course.measure()
	_courses.append(course)


static func add_basin(bounds: Rect2) -> void:
	_basins.append(bounds)


## ¿Cae el punto en agua honda (un río, fuera de sus pasos)? `margin` aleja además de la orilla.
static func deep_at(x: float, z: float, margin: float = 0.0) -> bool:
	var point := Vector2(x, z)
	for basin in _basins:
		if basin.grow(margin).has_point(point):
			return true
	for course in _courses:
		if course.kind != Kind.RIVER or not course.bounds.grow(margin).has_point(point):
			continue
		if Ribbon.distance_to(course.points, point) < course.half_width + margin and course.crossing_at(point, -margin - 1.0).is_empty():
			return true
	return false


## Factor de velocidad de un tanque en ese punto: 1 en seco, menos metido en el agua.
static func drag_at(x: float, z: float) -> float:
	if _courses.is_empty():
		return 1.0
	var point := Vector2(x, z)
	for course in _courses:
		if not course.bounds.has_point(point) or Ribbon.distance_to(course.points, point) >= course.half_width:
			continue
		match course.kind:
			Kind.STREAM:
				return STREAM_DRAG
			Kind.WADI:
				return WADI_DRAG
			_:
				var crossing: Dictionary = course.crossing_at(point)
				if not crossing.is_empty() and not crossing["bridge"]:
					return FORD_DRAG
	return 1.0


## ¿Es este punto parte de un paso (puente o vado) por el que la máquina puede trazar ruta?
## Lo usa NavGrid para dar por libres esas celdas aunque rocen las barreras de los lados.
static func on_crossing(x: float, z: float) -> bool:
	var point := Vector2(x, z)
	for course in _courses:
		if course.kind != Kind.RIVER:
			continue
		for crossing in course.crossings:
			var offset: Vector2 = point - (crossing["at"] as Vector2)
			var dir: Vector2 = crossing["dir"]
			if absf(offset.dot(dir)) <= crossing["half"] - 3.4 and absf(offset.dot(Vector2(-dir.y, dir.x))) <= course.half_width + 7.0:
				return true
	return false


## Rectángulos que ocupa el cauce (uno por tramo), para que el decorado no se le ponga encima.
static func rects(course: Course, margin: float = 3.0) -> Array[Rect2]:
	var list: Array[Rect2] = []
	var reach: float = course.half_width + margin
	for i in range(1, course.points.size()):
		var a: Vector2 = course.points[i - 1]
		var b: Vector2 = course.points[i]
		var rect := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())
		list.append(rect.grow(reach))
	return list


## Monta el cauce en el campo: el agua (o el lecho seco), las orillas, las barreras del río y
## sus vados. Los puentes los pone PropFactory.bridge() sobre cada paso (ver Arena).
static func build(course: Course, front: int) -> Node3D:
	course.measure()
	_courses.append(course)
	var root := Node3D.new()
	root.name = "Cauce"
	var desert: bool = front == Fronts.Id.AFRICA
	var width: float = course.half_width * 2.0
	if course.kind == Kind.WADI:
		var sand: Color = Fronts.ground_colors(front)[2]
		root.add_child(Ribbon.node(course.points, course.half_width + 1.5, Ribbon.Y_BANK, Ribbon.strip(sand.darkened(0.12), sand.darkened(0.4), 5, width + 3.0, 0.9)))
		return root
	var mud: Color = Fronts.ground_colors(front)[2].darkened(0.15)
	var river: bool = course.kind == Kind.RIVER
	if river:
		# El río va hundido en su cauce, con las orillas en talud de tierra mojada que bajan
		# hasta el agua (el suelo de encima se recorta: ver cut_ground). En los vados el cauce
		# sube en rampa hasta el llano, por donde cruzan los tanques.
		var bank_look: ShaderMaterial = Ribbon.strip(mud, mud.darkened(0.55), 2, BANK_SLOPE * 2.0, 0.0)
		for span: Array in _dry_spans(course):
			var stretch: PackedVector2Array = _slice(course.points, span[0], span[1])
			if stretch.size() < 2:
				continue
			for side: float in [-1.0, 1.0]:
				root.add_child(_slope(stretch, course.half_width - 0.4, course.half_width + BANK_SLOPE, -RIVER_SINK - 0.25, 0.03, side, bank_look))
		for crossing in course.crossings:
			if crossing["bridge"]:
				continue
			for end: float in [-1.0, 1.0]:
				root.add_child(_ramp(course, crossing, end, bank_look))
	else:
		# Con el paisaje detallado la hierba llega casi al agua: solo una franja de barro, más comida.
		var bank: float = 1.3 if Scenery.detailed() else 2.2
		root.add_child(Ribbon.node(course.points, course.half_width + bank, Ribbon.Y_BANK, Ribbon.strip(mud, mud.darkened(0.5), 2, width + bank * 2.0, 1.0 if Scenery.detailed() else 0.8)))
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/water.gdshader")
	water.set_shader_parameter("noise_tex", VectorMaterials.noise())
	water.set_shader_parameter("width", width)
	if desert:
		water.set_shader_parameter("deep_color", Color(0.1, 0.2, 0.2))
		water.set_shader_parameter("shallow_color", Color(0.4, 0.42, 0.3))
	if course.kind == Kind.STREAM:
		water.set_shader_parameter("shallows", 0.75)
		water.set_shader_parameter("flow", 1.8)
	if Scenery.detailed():
		water.set_shader_parameter("mirror", 1.0)
	var surface: MeshInstance3D = Ribbon.node(course.points, course.half_width + (0.2 if river else 0.0), -RIVER_SINK if river else Ribbon.Y_WATER, water)
	surface.add_to_group(&"water_surfaces")
	root.add_child(surface)
	if Scenery.high():
		surface.layers = Scenery.WATER_LAYER
		# Las sondas, un momento después de montar el campo: si fotografían en el primer
		# fotograma, el cielo aún no está listo y el agua sale negra.
		root.ready.connect(func() -> void: _add_probes(root, course), CONNECT_ONE_SHOT)
	if course.kind != Kind.RIVER:
		return root
	# Vados: un tramo de agua clara y baja, con piedras que asoman.
	var shallow: ShaderMaterial = water.duplicate()
	shallow.set_shader_parameter("shallows", 1.0)
	shallow.set_shader_parameter("shallow_color", Color(0.42, 0.44, 0.33))
	shallow.set_shader_parameter("flow", 2.4)
	for crossing in course.crossings:
		if crossing["bridge"]:
			continue
		var from: float = crossing["distance"] - crossing["half"]
		var patch := PackedVector2Array()
		for step in 6:
			patch.append(Ribbon.point_at(course.points, from + crossing["half"] * 2.0 * step / 5.0))
		var ford: MeshInstance3D = Ribbon.node(patch, course.half_width - 0.3, Ribbon.Y_WATER + 0.03, shallow)
		ford.add_to_group(&"water_surfaces")
		if Scenery.high():
			ford.layers = Scenery.WATER_LAYER
		root.add_child(ford)
	# Barreras: una caja por tramo, cortada donde hay paso.
	var marks: PackedFloat32Array = Ribbon.lengths(course.points)
	for i in range(1, course.points.size()):
		var spans: Array = [[marks[i - 1], marks[i]]]
		for crossing in course.crossings:
			var low: float = crossing["distance"] - crossing["half"]
			var high: float = crossing["distance"] + crossing["half"]
			var cut: Array = []
			for span: Array in spans:
				if high <= span[0] or low >= span[1]:
					cut.append(span)
					continue
				if low > span[0]:
					cut.append([span[0], low])
				if high < span[1]:
					cut.append([high, span[1]])
			spans = cut
		var a: Vector2 = course.points[i - 1]
		var b: Vector2 = course.points[i]
		var length: float = marks[i] - marks[i - 1]
		if length <= 0.0:
			continue
		for span: Array in spans:
			if span[1] - span[0] < 0.3:
				continue
			var from: Vector2 = a.lerp(b, (span[0] - marks[i - 1]) / length)
			var to: Vector2 = a.lerp(b, (span[1] - marks[i - 1]) / length)
			root.add_child(_barrier(from, to, course.half_width))
	return root


## Tramos del río (en metros desde su comienzo) que no son vado: ahí va hundido.
static func _dry_spans(course: Course) -> Array:
	var total: float = Ribbon.lengths(course.points)[course.points.size() - 1]
	var spans: Array = [[0.0, total]]
	for crossing in course.crossings:
		if crossing["bridge"]:
			continue
		var low: float = crossing["distance"] - crossing["half"]
		var high: float = crossing["distance"] + crossing["half"]
		var cut: Array = []
		for span: Array in spans:
			if high <= span[0] or low >= span[1]:
				cut.append(span)
				continue
			if low > span[0]:
				cut.append([span[0], low])
			if high < span[1]:
				cut.append([high, span[1]])
		spans = cut
	return spans


## Trozo de la línea entre `from` y `to` metros de su comienzo (con un punto cada pocos metros).
static func _slice(points: PackedVector2Array, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var marks: PackedFloat32Array = Ribbon.lengths(points)
	out.append(Ribbon.point_at(points, from))
	for i in points.size():
		if marks[i] > from and marks[i] < to:
			out.append(points[i])
	out.append(Ribbon.point_at(points, to))
	return out


## Talud de una orilla a lo largo de `points`, del lado `side` (+1 izquierda, -1 derecha): de
## `inner` m del centro a la altura `y_in` hasta `outer` m a `y_out`. UV.x de 0,5 (agua) a 1 (llano),
## como la mitad de una cinta de barro (ground_strip, patrón 2: más oscuro y mojado junto al agua).
static func _slope(points: PackedVector2Array, inner: float, outer: float, y_in: float, y_out: float, side: float, look: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	var count: int = points.size()
	for i in count:
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 1, count - 1)]
		var dir: Vector2 = (after - before).normalized()
		var normal_side := Vector2(-dir.y, dir.x) * side
		if i > 0:
			run += points[i - 1].distance_to(points[i])
		var low: Vector2 = points[i] + normal_side * inner
		var high: Vector2 = points[i] + normal_side * outer
		tool.set_uv(Vector2(0.5, run))
		tool.add_vertex(Vector3(low.x, y_in, low.y))
		tool.set_uv(Vector2(1.0, run))
		tool.add_vertex(Vector3(high.x, y_out, high.y))
	for i in count - 1:
		var a: int = i * 2
		# Caras hacia arriba (hacia el agua y el cielo), según el lado.
		var quad: Array = [a, a + 2, a + 1, a + 1, a + 2, a + 3] if side > 0.0 else [a, a + 1, a + 2, a + 2, a + 1, a + 3]
		for index: int in quad:
			tool.add_index(index)
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Rampa del cauce que sube al vado: de lado a lado del río, desde el agua (a 3 m del vado) hasta
## el llano en el borde del vado. `end` -1 es la entrada aguas arriba y +1 la de aguas abajo.
static func _ramp(course: Course, crossing: Dictionary, end: float, look: Material) -> MeshInstance3D:
	var edge: float = crossing["distance"] + end * crossing["half"]
	var foot: float = edge + end * 3.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach: float = course.half_width + BANK_SLOPE
	var rows: Array = [[foot, -RIVER_SINK - 0.25], [edge, 0.03]]
	for row: Array in rows:
		var at: Vector2 = Ribbon.point_at(course.points, row[0])
		var dir: Vector2 = Ribbon.direction_at(course.points, row[0])
		var across := Vector2(-dir.y, dir.x)
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = at + across * side * reach
			tool.set_uv(Vector2(0.5 + side * 0.5, row[0]))
			tool.add_vertex(Vector3(p.x, row[1], p.y))
	var quad: Array = [0, 2, 1, 1, 2, 3] if end > 0.0 else [0, 1, 2, 1, 3, 2]
	for index: int in quad:
		tool.add_index(index)
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Recorta el suelo (VectorMaterials.ground) por el cauce de los ríos hundidos, fuera de los vados,
## con una máscara de 2 m por píxel. Sin ríos, el suelo de siempre (sin recorte).
static func cut_ground(material: ShaderMaterial) -> void:
	var rivers: Array[Course] = []
	var bounds := Rect2()
	for course in _courses:
		if course.kind == Kind.RIVER:
			bounds = course.bounds if rivers.is_empty() else bounds.merge(course.bounds)
			rivers.append(course)
	if rivers.is_empty():
		material.shader = load("res://shaders/grid_ground.gdshader")
		return
	material.shader = load("res://shaders/grid_ground_cut.gdshader")
	var step: float = 2.0
	bounds = bounds.grow(8.0)
	var cells := Vector2i(int(ceil(bounds.size.x / step)), int(ceil(bounds.size.y / step)))
	var image := Image.create(cells.x, cells.y, false, Image.FORMAT_L8)
	for course in rivers:
		var radius: float = (course.half_width + CUT_MARGIN) / step
		for span: Array in _dry_spans(course):
			var stretch: PackedVector2Array = _slice(course.points, span[0], span[1])
			for k in range(1, stretch.size()):
				var a: Vector2 = stretch[k - 1]
				var b: Vector2 = stretch[k]
				var steps: int = maxi(int(a.distance_to(b) / step), 1)
				for t in steps + 1:
					var c: Vector2 = (a.lerp(b, float(t) / steps) - bounds.position) / step
					for j in range(maxi(int(c.y - radius), 0), mini(int(c.y + radius) + 1, cells.y)):
						for i in range(maxi(int(c.x - radius), 0), mini(int(c.x + radius) + 1, cells.x)):
							if Vector2(i + 0.5, j + 0.5).distance_to(c) <= radius:
								image.set_pixel(i, j, Color.WHITE)
	material.set_shader_parameter("river_mask", ImageTexture.create_from_image(image))
	material.set_shader_parameter("mask_origin", bounds.position)
	material.set_shader_parameter("mask_size", Vector2(cells) * step)


## Paisaje en ALTO: sondas de reflejo a lo largo del cauce, cada ~70 m, que fotografían una vez
## la orilla, los árboles y el cielo al empezar la partida. Solo las recibe el agua (su capa de
## dibujo propia) y el agua no sale en ellas.
static func _add_probes(root: Node3D, course: Course) -> void:
	await root.get_tree().create_timer(0.6, true).timeout
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	# Avoid a burst of expensive cubemap renders during loading or on a degraded device.
	while Loading.current != null:
		await root.get_tree().process_frame
		if not is_instance_valid(root) or not root.is_inside_tree():
			return
	var total: float = Ribbon.lengths(course.points)[course.points.size() - 1]
	var count: int = maxi(1, int(ceil(total / 70.0)))
	var step: float = total / count
	for i in count:
		if OS.get_name() == "Android" and GameSettings.graphics_auto and GameSettings.performance_stage >= 2:
			return
		var at: Vector2 = Ribbon.point_at(course.points, step * (i + 0.5))
		var probe := ReflectionProbe.new()
		probe.name = "Reflejo"
		probe.position = Vector3(at.x, 1.2, at.y)
		probe.size = Vector3(step + 50.0, 36.0, step + 50.0)
		probe.box_projection = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.max_distance = 260.0
		probe.cull_mask = 0xFFFFF & ~Scenery.WATER_LAYER
		probe.reflection_mask = Scenery.WATER_LAYER
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		# Sin la bruma del horizonte el reflejo sale lechoso: algo más apagado que el cielo.
		probe.intensity = 0.62
		probe.mesh_lod_threshold = 4.0
		probe.add_to_group(&"adaptive_reflection")
		root.add_child(probe)
		if OS.get_name() == "Android" and i + 1 < count:
			await root.get_tree().create_timer(0.25, true).timeout
			if not is_instance_valid(root) or not root.is_inside_tree():
				return


## Barrera invisible de un tramo de río: solo la tocan los tanques.
static func _barrier(from: Vector2, to: Vector2, half_width: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Rio"
	body.collision_layer = Tank.LAYER_WATER
	body.collision_mask = 0
	var middle: Vector2 = (from + to) * 0.5
	var dir: Vector2 = to - from
	body.position = Vector3(middle.x, 2.0, middle.y)
	body.rotation.y = atan2(-dir.y, dir.x)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Un poco más larga que el tramo, para que no queden rendijas en las curvas.
	box.size = Vector3(dir.length() + 1.2, 4.0, maxf(half_width * 2.0 - 1.6, 1.0))
	shape.shape = box
	body.add_child(shape)
	return body
