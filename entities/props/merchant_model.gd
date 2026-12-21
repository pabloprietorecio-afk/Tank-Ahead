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


## Buque de guerra 3D para Supervivencia Puerto (decisión de Pablo 20/12: fuera la
## imagen, vuelta al 3D más detallado). Acorazado original de la época: casco largo
## con proa afilada y popa redondeada, casamatas, superestructura por capas con
## puente y ventanales, dos chimeneas, mástiles de celosía con cofa y jarcia,
## cuatro torretas dobles (dos a proa, dos a popa) con los cañones hacia la costa
## (+Z local al fondear de costado), antiaéreas, botes, grúa, ventiladores,
## barandillas, anclas y ojos de buey. Fusionado en mallas por parte dañable
## (casco, pertrechos, superestructura, chimeneas, mástiles y una por torreta
## para que giren hacia la salva): construido una sola vez. Proa en +X.
static func build_warship(model: Node3D) -> Array[Node3D]:
	var stretch := 1.42
	var beam := 1.28
	var stations: Array[Vector4] = []
	for s in STATIONS:
		stations.append(Vector4(s.x * stretch, s.y * beam, s.z + 0.55, s.w * beam))
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in stations.size() - 1:
		var a: Vector4 = stations[i]
		var b: Vector4 = stations[i + 1]
		var al := _section(a, -1.0)
		var bl := _section(b, -1.0)
		var ar := _section(a, 1.0)
		var br := _section(b, 1.0)
		for j in 5:
			var paint: Color = [RED.darkened(0.30), RED.darkened(0.12), Color("#4a3f38"),
				Color("#36434b"), Color("#414e57")][j]
			paint = paint.lightened(0.022 * sin(i * 1.9 + j * 2.3))
			_quad(hull, al[j], bl[j], bl[j + 1], al[j + 1], paint, Vector3.FORWARD)
			_quad(hull, ar[j], br[j], br[j + 1], ar[j + 1], paint, Vector3.BACK)
		# Cubierta de madera grisácea con junta central.
		_quad(hull, al[5], bl[5], br[5], ar[5], Color("#6d6357").lightened(0.03 * sin(i * 2.7)), Vector3.UP)
		_quad(hull, al[0], bl[0], br[0], ar[0], RED.darkened(0.38), Vector3.DOWN)
	for i in [0, stations.size() - 1]:
		var station: Vector4 = stations[i]
		var left := _section(station, -1.0)
		var right := _section(station, 1.0)
		for j in 5:
			_quad(hull, left[j], right[j], right[j + 1], left[j + 1],
				RED.darkened(0.2) if j < 3 else Color("#3a454d"),
				Vector3.RIGHT if i > 0 else Vector3.LEFT)
	_finish(model, hull, "WarshipHull")

	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Partes dañables por separado (Pablo: que se note ir destruyendo el barco):
	# superestructura, cada chimenea y cada mástil van en su propia malla para
	# poder ennegrecerlas, deformarlas o tumbarlas al perder su vida.
	var super_s := SurfaceTool.new()
	super_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var funnel_a := SurfaceTool.new()
	funnel_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var funnel_b := SurfaceTool.new()
	funnel_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mast_a := SurfaceTool.new()
	mast_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mast_b := SurfaceTool.new()
	mast_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grey := Color("#4c575f")
	var dark := Color("#333c43")
	var light := Color("#67737c")
	var deck_grey := Color("#39444b")
	# --- Casco: ojos de buey, casamatas con cañones secundarios, anclas y cadenas.
	for side in [-1.0, 1.0]:
		for i in 17:
			var x := -28.0 + i * 3.5
			var half := 5.45 - 0.055 * pow(absf(x) / 3.0, 1.6)
			_tube(g, Vector3(x, 2.55, side * (half - 0.12)), Vector3(x, 2.55, side * (half + 0.04)),
				0.21, 0.21, dark, 8)
		for i in 5:
			var x := -13.0 + i * 6.5
			_box(g, Vector3(x, 3.35, side * 5.15), Vector3(3.4, 1.7, 0.9), grey.darkened(0.06))
			_box(g, Vector3(x, 3.55, side * 5.62), Vector3(1.15, 0.85, 0.16), dark)
			_tube(g, Vector3(x, 3.55, side * 5.5), Vector3(x, 3.85, side * 8.6), 0.13, 0.09, dark)
		# Ancla en la proa con su escobén y cadena hacia cubierta.
		var at := Vector3(32.6, 2.9, side * 2.35)
		_tube(g, at + Vector3(-0.5, 0.9, -side * 0.35), at + Vector3(0.1, 0.1, 0.0), 0.16, 0.16, dark)
		_tube(g, at + Vector3(0.1, 0.1, 0.0), at + Vector3(0.15, -1.15, side * 0.12), 0.15, 0.15, dark)
		_tube(g, at + Vector3(-0.85, -0.85, side * 0.28), at + Vector3(0.95, -1.25, -side * 0.1), 0.14, 0.14, dark)
		_tube(g, Vector3(30.5, 4.55, side * 2.2), at + Vector3(-0.5, 0.9, -side * 0.35), 0.07, 0.07, dark, 5)
		# Bita y cabrestante en cubierta.
		for x in [-30.0, 29.0]:
			_tube(g, Vector3(x, 4.1, side * 2.6), Vector3(x, 4.95, side * 2.6), 0.30, 0.34, dark, 10)
	# --- Superestructura por capas: caseta corrida, pisos y puente con alas.
	_box(super_s, Vector3(-1.0, 4.85, 0.0), Vector3(24.0, 2.3, 8.6), grey)
	_box(super_s, Vector3(-1.0, 6.12, 0.0), Vector3(24.6, 0.28, 9.1), deck_grey)
	_box(super_s, Vector3(1.0, 7.15, 0.0), Vector3(17.0, 1.9, 7.6), light)
	_box(super_s, Vector3(1.0, 8.22, 0.0), Vector3(17.6, 0.26, 8.1), deck_grey)
	_box(super_s, Vector3(6.5, 9.25, 0.0), Vector3(9.0, 1.9, 7.0), grey)
	_box(super_s, Vector3(7.5, 10.95, 0.0), Vector3(7.0, 1.6, 11.6), light)
	_box(super_s, Vector3(7.5, 11.88, 0.0), Vector3(7.6, 0.28, 12.2), deck_grey)
	# Ventanales del puente: frente y costados, con montantes.
	_box(super_s, Vector3(11.06, 11.15, 0.0), Vector3(0.18, 0.72, 10.6), GLASS)
	for i in 9:
		_box(super_s, Vector3(11.16, 11.15, -4.8 + i * 1.2), Vector3(0.10, 0.82, 0.16), light)
	for side in [-1.0, 1.0]:
		_box(super_s, Vector3(7.5, 11.15, side * 5.84), Vector3(6.4, 0.66, 0.16), GLASS)
		# Ventanas y puertas de las casetas, en los dos costados.
		for i in 10:
			_box(super_s, Vector3(-11.0 + i * 2.3, 5.25, side * 4.34), Vector3(0.52, 0.62, 0.12), GLASS)
		for i in 7:
			_box(super_s, Vector3(-6.0 + i * 2.3, 7.45, side * 3.84), Vector3(0.48, 0.56, 0.12), GLASS)
		for x in [-9.5, 3.5, 10.5]:
			_box(super_s, Vector3(x, 4.85, side * 4.34), Vector3(0.95, 1.9, 0.14), dark)
		# Escaleras exteriores entre pisos (peldaños y pasamanos).
		for step in 6:
			_box(super_s, Vector3(10.9 + step * 0.42, 4.15 + step * 0.34, side * 3.95),
				Vector3(0.5, 0.12, 1.1), dark)
			_tube(super_s, Vector3(10.9 + step * 0.42, 3.7, side * 4.35),
				Vector3(10.9 + step * 0.42, 4.15 + step * 0.34, side * 4.35), 0.05, 0.05, dark, 5)
		_box(super_s, Vector3(13.4, 6.18, side * 3.95), Vector3(1.3, 0.16, 1.2), deck_grey)
		_tube(super_s, Vector3(10.7, 5.1, side * 4.5), Vector3(13.5, 7.1, side * 4.5), 0.05, 0.05, RAIL, 5)
	# Telémetro y director de tiro sobre el puente.
	_box(super_s, Vector3(7.5, 12.55, 0.0), Vector3(3.6, 1.05, 3.4), grey)
	_tube(super_s, Vector3(7.5, 13.25, -3.4), Vector3(7.5, 13.25, 3.4), 0.30, 0.30, dark, 10)
	for side in [-1.0, 1.0]:
		_tube(super_s, Vector3(7.5, 13.25, side * 3.4), Vector3(7.5, 13.7, side * 3.4), 0.22, 0.26, dark, 8)
		_tube(super_s, Vector3(7.5, 12.05, side * 2.9), Vector3(7.5, 13.2, side * 3.25), 0.09, 0.09, dark, 6)
	# --- Dos chimeneas con caperuza, banda y tuberías de vapor.
	for x in [0.5, -7.5]:
		var fg: SurfaceTool = funnel_a if x > 0.0 else funnel_b
		_tube(fg, Vector3(x, 6.0, 0.0), Vector3(x - 0.7, 13.4, 0.0), 1.45, 1.22, grey.darkened(0.10), 14)
		_tube(fg, Vector3(x - 0.58, 12.35, 0.0), Vector3(x - 0.72, 13.45, 0.0), 1.28, 1.24, dark, 14)
		_tube(fg, Vector3(x - 0.30, 10.4, 0.0), Vector3(x - 0.36, 11.1, 0.0), 1.36, 1.33, light, 14)
		for side in [-1.0, 1.0]:
			_tube(fg, Vector3(x + 1.7, 6.2, side * 1.1), Vector3(x + 0.9, 10.8, side * 0.8),
				0.16, 0.16, dark, 6)
			_tube(fg, Vector3(x + 1.35, 8.3, side * 0.95), Vector3(x - 0.25, 8.3, side * 0.55),
				0.06, 0.06, dark, 5)
			_tube(fg, Vector3(x + 0.95, 10.5, side * 0.82), Vector3(x - 0.45, 10.5, side * 0.5),
				0.06, 0.06, dark, 5)
	# --- Mástiles de celosía con cofa, vergas, antenas y jarcia.
	for mast_x in [14.5, -13.5]:
		var mg: SurfaceTool = mast_a if mast_x > 0.0 else mast_b
		var base_y := 3.65
		var top := Vector3(mast_x - 0.6, 20.5, 0.0)
		for side in [-1.0, 1.0]:
			_tube(mg, Vector3(mast_x, base_y, side * 1.9), top, 0.17, 0.08, dark)
			_tube(mg, Vector3(mast_x - 2.2, base_y, side * 1.2), top - Vector3(0.0, 2.5, 0.0),
				0.10, 0.06, dark)
			_box(mg, Vector3(mast_x, base_y + 0.22, side * 1.9), Vector3(0.85, 0.45, 0.85),
				grey.darkened(0.15))
		for rung in 6:
			var t := float(rung) / 5.0
			var y := lerpf(base_y + 1.6, 18.6, t)
			var half := lerpf(1.65, 0.25, t)
			_tube(mg, Vector3(mast_x - 0.6 * t, y, -half), Vector3(mast_x - 0.6 * t, y, half),
				0.055, 0.055, dark, 5)
		_box(mg, Vector3(mast_x - 0.42, 15.6, 0.0), Vector3(2.3, 0.24, 3.6), grey.darkened(0.12))
		_box(mg, Vector3(mast_x - 0.42, 16.15, 0.0), Vector3(1.5, 0.85, 1.7), grey)
		_tube(mg, top - Vector3(0.0, 1.6, 2.6), top - Vector3(0.0, 1.6, -2.6), 0.07, 0.07, dark)
		_tube(mg, top, top + Vector3(0.0, 2.0, 0.0), 0.045, 0.02, dark, 5)
		for side in [-1.0, 1.0]:
			_tube(mg, top, Vector3(mast_x - 7.5, 4.4, side * 4.6), 0.028, 0.028, dark, 4)
			_tube(mg, top, Vector3(mast_x + 8.0, 4.4, side * 4.4), 0.028, 0.028, dark, 4)
			_tube(mg, top - Vector3(0.0, 1.6, side * 2.6),
				Vector3(mast_x - 4.5, 8.3, side * 3.9), 0.024, 0.024, dark, 4)
	_tube(mast_a, Vector3(13.9, 22.3, 0.0), Vector3(-14.1, 22.3, 0.0), 0.026, 0.026, dark, 4)
	_tube(mast_a, Vector3(13.9, 20.4, 0.0), Vector3(-14.1, 20.4, 0.0), 0.022, 0.022, dark, 4)
	# --- Antiaéreas: montajes dobles con escudo en casetas y cubierta.
	for mount in [Vector3(8.3, 8.35, 2.9), Vector3(8.3, 8.35, -2.9),
			Vector3(-6.3, 8.35, 2.9), Vector3(-6.3, 8.35, -2.9),
			Vector3(16.5, 3.72, 3.6), Vector3(-16.5, 3.62, -3.6)]:
		_tube(g, mount - Vector3(0.0, 0.35, 0.0), mount + Vector3(0.0, 0.85, 0.0), 0.78, 0.58, grey, 10)
		_box(g, mount - Vector3(0.0, 0.18, 0.0), Vector3(1.9, 0.36, 1.9), deck_grey)
		_box(g, mount + Vector3(0.0, 1.25, 0.55), Vector3(1.7, 1.05, 0.16), grey.darkened(0.08))
		for dx in [-0.34, 0.34]:
			_tube(g, mount + Vector3(dx, 1.25, 0.3), mount + Vector3(dx, 3.1, 2.5), 0.075, 0.055, dark)
	# --- Botes salvavidas con pescantes, a los dos costados.
	for side in [-1.0, 1.0]:
		for bx in [-3.5, 3.5]:
			_tube(g, Vector3(bx - 2.6, 7.0, side * 4.55), Vector3(bx + 2.6, 7.0, side * 4.55),
				0.52, 0.36, light, 9)
			_box(g, Vector3(bx, 7.38, side * 4.55), Vector3(4.9, 0.16, 0.95), CANVAS)
			for dx in [-2.2, 2.2]:
				_tube(g, Vector3(bx + dx, 6.25, side * 3.9), Vector3(bx + dx, 7.95, side * 4.75),
					0.07, 0.07, RAIL, 5)
				_tube(g, Vector3(bx + dx, 7.95, side * 4.75), Vector3(bx + dx, 7.45, side * 4.55),
					0.028, 0.028, dark, 4)
				_tube(g, Vector3(bx + dx, 6.26, side * 4.35), Vector3(bx + dx, 6.62, side * 4.55),
					0.08, 0.08, dark, 5)
			_box(g, Vector3(bx, 6.42, side * 4.55), Vector3(4.6, 0.18, 0.8), deck_grey)
	# --- Grúa de botes a popa de la superestructura y ventiladores de cubierta.
	_tube(g, Vector3(-15.5, 3.55, 0.0), Vector3(-15.5, 10.6, 0.0), 0.38, 0.22, grey.darkened(0.1), 10)
	_box(g, Vector3(-15.5, 3.85, 0.0), Vector3(1.7, 0.6, 1.7), grey.darkened(0.18))
	_tube(g, Vector3(-15.5, 9.6, 0.0), Vector3(-21.5, 12.6, 2.8), 0.16, 0.09, dark)
	_tube(g, Vector3(-15.5, 10.6, 0.0), Vector3(-21.5, 12.6, 2.8), 0.028, 0.028, dark, 4)
	_tube(g, Vector3(-21.5, 12.6, 2.8), Vector3(-21.5, 8.8, 2.8), 0.024, 0.024, dark, 4)
	for vent in [Vector3(15.0, 3.72, -3.4), Vector3(-15.0, 3.62, 3.4),
			Vector3(5.0, 8.35, -3.2), Vector3(-6.0, 8.35, 3.2)]:
		_tube(g, vent, vent + Vector3(0.0, 1.5, 0.0), 0.30, 0.30, light, 9)
		_tube(g, vent + Vector3(0.0, 1.5, 0.0), vent + Vector3(0.75, 1.95, 0.0), 0.42, 0.52, light, 9)
	# Tambores de focos sobre plataformas (las lentes encendidas van en los pivotes).
	for spot in [Vector3(10.5, 12.6, 3.2), Vector3(-1.0, 9.6, 3.9), Vector3(-13.9, 16.95, 1.1)]:
		_box(g, spot - Vector3(0.0, 0.75, 0.0), Vector3(1.5, 0.22, 1.5), deck_grey)
		var floor_y: float = 16.58 if spot.y > 15.0 else (12.02 if spot.y > 12.0 else 8.35)
		_tube(g, Vector3(spot.x, floor_y, spot.z), spot - Vector3(0.0, 0.7, 0.0),
			0.14, 0.14, dark, 7)
		_tube(g, spot + Vector3(0.0, 0.0, -0.45), spot + Vector3(0.0, 0.0, 0.45), 0.52, 0.58, dark, 12)
	# --- Barandilla corrida con candeleros, siguiendo la arrufo de cubierta.
	for side in [-1.0, 1.0]:
		for i in stations.size() - 1:
			var p := _rail(stations[i], side)
			var q := _rail(stations[i + 1], side)
			_tube(g, p, q, 0.05, 0.05, RAIL, 5)
			_tube(g, p - Vector3.UP * 0.38, q - Vector3.UP * 0.38, 0.032, 0.032, RAIL, 4)
			var n := maxi(1, ceili(p.distance_to(q) / 2.4))
			for j in n:
				var at := p.lerp(q, float(j) / n)
				_tube(g, at - Vector3.UP * 0.72, at, 0.055, 0.04, RAIL, 5)
	_finish(model, g, "WarshipGear")
	_finish(model, super_s, "WarshipSuper")
	_finish(model, funnel_a, "WarshipFunnelA")
	_finish(model, funnel_b, "WarshipFunnelB")
	_finish(model, mast_a, "WarshipMastA")
	_finish(model, mast_b, "WarshipMastB")

	# --- Cuatro torretas dobles en nodos propios para girar hacia la salva.
	var turrets: Array[Node3D] = []
	for spec in [Vector3(26.0, 4.35, 0.0), Vector3(19.0, 5.75, 0.0),
			Vector3(-19.0, 5.75, 0.0), Vector3(-26.0, 4.35, 0.0)]:
		var pivot := Node3D.new()
		pivot.name = "TorretaBuque"
		pivot.position = spec
		model.add_child(pivot)
		_build_warship_turret(pivot, spec.y > 5.0)
		turrets.append(pivot)
	return turrets


## Torreta doble: barbeta, casamata con frente inclinado, manteletes y dos cañones
## con freno de boca apuntando a +Z (hacia la costa al fondear de costado).
static func _build_warship_turret(pivot: Node3D, raised: bool) -> void:
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grey := Color("#4c575f")
	var dark := Color("#333c43")
	var light := Color("#67737c")
	var barbette_h := 2.15 if raised else 0.95
	_tube(g, Vector3(0.0, -barbette_h, 0.0), Vector3(0.0, 0.55, 0.0), 2.65, 2.45, grey.darkened(0.14), 14)
	_box(g, Vector3(0.0, 1.15, -0.35), Vector3(4.5, 1.25, 5.6), grey)
	_box(g, Vector3(0.0, 1.92, -0.55), Vector3(4.05, 0.34, 5.0), light)
	_obox(g, Vector3(0.0, 1.35, 2.55), Vector3(4.5, 1.5, 0.5), grey.darkened(0.05),
		Basis(Vector3.RIGHT, -0.42))
	_box(g, Vector3(0.0, 2.22, -1.7), Vector3(1.7, 0.42, 1.5), grey.darkened(0.1))
	_tube(g, Vector3(0.0, 2.55, -2.6), Vector3(0.0, 2.55, 0.6), 0.20, 0.20, dark, 8)
	for dx in [-1.05, 1.05]:
		_box(g, Vector3(dx, 1.42, 2.72), Vector3(1.05, 1.05, 0.65), dark)
		_tube(g, Vector3(dx, 1.48, 2.8), Vector3(dx, 2.05, 6.2), 0.30, 0.21, dark, 10)
		_tube(g, Vector3(dx, 2.05, 6.2), Vector3(dx, 2.42, 9.8), 0.20, 0.145, dark, 10)
		_tube(g, Vector3(dx, 2.34, 9.15), Vector3(dx, 2.46, 10.15), 0.24, 0.24, dark, 10)
	_finish(pivot, g, "Torreta")


## Caja orientada (para frentes inclinados) dentro de la malla fusionada.
static func _obox(s: SurfaceTool, center: Vector3, size: Vector3, col: Color, basis: Basis) -> void:
	for face_normal in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var normal: Vector3 = face_normal
		var axis := Vector3.BACK if absf(normal.y) > 0.5 else Vector3.UP
		var across := normal.cross(axis)
		var p := center + basis * (normal * size * 0.5)
		var u := basis * (axis * size * 0.5)
		var v := basis * (across * size * 0.5)
		_quad(s, p - u - v, p + u - v, p + u + v, p - u + v, col, basis * normal)
