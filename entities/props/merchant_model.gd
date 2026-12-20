extends RefCounted
## Compact break-bulk freighter for the port missions. Original geometry, using the
## NPS photographs of SS Jeremiah O'Brien as a silhouette reference, not a 1:1 replica:
## https://www.nps.gov/places/ss-jeremiah-o-brien.htm
## Longitudinal axis +X is the bow. Local y=0 is the design waterline.
## Two batched meshes keep the model inexpensive even with the objective outline.

# Station: x, waterline half breadth, sheer height, deck half breadth.
const STATIONS := [
	Vector4(-26.0, 0.32, 3.6, 0.85),
	Vector4(-24.4, 2.15, 3.43, 2.73),
	Vector4(-21.0, 3.55, 3.22, 3.92),
	Vector4(-16.0, 4.12, 3.05, 4.28),
	Vector4(-9.0, 4.27, 2.94, 4.37),
	Vector4(2.0, 4.27, 2.94, 4.37),
	Vector4(10.0, 4.10, 3.00, 4.27),
	Vector4(17.0, 3.33, 3.20, 3.72),
	Vector4(21.3, 2.25, 3.49, 2.87),
	Vector4(24.4, 1.17, 3.85, 1.65),
	Vector4(26.0, 0.04, 4.23, 0.17),
]
const RED := Color("#884335")
const WATERLINE := Color("#964e3d")
const STEEL := Color("#3d4c50")
const RAIL := Color("#9d9c86")
const CREAM := Color("#c1bba4")
const WOOD := Color("#8d7457")
const CANVAS := Color("#7d8874")
const GLASS := Color("#283f43")


static func build(model: Node3D) -> void:
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STATIONS.size() - 1:
		var a: Vector4 = STATIONS[i]
		var b: Vector4 = STATIONS[i + 1]
		var al := _section(a, -1.0)
		var bl := _section(b, -1.0)
		var ar := _section(a, 1.0)
		var br := _section(b, 1.0)
		for j in 5:
			var paint: Color = [RED.darkened(0.18), RED, WATERLINE, STEEL, STEEL.lightened(0.10)][j]
			paint = paint.lightened(0.028 * sin(i * 2.1 + j))
			_quad(hull, al[j], bl[j], bl[j + 1], al[j + 1], paint, Vector3.FORWARD)
			_quad(hull, ar[j], br[j], br[j + 1], ar[j + 1], paint, Vector3.BACK)
		_quad(hull, al[5], bl[5], br[5], ar[5], WOOD.lightened(0.04 * sin(i)), Vector3.UP)
		_quad(hull, al[0], bl[0], br[0], ar[0], RED.darkened(0.27), Vector3.DOWN)
	for i in [0, STATIONS.size() - 1]:
		var station: Vector4 = STATIONS[i]
		var left := _section(station, -1.0)
		var right := _section(station, 1.0)
		for j in 5:
			_quad(hull, left[j], right[j], right[j + 1], left[j + 1],
				RED if j < 3 else STEEL, Vector3.RIGHT if i > 0 else Vector3.LEFT)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/merchant_hull.gdshader")
	paint.set_shader_parameter("noise_tex", VectorMaterials.noise())
	_finish(model, hull, "MerchantHull", paint)

	var items := SurfaceTool.new()
	items.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tapered bridge, overhanging wings, windows recessed under the brow.
	_box(items, Vector3(-3.0, 3.83, 0.0), Vector3(8.7, 1.76, 6.35), CREAM.darkened(0.09))
	_box(items, Vector3(-2.2, 5.18, 0.0), Vector3(5.5, 1.07, 5.8), CREAM)
	_box(items, Vector3(0.38, 5.22, 0.0), Vector3(0.22, 0.37, 4.9), GLASS)
	for i in 6:
		_box(items, Vector3(0.51, 5.22, -2.31 + i * 0.92), Vector3(0.07, 0.45, 0.13), CREAM)
	_box(items, Vector3(-1.55, 5.79, 0.0), Vector3(4.3, 0.16, 6.65), CREAM.lightened(0.08))
	_box(items, Vector3(-4.99, 5.13, 0.0), Vector3(0.9, 0.53, 5.2), CREAM.darkened(0.06))
	_tube(items, Vector3(-5.3, 5.73, 0.0), Vector3(-5.58, 8.7, 0.0), 0.74, 0.65, STEEL.darkened(0.35))
	_tube(items, Vector3(-5.55, 8.34, 0.0), Vector3(-5.62, 8.86, 0.0), 0.7, 0.73, RED)
	_tube(items, Vector3(-5.62, 8.86, 0.0), Vector3(-5.63, 8.95, 0.0), 0.69, 0.69, GLASS)
	for side in [-1.0, 1.0]:
		for i in 5:
			_box(items, Vector3(-6.3 + i * 1.37, 4.04, side * 3.18), Vector3(0.26, 0.31, 0.10), GLASS)
		# Canvas-covered lifeboats hung under davits, not loose boxes on deck.
		_tube(items, Vector3(-5.8, 4.81, side * 3.45), Vector3(-2.25, 4.81, side * 3.45), 0.37, 0.26, CREAM, 8)
		_box(items, Vector3(-4.1, 5.04, side * 3.45), Vector3(3.2, 0.13, 0.57), CANVAS)
		for x in [-5.4, -2.55]:
			_tube(items, Vector3(x, 4.53, side * 2.95), Vector3(x, 5.51, side * 3.57), 0.06, 0.06, RAIL)
			_tube(items, Vector3(x, 5.51, side * 3.57), Vector3(x, 4.97, side * 3.45), 0.023, 0.023, STEEL)

	# Raised hatch coamings and covered holds. A deck load of crates breaks up the profile.
	for x in [-19.0, -12.9, 5.35, 12.5, 18.3]:
		var span := 3.9 if absf(x) > 17.0 else 5.3
		var y := 3.23 if absf(x) > 17.0 else 3.02
		_box(items, Vector3(x, y + 0.14, 0.0), Vector3(4.6, 0.43, span), STEEL.lightened(0.10))
		_box(items, Vector3(x, y + 0.39, 0.0), Vector3(4.32, 0.17, span - 0.27), CANVAS)
		for seam in [-1.15, 0.0, 1.15]:
			_box(items, Vector3(x + seam, y + 0.483, 0.0), Vector3(0.065, 0.025, span - 0.30), RAIL)
	for p in [Vector3(5.6, 3.62, 0.8), Vector3(6.7, 3.64, -0.5), Vector3(-12.4, 3.65, 0.7)]:
		_box(items, p, Vector3(0.94, 0.59, 0.80), WOOD.lightened(0.23))
		for dx in [-0.28, 0.28]:
			_box(items, p + Vector3(dx, 0.30, 0), Vector3(0.09, 0.06, 0.83), WOOD.darkened(0.18))

	for x in [-16.0, 9.0, 15.8]:
		var foot := Vector3(x, 3.04, 0.0)
		var top := Vector3(x - 0.24, 10.1 if x != 15.8 else 8.75, 0.0)
		_tube(items, foot, top, 0.18, 0.08, STEEL.lightened(0.15))
		_tube(items, top - Vector3(0.08, 0.7, 1.04), top - Vector3(0.08, 0.7, -1.04), 0.085, 0.085, STEEL)
		for side in [-1.0, 1.0]:
			var hinge := foot + Vector3(0.2, 1.6, 0.0)
			var tip := foot + Vector3(3.6 if side > 0.0 else -3.4, 3.8, 2.05 * side)
			_tube(items, hinge, tip, 0.105, 0.062, STEEL.lightened(0.23))
			_tube(items, top, tip, 0.025, 0.025, STEEL.darkened(0.18), 4)
			_tube(items, top - Vector3.UP * 0.65, foot + Vector3(-1.9, 0.03, side * 3.0), 0.026, 0.026, STEEL.darkened(0.15), 4)
		_box(items, foot + Vector3(0.4, 0.26, 0.0), Vector3(1.02, 0.52, 1.48), STEEL.darkened(0.1))
	_tube(items, Vector3(-16.24, 10.07, 0.0), Vector3(8.76, 10.07, 0.0), 0.025, 0.025, STEEL, 4)

	for side in [-1.0, 1.0]:
		for i in STATIONS.size() - 1:
			var p := _rail(STATIONS[i], side)
			var q := _rail(STATIONS[i + 1], side)
			_tube(items, p, q, 0.043, 0.043, RAIL, 5)
			_tube(items, p - Vector3.UP * 0.34, q - Vector3.UP * 0.34, 0.028, 0.028, RAIL, 4)
			var n := maxi(1, ceili(p.distance_to(q) / 2.25))
			for j in n:
				var at := p.lerp(q, float(j) / n)
				_tube(items, at - Vector3.UP * 0.69, at, 0.050, 0.038, RAIL, 5)
		for x in [-23.0, 22.2]:
			_tube(items, Vector3(x, 3.41, side * 1.70), Vector3(x, 3.95, side * 1.70), 0.17, 0.18, STEEL)
		# Anchor silhouette on the flared bow, above the waterline.
		var at := Vector3(22.75, 2.35, side * 2.19)
		_tube(items, at - Vector3(0.19, 0.50, -side * 0.11), at + Vector3(0.27, 0.50, -side * 0.10), 0.095, 0.095, STEEL.darkened(0.4))
		_tube(items, at + Vector3(-0.67, -0.37, side * 0.14), at + Vector3(0.23, -0.61, -side * 0.08), 0.095, 0.095, STEEL.darkened(0.4))
	_finish(model, items, "MerchantDeckGear")


static func mooring_lines(parent: Node3D, stern_bollard: Vector3, bow_bollard: Vector3) -> void:
	var ropes := SurfaceTool.new()
	ropes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in [[Vector3(-23.0, 3.72, 1.70), stern_bollard], [Vector3(22.2, 3.72, 1.70), bow_bollard]]:
		var start: Vector3 = line[0]
		var end: Vector3 = line[1]
		var prev := start
		for i in range(1, 7):
			var t := float(i) / 6.0
			var point := start.lerp(end, t) - Vector3.UP * sin(PI * t) * 0.56
			_tube(ropes, prev, point, 0.051, 0.051, WOOD.darkened(0.35), 5)
			prev = point
	_finish(parent, ropes, "MooringLines")


static func _section(station: Vector4, side: float) -> PackedVector3Array:
	var x := station.x
	return PackedVector3Array([
		Vector3(x * 0.94, -1.95, station.y * side * 0.47),
		Vector3(x * 0.98, -0.63, station.y * side * 0.94),
		Vector3(x, 0.0, station.y * side),
		Vector3(x, 0.68, lerpf(station.y, station.w, 0.25) * side),
		Vector3(x, station.z - 0.23, station.w * 0.99 * side),
		Vector3(x, station.z, station.w * side),
	])


static func _rail(station: Vector4, side: float) -> Vector3:
	return Vector3(station.x, station.z + 0.69, maxf(0.0, station.w - 0.14) * side)


static func _finish(parent: Node3D, surface: SurfaceTool, label: String, skin: Material = null) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.87
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = surface.commit()
	node.material_override = skin if skin != null else mat
	parent.add_child(node)


static func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, outward: Vector3) -> void:
	_tri(s, a, b, c, col, outward)
	_tri(s, a, c, d, col, outward)


static func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var swap := normal.dot(outward) < 0.0
	for p in [a, c if swap else b, b if swap else c]:
		s.set_normal(-normal if swap else normal)
		s.set_color(col)
		s.add_vertex(p)


static func _box(s: SurfaceTool, center: Vector3, size: Vector3, col: Color) -> void:
	for face_normal in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var normal: Vector3 = face_normal
		var axis := Vector3.BACK if absf(normal.y) > 0.5 else Vector3.UP
		var across := normal.cross(axis)
		var p := center + normal * size * 0.5
		var u := axis * size * 0.5
		var v := across * size * 0.5
		_quad(s, p - u - v, p + u - v, p + u + v, p - u + v, col, normal)


static func _tube(s: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides: int = 10) -> void:
	var axis := (b - a).normalized()
	if axis.length_squared() < 0.1:
		return
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in sides:
		var angle := TAU * float(i) / sides
		var next := TAU * float(i + 1) / sides
		var q := u * cos(angle) + v * sin(angle)
		var w := u * cos(next) + v * sin(next)
		_quad(s, a + r0 * q, a + r0 * w, b + r1 * w, b + r1 * q, col, q + w)
		_tri(s, a, a + r0 * q, a + r0 * w, col, -axis)
		_tri(s, b, b + r1 * q, b + r1 * w, col, axis)


## Buque de guerra para Supervivencia Puerto: casco largo con proa afilada (mismas
## estaciones que el mercante, estiradas), gris naval, puente con alas, dos chimeneas,
## mástiles con cofa, torretas dobles a proa y popa con los cañones hacia la costa
## (-Z local al fondear de costado) y antiaéreas. Se lee como barco, no como cajas.
static func build_warship(model: Node3D) -> void:
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stretch := 1.32
	for i in STATIONS.size() - 1:
		var a: Vector4 = STATIONS[i]
		var b: Vector4 = STATIONS[i + 1]
		a.x *= stretch
		b.x *= stretch
		var al := _section(a, -1.0)
		var bl := _section(b, -1.0)
		var ar := _section(a, 1.0)
		var br := _section(b, 1.0)
		for j in 5:
			var paint: Color = [RED.darkened(0.25), RED.darkened(0.1), Color("#5a4a42"),
				Color("#4c565c"), Color("#576268")][j]
			paint = paint.lightened(0.02 * sin(i * 1.7 + j))
			_quad(hull, al[j], bl[j], bl[j + 1], al[j + 1], paint, Vector3.FORWARD)
			_quad(hull, ar[j], br[j], br[j + 1], ar[j + 1], paint, Vector3.BACK)
		_quad(hull, al[5], bl[5], br[5], ar[5], Color("#6a6257"), Vector3.UP)
		_quad(hull, al[0], bl[0], br[0], ar[0], RED.darkened(0.35), Vector3.DOWN)
	_finish(model, hull, "WarshipHull")

	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grey := Color("#5d676e")
	var dark := Color("#394148")
	var light := Color("#77828a")
	# Caseta corrida y puente con alas y ventanales.
	_box(g, Vector3(-1.0, 4.1, 0.0), Vector3(15.0, 2.2, 6.4), grey)
	_box(g, Vector3(1.5, 6.0, 0.0), Vector3(7.5, 1.8, 6.0), light)
	_box(g, Vector3(2.6, 7.6, 0.0), Vector3(5.2, 1.5, 8.6), grey)
	_box(g, Vector3(5.25, 7.75, 0.0), Vector3(0.25, 0.62, 7.6), GLASS)
	for side in [-1.0, 1.0]:
		_box(g, Vector3(2.6, 7.75, side * 4.32), Vector3(4.6, 0.55, 0.18), GLASS)
		for i in 7:
			_box(g, Vector3(-6.6 + i * 1.9, 4.45, side * 3.22), Vector3(0.34, 0.4, 0.1), GLASS)
	# Dos chimeneas con caperuza oscura y banda.
	for x in [-3.6, -8.6]:
		_tube(g, Vector3(x, 5.2, 0.0), Vector3(x - 0.5, 10.6, 0.0), 1.05, 0.92, grey.darkened(0.12))
		_tube(g, Vector3(x - 0.42, 9.9, 0.0), Vector3(x - 0.5, 10.65, 0.0), 0.95, 0.93, dark)
	# Mástiles de proa y popa con cofa, vergas y obenques.
	for mast in [Vector3(9.5, 3.2, 0.0), Vector3(-13.5, 3.2, 0.0)]:
		var top: Vector3 = mast + Vector3(-0.4, 12.5, 0.0)
		_tube(g, mast, top, 0.20, 0.08, dark)
		_box(g, mast + Vector3(-0.18, 7.6, 0.0), Vector3(1.7, 0.22, 2.5), grey.darkened(0.15))
		_tube(g, top - Vector3(0.0, 1.1, 1.7), top - Vector3(0.0, 1.1, -1.7), 0.07, 0.07, dark)
		for side in [-1.0, 1.0]:
			_tube(g, top, mast + Vector3(-3.2, 0.1, side * 3.6), 0.03, 0.03, dark, 4)
			_tube(g, top, mast + Vector3(3.4, 0.1, side * 3.4), 0.03, 0.03, dark, 4)
	_tube(g, Vector3(9.1, 15.5, 0.0), Vector3(-13.9, 15.5, 0.0), 0.03, 0.03, dark, 4)
	# Torretas dobles: dos a proa (una elevada) y una a popa, cañones hacia la costa (-Z).
	for turret in [Vector3(17.5, 3.6, 0.0), Vector3(12.8, 4.6, 0.0), Vector3(-19.5, 3.6, 0.0)]:
		_tube(g, turret, turret + Vector3(0.0, 0.75, 0.0), 2.05, 1.9, grey.darkened(0.08), 12)
		_box(g, turret + Vector3(0.0, 1.15, -0.35), Vector3(3.5, 0.95, 4.1), grey)
		_box(g, turret + Vector3(0.0, 1.72, -0.55), Vector3(3.1, 0.28, 3.6), light)
		for dx in [-0.85, 0.85]:
			_tube(g, turret + Vector3(dx, 1.28, -2.2), turret + Vector3(dx, 1.85, -8.6), 0.17, 0.12, dark)
			_tube(g, turret + Vector3(dx, 1.28, -2.2), turret + Vector3(dx, 1.38, -3.4), 0.30, 0.26, dark)
	# Antiaéreas y botes a los costados de la caseta.
	for side in [-1.0, 1.0]:
		for x in [5.5, -11.5]:
			_tube(g, Vector3(x, 5.2, side * 2.7), Vector3(x, 6.0, side * 2.7), 0.55, 0.45, grey, 10)
			_tube(g, Vector3(x, 6.0, side * 2.7), Vector3(x + 0.5, 7.6, side * 3.6), 0.07, 0.05, dark)
		_tube(g, Vector3(-1.5, 5.6, side * 3.6), Vector3(2.8, 5.6, side * 3.6), 0.42, 0.30, light, 8)
		_box(g, Vector3(0.65, 5.85, side * 3.6), Vector3(3.9, 0.14, 0.72), CANVAS)
	# Barandilla corrida y anclas en la proa.
	for side in [-1.0, 1.0]:
		for i in STATIONS.size() - 1:
			var a: Vector4 = STATIONS[i]
			var b: Vector4 = STATIONS[i + 1]
			a.x *= stretch
			b.x *= stretch
			var p := _rail(a, side)
			var q := _rail(b, side)
			_tube(g, p, q, 0.045, 0.045, RAIL, 5)
			_tube(g, p - Vector3.UP * 0.36, q - Vector3.UP * 0.36, 0.03, 0.03, RAIL, 4)
		var at := Vector3(29.5, 2.5, side * 2.0)
		_tube(g, at - Vector3(0.2, 0.55, -side * 0.12), at + Vector3(0.3, 0.55, -side * 0.1), 0.11, 0.11, dark)
		_tube(g, at + Vector3(-0.75, -0.4, side * 0.15), at + Vector3(0.25, -0.68, -side * 0.08), 0.11, 0.11, dark)
	_finish(model, g, "WarshipGear")
