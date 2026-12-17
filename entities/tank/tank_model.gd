class_name TankModel
## Construye el modelo de un vehículo histórico a partir de su ficha (TankStats) y su pintura.
## Toda la geometría se genera por código con MeshKit y se funde en tres mallas (casco,
## torreta y cañón) que comparten un único material (armor.gdshader): mucho detalle con muy
## pocas llamadas de dibujo. Las mallas se guardan en caché por modelo.

const HULL_SIZE := Vector3(3.2, 0.9, 4.6)
const TURRET_SIZE := Vector3(1.8, 0.7, 2.0)
const BARREL_SIZE := Vector3(0.22, 0.22, 2.6)

const PAINT := Color(1.0, 1.0, 1.0)
const PAINT_DARK := Color(0.8, 0.8, 0.8)
const DARK_METAL := Color(0.17, 0.16, 0.15)
const TRACK_METAL := Color(0.23, 0.21, 0.2)
const RUST := Color(0.3, 0.17, 0.1)
const RUBBER := Color(0.07, 0.07, 0.07)
const WOOD := Color(0.45, 0.32, 0.19)
const CANVAS := Color(0.42, 0.4, 0.28)
const SKIN := Color(0.78, 0.6, 0.47)

static var _cache: Dictionary = {}

var tank: Node3D
var stats: TankStats
var paint: Dictionary
var k: float
var own: Array[MeshInstance3D] = []
## Material compartido por las tres mallas (el tanque anima con él las orugas).
var material: ShaderMaterial

var turret: Node3D
var gun_pivot: Node3D
var muzzle: Marker3D
var hull_size: Vector3
var hull_bottom: float
var deck: float

var _gallery_material := false
var _display_detail: bool = false
var _player: bool = false
var _tracked: bool = true
## 0 = ahorro, 1 = equilibrado, 2 = detalle completo. Sigue el perfil AUTO/manual.
var _detail_quality: int = 2
var _front: float
var _rear: float
var _hw: float
var _mid: float
var _out: float
var _top_half: float
var _nose_y: float
var _glacis_len: float
var _glacis_angle: float
var _turret_size: Vector3
var _turret_pos: Vector3
var _barrel: Vector3
## Radio relativo del costado de la torreta abajo y arriba (para apoyar distintivos y equipo).
var _turret_badges_fitted := false
var _side_r: Vector2 = Vector2(0.5, 0.5)
var _g: MeshKit


static func build(owner_tank: Node3D, tank_stats: TankStats, tank_paint: Dictionary, is_player: bool, display_detail: bool = false, inspection_detail: bool = false) -> TankModel:
	var model := TankModel.new()
	model.tank = owner_tank
	model.stats = tank_stats
	model.paint = tank_paint
	model.k = tank_stats.body_scale * tank_stats.model_unit_factor
	model._player = is_player
	model._display_detail = display_detail or inspection_detail
	model._gallery_material = display_detail
	GameSettings.ensure_loaded()
	model._detail_quality = 2 if model._display_detail else clampi(GameSettings.active_scenery, 0, 2)
	model._build()
	return model


## Pintura por defecto (verde oliva liso).
static func plain_paint(base: Color) -> Dictionary:
	return {"base": base, "mode": 0, "a": base, "b": base}


func _build() -> void:
	_layout()
	turret = Node3D.new()
	turret.name = "Turret"
	turret.position = _turret_pos
	tank.add_child(turret)
	gun_pivot = Node3D.new()
	gun_pivot.name = "GunPivot"
	gun_pivot.position = Vector3(0.20 * k if stats.id == "su85" else 0.0, 0.05 * k, -_turret_size.z * 0.5)
	turret.add_child(gun_pivot)
	muzzle = Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0.0, 0.0, -_barrel.z - 0.15 * k)
	gun_pivot.add_child(muzzle)
	if stats.traverse_limit_deg > 0.0:
		turret.set_meta("traverse_limit", deg_to_rad(stats.traverse_limit_deg))

	var key: String = "%s|%.3f|%s|%s|%.2f|%.2f|%.2f|%d" % [stats.id, k, _player, stats.hull_proportions, stats.turret_scale, stats.barrel_length, stats.barrel_thickness, _detail_quality]
	var meshes: Array = [] if _display_detail else _cache.get(key, [])
	if meshes.is_empty():
		_g = MeshKit.new()
		_g.bevel_plates = _detail_quality >= 2
		_g.display_detail = _display_detail
		_hull_geometry()
		var hull_mesh: ArrayMesh = _g.commit()
		_g = MeshKit.new()
		_g.bevel_plates = _detail_quality >= 2
		_g.display_detail = _display_detail
		_turret_geometry()
		var turret_mesh: ArrayMesh = _g.commit()
		_g = MeshKit.new()
		_g.bevel_plates = _detail_quality >= 2
		_g.display_detail = _display_detail
		_gun_geometry()
		var gun_mesh: ArrayMesh = _g.commit()
		_g = null
		meshes = [hull_mesh, turret_mesh, gun_mesh]
		if stats.id != "" and not _display_detail:
			_cache[key] = meshes

	var dust: Color = Color(0.27, 0.24, 0.20) if _gallery_material else Fronts.ground_colors(GameSession.front)[2]
	material = VectorMaterials.armor(paint, k, dust, _gallery_material)
	material.set_shader_parameter("paint_base", paint.get("base", Color(0.35, 0.38, 0.25)))
	var parents: Array[Node3D] = [tank, turret, gun_pivot]
	for i in 3:
		var mesh: ArrayMesh = meshes[i]
		if mesh.get_surface_count() == 0:
			continue
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = material
		parents[i].add_child(instance)
		own.append(instance)


func _layout() -> void:
	hull_size = HULL_SIZE * stats.hull_proportions * k
	_tracked = stats.wheels <= 0
	hull_bottom = (0.25 if _tracked else 0.55) * k
	deck = hull_bottom + hull_size.y
	_front = -hull_size.z * 0.5
	_rear = hull_size.z * 0.5
	_hw = hull_size.x * 0.5
	_turret_size = TURRET_SIZE * stats.turret_proportions * stats.turret_scale * k
	if stats.casemate:
		_turret_size = Vector3(hull_size.x * 0.95, hull_size.y * 0.8, hull_size.z * 0.55) * stats.turret_proportions
	_turret_pos = Vector3(0.0, deck + _turret_size.y * 0.5, hull_size.z * stats.turret_offset)
	if stats.id == "churchill":
		# Mk VII: torreta de fundición alta sobre una barcaza entre las orugas.
		deck = 1.49 * k
		_turret_size = Vector3(2.19, 0.982, 2.24) * k
		_turret_pos = Vector3(0.0, deck + _turret_size.y * 0.5, -0.37 * k)
	_barrel = Vector3(BARREL_SIZE.x * stats.barrel_thickness, BARREL_SIZE.y * stats.barrel_thickness, BARREL_SIZE.z * stats.barrel_length) * k
	if _tracked:
		_mid = minf(0.93 * k, deck - 0.1 * k)
		_out = _hw + (0.22 if stats.id == "churchill" else 0.46) * k
		_nose_y = lerpf(hull_bottom + 0.12 * k, _mid, 0.45)
	else:
		_mid = hull_bottom + hull_size.y * 0.45
		_out = _hw
		_nose_y = lerpf(hull_bottom, _mid, 0.5)
	_top_half = _out - (deck - _mid) * (0.75 if stats.sloped else 0.12)
	if not _tracked:
		_top_half = maxf(_top_half, minf(_out * 0.88, _turret_size.x * 0.48))
	if stats.id == "m4_sherman":
		# La cubierta sostiene todo el anillo de la torreta sobre los voladizos laterales.
		_top_half = maxf(_top_half, minf(_turret_size.x, _turret_size.z) * 0.44)
	_glacis_len = hull_size.z * (0.27 if stats.sloped else 0.13)
	_glacis_angle = atan2(deck - _nose_y, _glacis_len)


# ---------------------------------------------------------------- utilidades

func _p(color: Color, kind: int) -> MeshKit:
	return _g.paint(color, kind)


## Cilindro tumbado a lo largo del eje Z, centrado en `pos`.
func _tube_z(pos: Vector3, radius: float, length: float, segments: int = 8, radius_front: float = -1.0) -> void:
	_g.at(pos, Vector3(-PI * 0.5, 0.0, 0.0))
	_g.tube(radius, radius if radius_front < 0.0 else radius_front, length, segments)


## Cilindro tumbado a lo largo del eje X, centrado en `pos`.
func _tube_x(pos: Vector3, radius: float, length: float, segments: int = 8) -> void:
	_g.at(pos, Vector3(0.0, 0.0, -PI * 0.5))
	_g.tube(radius, radius, length, segments)


## Punto del frontal del casco a la fracción `t` de su altura (0 = morro, 1 = cubierta).
func _glacis_point(t: float, lift: float = 0.0) -> Vector3:
	var z: float = _front + _glacis_len * t
	var y: float = lerpf(_nose_y, deck, t)
	var normal := Vector3(0.0, cos(_glacis_angle), -sin(_glacis_angle))
	return Vector3(0.0, y, z) + normal * lift


# ---------------------------------------------------------------- casco

func _hull_geometry() -> void:
	if stats.id == "ba64":
		_scout_car_hull()
		return
	if stats.id in ["m8_greyhound", "puma"]:
		_recon_hull()
		return
	if stats.id == "churchill":
		_churchill_hull()
		return
	var g: MeshKit = _g
	var b: float = hull_bottom + (0.12 * k if _tracked else 0.0)
	var f: float = _front
	var r: float = _rear
	# Punto donde el frontal inclinado alcanza la altura de los guardabarros.
	var zm: float = f + _glacis_len * (_mid - _nose_y) / maxf(deck - _nose_y, 0.01)
	var tub_w: float = (hull_size.x - 0.16 * k) if _tracked else hull_size.x * 0.8

	# Barcaza inferior (entre las orugas o los ejes).
	g.at(Vector3.ZERO)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(r - 0.35 * k, b), Vector2(f + 0.65 * k, b), Vector2(f, _nose_y),
		Vector2(zm, _mid), Vector2(r - 0.05 * k, _mid), Vector2(r, lerpf(b, _mid, 0.5)),
	]), tub_w)

	# Casco superior: sobresale por encima de las orugas; frontal, costados y zaga inclinados.
	_p(PAINT, MeshKit.ARMOR)
	var rear_top: float = r - (0.5 * k if stats.sloped else 0.15 * k)
	var front_top: float = f + _glacis_len
	if stats.id == "is2":
		# La proa pierde anchura hacia la punta; el IS-2 de 1944 tiene un glacis continuo.
		var length := r - 0.05 * k - zm
		var nose := 0.43
		var shift := (front_top - zm + rear_top - r + 0.05 * k) * 0.5
		g.at(Vector3(0, _mid, zm + length * 0.5))
		g.plate_shell([Vector2(nose, -0.5), Vector2(0.5, -0.34), Vector2(0.5, 0.34), Vector2(0.44, 0.5)], Vector3(2 * _out, deck - _mid, length), Vector2(_top_half / _out, (rear_top - front_top) / length), shift)
	else:
		g.hexa([
			Vector3(-_out, _mid, zm), Vector3(_out, _mid, zm), Vector3(_out, _mid, r - 0.05 * k), Vector3(-_out, _mid, r - 0.05 * k),
			Vector3(-_top_half, deck, front_top), Vector3(_top_half, deck, front_top), Vector3(_top_half, deck, rear_top), Vector3(-_top_half, deck, rear_top),
		])

	if _tracked:
		for side in [-1.0, 1.0]:
			_running_gear(side)
	else:
		_wheels()

	if stats.casemate:
		_casemate()
	else:
		# Anillo de la torreta.
		g.at(Vector3(_turret_pos.x, deck + 0.02 * k, _turret_pos.z))
		_p(DARK_METAL, MeshKit.STEEL)
		g.tube(minf(_turret_size.x, _turret_size.z) * 0.4, minf(_turret_size.x, _turret_size.z) * 0.4, 0.06 * k, 14)

	_hull_details(zm, front_top, rear_top)
	_hull_markings()


## BA-64 de vía estrecha. El capó bajo termina delante del puesto de conducción.
func _scout_car_hull() -> void:
	var g := _g
	var stations := [
		# Z relativa al casco, semiancho, altura del hombro y altura de la tapa.
		Vector4(-0.49, 0.62, 0.70, 0.88), Vector4(-0.36, 0.85, 0.84, 1.03),
		Vector4(-0.14, 1.00, 0.88, 1.09), Vector4(-0.02, 1.00, 0.90, deck),
		Vector4(0.31, 0.99, 0.90, deck), Vector4(0.48, 0.74, 0.83, 1.28),
	]
	_car_shell(stations, 0.68)
	# Rueda de repuesto vertical apoyada en la trasera.
	var spare := Vector3(0, 0.96, hull_size.z * 0.48 + 0.17)
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(spare - Vector3.BACK * 0.18)
	g.box(Vector3(0.23, 0.25, 0.22))
	_p(RUBBER, MeshKit.RUBBER)
	_tube_z(spare, 0.37, 0.30, 20)
	_p(PAINT_DARK, MeshKit.CAST)
	_tube_z(spare + Vector3.BACK * 0.15, 0.22, 0.055, 16)
	_wheels()
	_p(PAINT_DARK, MeshKit.ARMOR)
	var visor := Vector3(0, lerpf(1.09, deck, 0.67), hull_size.z * lerpf(-0.14, -0.02, 0.67))
	g.at(visor, Vector3(-atan2(deck - 1.09, hull_size.z * 0.12), 0, 0))
	g.box(Vector3(0.48, 0.045, 0.26) * k)
	_p(DARK_METAL, MeshKit.STEEL)
	g.box(Vector3(0.27, 0.025, 0.045) * k, Vector3.UP * 0.03 * k)
	# Distintivo centrado en el paño inclinado de la cabina.
	for side in [-1.0, 1.0]:
		var y := (deck + 0.90) * 0.5
		var tilt := atan2(_hw * 0.32, deck - 0.90)
		g.at(Vector3(side * (_hw * 0.84 + 0.008), y, hull_size.z * 0.14), Vector3(-tilt, side * PI * 0.5, 0))
		_marking(0.28)


## Secciones transversales comunes a los blindados de ruedas, de morro a cola.
func _car_shell(stations: Array, roof_fraction: float) -> void:
	var g := _g
	g.at(Vector3.ZERO)
	var previous: Array[Vector3] = []
	for station: Vector4 in stations:
		var w := _hw * station.y
		var z := hull_size.z * station.x
		var bottom_z := z
		if stats.id == "m8_greyhound":
			bottom_z = clampf(z, -2.22, 2.26)
		var ring: Array[Vector3] = []
		for shape: Vector2 in [Vector2(-0.64, hull_bottom), Vector2(0.64, hull_bottom),
				Vector2(1, station.z), Vector2(roof_fraction, station.w), Vector2(-roof_fraction, station.w), Vector2(-1, station.z)]:
			ring.append(Vector3(w * shape.x, shape.y, bottom_z if ring.size() < 2 else z))
		_p(PAINT, MeshKit.ARMOR)
		if previous.is_empty():
			g.face(ring, Vector3.FORWARD)
		else:
			for i in ring.size():
				var j := (i + 1) % ring.size()
				var edge := ring[j] - ring[i]
				g.face([previous[i], previous[j], ring[j], ring[i]], edge.cross(Vector3.BACK))
		previous = ring
	g.face(previous, Vector3.BACK)


func _recon_hull() -> void:
	var greyhound := stats.id == "m8_greyhound"
	var length := hull_size.z
	var waist := 1.08
	var low_deck := deck - (0.13 if greyhound else 0.28)
	var stations: Array[Vector4]
	if greyhound:
		stations = [
			Vector4(-0.5284, 0.74, 0.76, 0.78), Vector4(-0.388, 0.98, 1.04, 1.28),
			Vector4(-0.31, 1.00, waist, 1.33), Vector4(-0.22, 1.00, waist, deck),
			Vector4(0.13, 1.00, waist, deck), Vector4(0.24, 1.00, waist, low_deck),
			Vector4(0.45, 0.99, waist, low_deck), Vector4(0.527, 0.88, 0.87, 1.19)]
	else:
		stations = [
			Vector4(-0.5228, 0.56, 0.82, 0.87), Vector4(-0.37, 0.89, waist, 1.18),
			Vector4(-0.22, 1.00, waist, deck), Vector4(0.18, 1.00, waist, deck),
			Vector4(0.28, 1.00, waist, low_deck), Vector4(0.45, 0.94, waist, low_deck),
			Vector4(0.5228, 0.67, 0.86, 0.99)]
	_car_shell(stations, 0.78 if greyhound else 0.76)
	_wheels()
	var g := _g
	for side: int in [-1, 1]:
		var vent := Vector3(side * _hw * 0.40, low_deck + 0.012, length * 0.355)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(vent)
		g.box(Vector3(_hw * 0.51, 0.022, length * 0.12))
		_p(PAINT_DARK, MeshKit.ARMOR)
		var count := 8 if _detail_quality >= 1 else 4
		for slat in count:
			g.at(vent + Vector3(0, 0.02, length * 0.12 * ((slat + 0.5) / count - 0.5)))
			g.box(Vector3(_hw * 0.49, 0.026, length * 0.083 / count))
		var lamp := Vector3(side * _hw * 0.76, 1.04, length * -0.415)
		if greyhound:
			lamp = Vector3(side * 0.86, 1.28, -1.96)
			_p(PAINT_DARK, MeshKit.STEEL)
			g.at(lamp + Vector3(0, -0.088, 0.055))
			g.box(Vector3(0.08, 0.19, 0.08))
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_z(lamp, 0.078, 0.13, 12)
		_p(Color(0.62, 0.58, 0.42), MeshKit.GLASS)
		_tube_z(lamp + Vector3.FORWARD * 0.066, 0.061, 0.012, 12)
		if greyhound or side == -1:
			var hatch := Vector3(side * _hw * (0.40 if greyhound else 0.16), deck, length * -0.203)
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(hatch)
			g.taper(Vector2(0.47, 0.31), Vector2(0.40, 0.24), 0.066)
			g.at(hatch + Vector3(0, 0.038, -0.155))
			_p(DARK_METAL, MeshKit.STEEL)
			g.box(Vector3(0.26, 0.028, 0.025))
	# Anillo de 54 pulgadas del M8. El suelo de la torreta cubre el centro.
	var ring := 0.6858 if greyhound else _turret_size.x * 0.39
	g.at(Vector3(0, deck + 0.005, _turret_pos.z))
	_p(DARK_METAL, MeshKit.STEEL)
	g.tube(ring, ring, 0.045, 24)


## Churchill Mk VII: barcaza estrecha, orugas envolventes y tapas de acceso laterales.
func _churchill_hull() -> void:
	var g: MeshKit = _g
	var end: float = hull_size.z * 0.5
	var track_x: float = 1.12 * k
	g.at(Vector3.ZERO)
	_p(PAINT, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(-end + 0.12 * k, 0.61 * k), Vector2(-end + 0.46 * k, 0.34 * k),
		Vector2(end - 0.37 * k, 0.34 * k), Vector2(end - 0.16 * k, 1.29 * k),
		Vector2(end - 0.45 * k, deck), Vector2(-end + 0.85 * k, deck),
		Vector2(-end + 0.78 * k, 1.13 * k), Vector2(-end + 0.34 * k, 1.10 * k),
	]), 2.04 * k)

	for side in [-1.0, 1.0]:
		var x: float = side * track_x
		var nose: float = -end + 0.06 * k
		var tail: float = end - 0.06 * k
		g.at(Vector3.ZERO)
		_p(TRACK_METAL, MeshKit.TRACK)
		g.belt(PackedVector2Array([
			Vector2(nose + 0.79 * k, 0.06 * k), Vector2(tail - 0.72 * k, 0.06 * k),
			Vector2(tail - 0.18 * k, 0.43 * k), Vector2(tail, 0.95 * k),
			Vector2(tail - 0.18 * k, 1.38 * k), Vector2(tail - 0.53 * k, 1.57 * k),
			Vector2(nose + 0.54 * k, 1.57 * k), Vector2(nose + 0.20 * k, 1.40 * k),
			Vector2(nose, 0.98 * k), Vector2(nose + 0.22 * k, 0.49 * k),
		]), 0.56 * k, x, 0.065 * k)
		_sprocket(Vector3(x, 0.99 * k, tail - 0.43 * k), 0.33 * k, side, true)
		_sprocket(Vector3(x, 0.99 * k, nose + 0.44 * k), 0.33 * k, side, false)
		for i in 11:
			var z: float = lerpf(nose + 0.75 * k, tail - 0.69 * k, i / 10.0)
			_wheel(Vector3(x + side * 0.11 * k, 0.27 * k, z), 0.20 * k, 0.27 * k, side, false)

		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(nose + 0.38 * k, 0.70 * k), Vector2(tail - 0.36 * k, 0.70 * k),
			Vector2(tail - 0.45 * k, 1.38 * k), Vector2(nose + 0.50 * k, 1.38 * k),
		]), 0.07 * k, side * 1.36 * k)
		_p(PAINT, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(nose - 0.03 * k, 0.98 * k), Vector2(nose + 0.11 * k, 1.40 * k),
			Vector2(nose + 0.32 * k, 1.60 * k), Vector2(nose + 0.58 * k, 1.66 * k),
			Vector2(tail - 0.38 * k, 1.66 * k), Vector2(tail - 0.22 * k, 1.55 * k),
			Vector2(nose + 0.58 * k, 1.55 * k), Vector2(nose + 0.35 * k, 1.49 * k),
			Vector2(nose + 0.19 * k, 1.32 * k), Vector2(nose + 0.06 * k, 0.98 * k),
		]), 0.64 * k, x)
		for joint in [-0.24, 0.02, 0.28]:
			_p(PAINT_DARK, MeshKit.STEEL)
			g.at(Vector3(x, 1.661 * k, hull_size.z * joint))
			g.box(Vector3(0.635, 0.012, 0.025) * k)
		var door := Vector3(side * 1.405 * k, 1.04 * k, -0.73 * k)
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_x(door, 0.32 * k, 0.035 * k, 20)
		_p(PAINT, MeshKit.ARMOR)
		_tube_x(door + Vector3.RIGHT * side * 0.02 * k, 0.29 * k, 0.03 * k, 20)
		g.at(door + Vector3(side * 0.045, 0.03, -0.23) * k)
		g.box(Vector3(0.04, 0.15, 0.06) * k)

	_churchill_louvres(end - 0.45 * k)
	# Rejillas sobre la cubierta del motor entre las dos bandas de oruga.
	for side: int in [-1, 1]:
		var vent := Vector3(side * 0.45 * k, deck + 0.02 * k, end - 1.30 * k)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(vent)
		g.box(Vector3(0.73, 0.04, 1.30) * k)
		_p(PAINT_DARK, MeshKit.ARMOR)
		for slat in 8:
			g.at(vent + Vector3(0, 0.035, (slat - 3.5) * 0.14) * k)
			g.box(Vector3(0.70, 0.035, 0.09) * k)

	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(-0.49 * k, 1.26 * k, -end + 0.73 * k))
	g.box(Vector3(0.40, 0.15, 0.08) * k)
	_p(PAINT, MeshKit.CAST)
	g.at(Vector3(0.49 * k, 1.20 * k, -end + 0.69 * k))
	g.blob(Vector3(0.19, 0.17, 0.13) * k, 10, 5)
	_p(DARK_METAL, MeshKit.STEEL)
	_tube_z(Vector3(0.49 * k, 1.20 * k, -end + 0.55 * k), 0.026 * k, 0.30 * k)
	g.at(Vector3(0.0, deck + 0.02 * k, _turret_pos.z))
	g.tube(0.74 * k, 0.74 * k, 0.06 * k, 14)


## Orugas, ruedas de rodaje, rueda motriz, tensora y rodillos de un lado.
func _running_gear(side: float) -> void:
	var g: MeshKit = _g
	var th: float = 0.06 * k
	# Churchill Mk VII: oruga de 560 mm y tren de rodaje característico, más estrecho.
	var track_w: float = (0.45 if stats.id == "churchill" else 0.6) * k
	var track_x: float = side * (_hw + 0.2 * k)
	var track_h: float = maxf(0.85, 2.0 * stats.road_wheel_radius + 0.10) * k
	var half_len: float = hull_size.z * 0.51
	var rf: float = 0.3 * k
	var ri: float = 0.27 * k
	var front_wheel := Vector2(-half_len + rf + th, track_h - rf - th)
	var rear_wheel := Vector2(half_len - ri - th, track_h - ri - th - 0.02 * k)

	var count: int = stats.road_wheels
	var rw: float = stats.road_wheel_radius * k
	var rollers: int = stats.return_rollers
	var interleaved: bool = stats.interleaved_wheels
	var wheel_layers: int = 1
	match stats.id:
		"tiger1":
			wheel_layers = 3
		"panther":
			count = 8
			wheel_layers = 2
		"tiger2", "elefant", "marder3", "panzer4":
			wheel_layers = 2
		"churchill":
			count = 11
			rw = 0.12 * k
			rollers = 0

	var z_first: float = -half_len + rf + 0.6 * k
	var z_last: float = half_len - ri - 0.55 * k
	var path := PackedVector2Array()
	path.append(Vector2(z_first - rw * 0.3, 0.0))
	path.append(Vector2(z_last + rw * 0.3, 0.0))
	for i in 8:
		var a: float = deg_to_rad(-50.0 + 20.0 * i)
		path.append(rear_wheel + Vector2(cos(a), sin(a)) * (ri + th))
	for i in 8:
		var a: float = deg_to_rad(90.0 + 20.0 * i)
		path.append(front_wheel + Vector2(cos(a), sin(a)) * (rf + th))
	_p(TRACK_METAL, MeshKit.TRACK)
	g.at(Vector3.ZERO)
	g.belt(path, track_w, track_x, th)

	# Ruedas de rodaje.
	var wheel_x: float = track_x + side * (track_w * 0.5 - 0.11 * k)
	for i in count:
		var z: float = lerpf(z_first, z_last, float(i) / float(count - 1))
		var x: float = wheel_x
		if interleaved and i % 2 == 1:
			x -= side * 0.13 * k
		for layer in wheel_layers:
			var layer_x: float = x + side * (float(layer) - float(wheel_layers - 1) * 0.5) * 0.16 * k
			var layer_z: float = z + (0.045 * k if layer % 2 == 1 else 0.0)
			_wheel(Vector3(layer_x, rw + th, layer_z), rw, 0.16 * k, side, not (stats.nation == "SU" and stats.body_scale >= 1.2))
	# Bogies de los carros americanos y británicos pequeños: soporte entre cada par de ruedas.
	if stats.id in ["m4_sherman", "m10_wolverine"]:
		_p(PAINT_DARK, MeshKit.CAST)
		for i in count / 2:
			var z: float = lerpf(z_first, z_last, (i * 2 + 0.5) / float(count - 1))
			g.at(Vector3(wheel_x + side * 0.02 * k, rw + th + 0.2 * k, z))
			g.taper(Vector2(0.23 * k, 0.90 * k), Vector2(0.26 * k, 0.45 * k), 0.30 * k)
			for end in [-1, 1]:
				g.at(Vector3(wheel_x + side * 0.075 * k, rw + th + 0.12 * k, z + end * 0.25 * k), Vector3(end * 0.64, 0, 0))
				g.box(Vector3(0.15, 0.46, 0.13) * k)
	# Rodillos de retorno.
	for i in rollers:
		var z: float = lerpf(z_first, z_last, (i + 0.5) / float(rollers))
		_wheel(Vector3(wheel_x, track_h - th - 0.1 * k, z), 0.1 * k, 0.12 * k, side, true)
	# El recorrido de la cadena es independiente del extremo que lleva la corona dentada.
	var rear_drive := stats.id in ["m26_pershing", "kv1", "t34_76", "t34_85", "su85", "is2", "crusader", "cromwell", "elefant"]
	_sprocket(Vector3(wheel_x, front_wheel.y, front_wheel.x), rf, side, not rear_drive)
	_sprocket(Vector3(wheel_x, rear_wheel.y, rear_wheel.x), ri, side, rear_drive)

	# Guardabarros delantero y trasero.
	_p(PAINT_DARK, MeshKit.ARMOR)
	var fender_x: float = side * (_hw + 0.24 * k)
	g.at(Vector3(fender_x, _mid - 0.02 * k, -half_len + 0.6 * k))
	g.box(Vector3(0.66 * k, 0.03 * k, 1.3 * k))
	g.at(Vector3(fender_x, _mid - 0.13 * k, -half_len - 0.1 * k), Vector3(deg_to_rad(-50.0), 0.0, 0.0))
	g.box(Vector3(0.66 * k, 0.03 * k, 0.32 * k))
	g.at(Vector3(fender_x, _mid - 0.11 * k, half_len + 0.02 * k), Vector3(deg_to_rad(40.0), 0.0, 0.0))
	g.box(Vector3(0.66 * k, 0.03 * k, 0.3 * k))

	# Faldones laterales (Schürzen): planchas colgadas con pequeñas separaciones.
	if stats.skirts:
		_p(PAINT, MeshKit.ARMOR)
		var plate_x := 1.69 * k if stats.id == "stug3" else _hw + 0.56 * k
		var plates: int = 5
		var plate_len: float = hull_size.z * 0.86 / plates
		for i in plates:
			g.at(Vector3(side * plate_x, _mid - 0.2 * k + (0.015 * k if i % 2 == 0 else 0.0), -hull_size.z * 0.43 + plate_len * (i + 0.5)))
			g.box(Vector3(0.03 * k, 0.5 * k, plate_len * 0.95))
		# El carril recorre el interior de las planchas. En el StuG tres ménsulas
		# retranqueadas sujetan el conjunto sin sobresalir por la zaga.
		_p(PAINT_DARK, MeshKit.STEEL)
		if stats.id == "stug3":
			g.at(Vector3(side * (plate_x - 0.035 * k), _mid + 0.025 * k, 0.0))
			g.box(Vector3(0.035 * k, 0.06 * k, plate_len * 4.85))
			for station in [-1, 0, 1]:
				g.at(Vector3(side * (_out + plate_x) * 0.5, _mid - 0.015 * k, station * plate_len * 1.65))
				g.box(Vector3(plate_x - _out, 0.055 * k, 0.10 * k))
		else:
			for i in plates + 1:
				g.at(Vector3(side * (_out + plate_x) * 0.5, _mid + 0.04 * k, -hull_size.z * 0.43 + plate_len * i))
				g.box(Vector3(plate_x - _out, 0.03 * k, 0.04 * k))


## Rueda con llanta de goma (o de acero) y plato con buje.
func _wheel(center: Vector3, radius: float, width: float, side: float, rubber: bool) -> void:
	var g: MeshKit = _g
	var w: float = width * 0.5
	var wheel_segments: int = 16 if _detail_quality >= 2 else (12 if _detail_quality == 1 else 8)
	g.at(center, Vector3(0.0, 0.0, -side * PI * 0.5))
	_p(RUBBER if rubber else DARK_METAL, MeshKit.RUBBER if rubber else MeshKit.STEEL)
	g.lathe(PackedVector2Array([Vector2(0.0, -w), Vector2(radius, -w), Vector2(radius, w), Vector2(radius * 0.84, w) ]), wheel_segments)
	_p(PAINT_DARK, MeshKit.CAST)
	g.lathe(PackedVector2Array([
		Vector2(radius * 0.84, w), Vector2(radius * 0.76, w * 0.55), Vector2(radius * 0.36, w * 0.45),
		Vector2(radius * 0.3, w * 1.1), Vector2(radius * 0.14, w * 1.25), Vector2(0.0, w * 1.25),
	]), wheel_segments)

	if _detail_quality >= 1 and radius > 0.36 * k and stats.id in ["t34_76","t34_85","su85","panther"]:
		for stud in 6:
			var angle := TAU * stud / 6.0
			var point := center + Vector3(side * w * 0.57, radius * 0.53 * cos(angle), radius * 0.53 * sin(angle))
			_tube_x(point, 0.024 * k, 0.028 * k, 6)


func _sprocket(center: Vector3, radius: float, side: float, toothed: bool) -> void:
	var g: MeshKit = _g
	var w: float = 0.11 * k
	g.at(center, Vector3(0.0, 0.0, -side * PI * 0.5))
	_p(DARK_METAL if toothed else PAINT_DARK, MeshKit.STEEL if toothed else MeshKit.CAST)
	if toothed:
		# Corona dentada: polígono con dientes alternos.
		var teeth: int = 20 if _detail_quality >= 2 else (16 if _detail_quality == 1 else 12)
		for i in teeth:
			var a0: float = TAU * i / teeth
			var a1: float = TAU * (i + 1) / teeth
			var r0: float = radius * (1.0 if i % 2 == 0 else 0.88)
			g.face([Vector3(cos(a0) * r0, w, sin(a0) * r0), Vector3(cos(a1) * r0, w, sin(a1) * r0), Vector3(cos(a1) * radius * 0.5, w, sin(a1) * radius * 0.5), Vector3(cos(a0) * radius * 0.5, w, sin(a0) * radius * 0.5)], Vector3.UP)
		g.lathe(PackedVector2Array([Vector2(0.0, -w), Vector2(radius * 0.88, -w), Vector2(radius * 0.88, w)]), 16)
		_p(PAINT_DARK, MeshKit.CAST)
		g.lathe(PackedVector2Array([Vector2(radius * 0.5, w), Vector2(radius * 0.42, w * 1.6), Vector2(radius * 0.2, w * 1.9), Vector2(0.0, w * 1.9)]), 10)
	else:
		g.lathe(PackedVector2Array([
			Vector2(0.0, -w), Vector2(radius, -w), Vector2(radius, w), Vector2(radius * 0.85, w),
			Vector2(radius * 0.7, w * 0.4), Vector2(radius * 0.3, w * 0.4), Vector2(radius * 0.22, w * 1.3), Vector2(0.0, w * 1.3),
		]), 12)


## Vehículos de ruedas: neumáticos grandes con dibujo, bujes y guardabarros.
func _axle_z(index: int, per_side: int) -> float:
	# En el Greyhound los dos ejes traseros forman un tándem.
	if stats.id == "m8_greyhound":
		return -1.60 + PackedFloat32Array([0.0, 2.032, 3.2512])[index]
	return lerpf(_front * 0.7, _rear * 0.7, float(index) / maxf(per_side - 1, 1))


## Faldones desmontables del M8. El delantero se recorta siguiendo el glacis.
func _greyhound_skirts(side: float) -> void:
	var g := _g
	g.at(Vector3.ZERO)
	_p(PAINT, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(-2.48, 0.79), Vector2(-1.88, 1.235), Vector2(2.31, 1.235),
		Vector2(2.44, 1.135), Vector2(-1.84, 1.135), Vector2(-2.40, 0.72)
	]), 0.48, side * 0.99)
	g.prism(PackedVector2Array([
		Vector2(-2.46, 0.77), Vector2(-1.87, 1.215), Vector2(-1.14, 1.215),
		Vector2(-1.09, 0.76)
	]), 0.045, side * 1.243)
	g.prism(PackedVector2Array([
		Vector2(-0.025, 0.55), Vector2(-0.065, 1.215),
		Vector2(2.315, 1.215), Vector2(2.47, 0.55)
	]), 0.045, side * 1.243)
	# Cofre entre el eje delantero y el tándem, con tapa y dos cierres.
	g.at(Vector3(side * 1.035, 0.91, -0.60))
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.box(Vector3(0.414, 0.50, 0.98))
	_p(PAINT, MeshKit.ARMOR)
	g.box(Vector3(0.44, 0.075, 1.015), Vector3.UP * 0.235)
	if _detail_quality >= 1:
		for z in [-0.98, -0.22]:
			g.at(Vector3(side * 1.254, 1.085, z))
			_p(DARK_METAL, MeshKit.STEEL)
			g.box(Vector3(0.027, 0.106, 0.048))
		_p(PAINT_DARK, MeshKit.ARMOR)
		for y in [0.66, 0.85, 1.04]:
			g.at(Vector3(side * 1.256, y, 1.15))
			g.box(Vector3(0.028, 0.038, 2.26))
		for z in [-1.77, -1.30, 0.11, 0.79, 1.46, 2.22]:
			_tube_x(Vector3(side * 1.26, 1.16, z), 0.021, 0.02, 6)


func _wheels() -> void:
	var g: MeshKit = _g
	var per_side: int = stats.wheels / 2
	var radius: float = 0.53 * k if stats.id == "ba64" else (0.52 if stats.id == "puma" else 0.475)
	for side in [-1.0, 1.0]:
		for i in per_side:
			var z: float = _axle_z(i, per_side)
			var wheel_x := 0.95 if stats.id == "m8_greyhound" else _hw + 0.2 * k
			var center := Vector3(side * wheel_x, radius, z)
			g.at(center, Vector3(0.0, 0.0, -side * PI * 0.5))
			var w: float = 0.17 * k
			_p(RUBBER, MeshKit.RUBBER)
			g.lathe(PackedVector2Array([
				Vector2(0.0, -w), Vector2(radius * 0.9, -w), Vector2(radius, -w * 0.6), Vector2(radius, w * 0.6),
				Vector2(radius * 0.9, w), Vector2(radius * 0.6, w),
			]), 24 if _detail_quality >= 1 else 14, 1.0, 1.0, true)
			_p(PAINT_DARK, MeshKit.CAST)
			g.lathe(PackedVector2Array([
				Vector2(radius * 0.6, w), Vector2(radius * 0.52, w * 0.4), Vector2(radius * 0.25, w * 0.4),
				Vector2(radius * 0.2, w * 1.2), Vector2(0.0, w * 1.2),
			]), 12)
			if _detail_quality >= 1:
				for nut in 6:
					var a := TAU * nut / 6.0
					_tube_x(center + Vector3(side * w * 0.69, cos(a) * radius * 0.36, sin(a) * radius * 0.36), 0.018, 0.035, 6)
			if stats.id == "ba64":
				_p(PAINT_DARK, MeshKit.ARMOR)
				g.at(Vector3(side * (_hw + 0.22 * k), radius * 2.0 + 0.08 * k, z))
				g.box(Vector3(0.42 * k, 0.035 * k, 0.8 * k))
				for end in [-1.0, 1.0]:
					g.at(Vector3(side * (_hw + 0.22 * k), radius * 2.0 - 0.04 * k, z + end * 0.52 * k), Vector3(end * deg_to_rad(40.0), 0, 0))
					g.box(Vector3(0.42 * k, 0.035 * k, 0.34 * k))
		if stats.id == "m8_greyhound":
			_greyhound_skirts(side)
		elif stats.id == "puma":
			var shelf := _hw + 0.17 * k
			var width := 0.466 * k
			var first := _axle_z(0, per_side)
			var last := _axle_z(per_side - 1, per_side)
			var high := radius * 2.0 + 0.055
			var reach := radius * 1.47
			# Una chapa plegada envuelve el tren completo. Las cajas ocupan los vanos entre ruedas.
			g.at(Vector3.ZERO)
			_p(PAINT, MeshKit.ARMOR)
			g.prism(PackedVector2Array([
				Vector2(first-reach, high-0.21), Vector2(first-0.34, high), Vector2(last+0.32, high),
				Vector2(last+reach, high-0.18), Vector2(last+reach, high-0.23),
				Vector2(last+0.30, high-0.055), Vector2(first-0.32, high-0.055), Vector2(first-reach, high-0.26)]), width, side * shelf)
			for i in per_side - 1:
				var z0 := _axle_z(i, per_side)
				var z1 := _axle_z(i + 1, per_side)
				var bin_len := z1 - z0 - radius * 1.12
				var z_mid := (z1 + z0) * 0.5
				g.at(Vector3(side * shelf, high - 0.43, z_mid))
				_p(PAINT, MeshKit.ARMOR)
				g.taper(Vector2(width * 0.92, bin_len * 0.72), Vector2(width, bin_len), 0.40)
				_p(PAINT_DARK, MeshKit.ARMOR)
				g.at(Vector3(side * (shelf + width * 0.47), high - 0.17, z_mid))
				g.box(Vector3(0.024, 0.21, bin_len * 0.68))
				_p(DARK_METAL, MeshKit.STEEL)
				g.box(Vector3(0.034, 0.046, 0.075), Vector3(side * 0.014, 0.06, 0))
	# Ejes.
	_p(DARK_METAL, MeshKit.STEEL)
	for i in per_side:
		var z: float = _axle_z(i, per_side)
		_tube_x(Vector3(0.0, radius, z), 0.07 * k, hull_size.x + 0.3 * k, 6)


## Superestructura fija de los cazacarros (el cañón apenas gira dentro de ella).
func _casemate() -> void:
	var g: MeshKit = _g
	var ts: Vector3 = _turret_size
	var base := Vector3(0.0, deck, _turret_pos.z)
	_p(PAINT, MeshKit.ARMOR)
	if stats.open_top:
		# Escudo de tres caras, abierto por arriba y por detrás.
		var t: float = 0.05 * k
		g.at(Vector3.ZERO)
		for side in [-1, 1]:
			var center_low := base + Vector3(0, ts.y * 0.01, -ts.z * 0.45)
			var corner_low := base + Vector3(side * ts.x * 0.43, ts.y * 0.13, -ts.z * 0.38)
			var corner_high := base + Vector3(side * ts.x * 0.40, ts.y * 1.15, -ts.z * 0.34)
			var center_high := base + Vector3(0, ts.y * 1.25, -ts.z * 0.39)
			var offset := Vector3.BACK * t
			g.hexa([center_low, corner_low, corner_low+offset, center_low+offset,
				center_high, corner_high, corner_high+offset, center_high+offset])
		for side in [-1.0, 1.0]:
			g.at(base + Vector3(side * ts.x * 0.44, ts.y * 0.6, -ts.z * 0.05), Vector3(0.0, 0.0, side * deg_to_rad(8.0)))
			g.prism(PackedVector2Array([
				Vector2(-ts.z * 0.33, -ts.y * 0.44), Vector2(ts.z * 0.52, -ts.y * 0.59),
				Vector2(ts.z * 0.52, ts.y * 0.25), Vector2(ts.z * 0.22, ts.y * 0.52),
				Vector2(-ts.z * 0.30, ts.y * 0.60),
			]), t)
		g.at(base + Vector3(0, ts.y * 0.26, ts.z * 0.46))
		g.box(Vector3(ts.x * 0.82, ts.y * 0.45, t))
		g.at(Vector3(-_top_half * 0.50, deck, _front + hull_size.z * 0.28))
		g.taper(Vector2(_top_half * 0.74, ts.z * 0.28), Vector2(_top_half * 0.52, ts.z * 0.19), ts.y * 0.32)
		_open_stations(base, ts, false)
		# Recámara del cañón y cajas de munición a la vista.
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(base + Vector3(0.0, ts.y * 0.6, -ts.z * 0.12))
		g.box(Vector3(0.3 * k, 0.3 * k, 0.8 * k))
		_p(Color(0.3, 0.3, 0.22), MeshKit.MATTE)
		for side in [-1.0, 1.0]:
			g.at(base + Vector3(side * ts.x * 0.28, 0.16 * k, ts.z * 0.05))
			g.box(Vector3(0.25 * k, 0.30 * k, 0.40 * k))
	else:
		var bottom := Vector2(minf(ts.x * 1.04, _top_half * 2.0), ts.z)
		var top := Vector2(ts.x * 0.8, ts.z * 0.72)
		g.at(base)
		match stats.id:
			"stug3":
				# Hombros bajos por encima de las orugas y frente escalonado del puesto de conducción.
				g.plate_shell([Vector2(0.30, -0.51), Vector2(0.51, -0.31), Vector2(0.52, 0.28), Vector2(0.42, 0.49)], Vector3(bottom.x, ts.y * 0.51, ts.z), Vector2(0.92, 0.95))
				g.at(base + Vector3.UP * ts.y * 0.47)
				g.plate_shell([Vector2(0.31, -0.43), Vector2(0.47, -0.23), Vector2(0.45, 0.31), Vector2(0.38, 0.47)], Vector3(bottom.x, ts.y * 0.53, ts.z), Vector2(0.84, 0.87))
				g.at(base + Vector3(-bottom.x * 0.31, ts.y * 0.22, -ts.z * 0.40))
				g.taper(Vector2(bottom.x * 0.33, ts.z * 0.28), Vector2(bottom.x * 0.28, ts.z * 0.19), ts.y * 0.46)
			"elefant":
				g.plate_shell([Vector2(0.40, -0.50), Vector2(0.50, -0.39), Vector2(0.50, 0.36), Vector2(0.41, 0.50)], Vector3(_out * 1.94, ts.y, ts.z), Vector2(0.83, 0.80), ts.z * 0.06)
				# Dos tapas en la amplia cubierta entre la cabina delantera y la casamata.
				for side in [-1, 1]:
					g.at(Vector3(side * _top_half * 0.45, deck + 0.012 * k, base.z - ts.z * 0.65))
					g.box(Vector3(_top_half * 0.73, 0.025 * k, ts.z * 0.25))
					_p(DARK_METAL, MeshKit.STEEL)
					for slot in 7:
						g.box(Vector3(_top_half * 0.61, 0.016 * k, ts.z * 0.012), Vector3(0, 0.018 * k, (slot - 3) * ts.z * 0.030))
					_p(PAINT, MeshKit.ARMOR)
				# Cabina delantera baja y separada de la casamata del Ferdinand de 1943.
				g.at(Vector3(0, deck, _front + hull_size.z * 0.25))
				g.taper(Vector2(_top_half * 1.80, hull_size.z * 0.16), Vector2(_top_half * 1.58, hull_size.z * 0.11), 0.16 * k)

			"su85":
				g.plate_shell([Vector2(0.39, -0.53), Vector2(0.52, -0.31), Vector2(0.48, 0.38), Vector2(0.39, 0.47)], Vector3(bottom.x, ts.y, ts.z), Vector2(0.73, 0.77), ts.z * 0.09)
				g.at(base + Vector3(0.20 * k, ts.y * 0.52, -ts.z * 0.39))
				_p(PAINT, MeshKit.CAST)
				g.blob(Vector3(ts.x * 0.24, ts.y * 0.45, ts.z * 0.15), 16, 6)
			_:
				g.taper(bottom, top, ts.y, Vector3.ZERO, Vector2(0.0, ts.z * 0.07))
		match stats.id:
			"elefant":
				_side_r = Vector2(1.0, 0.83) * (_out * 0.97 / ts.x)
			"su85":
				_side_r = Vector2(1.0, 0.73) * (bottom.x * 0.50 / ts.x)
			_:
				_side_r = Vector2(bottom.x * 0.5 / ts.x, top.x * 0.5 / ts.x)
		var roof: float = ts.y
		# Escotillas, periscopios y ventilador del techo.
		_p(PAINT_DARK, MeshKit.ARMOR)
		for side in [-1.0, 1.0]:
			g.at(base + Vector3(side * ts.x * 0.18, roof + 0.015 * k, ts.z * 0.2))
			g.box(Vector3(0.5 * k, 0.03 * k, 0.5 * k))
		_p(Color(0.08, 0.1, 0.12), MeshKit.GLASS)
		g.at(base + Vector3(-ts.x * 0.25, roof + 0.05 * k, -ts.z * 0.12))
		g.box(Vector3(0.18 * k, 0.1 * k, 0.1 * k))
		if stats.id == "stug3" and _detail_quality >= 1:
			# Bisagras y asidero en la tapa del cargador, visibles con prismáticos.
			var hatch := base + Vector3(-ts.x * 0.18, roof + 0.03 * k, ts.z * 0.2)
			_p(PAINT_DARK, MeshKit.STEEL)
			for offset: float in [-0.16, 0.16]:
				_tube_z(hatch + Vector3(-0.24, 0.008, offset) * k, 0.026 * k, 0.12 * k)
			for foot: float in [-0.08, 0.08]:
				g.at(hatch + Vector3(foot, 0.03, 0) * k)
				g.tube(0.018 * k, 0.018 * k, 0.06 * k, 6)
			_tube_x(hatch + Vector3.UP * 0.06 * k, 0.018 * k, 0.19 * k)
		if stats.has_dome:
			_cupola(base + Vector3(ts.x * 0.2, roof, ts.z * 0.15))


# ---------------------------------------------------------------- detalles del casco

func _hull_details(zm: float, front_top: float, rear_top: float) -> void:
	var g: MeshKit = _g
	var f: float = _front
	var r: float = _rear
	var slope := Vector3(-_glacis_angle, 0.0, 0.0)

	if stats.id == "m26_pershing":
		_pershing_fenders()
	if stats.id in ["crusader", "cromwell"]:
		var x := _top_half * 0.54
		g.at(Vector3(x, deck, front_top + 0.25 * k))
		_p(PAINT, MeshKit.ARMOR)
		g.taper(Vector2(0.70, 0.65) * k, Vector2(0.58, 0.49) * k, 0.22 * k)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(x, deck + 0.14 * k, front_top - 0.043 * k))
		g.box(Vector3(0.34, 0.06, 0.046) * k)

	for side in [-1.0, 1.0]:
		# Faros (delante) y pilotos rojos (detrás): dejan claro el frente y la cola.
		var lamp := Vector3(side * (_out - 0.2 * k), _mid + 0.14 * k, zm - 0.02 * k)
		if not _tracked:
			lamp = Vector3(side * _hw * 0.75, _mid + 0.1 * k, zm - 0.05 * k)
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_z(lamp, 0.095 * k, 0.12 * k, 8)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(lamp + Vector3(0.0, -0.1 * k, 0.02 * k))
		g.box(Vector3(0.03 * k, 0.12 * k, 0.03 * k))
		_p(Color(1.0, 0.95, 0.75), MeshKit.LIGHT)
		g.at(lamp + Vector3(0.0, 0.0, -0.065 * k), Vector3(0.0, PI, 0.0))
		g.disc(0.075 * k, 10)
		_p(Color(0.35, 0.055, 0.04), MeshKit.GLASS)
		g.at(Vector3(side * (_out - 0.22 * k), _mid + 0.06 * k, r - 0.03 * k))
		g.box(Vector3(0.16 * k, 0.08 * k, 0.04 * k))
		# Ganchos de remolque.
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(side * _hw * 0.55, _nose_y - 0.08 * k, f + 0.02 * k))
		g.box(Vector3(0.08 * k, 0.16 * k, 0.14 * k))
		g.at(Vector3(side * _hw * 0.55, lerpf(hull_bottom, _mid, 0.55), r + 0.02 * k))
		g.box(Vector3(0.08 * k, 0.16 * k, 0.12 * k))

	# Escapes.
	_p(RUST, MeshKit.STEEL)
	if stats.id == "stug3":
		for side in [-1.0, 1.0]:
			var silencer := Vector3(side * _hw * 0.54, lerpf(hull_bottom, _mid, 0.74), r + 0.13 * k)
			_p(RUST, MeshKit.STEEL)
			_tube_x(silencer, 0.13 * k, _hw * 0.82, 12)
			_tube_z(silencer + Vector3(side * _hw * 0.27, -0.035 * k, 0.13 * k), 0.055 * k, 0.08 * k)
			_p(DARK_METAL, MeshKit.STEEL)
			for band in [-1.0, 1.0]:
				_tube_x(silencer + Vector3.RIGHT * band * _hw * 0.26, 0.137 * k, 0.045 * k, 12)
	elif stats.nation == "DE" and stats.body_scale >= 1.3:
		for side in [-1.0, 1.0]:
			g.at(Vector3(side * _hw * 0.42, _mid + 0.08 * k, r + 0.13 * k))
			g.tube(0.13 * k, 0.13 * k, 0.55 * k, 10)
			g.at(Vector3(side * _hw * 0.42, _mid + 0.4 * k, r + 0.13 * k))
			g.tube(0.07 * k, 0.07 * k, 0.12 * k, 8)
	else:
		for side in [-1.0, 1.0]:
			_tube_z(Vector3(side * _hw * 0.5, lerpf(hull_bottom, _mid, 0.75), r + 0.1 * k), 0.07 * k, 0.4 * k, 8)

	# Rejillas del motor: lamas a ambos lados de la cubierta trasera.
	var deck_len: float = rear_top - (_turret_pos.z + _turret_size.z * 0.55)
	if stats.id == "stug3" and deck_len > 0.5 * k:
		for side in [-1.0, 1.0]:
			var lid := Vector3(side * _top_half * 0.40, deck + 0.018 * k, rear_top - deck_len * 0.51)
			var size := Vector3(_top_half * 0.72, 0.03 * k, deck_len * 0.86)
			_p(DARK_METAL, MeshKit.STEEL)
			g.at(lid)
			g.box(size)
			_p(PAINT, MeshKit.ARMOR)
			g.at(lid + Vector3.UP * 0.017 * k)
			g.box(size - Vector3(0.035, 0.0, 0.035) * k)
			for hinge in [-1.0, 1.0]:
				_tube_z(lid + Vector3(side * size.x * 0.48, 0.035 * k, hinge * size.z * 0.26), 0.034 * k, 0.16 * k)
			_p(DARK_METAL, MeshKit.STEEL)
			g.at(Vector3(side * _top_half * 0.88, deck + 0.028 * k, lid.z))
			g.box(Vector3(_top_half * 0.18, 0.05 * k, size.z))
			if _detail_quality >= 1:
				_p(PAINT_DARK, MeshKit.STEEL)
				for rib in 8:
					g.at(Vector3(side * _top_half * 0.88, deck + 0.06 * k, lid.z + (rib - 3.5) * size.z / 8.0))
					g.box(Vector3(_top_half * 0.19, 0.025 * k, 0.035 * k))
	elif deck_len > 0.5 * k and not stats.casemate:
		var slats: int = clampi(int(deck_len / (0.13 * k)), 3, 7)
		for side in [-1.0, 1.0]:
			_p(DARK_METAL, MeshKit.STEEL)
			g.at(Vector3(side * _top_half * 0.66, deck + 0.012 * k, rear_top - slats * 0.065 * k - 0.1 * k))
			g.box(Vector3(_top_half * 0.5, 0.02 * k, slats * 0.13 * k + 0.06 * k))
			_p(PAINT_DARK, MeshKit.ARMOR)
			for i in slats:
				g.at(Vector3(side * _top_half * 0.66, deck + 0.04 * k, rear_top - 0.16 * k - i * 0.13 * k), Vector3(deg_to_rad(25.0), 0.0, 0.0))
				g.box(Vector3(_top_half * 0.46, 0.015 * k, 0.1 * k))

	if stats.id == "m4_sherman" and deck_len > 0.5 * k and _detail_quality >= 1:
		# La unión soldada sigue la arista y enmarca los dos soportes de eslabones.
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_x(Vector3(0, deck, rear_top), 0.024 * k, 1.94 * _top_half)
		var rear_slope := atan2(r - 0.05 * k - rear_top, deck - _mid)
		var plate_rot := Vector3(-rear_slope, 0, 0)
		var plate_basis := Basis.from_euler(plate_rot)
		for side in [-1.0, 1.0]:
			var rack := Vector3(side * _top_half * 0.58, lerpf(_mid, deck, 0.50), lerpf(r - 0.05 * k, rear_top, 0.50))
			_p(DARK_METAL, MeshKit.STEEL)
			g.at(rack, plate_rot)
			g.box(Vector3(0.50, 0.43, 0.08) * k)
			for row in [-1, 0, 1]:
				var shoe := rack + plate_basis * Vector3(0, row * 0.14, 0.08) * k
				_p(DARK_METAL, MeshKit.STEEL)
				g.at(shoe, plate_rot)
				g.box(Vector3(0.44, 0.125, 0.095) * k)
				_p(RUBBER, MeshKit.RUBBER)
				g.at(shoe + plate_basis.z * 0.065 * k, plate_rot)
				g.box(Vector3(0.32, 0.10, 0.065) * k)
		# Tapa central de inspección entre las rejillas, junta, bisagras y tirador.
		var panel := Vector3(0, deck, rear_top - deck_len * 0.50)
		var cover := Vector3(_top_half * 0.70, 0.035 * k, deck_len * 0.72)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(panel + Vector3.UP * 0.015 * k)
		g.box(cover + Vector3(0.045, 0, 0.045) * k)
		_p(PAINT, MeshKit.ARMOR)
		g.at(panel + Vector3.UP * 0.035 * k)
		g.box(cover)
		_p(PAINT_DARK, MeshKit.STEEL)
		for side in [-1.0, 1.0]:
			_tube_x(panel + Vector3(side * cover.x * 0.33, 0.07 * k, -cover.z * 0.46), 0.035 * k, 0.12 * k)
			g.at(panel + Vector3(side * 0.09 * k, 0.085 * k, cover.z * 0.24))
			g.box(Vector3(0.032, 0.07, 0.032) * k)
		_tube_x(panel + Vector3(0, 0.12 * k, cover.z * 0.24), 0.020 * k, 0.21 * k)

	# Escotillas de conductor y radio, visor y ametralladora de casco.
	_p(PAINT_DARK, MeshKit.ARMOR)
	if stats.sloped:
		var positions := [-1] if stats.id in ["t34_76", "t34_85", "su85"] else [-1, 1]
		for side: int in positions:
			g.at(_glacis_point(0.7, 0.02 * k) + Vector3(side * _hw * 0.45, 0.0, 0.0), slope)
			g.box(Vector3(0.5 * k, 0.04 * k, 0.42 * k))
	else:
		var hatch_z: float = front_top + 0.32 * k
		if hatch_z < _turret_pos.z - _turret_size.z * 0.55:
			for side in [-1.0, 1.0]:
				g.at(Vector3(side * _top_half * 0.5, deck + 0.015 * k, hatch_z))
				g.box(Vector3(0.48 * k, 0.03 * k, 0.4 * k))
	_p(Color(0.08, 0.1, 0.12), MeshKit.GLASS)
	g.at(_glacis_point(0.82, 0.035 * k) + Vector3(-_hw * 0.45, 0.0, 0.0), slope)
	g.box(Vector3(0.3 * k, 0.03 * k, 0.07 * k))
	if stats.bow_mg:
		var mount: Vector3 = _glacis_point(0.62, 0.0) + Vector3(_hw * 0.45, 0.0, 0.0)
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(mount)
		g.blob(Vector3.ONE * 0.12 * k, 8, 4)
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_z(mount + Vector3(0.0, 0.0, -0.3 * k), 0.028 * k, 0.5 * k, 6)

	# Equipo y microdetalles: se omiten en AUTO bajo para ahorrar geometría.
	if _detail_quality >= 1:
		# Eslabones de repuesto sobre el frontal.
		if _tracked:
			_p(TRACK_METAL, MeshKit.STEEL)
			for i in 5:
				g.at(_glacis_point(0.32, 0.03 * k) + Vector3((i - 2) * 0.24 * k, 0.0, 0.0), slope)
				g.box(Vector3(0.2 * k, 0.05 * k, 0.16 * k))

		# Herramientas: pala y palanca sobre el costado derecho, taco de madera a la izquierda.
		var tool_y: float = deck + 0.035 * k
		var tool_x: float = _top_half - 0.14 * k
		_p(WOOD, MeshKit.WOOD)
		_tube_z(Vector3(tool_x, tool_y, 0.2 * k), 0.022 * k, 1.0 * k, 5)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(tool_x, tool_y, -0.42 * k))
		g.box(Vector3(0.16 * k, 0.02 * k, 0.26 * k))
		_tube_z(Vector3(tool_x - 0.1 * k, tool_y, 0.3 * k), 0.016 * k, 1.3 * k, 5)
		_p(WOOD, MeshKit.WOOD)
		g.at(Vector3(-tool_x, deck + 0.07 * k, -0.5 * k))
		g.box(Vector3(0.22 * k, 0.14 * k, 0.4 * k))

		# Cable de remolque enrollado a lo largo del costado izquierdo.
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_z(Vector3(-tool_x, deck + 0.025 * k, 0.5 * k), 0.02 * k, 1.5 * k, 5)

		# Equipo propio de cada ejército en la zaga.
		var rear_y: float = deck
		match stats.nation:
			"SU" when _tracked:
				# Depósitos exteriores de combustible y tronco para desatascar.
				_p(PAINT_DARK, MeshKit.CAST)
				for side in [-1.0, 1.0]:
					_tube_z(Vector3(side * (_top_half - 0.04 * k), rear_y + 0.12 * k, r - 0.85 * k), 0.17 * k, 0.75 * k, 10)
				_p(DARK_METAL, MeshKit.STEEL)
				for side in [-1.0, 1.0]:
					for band in [-0.25, 0.25]:
						_tube_z(Vector3(side * (_top_half - 0.04 * k), rear_y + 0.12 * k, r - 0.85 * k + band * k), 0.178 * k, 0.04 * k, 10)
				_p(WOOD, MeshKit.WOOD)
				_tube_z(Vector3(_top_half + 0.05 * k, rear_y - 0.03 * k, -0.2 * k), 0.1 * k, hull_size.z * 0.4, 8)
			"DE" when stats.id != "stug3":
				# Bidones de combustible y gato.
				_p(Color(0.36, 0.34, 0.29), MeshKit.MATTE)
				for side in [-1.0, 1.0]:
					_jerrycan(Vector3(side * (_top_half - 0.14 * k), rear_y, rear_top - 0.2 * k))
				_p(DARK_METAL, MeshKit.STEEL)
				g.at(Vector3(0.0, rear_y + 0.07 * k, rear_top - 0.12 * k))
				g.box(Vector3(0.5 * k, 0.12 * k, 0.14 * k))
			"UK":
				# Cajones de estiba en los costados.
				_p(PAINT_DARK, MeshKit.ARMOR)
				for side in [-1.0, 1.0]:
					g.at(Vector3(side * (_top_half - 0.18 * k), rear_y + 0.13 * k, rear_top - 0.5 * k))
					g.box(Vector3(0.32 * k, 0.26 * k, 0.8 * k))
			"US" when stats.id == "m4_sherman":
				# Cubierta libre: las rejillas y la tapa del motor quedan a la vista.
				# Dos anillas de izado en las esquinas de la plancha posterior.
				_p(PAINT_DARK, MeshKit.CAST)
				for side in [-1.0, 1.0]:
					var anchor := Vector3(side * (_top_half - 0.12 * k), deck, rear_top - 0.10 * k)
					for end in [-1.0, 1.0]:
						g.at(anchor + Vector3(0, 0.065 * k, end * 0.10 * k), Vector3(end * -0.3, 0, 0))
						g.tube(0.042 * k, 0.035 * k, 0.15 * k, 8)
					_tube_z(anchor + Vector3.UP * 0.13 * k, 0.034 * k, 0.18 * k)
			_ when stats.id not in ["stug3", "ba64"]:
				# Petates y lonas atados en la zaga, y bidones.
				_p(CANVAS, MeshKit.CANVAS)
				g.at(Vector3(0.0, rear_y + 0.12 * k, rear_top - 0.2 * k))
				g.blob(Vector3(_top_half * 0.7, 0.14 * k, 0.2 * k), 8, 4)
				_p(Color(0.3, 0.33, 0.22), MeshKit.MATTE)
				for side in [-1.0, 1.0]:
					_jerrycan(Vector3(side * (_top_half - 0.14 * k), rear_y, rear_top - 0.55 * k))

	if _player:
		# Galones amarillos sobre el frontal: distinguen el carro propio en las vistas exteriores.
		_p(Color(1.0, 0.85, 0.1), MeshKit.DECAL)
		for side in [-1.0, 1.0]:
			g.at(Vector3(side * _top_half * 0.3, deck + 0.012 * k, front_top + 0.22 * k), Vector3(0.0, side * deg_to_rad(-38.0), 0.0))
			g.box(Vector3(0.14 * k, 0.02 * k, _top_half * 0.7))



## El Pershing lleva una línea de cofres sobre los guardabarros, a ambos lados de la torreta.
func _pershing_fenders() -> void:
	for side in [-1.0, 1.0]:
		var x: float = side * (_hw + 0.21 * k)
		_p(PAINT_DARK, MeshKit.ARMOR)
		_g.at(Vector3(x, _mid + 0.045 * k, 0.08 * k))
		_g.box(Vector3(0.60 * k, 0.09 * k, hull_size.z * 0.88))
		for i in 3:
			var z := hull_size.z * (-0.21 + 0.22 * i)
			_p(PAINT, MeshKit.ARMOR)
			_g.at(Vector3(x, _mid + 0.25 * k, z))
			_g.box(Vector3(0.56 * k, 0.34 * k, hull_size.z * 0.21))
			_p(PAINT_DARK, MeshKit.ARMOR)
			_g.at(Vector3(x, _mid + 0.43 * k, z))
			_g.box(Vector3(0.57 * k, 0.032 * k, hull_size.z * 0.21))
			_g.at(Vector3(x + side * 0.29 * k, _mid + 0.36 * k, z))
			_g.box(Vector3(0.025, 0.09, 0.07) * k)
		_g.at(Vector3(x + side * 0.302 * k, _mid + 0.25 * k, hull_size.z * 0.01), Vector3(0, side * PI * 0.5, 0))
		_marking(0.26 * k)


## Churchill Mk VII: louvers laterales de refrigeración que definen la anchura total.
## Anchura exterior 3,25 m; el tren de rodaje queda en 2,74 m.
func _churchill_louvres(rear_top: float) -> void:
	var g: MeshKit = _g
	var outer_x: float = 1.65 * k
	var center_x: float = 1.51 * k
	var center_z: float = rear_top - 0.95 * k
	var center_y: float = 1.20 * k
	for side in [-1.0, 1.0]:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(side * center_x, center_y, center_z))
		g.box(Vector3(0.28 * k, 0.54 * k, 1.5 * k))
		_p(DARK_METAL, MeshKit.STEEL)
		for i in 9:
			var z: float = center_z - 0.64 * k + float(i) * 0.16 * k
			g.at(Vector3(side * outer_x, center_y, z))
			g.box(Vector3(0.018 * k, 0.41 * k, 0.105 * k))
		# Tapa superior y bisel de la carcasa de refrigeración.
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(side * center_x, center_y + 0.28 * k, center_z))
		g.box(Vector3(0.29 * k, 0.035 * k, 1.55 * k))


func _jerrycan(base: Vector3) -> void:
	var g: MeshKit = _g
	g.at(base + Vector3(0.0, 0.2 * k, 0.0))
	g.box(Vector3(0.15 * k, 0.4 * k, 0.3 * k))
	g.at(base + Vector3(0.0, 0.43 * k, 0.0))
	g.box(Vector3(0.05 * k, 0.06 * k, 0.16 * k))


## Distintivos nacionales en los costados y en la cubierta trasera (identificación aérea).
func _hull_markings() -> void:
	var g: MeshKit = _g
	var side_height: float = deck - _mid
	# En los costados del casco cuando son altos (Sherman) o cuando es una casamata.
	if stats.id == "stug3":
		var ts := _turret_size
		var width := minf(ts.x * 1.04, _top_half * 2.0)
		_panel_badges(Vector3(0, deck + ts.y * 0.47, _turret_pos.z), Vector3(width, ts.y * 0.53, ts.z), Vector2(0.84, 0.87), 0.0, Vector2(0.47, -0.23), Vector2(0.45, 0.31))
	elif stats.casemate and not stats.open_top:
		var ts: Vector3 = _turret_size
		var tilt: float = atan2((_side_r.x - _side_r.y) * ts.x, ts.y)
		for side in [-1.0, 1.0]:
			var x: float = side * ((_side_r.x + _side_r.y) * 0.5 * ts.x + 0.012 * k)
			g.at(Vector3(x, deck + ts.y * 0.5, _turret_pos.z + ts.z * 0.07), Vector3(-tilt, side * PI * 0.5, 0.0))
			_marking(minf(0.7 * k, ts.y * 0.8))
	elif side_height >= 0.36 * k and not stats.skirts and stats.id not in ["kv1", "m26_pershing", "t34_76", "cromwell", "crusader", "panzer3"]:
		var tilt: float = atan2(_out - _top_half, side_height)
		for side in [-1.0, 1.0]:
			g.at(Vector3(side * ((_out + _top_half) * 0.5 + 0.012 * k), (_mid + deck) * 0.5, hull_size.z * 0.12), Vector3(-tilt, side * PI * 0.5, 0.0))
			_marking(side_height * 0.8)
	# Sobre la cubierta trasera, entre las rejillas.
	var rear_top: float = _rear - (0.5 * k if stats.sloped else 0.15 * k)
	var free: float = rear_top - (_turret_pos.z + _turret_size.z * 0.5 + (0.42 * k if stats.nation == "DE" else 0.2 * k))
	if free > 0.5 * k and not stats.casemate and stats.nation == "US":
		g.at(Vector3(0.0, deck + 0.012 * k, rear_top - free * 0.5), Vector3(-PI * 0.5, 0.0, 0.0))
		_marking(minf(minf(free * 0.85, _top_half * 0.6), 0.9 * k))


## Coloca cada distintivo en la cara que une dos estaciones de una planta convexa.
func _panel_badges(origin: Vector3, size: Vector3, taper: Vector2, shift: float, start: Vector2, end: Vector2) -> void:
	for side: int in [-1, 1]:
		var a := Vector3(side * size.x * start.x, 0, size.z * start.y)
		var b := Vector3(side * size.x * end.x, 0, size.z * end.y)
		var lower := (a + b) * 0.5
		var upper := Vector3(lower.x * taper.x, size.y, lower.z * taper.y + shift)
		var normal := (upper - lower).cross(b - a).normalized() * side
		var horizontal := Vector3.UP.cross(normal).normalized()
		var frame := Basis(horizontal, normal.cross(horizontal), normal)
		_g.xf = Transform3D(frame, origin + (lower + upper) * 0.5 + normal * (0.044 if stats.id == "panzer3" else 0.008) * k)
		_marking(minf(0.7 * k, minf(size.y, a.distance_to(b)) * 0.78))


## Dibuja el distintivo de la nación en el plano XY local (mirando a +Z).
func _marking(size: float) -> void:
	var g: MeshKit = _g
	var lift: float = 0.004 * k
	match stats.nation:
		"DE":
			# Balkenkreuz: cruz negra con bordes blancos.
			_p(Color(0.93, 0.93, 0.9), MeshKit.DECAL)
			g.rect(Vector2(size * 0.4, size))
			g.rect(Vector2(size, size * 0.4))
			_p(Color(0.04, 0.04, 0.04), MeshKit.DECAL)
			g.rect(Vector2(size * 0.24, size * 0.94), Vector3(0.0, 0.0, lift))
			g.rect(Vector2(size * 0.94, size * 0.24), Vector3(0.0, 0.0, lift))
		"SU":
			_p(Color(0.8, 0.07, 0.05), MeshKit.DECAL)
			g.star(size * 0.40)
		"UK":
			# Cuadrado de escuadrón en el costado de la torreta.
			_p(Color(0.61, 0.20, 0.12), MeshKit.DECAL)
			var span := size * 0.62
			var stroke := span * 0.09
			for edge in [-1, 1]:
				g.rect(Vector2(span, stroke), Vector3(0, edge * (span-stroke) * 0.5, 0))
				g.rect(Vector2(stroke, span - stroke * 2), Vector3(edge * (span-stroke) * 0.5, 0, 0))
		_:
			_p(Color(0.93, 0.93, 0.9), MeshKit.DECAL)
			g.star(size * 0.40)


# ---------------------------------------------------------------- torreta

func _turret_geometry() -> void:
	if stats.casemate:
		return
	var g: MeshKit = _g
	var ts: Vector3 = _turret_size
	var h: float = ts.y * 0.5
	var octagon: float = PI / 8.0
	var facet: float = cos(octagon)
	# Radio relativo de la parte plana del techo.
	var roof_r: float = 0.44
	g.at(Vector3.ZERO)
	if stats.open_top:
		# Torreta abierta: paredes inclinadas, interior con suelo y recámara.
		_side_r = Vector2(0.56, 0.5) * facet
		_p(PAINT, MeshKit.ARMOR)
		if stats.id == "m10_wolverine":
			g.at(Vector3.DOWN * h)
			g.plate_shell([Vector2(0.31, -0.5), Vector2(0.54, 0.17), Vector2(0, 0.62)], ts, Vector2(0.91, 0.92), 0.0, true)
			for side in [-1, 1]:
				g.at(Vector3(side * ts.x * 0.255, -h * 0.17, ts.z * 0.43), Vector3(0, -side * 0.79, 0))
				_p(PAINT_DARK, MeshKit.CAST)
				g.taper(Vector2(ts.x * 0.30, ts.z * 0.40), Vector2(ts.x * 0.26, ts.z * 0.43), h * 0.88)
		elif stats.id == "m8_greyhound":
			var outline: Array[Vector2] = [Vector2(0.29,-0.49), Vector2(0.39,-0.41), Vector2(0.46,-0.27),
				Vector2(0.50,-0.09), Vector2(0.50,0.11), Vector2(0.46,0.29), Vector2(0.37,0.44), Vector2(0.24,0.50)]
			g.at(Vector3.DOWN * h)
			g.plate_shell(outline, ts, Vector2(0.78, 0.79), 0, true)
			_panel_badges(Vector3.DOWN * h, ts, Vector2(0.78, 0.79), 0, outline[3], outline[4])
			# Aro elevado M49C, desplazado hacia la parte posterior del techo abierto.
			var ring_z := ts.z * 0.125
			var ring_radius := ts.x * 0.36
			var ring_y := h + 0.185
			for i in 4:
				var a := PI * 0.25 + i * PI * 0.5
				var post := Vector3(cos(a) * ring_radius, h + 0.078, ring_z + sin(a) * ring_radius)
				_p(PAINT_DARK, MeshKit.STEEL)
				g.at(post)
				g.box(Vector3(0.055, 0.225, 0.055))
				var wall_x := ts.x * (0.24 if sin(a) > 0 else 0.37) * signf(cos(a))
				g.at(Vector3((wall_x + post.x)*0.5, h-0.014, post.z))
				g.box(Vector3(absf(wall_x-post.x)+0.085, 0.038, 0.075))
			g.at(Vector3(0, ring_y, ring_z))
			g.lathe(PackedVector2Array([Vector2(ring_radius,-0.025), Vector2(ring_radius,0.025),
				Vector2(ring_radius-0.037,0.025), Vector2(ring_radius-0.037,-0.025),
				Vector2(ring_radius,-0.025)]), 28 if _detail_quality >= 1 else 16)

		else:
			g.lathe(PackedVector2Array([
				Vector2(0.56, -h), Vector2(0.5, h), Vector2(0.45, h), Vector2(0.49, -h + 0.06 * k), Vector2(0.0, -h + 0.06 * k),
			]), 8, ts.x, ts.z, false, true, octagon)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(0.0, 0.0, -ts.z * 0.2))
		g.box(Vector3(0.10, 0.12, 0.30) * k if stats.id == "ba64" else Vector3(0.26 * k, 0.26 * k, ts.z * 0.5))
		_open_stations(Vector3.DOWN * h, ts, stats.id == "ba64")
		if not _player and not _display_detail:
			_crewman(Vector3(ts.x * 0.2, -h + 0.06 * k - 0.05 * k, ts.z * 0.1))
			if stats.id != "ba64":
				_crewman(Vector3(-ts.x * 0.22, -h + 0.06 * k - 0.12 * k, ts.z * 0.18))
	elif stats.id == "churchill":
		# Paredes de fundición casi verticales y cubierta soldada con esquina redondeada.
		var outline: Array[Vector2] = [Vector2(0.31,-0.49), Vector2(0.41,-0.46), Vector2(0.47,-0.38),
			Vector2(0.50,-0.21), Vector2(0.49,0.28), Vector2(0.46,0.41), Vector2(0.39,0.48), Vector2(0.30,0.50)]
		var shoulder := Vector2(0.96, 0.97)
		_side_r = Vector2(0.5, 0.47)
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3.DOWN * h)
		g.plate_shell(outline, Vector3(ts.x, ts.y * 0.92, ts.z), shoulder)
		g.at(Vector3.UP * h * 0.84)
		g.plate_shell(outline, Vector3(ts.x * shoulder.x, ts.y * 0.08, ts.z * shoulder.y), Vector2(0.95, 0.95))
		if _detail_quality >= 1:
			for side in [-1, 1]:
				var lug := Vector3(side * ts.x * 0.42, h * 0.56, -ts.z * 0.36)
				_p(PAINT_DARK, MeshKit.CAST)
				_tube_z(lug, 0.055*k, 0.11*k, 10)
			# Caja de estiba adosada a la cara posterior.
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(Vector3(0, -h*0.08, ts.z*0.51))
			g.box(Vector3(ts.x*0.67, ts.y*0.43, 0.26*k))
			_p(PAINT, MeshKit.ARMOR)
			g.box(Vector3(ts.x*0.69, 0.036*k, 0.29*k), Vector3.UP*ts.y*0.22)
	elif stats.id == "m4_sherman":
		# Fundición con hombros redondeados y la prolongación trasera de la torreta.
		_side_r = Vector2(0.53, 0.47)
		roof_r = 0.36
		var rings: int = 28 if _detail_quality >= 1 else 16
		_p(PAINT, MeshKit.CAST)
		# Una sola pieza de fundición: la nuca prolonga el cuerpo sin intersectar otra malla.
		g.at(Vector3(0.0, 0.0, ts.z * 0.08))
		g.lathe(PackedVector2Array([
			Vector2(0.0, -h), Vector2(0.44, -h), Vector2(0.51, -0.85 * h),
			Vector2(0.53, -0.52 * h), Vector2(0.52, 0.42 * h), Vector2(0.49, 0.77 * h),
			Vector2(0.41, 0.96 * h), Vector2(0.34, h), Vector2(0.0, h)
		]), rings, ts.x, ts.z * 1.16, true)
		if _detail_quality >= 1:
			# Portezuela lateral y orejetas traseras, solidarias con la torreta.
			var port := Vector3(-ts.x * 0.507, h * 0.06, ts.z * 0.20)
			_p(PAINT_DARK, MeshKit.CAST)
			g.at(port, Vector3(0, 0.12, -0.07))
			g.box(Vector3(0.10, 0.32, 0.46) * k)
			_p(PAINT, MeshKit.CAST)
			g.at(port + Vector3.LEFT * 0.04 * k, Vector3(0, 0.12, -0.07))
			g.box(Vector3(0.055, 0.26, 0.39) * k)
			_tube_z(port + Vector3(-0.06, 0.15, 0) * k, 0.035 * k, 0.34 * k)
			for side in [-1, 1]:
				var lug := Vector3(side * ts.x * 0.24, h * 0.84, ts.z * 0.48)
				for end in [-1, 1]:
					g.at(lug + Vector3(end * 0.072, 0.045, 0) * k)
					g.tube(0.034 * k, 0.031 * k, 0.15 * k, 8)
				_tube_x(lug + Vector3.UP * 0.117 * k, 0.03 * k, 0.18 * k)
	elif stats.round_turret:
		_side_r = Vector2(0.50, 0.48)
		roof_r = 0.40
		_p(PAINT, MeshKit.CAST)
		match stats.id:
			"m26_pershing":
				# Frente ancho para el escudo, hombros por delante de la corona y cola estrecha.
				g.casting([Vector4(-0.49, 0.35, -0.32, 0.24), Vector4(-0.34, 0.47, -0.47, 0.43),
					Vector4(-0.10, 0.51, -0.50, 0.50), Vector4(0.23, 0.46, -0.43, 0.50),
					Vector4(0.42, 0.39, -0.22, 0.47), Vector4(0.57, 0.28, -0.16, 0.38)], ts, true)
			"t34_85":
				g.casting([Vector4(-0.50, 0.22, -0.35, 0.24), Vector4(-0.33, 0.39, -0.49, 0.47),
					Vector4(-0.07, 0.50, -0.50, 0.50), Vector4(0.22, 0.49, -0.45, 0.50),
					Vector4(0.44, 0.42, -0.22, 0.48), Vector4(0.62, 0.25, -0.06, 0.37)], ts, true)
			"is2":
				g.casting([Vector4(-0.49, 0.25, -0.30, 0.26), Vector4(-0.30, 0.42, -0.48, 0.44),
					Vector4(-0.04, 0.51, -0.50, 0.50), Vector4(0.23, 0.47, -0.44, 0.50),
					Vector4(0.46, 0.36, -0.36, 0.44), Vector4(0.57, 0.18, -0.23, 0.27)], ts, true)
			_:
				g.blob(ts * 0.5, 24, 8)
	elif stats.id in ["tiger1", "tiger2", "panther", "panzer3", "panzer4", "t34_76", "kv1", "puma"]:
		_welded_turret(ts)

	elif stats.id == "crusader":
		# La línea de máxima anchura está bajo las mejillas inclinadas del Mk III.
		var outline: Array[Vector2] = [Vector2(0.32,-0.50), Vector2(0.49,-0.26), Vector2(0.50,0.20), Vector2(0.35,0.51)]
		_side_r = Vector2(0.50, 0.36)
		roof_r = 0.36
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3.DOWN * h)
		g.plate_shell(outline, Vector3(ts.x * 0.81, ts.y * 0.30, ts.z * 0.86), Vector2(1.0 / 0.81, 1.0 / 0.86))
		g.at(Vector3.DOWN * h * 0.40)
		g.plate_shell(outline, Vector3(ts.x, ts.y * 0.70, ts.z), Vector2(0.73, 0.83), ts.z * 0.035)
		_turret_badges_fitted = true
		_panel_badges(Vector3.DOWN * h * 0.40, Vector3(ts.x, ts.y * 0.70, ts.z), Vector2(0.73,0.83), ts.z * 0.035, outline[1], outline[2])
	elif stats.nation == "UK" or stats.nation == "US":
		# Torreta de planchas atornilladas, casi vertical.
		_side_r = Vector2(0.5, 0.47)
		_p(PAINT, MeshKit.ARMOR)
		g.taper(Vector2(ts.x, ts.z), Vector2(ts.x * 0.94, ts.z * 0.92), ts.y, Vector3(0.0, -h, 0.0))
		if stats.id == "cromwell" and _detail_quality >= 1:
			# Cabezas de los pernos de los paños laterales, en dos hileras.
			for side in [-1, 1]:
				for row in [-1, 1]:
					var y: float = row * h * 0.64
					var x := lerpf(ts.x * 0.50, ts.x * 0.47, (y+h)/ts.y)
					for station in 5:
						_p(PAINT_DARK, MeshKit.STEEL)
						_tube_x(Vector3(side * (x+0.006*k), y, (station-2)*ts.z*0.18), 0.030*k, 0.027*k, 6)
			_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(0.0, -h * 0.1, -ts.z * 0.5))
		g.taper(Vector2(ts.x * 0.8, 0.3 * k), Vector2(ts.x * 0.7, 0.16 * k), ts.y * 0.8, Vector3(0.0, -h * 0.8, 0.0))
	else:
		# Torreta soldada de ocho caras.
		var top: float = 0.5 if (stats.nation == "DE" and stats.body_scale >= 1.3 and not stats.sloped) else 0.42
		_side_r = Vector2(0.52, top) * facet
		roof_r = top * 0.95
		_p(PAINT, MeshKit.ARMOR)
		g.lathe(PackedVector2Array([Vector2(0.0, -h), Vector2(0.52, -h), Vector2(top, h), Vector2(0.0, h)]), 8, ts.x, ts.z, false, true, octagon)

	var roof: float = h
	if not stats.open_top:
		# Cajón o lona en la nuca de la torreta.
		if stats.id in ["panzer3", "panzer4", "tiger1"]:
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(Vector3(0.0, -h * 0.1, ts.z * 0.49 + 0.08 * k))
			g.box(Vector3(ts.x * 0.55, ts.y * 0.6, 0.4 * k))
		elif stats.nation in ["UK", "US"] and stats.id not in ["churchill", "m4_sherman", "m26_pershing"]:
			_p(CANVAS, MeshKit.CANVAS)
			_g.at(Vector3(0.0, h * 0.2, ts.z * 0.45 + 0.055 * k), Vector3(0.0, 0.0, -PI * 0.5))
			_g.tube(0.14 * k, 0.14 * k, ts.x * 0.6, 8)
		# Escotilla del cargador con bisagras, periscopios y ventilador.
		_p(PAINT_DARK, MeshKit.ARMOR)
		var loader_side := 1.0 if stats.id in ["t34_85", "is2"] else -1.0
		g.at(Vector3(loader_side * ts.x * roof_r * 0.5, roof + 0.015 * k, ts.z * 0.12))
		if stats.id == "t34_76":
			g.tube(0.25 * k, 0.25 * k, 0.04 * k, 18)
		else:
			g.box(Vector3(0.46 * k, 0.03 * k, 0.42 * k))
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(loader_side * ts.x * roof_r * 0.5, roof + 0.04 * k, ts.z * 0.12 + 0.22 * k))
		g.box(Vector3(0.3 * k, 0.03 * k, 0.04 * k))
		_p(Color(0.08, 0.1, 0.12), MeshKit.GLASS)
		for i in 2:
			g.at(Vector3((0.5 - i) * ts.x * roof_r * 0.9, roof + 0.05 * k, -ts.z * roof_r * 0.55))
			g.box(Vector3(0.16 * k, 0.1 * k, 0.1 * k))
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0.0, roof, ts.z * roof_r * 0.75))
		g.blob(Vector3(0.14 * k, 0.07 * k, 0.14 * k), 8, 3)
		var hatch := Vector3(ts.x * roof_r * 0.5, roof, ts.z * 0.14)
		if stats.id in ["t34_85", "is2"]:
			# La cúpula soviética va a la izquierda; el cargador ocupa el otro lado.
			hatch = Vector3(-ts.x * 0.20, roof, ts.z * 0.22)
		if stats.id == "m4_sherman" and (_player or _display_detail):
			_sherman_hatch(hatch)
		elif stats.id == "churchill":
			_p(PAINT_DARK, MeshKit.CAST)
			g.at(hatch)
			g.lathe(PackedVector2Array([Vector2(0.32,0), Vector2(0.32,0.065), Vector2(0.27,0.112), Vector2(0,0.112)]), 20, k, k)
		elif stats.has_dome:
			_cupola(hatch)
		else:
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(hatch + Vector3(0.0, 0.02 * k, 0.0))
			g.tube(0.25 * k, 0.25 * k, 0.04 * k, 18 if _detail_quality >= 1 else 10)
		if not _player and not _display_detail:
			# Comandante asomado, con la tapa de la escotilla abierta detrás.
			_crewman(hatch + Vector3(0.0, (0.26 if stats.has_dome else 0.02) * k - 0.28 * k, 0.0))
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(hatch + Vector3(0.0, (0.5 if stats.has_dome else 0.26) * k, 0.27 * k), Vector3(deg_to_rad(80.0), 0.0, 0.0))
			g.tube(0.24 * k, 0.24 * k, 0.03 * k, 10)
		# Asideros para la infantería que viajaba sobre los carros soviéticos.
		var side_mid: float = (_side_r.x + _side_r.y) * 0.5 * ts.x
		if stats.nation == "SU":
			_p(DARK_METAL, MeshKit.STEEL)
			for side in [-1.0, 1.0]:
				_tube_z(Vector3(side * (side_mid + 0.06 * k), 0.0, ts.z * 0.05), 0.014 * k, ts.z * 0.4, 4)
				for end in [-1.0, 1.0]:
					_tube_x(Vector3(side * (side_mid + 0.02 * k), 0.0, ts.z * 0.05 + end * ts.z * 0.2), 0.014 * k, 0.1 * k, 4)
		if stats.nation == "US":
			_roof_mg(Vector3(-ts.x * roof_r * 0.2, roof, ts.z * roof_r * 0.5))
		if stats.id != "churchill":
			_turret_markings()
	if stats.has_antenna:
		_p(DARK_METAL, MeshKit.STEEL)
		var foot := Vector3(-ts.x * _side_r.y * 0.75, roof, ts.z * 0.3)
		if stats.id == "m8_greyhound":
			foot = Vector3(-ts.x * 0.26, roof, ts.z * 0.35)
		g.at(foot + Vector3(0.0, 0.06 * k, 0.0))
		g.tube(0.04 * k, 0.03 * k, 0.12 * k, 6)
		g.at(foot + Vector3(0.0, 1.4 * k, 0.0))
		g.tube(0.014 * k, 0.005 * k, 2.6 * k, 4)


## Asientos con respaldo y soporte sobre el piso, visibles también en calidad de ahorro.
func _open_stations(base: Vector3, ts: Vector3, single: bool) -> void:
	var g := _g
	var cushion := Color(0.22, 0.17, 0.11)
	for side: int in ([0] if single else [-1, 1]):
		var seat := base + Vector3(ts.x * 0.23 * side, ts.y * 0.35, ts.z * 0.18)
		var width := minf(ts.x * 0.26, 0.37)
		var depth := minf(ts.z * 0.25, 0.35)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(seat - Vector3.UP * ts.y * 0.12)
		g.tube(0.034, 0.034, ts.y * 0.25, 6)
		_p(cushion, MeshKit.MATTE)
		g.at(seat)
		g.box(Vector3(width, 0.055, depth))
		g.at(seat + Vector3(0, ts.y * 0.12, depth * 0.47), Vector3(0.10, 0, 0))
		g.box(Vector3(width * 0.91, ts.y * 0.24, 0.052))
	if not single:
		var radio := base + Vector3(-ts.x * 0.27, ts.y * 0.46, -ts.z * 0.13)
		_p(PAINT_DARK, MeshKit.STEEL)
		g.at(radio)
		g.box(Vector3(ts.x * 0.20, ts.y * 0.26, ts.z * 0.20))
		if _detail_quality >= 1:
			_p(DARK_METAL, MeshKit.STEEL)
			for dial in [-1, 1]:
				_tube_z(radio + Vector3(dial * ts.x * 0.045, 0, ts.z * 0.104), 0.026, 0.02, 8)


## Contornos en planta del cuerpo, sin cajones ni pantallas desmontables.
func _welded_turret(ts: Vector3) -> void:
	var plan: Array[Vector2]
	var roof := Vector2(0.82, 0.84)
	match stats.id:
		"tiger1":
			plan = [Vector2(0.38, -0.50), Vector2(0.50, -0.26), Vector2(0.51, 0.09), Vector2(0.46, 0.31), Vector2(0.31, 0.47), Vector2(0.14, 0.54), Vector2(0, 0.55)]
			roof = Vector2(0.98, 0.98)
		"tiger2":
			plan = [Vector2(0.29, -0.53), Vector2(0.51, 0.04), Vector2(0.42, 0.67), Vector2(0.30, 0.72)]
			roof = Vector2(0.77, 0.88)
		"panther":
			plan = [Vector2(0.39, -0.50), Vector2(0.52, -0.19), Vector2(0.39, 0.60)]
		"t34_76":
			plan = [Vector2(0.32, -0.49), Vector2(0.53, -0.05), Vector2(0.34, 0.51)]
		"kv1":
			# Torreta soldada de 1941, con caras laterales largas y zaga plana.
			plan = [Vector2(0.32, -0.49), Vector2(0.50, -0.23), Vector2(0.46, 0.32), Vector2(0.33, 0.54)]
			roof = Vector2(0.76, 0.80)
		"panzer3":
			plan = [Vector2(0.34, -0.49), Vector2(0.50, -0.16), Vector2(0.46, 0.20), Vector2(0.27, 0.50)]
		"panzer4":
			plan = [Vector2(0.38, -0.49), Vector2(0.52, -0.25), Vector2(0.46, 0.24), Vector2(0.22, 0.51)]
		_: # Puma
			plan = [Vector2(0.22, -0.50), Vector2(0.48, -0.25), Vector2(0.51, 0.05), Vector2(0.37, 0.47), Vector2(0.26, 0.53)]
			roof = Vector2(0.77, 0.82)
	_side_r = Vector2(0.50, roof.x * 0.50)
	_p(PAINT, MeshKit.ARMOR)
	_g.at(Vector3.DOWN * ts.y * 0.5)
	_g.plate_shell(plan, ts, roof)
	_turret_badges_fitted = true
	if stats.id in ["panzer3", "panzer4"] and _detail_quality >= 1:
		var middle := (plan[1] + plan[2]) * 0.5
		for side in [-1, 1]:
			var pos := Vector3(side * middle.x * ts.x * (1.0+roof.x)*0.5, 0, middle.y * ts.z * (1.0+roof.y)*0.5)
			var slope: float = -side * atan2(middle.x * ts.x * (1.0-roof.x), ts.y)
			var yaw: float = side * atan2((plan[2].x-plan[1].x)*ts.x, (plan[2].y-plan[1].y)*ts.z)
			_g.at(pos, Vector3(0, yaw, -slope))
			_p(PAINT_DARK, MeshKit.ARMOR)
			_g.box(Vector3(0.045*k, ts.y*0.57, ts.z*0.34))
			_p(PAINT, MeshKit.ARMOR)
			for leaf in [-1, 1]:
				_g.box(Vector3(0.05*k, ts.y*0.52, ts.z*0.157), Vector3(side*0.012*k, 0, leaf*ts.z*0.083))
	if stats.id != "panzer4":
		_panel_badges(Vector3.DOWN * ts.y * 0.5, ts, roof, 0.0, plan[1], plan[2])
	if stats.id == "panzer4":
		# Pantalla abierta por delante y separada de la torreta.
		_p(PAINT, MeshKit.ARMOR)
		var outline := [Vector2(0.58, -0.33), Vector2(0.62, 0.16), Vector2(0.46, 0.59), Vector2(0, 0.70)]
		for side in [-1, 1]:
			for i in 3:
				var a: Vector2 = outline[i] * Vector2(ts.x * side, ts.z)
				var b: Vector2 = outline[i + 1] * Vector2(ts.x * side, ts.z)
				var mid := (a + b) * 0.5
				_g.at(Vector3(mid.x, ts.y * 0.03, mid.y), Vector3(0, atan2(b.x - a.x, b.y - a.y), 0))
				_g.box(Vector3(0.025 * k, ts.y * 0.83, a.distance_to(b) * 0.97))
			_g.at(Vector3(side * ts.x * 0.51, 0, 0))
			_g.box(Vector3(ts.x * 0.20, 0.045 * k, 0.09 * k))
		_panel_badges(Vector3(0, -0.385 * ts.y, 0), Vector3(ts.x, ts.y * 0.83, ts.z), Vector2.ONE, 0.0, outline[0] + Vector2(0.02 * k / ts.x, 0), outline[1] + Vector2(0.02 * k / ts.x, 0))


func _turret_markings() -> void:
	if _turret_badges_fitted:
		return
	var ts: Vector3 = _turret_size
	var side_height: float = deck - _mid
	if stats.round_turret and side_height >= 0.36 * k and not stats.skirts:
		return
	var tilt: float = atan2((_side_r.x - _side_r.y) * ts.x, ts.y)
	var size: float = minf(0.72 * k, ts.y * 0.82) * (0.8 if stats.round_turret else 1.0)
	var bulge: float = 0.03 * k if stats.round_turret else 0.012 * k
	for side in [-1.0, 1.0]:
		_g.at(Vector3(side * ((_side_r.x + _side_r.y) * 0.5 * ts.x + bulge), -ts.y * 0.04, ts.z * 0.02), Vector3(-tilt, side * PI * 0.5, 0.0))
		_marking(size)


## Cúpula del comandante con mirillas.
func _sherman_hatch(base: Vector3) -> void:
	var g := _g
	var segments := 12 if _detail_quality == 0 else 20
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(base)
	g.lathe(PackedVector2Array([Vector2(0.34, 0), Vector2(0.34, 0.07), Vector2(0.31, 0.145), Vector2(0.28, 0.15), Vector2(0, 0.15)]), segments, k, k)
	_p(PAINT, MeshKit.ARMOR)
	g.at(base + Vector3.UP * 0.16 * k)
	g.tube(0.28 * k, 0.27 * k, 0.04 * k, segments)
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(base + Vector3.UP * 0.182 * k)
	g.box(Vector3(0.025, 0.008, 0.53) * k)
	if _detail_quality >= 1:
		for side in [-1, 1]:
			_tube_z(base + Vector3(side * 0.25, 0.18, 0) * k, 0.035 * k, 0.22 * k)
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(base + Vector3(0.12, 0.21, -0.035) * k)
		g.box(Vector3(0.15, 0.085, 0.16) * k)
		_p(Color(0.05, 0.08, 0.085), MeshKit.GLASS)
		g.at(base + Vector3(0.12, 0.22, -0.118) * k)
		g.box(Vector3(0.12, 0.04, 0.015) * k)


func _cupola(base: Vector3) -> void:
	var g: MeshKit = _g
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(base)
	g.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.31 * k, 0.0), Vector2(0.31 * k, 0.2 * k), Vector2(0.27 * k, 0.26 * k), Vector2(0.2 * k, 0.26 * k),
		Vector2(0.2 * k, 0.2 * k), Vector2(0.0, 0.2 * k),
	]), 12)
	_p(Color(0.08, 0.1, 0.12), MeshKit.GLASS)
	for i in 6:
		var a: float = TAU * i / 6.0
		g.at(base + Vector3(sin(a) * 0.3 * k, 0.14 * k, cos(a) * 0.3 * k), Vector3(0.0, a, 0.0))
		g.box(Vector3(0.13 * k, 0.04 * k, 0.04 * k))


## Tripulante de cintura para arriba; `base` es la altura de la cintura.
func _crewman(base: Vector3) -> void:
	var g: MeshKit = _g
	var uniform := Color(0.33, 0.33, 0.24)
	var headgear := Color(0.3, 0.32, 0.22)
	match stats.nation:
		"DE":
			uniform = Color(0.16, 0.16, 0.18)
			headgear = Color(0.12, 0.12, 0.13)
		"SU":
			uniform = Color(0.32, 0.3, 0.2)
			headgear = Color(0.1, 0.1, 0.1)
		"UK":
			uniform = Color(0.4, 0.36, 0.25)
			headgear = Color(0.1, 0.1, 0.12)
	_p(uniform, MeshKit.MATTE)
	g.at(base)
	g.taper(Vector2(0.34 * k, 0.22 * k), Vector2(0.46 * k, 0.24 * k), 0.4 * k)
	# Brazos apoyados en el borde de la escotilla.
	for side in [-1.0, 1.0]:
		g.at(base + Vector3(side * 0.26 * k, 0.27 * k, -0.08 * k), Vector3(deg_to_rad(35.0), 0.0, side * deg_to_rad(-12.0)))
		g.box(Vector3(0.1 * k, 0.32 * k, 0.1 * k))
	_p(SKIN, MeshKit.MATTE)
	g.at(base + Vector3(0.0, 0.45 * k, 0.0))
	g.tube(0.05 * k, 0.05 * k, 0.1 * k, 6)
	g.at(base + Vector3(0.0, 0.58 * k, 0.0))
	g.blob(Vector3(0.105 * k, 0.13 * k, 0.115 * k), 10, 5)
	_p(headgear, MeshKit.MATTE)
	if stats.nation == "DE" or stats.nation == "UK":
		# Gorra o boina.
		g.at(base + Vector3(0.0, 0.67 * k, 0.01 * k))
		g.blob(Vector3(0.125 * k, 0.05 * k, 0.14 * k), 10, 3)
	else:
		# Casco de tanquista.
		g.at(base + Vector3(0.0, 0.62 * k, 0.0))
		g.lathe(PackedVector2Array([Vector2(0.125 * k, -0.03 * k), Vector2(0.125 * k, 0.03 * k), Vector2(0.09 * k, 0.1 * k), Vector2(0.0, 0.12 * k)]), 10, 1.0, 1.1, true)
	# Auriculares.
	_p(Color(0.08, 0.08, 0.08), MeshKit.MATTE)
	for side in [-1.0, 1.0]:
		g.at(base + Vector3(side * 0.105 * k, 0.59 * k, 0.015 * k))
		g.box(Vector3(0.025 * k, 0.05 * k, 0.05 * k))


## Ametralladora pesada sobre afuste en el techo (carros americanos).
func _roof_mg(base: Vector3) -> void:
	var g: MeshKit = _g
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(base + Vector3(0.0, 0.15 * k, 0.0))
	g.tube(0.03 * k, 0.025 * k, 0.3 * k, 6)
	g.at(base + Vector3(0.0, 0.33 * k, -0.05 * k))
	g.box(Vector3(0.07 * k, 0.09 * k, 0.4 * k))
	_tube_z(base + Vector3(0.0, 0.33 * k, -0.6 * k), 0.018 * k, 0.75 * k, 6)
	g.at(base + Vector3(0.0, 0.33 * k, 0.2 * k))
	g.box(Vector3(0.14 * k, 0.03 * k, 0.1 * k))
	_p(Color(0.28, 0.3, 0.2), MeshKit.MATTE)
	g.at(base + Vector3(-0.1 * k, 0.3 * k, -0.02 * k))
	g.box(Vector3(0.1 * k, 0.14 * k, 0.2 * k))


# ---------------------------------------------------------------- cañón

func _gun_geometry() -> void:
	var g: MeshKit = _g
	var ts: Vector3 = _turret_size
	# Mantelete.
	if stats.id == "ba64":
		# La DT del vehículo de reconocimiento tiene un tubo fino, sin camisa de cañón.
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_z(Vector3(0, 0, -_barrel.z * 0.5), _barrel.x * 0.49, _barrel.z)
		g.at(Vector3(0, 0, 0.10 * k))
		g.box(Vector3(0.11, 0.13, 0.33) * k)
		return
	if stats.id == "m26_pershing":
		# Escudo ancho, de dorso arqueado y caras recortadas en los extremos.
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3(0, 0, 0.03 * k))
		g.casting([Vector4(-0.50, 0.34, -0.32, 0.30), Vector4(-0.25, 0.47, -0.44, 0.44),
			Vector4(0.22, 0.50, -0.50, 0.50), Vector4(0.50, 0.45, -0.45, 0.42)],
			Vector3(ts.x * 0.80, ts.y * 0.97, 0.48 * k))
	elif stats.id == "kv1":
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_x(Vector3(0, 0, 0.07 * k), ts.y * 0.37, ts.x * 0.53, 16)
		_p(PAINT, MeshKit.CAST)
		_tube_z(Vector3(0, 0, -0.13 * k), ts.y * 0.21, 0.38 * k, 14, ts.y * 0.14)
	elif stats.id in ["panther", "tiger1"]:
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3(0, 0, 0.07 * k))
		if stats.id == "panther":
			_tube_x(Vector3(0, 0, 0.05 * k), ts.y * 0.42, ts.x * 0.77, 20)
		else:
			g.casting([Vector4(-0.5,0.38,-0.35,0.33), Vector4(-0.25,0.49,-0.49,0.49), Vector4(0.50,0.50,-0.50,0.50)], Vector3(ts.x * 0.85, ts.y * 0.88, 0.43 * k))
	elif stats.id in ["puma", "tiger2"]:
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3(0, 0, -0.085 * k))
		g.casting([Vector4(-0.55,0.21,-0.21,0.20), Vector4(-0.22,0.33,-0.35,0.36),
			Vector4(0.20,0.47,-0.48,0.47), Vector4(0.52,0.50,-0.50,0.50)],
			Vector3(ts.x * 0.60, ts.y * 0.78, 0.59 * k))
	elif stats.id == "marder3":
		# La cuna llega al escudo fijo. Su eje de giro está por delante del escudo.
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_z(Vector3(0,0,ts.z*0.075), 0.165*k, ts.z*0.28, 14, 0.12*k)
	elif stats.id == "elefant":
		# Campana frontal y collar apoyado en la plancha inclinada de la casamata.
		_p(PAINT_DARK, MeshKit.CAST)
		var rear := ts.z * 0.16
		g.at(Vector3(0, 0, rear), Vector3(-PI*0.5, 0, 0))
		g.lathe(PackedVector2Array([Vector2(0,0), Vector2(ts.y*0.35,0),
			Vector2(ts.y*0.36,rear*0.60), Vector2(ts.y*0.33,rear),
			Vector2(ts.y*0.27,rear+0.12*k), Vector2(ts.y*0.17,rear+0.27*k),
			Vector2(ts.y*0.15,rear+0.30*k)]), 22, 1, 1, true)
	elif stats.id == "su85":
		_p(PAINT, MeshKit.CAST)
		_tube_z(Vector3(0,0,0.06 * k), ts.y * 0.26, 0.42 * k, 18, ts.y * 0.19)
	elif stats.id == "stug3":
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3(0, 0, 0.06 * k))
		g.blob(Vector3(ts.x * 0.21, ts.y * 0.43, 0.47 * k), 18, 7)
	elif stats.casemate:
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0.0, 0.0, -0.02 * k))
		g.blob(Vector3(ts.x * 0.17, minf(ts.y * 0.45, 0.4 * k), 0.36 * k), 12, 5)
		g.at(Vector3(0.0, 0.0, 0.12 * k))
		_p(PAINT, MeshKit.ARMOR)
		g.box(Vector3(ts.x * 0.42, minf(ts.y * 0.7, 0.6 * k), 0.14 * k))
	elif stats.id == "churchill":
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0.0, 0.0, 0.04 * k))
		g.blob(Vector3(0.39, 0.27, 0.20) * k, 14, 6)
	elif stats.round_turret:
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0.0, 0.0, 0.02 * k))
		g.blob(Vector3(ts.x * 0.34, ts.y * 0.4, 0.3 * k), 12, 5)
	elif stats.id == "m8_greyhound":
		# La cara inferior del escudo apoya en el frontal inclinado de la torreta.
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_x(Vector3(0, 0, 0.076), 0.129, ts.x * 0.38, 16)
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(0, 0, 0.038), Vector3(-0.25, 0, 0))
		g.box(Vector3(ts.x * 0.48, ts.y * 0.68, 0.054))
	elif stats.open_top:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(0.0, 0.0, -0.06 * k), Vector3(deg_to_rad(-12.0), 0.0, 0.0))
		g.box(Vector3(ts.x * 0.55, ts.y * 0.7, 0.07 * k))
	else:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(0.0, 0.0, -0.05 * k))
		g.taper(Vector2(ts.x * 0.62, 0.34 * k), Vector2(ts.x * 0.62, 0.22 * k), ts.y * 0.66, Vector3(0.0, -ts.y * 0.33, 0.0), Vector2(0.0, -0.03 * k))

	var radius: float = _barrel.x * 0.5
	var length: float = _barrel.z
	var barrels: int = maxi(stats.barrel_count, 1)
	for index in barrels:
		var x: float = 0.0 if barrels == 1 else (index - (barrels - 1) * 0.5) * _barrel.x * 2.2
		# El perfil se tornea sobre el eje Y y se tumba hacia delante (-Z).
		g.at(Vector3(x, 0.0, 0.0), Vector3(-PI * 0.5, 0.0, 0.0))
		_p(PAINT_DARK, MeshKit.CAST)
		var sleeve: float = minf(0.3 * k, length * 0.14)
		var profile := PackedVector2Array([
			Vector2(radius * 1.8, 0.03 * k), Vector2(radius * 1.8, sleeve), Vector2(radius * 1.4, sleeve + 0.04 * k),
			Vector2(radius * 1.4, maxf(length * 0.26, sleeve + 0.08 * k)), Vector2(radius * 1.15, maxf(length * 0.3, sleeve + 0.12 * k)),
		])
		if stats.muzzle_brake:
			var m: float = length
			profile.append_array(PackedVector2Array([
				Vector2(radius, m - 0.46 * k), Vector2(radius * 1.9, m - 0.43 * k), Vector2(radius * 1.9, m - 0.3 * k),
				Vector2(radius * 1.15, m - 0.28 * k), Vector2(radius * 1.15, m - 0.22 * k), Vector2(radius * 1.75, m - 0.2 * k),
				Vector2(radius * 1.75, m - 0.07 * k), Vector2(radius * 1.2, m), Vector2(radius * 0.6, m),
			]))
		else:
			profile.append_array(PackedVector2Array([
				Vector2(radius * 0.95, length - 0.08 * k), Vector2(radius * 1.12, length - 0.07 * k), Vector2(radius * 1.12, length), Vector2(radius * 0.6, length),
			]))
		g.lathe(profile, 10)
		# Ánima.
		_p(Color(0.02, 0.02, 0.02), MeshKit.MATTE)
		g.lathe(PackedVector2Array([Vector2(radius * 0.6, length), Vector2(radius * 0.6, length - 0.2 * k), Vector2(0.0, length - 0.2 * k)]), 8)
	# Ametralladora coaxial.
	if not stats.casemate and not stats.open_top:
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_z(Vector3(ts.x * 0.16, 0.02 * k, -0.4 * k), 0.025 * k, 0.5 * k, 6)
