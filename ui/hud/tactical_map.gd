class_name TacticalMap
extends RefCounted
## Mapa táctico del campo de batalla, dibujado una vez al empezar la partida: agua y puentes,
## caminos y calles, vías, trincheras, pueblos y edificios, árboles y setos, trigales y lomas
## (sombreadas con luz del noroeste). Lo usan el radar (en tenue, girado con la torreta) y el
## mapa grande que se abre al tocar el radar (BattleMap, con el norte arriba).
##
## Una imagen RGBA de un píxel por metro: el campo queda transparente y encima van, opacos, los
## elementos; las lomas son un velo claro u oscuro. Píxel (i, j) = punto (origin.x + i, origin.y + j)
## del plano XZ: el norte (-Z) queda arriba.

## Metros por píxel.
const STEP: float = 1.0
## Margen alrededor del campo (m).
const MARGIN: float = 20.0
## Medio lado del campo (m), el ARENA_HALF de levels/arena.gd.
const FIELD_HALF: float = 200.0

const WATER := Color(0.27, 0.52, 0.9, 1.0)
const SEA := Color(0.2, 0.42, 0.78, 1.0)
const ROAD := Color(0.78, 0.7, 0.5, 1.0)
const PAVED := Color(0.72, 0.7, 0.66, 1.0)
const RAIL := Color(0.42, 0.4, 0.38, 1.0)
const TRENCH := Color(0.45, 0.32, 0.2, 1.0)
const WADI := Color(0.74, 0.62, 0.42, 0.8)
const BRIDGE := Color(0.92, 0.9, 0.84, 1.0)
const BUILDING := Color(0.93, 0.88, 0.8, 1.0)
const BUILDING_EDGE := Color(0.35, 0.25, 0.2, 1.0)
const RUBBLE := Color(0.6, 0.55, 0.5, 0.9)
const TREE := Color(0.16, 0.5, 0.2, 0.95)
const HEDGE := Color(0.1, 0.36, 0.14, 1.0)
const CROP := Color(0.78, 0.68, 0.25, 0.7)
const BORDER := Color(0.95, 0.4, 0.2, 0.8)

static var _cache: Dictionary = {}


## El mapa de la partida actual (se dibuja la primera vez que se pide): {"texture", "origin",
## "size", "field"} con `origin` la esquina noroeste (m), `size` el lado (m) y `field` el color
## del campo para el mapa grande (el radar lo deja transparente).
static func of(tree: SceneTree) -> Dictionary:
	var scene: Node = tree.current_scene
	if scene == null:
		return {}
	var key: int = scene.get_instance_id()
	if _cache.get("scene", -1) != key:
		_cache = _build(scene)
		_cache["scene"] = key
	return _cache


static func _build(scene: Node) -> Dictionary:
	var playable: Rect2 = scene.get_meta(&"playable_field",Rect2(-FIELD_HALF,-FIELD_HALF,FIELD_HALF*2.0,FIELD_HALF*2.0))
	var bounds := playable.grow(MARGIN)
	# Square texture and scalar size are required by the radar shader; outline the real playable rectangle.
	var span := maxf(bounds.size.x,bounds.size.y)
	var cells := ceili(span / STEP)
	var origin := bounds.get_center() - Vector2.ONE * (cells * STEP * .5)
	var image := Image.create(cells, cells, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	_relief(image, origin, cells)
	var desert: bool = GameSession.front == Fronts.Id.AFRICA
	# En el desierto las pistas, más oscuras que la arena; en el resto, más claras que el campo.
	var road: Color = Color(0.45, 0.35, 0.24, 1.0) if desert else ROAD
	var ground: Array[Color] = Fronts.ground_colors(GameSession.front)
	var field_color: Color = ground[0].lerp(ground[1], 0.3).darkened(0.2)
	# Trigales y girasoles.
	for node in scene.get_tree().get_nodes_in_group(&"crop_fields"):
		var field := node as Node3D
		var size: Vector2 = field.get_meta(&"size", Vector2.ZERO)
		var corners := PackedVector2Array()
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var p: Vector3 = field.global_transform * Vector3(corner.x * size.x, 0.0, corner.y * size.y)
			corners.append(Vector2(p.x, p.z))
		_fill_polygon(image, origin, cells, corners, CROP)
	# Cintas de suelo: caminos, calles y plazas, vías, trincheras, lechos secos.
	for node in scene.get_tree().get_nodes_in_group(&"ground_strips"):
		var strip := node as MeshInstance3D
		if strip == null or not strip.has_meta(&"ribbon"):
			continue
		var material := strip.material_override as ShaderMaterial
		var pattern: int = int(material.get_shader_parameter("pattern")) if material != null and material.get_shader_parameter("pattern") != null else 0
		var color: Color
		match pattern:
			0:
				color = road
			1:
				color = PAVED
			3, 6:
				# Balasto y traviesas de la vía (los puentes del río van aparte).
				color = RAIL
			4:
				color = TRENCH
			5:
				color = WADI
			_:
				continue
		var data: Array = strip.get_meta(&"ribbon")
		var shift: Vector3 = strip.global_position
		var points := PackedVector2Array()
		for point: Vector2 in data[0]:
			points.append(point + Vector2(shift.x, shift.z))
		_stroke(image, origin, cells, points, maxf(float(data[1]), 1.0), color)
	# Ríos y arroyos, y sus pasos.
	for course in Water.courses():
		if course.kind == Water.Kind.WADI:
			continue
		_stroke(image, origin, cells, course.points, course.half_width, WATER)
		for crossing: Dictionary in course.crossings:
			if not crossing.get("bridge", false):
				continue
			var at: Vector2 = crossing["at"]
			var dir: Vector2 = (crossing["dir"] as Vector2).normalized()
			var across := Vector2(-dir.y, dir.x) * (course.half_width + 4.0)
			var along: Vector2 = dir * maxf(float(crossing["half"]), 3.0)
			_fill_polygon(image, origin, cells, PackedVector2Array([at - across - along, at + across - along, at + across + along, at - across + along]), BRIDGE)
	# Edificios, árboles, setos y demás: por la planta de su forma de choque.
	var trees: Array[Vector2] = []
	for node in scene.find_children("*", "Destructible", true, false):
		var prop := node as Destructible
		if prop == null or prop.is_destroyed:
			continue
		for child in prop.get_children():
			var shape := child as CollisionShape3D
			if shape == null or shape.shape == null:
				continue
			var xf: Transform3D = shape.global_transform
			if shape.shape is BoxShape3D:
				var box: Vector3 = (shape.shape as BoxShape3D).size * xf.basis.get_scale()
				var corners := PackedVector2Array()
				var raw: Vector3 = (shape.shape as BoxShape3D).size * 0.5
				for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
					var p: Vector3 = xf * Vector3(corner.x * raw.x, 0.0, corner.y * raw.z)
					corners.append(Vector2(p.x, p.z))
				var long_side: float = maxf(box.x, box.z)
				var short_side: float = minf(box.x, box.z)
				if BuildingDamage.is_building(prop) or (box.y >= 2.5 and box.x * box.z >= 12.0):
					if prop.indestructible and long_side > 40.0:
						continue
					_fill_polygon(image, origin, cells, corners, BUILDING, BUILDING_EDGE)
				elif box.x * box.z <= 3.0 and box.y >= 2.5:
					trees.append(Vector2(xf.origin.x, xf.origin.z))
				elif (long_side > 5.0 and short_side < 3.2 and box.y >= 1.0) or (box.x * box.z >= 3.0 and box.y >= 0.6):
					# Setos, taludes, muros, sacos, ruinas...: del color de lo que son (sus cascotes).
					var tone: Color = prop.debris_color
					var green: bool = tone.g > tone.r * 1.05 and tone.g > tone.b
					_fill_polygon(image, origin, cells, corners, HEDGE if green else Color(tone.lightened(0.15), 0.95))
			elif shape.shape is CylinderShape3D or shape.shape is CapsuleShape3D:
				if xf.basis.get_scale().y * (shape.shape.get("height") as float) >= 2.5:
					trees.append(Vector2(xf.origin.x, xf.origin.z))
	for at in trees:
		_disc(image, origin, cells, at, 2.6, TREE)
	# Límite del campo.
	_stroke(image, origin, cells, PackedVector2Array([playable.position,Vector2(playable.end.x,playable.position.y),playable.end,Vector2(playable.position.x,playable.end.y),playable.position]),0.6,BORDER)
	image.generate_mipmaps()
	return {"texture": ImageTexture.create_from_image(image), "origin": origin, "size": cells * STEP, "field": field_color}


## Lomas (sombreado con luz del noroeste) y mar, en una rejilla de 4 m que luego se amplía.
static func _relief(image: Image, origin: Vector2, cells: int) -> void:
	var grid: float = 4.0
	var n: int = int(ceil(cells * STEP / grid)) + 1
	var flat: bool = Terrain.is_flat()
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	if not flat:
		for j in n:
			for i in n:
				heights[j * n + i] = Terrain.height(origin.x + i * grid, origin.y + j * grid)
	var small := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var light := Vector2(-0.7071, -0.7071)
	for j in n:
		for i in n:
			var x: float = origin.x + i * grid
			var z: float = origin.y + j * grid
			if Backdrop.in_sea(x, z):
				small.set_pixel(i, j, SEA)
				continue
			if flat:
				small.set_pixel(i, j, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var hx: float = heights[j * n + mini(i + 1, n - 1)] - heights[j * n + maxi(i - 1, 0)]
			var hz: float = heights[mini(j + 1, n - 1) * n + i] - heights[maxi(j - 1, 0) * n + i]
			var slope := Vector2(hx, hz) / (2.0 * grid)
			# Cara al noroeste (contra la pendiente que sube hacia allí) clara; la otra, oscura.
			var lit: float = clampf(-slope.dot(light) * 4.0, -1.0, 1.0)
			small.set_pixel(i, j, Color(1.0, 1.0, 0.9, lit * 0.45) if lit > 0.0 else Color(0.0, 0.05, 0.0, -lit * 0.5))
	small.resize(cells, cells, Image.INTERPOLATE_BILINEAR)
	image.blit_rect(small, Rect2i(0, 0, cells, cells), Vector2i.ZERO)


## Trazo grueso a lo largo de `points` (media anchura `half` m).
static func _stroke(image: Image, origin: Vector2, cells: int, points: PackedVector2Array, half: float, color: Color) -> void:
	for k in range(1, points.size()):
		var a: Vector2 = points[k - 1]
		var b: Vector2 = points[k]
		var steps: int = maxi(int(a.distance_to(b) / maxf(half * 0.5, STEP)), 1)
		for s in steps + 1:
			_disc(image, origin, cells, a.lerp(b, float(s) / steps), half, color)


static func _disc(image: Image, origin: Vector2, cells: int, center: Vector2, radius: float, color: Color) -> void:
	var c: Vector2 = (center - origin) / STEP
	var r: float = radius / STEP
	for j in range(maxi(int(c.y - r), 0), mini(int(c.y + r) + 1, cells)):
		for i in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, cells)):
			if Vector2(i + 0.5, j + 0.5).distance_to(c) <= r:
				_put(image, i, j, color)


## Rellena un polígono convexo (en metros); con `edge`, también su contorno.
static func _fill_polygon(image: Image, origin: Vector2, cells: int, polygon: PackedVector2Array, color: Color, edge: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var local := PackedVector2Array()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for p in polygon:
		var q: Vector2 = (p - origin) / STEP
		local.append(q)
		low = low.min(q)
		high = high.max(q)
	var grown: PackedVector2Array = Geometry2D.offset_polygon(local, -0.9)[0] if edge.a > 0.0 and not Geometry2D.offset_polygon(local, -0.9).is_empty() else local
	for j in range(maxi(int(low.y), 0), mini(int(high.y) + 1, cells)):
		for i in range(maxi(int(low.x), 0), mini(int(high.x) + 1, cells)):
			var cell := Vector2(i + 0.5, j + 0.5)
			if not Geometry2D.is_point_in_polygon(cell, local):
				continue
			if edge.a > 0.0 and not Geometry2D.is_point_in_polygon(cell, grown):
				_put(image, i, j, edge)
			else:
				_put(image, i, j, color)


static func _put(image: Image, i: int, j: int, color: Color) -> void:
	if color.a >= 0.99:
		image.set_pixel(i, j, color)
	else:
		var under: Color = image.get_pixel(i, j)
		var a: float = color.a + under.a * (1.0 - color.a)
		var rgb: Color = (color * color.a + under * under.a * (1.0 - color.a)) / maxf(a, 0.001)
		image.set_pixel(i, j, Color(rgb.r, rgb.g, rgb.b, a))
