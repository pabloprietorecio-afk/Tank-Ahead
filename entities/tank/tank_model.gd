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
	GameSettings.ensure_loaded()
	# Inspection tanks are mission objectives: keep their historical detail. The optional
	# gallery may use the device's configured geometry budget instead.
	var economical_gallery := display_detail and OS.get_name() == "Android" and GameSettings.graphics_auto and GameSettings.active_scenery < 2
	model._display_detail = (display_detail and not economical_gallery) or inspection_detail
	model._gallery_material = display_detail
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
	var meshes: Array = [] if _display_detail or _gallery_material else _cache.get(key, [])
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
		if stats.id != "" and not _display_detail and not _gallery_material:
			_cache[key] = meshes
			PerformanceProfile.trim_cache(_cache, 64 if GameSettings.performance_tier <= PerformanceProfile.MEDIUM else 128)

	var dust: Color = Color(0.27, 0.24, 0.20) if _gallery_material else Fronts.ground_colors(GameSession.front)[2]
	# La ficha muestra el ejemplar de referencia. Los colores que elija el jugador
	# en la partida no se sustituyen por el esquema de exposición.
	if stats.id == "cromwell" and _gallery_material:
		paint = plain_paint(Color(0.238, 0.263, 0.166))
		dust = Color(0.205, 0.191, 0.125)
	var german_scheme: Dictionary = {}
	if _gallery_material and stats.id in GERMAN_EXHIBIT_REFS:
		german_scheme = _german_exhibit_scheme()
		paint = german_scheme
		dust = Color("5b513b") if stats.id == "marder3" else Color("423c32")
	if _gallery_material:
		dust = _us_reference_livery(dust)
	var soviet_colors := _soviet_gallery_colors() if _gallery_material else Vector2i.ZERO
	if soviet_colors != Vector2i.ZERO:
		paint = plain_paint(Color.hex(soviet_colors.x))
		dust = Color.hex(soviet_colors.y)
	material = VectorMaterials.armor(paint, k, dust, _gallery_material)
	if not german_scheme.is_empty():
		material.set_shader_parameter("camo_scale", float(german_scheme.get("scale", 1.0)) * k)
		material.set_shader_parameter("recon_patina", 0.62 if stats.id in ["marder3", "panzer3"] else 0.48)
	material.set_shader_parameter("paint_base", paint.get("base", Color(0.35, 0.38, 0.25)))
	if _gallery_material and stats.id in ["m8_greyhound", "crusader", "puma", "churchill", "elefant", "cromwell"] and (_display_detail or _detail_quality >= 1):
		# La piel parte del mismo acabado que el Sherman, con un pase propio
		# de pintura envejecida y polvo, sin otro material ni otra malla.
		var patina: float = 1.0 if stats.id == "m8_greyhound" else (0.44 if stats.id == "cromwell" else 0.69)
		material.set_shader_parameter("recon_patina", patina)
	if soviet_colors != Vector2i.ZERO:
		material.set_shader_parameter("recon_patina", 0.61)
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
		_turret_size = Vector3(2.13, 0.79, 1.85) * k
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
	if stats.id == "panzer3":
		_panzer_iii_ausf_j_hull()
		return
	if stats.id == "m10_wolverine":
		_m10_reference_hull()
		return
	if stats.id == "m26_pershing":
		_pershing_hull()
		return
	if stats.id == "ba64":
		_soviet_ba64_body()
		return
	if stats.id == "cromwell":
		_cromwell_agamemnon_hull()
		return
	if stats.id == "elefant":
		_ferdinand_hull()
		return
	if stats.id == "crusader":
		_crusader_hull()
		return
	if stats.id == "puma":
		_puma_hull()
		return
	if stats.id == "m8_greyhound":
		_greyhound_hull()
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
	if stats.id in ["ba64", "puma", "is2"]:
		# La proa pierde anchura hacia la punta; el IS-2 de 1944 tiene un glacis continuo.
		var length := r - 0.05 * k - zm
		var nose := 0.43 if stats.id == "is2" else 0.30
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


## Ausf. J: chasis 73651 en depósito. Geometría decorativa del juego.
func _panzer_iii_ausf_j_hull() -> void:
	var g := _g
	var f: float = _front
	var r: float = _rear
	var length: float = hull_size.z
	var bottom: float = hull_bottom + 0.10 * k
	var sill: float = maxf(_mid, maxf(0.85, 2.0 * stats.road_wheel_radius + 0.10) * k + 0.075 * k)
	var glacis_start: float = f + length * 0.075
	var driver_front: float = f + length * 0.265
	var driver_top: float = driver_front + 0.07 * k
	var engine_top: float = deck - 0.08 * k
	var rear_break: float = r - length * 0.17
	var side_x: float = _hw + 0.06 * k
	g.at(Vector3.ZERO)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(f + length * 0.15, bottom), Vector2(f + length * 0.02, sill - 0.26 * k),
		Vector2(glacis_start, sill), Vector2(r - 0.09 * k, sill),
		Vector2(r - 0.03 * k, bottom + 0.12 * k), Vector2(r - length * 0.17, bottom),
	]), _hw * 1.89)
	_p(PAINT, MeshKit.ARMOR)
	g.at(Vector3.ZERO)
	g.prism(PackedVector2Array([
		Vector2(f + length * 0.02, sill - 0.23 * k), Vector2(glacis_start, sill),
		Vector2(driver_front, sill + 0.035 * k), Vector2(driver_top, deck),
		Vector2(rear_break, deck), Vector2(rear_break + 0.10 * k, engine_top),
		Vector2(r - 0.23 * k, engine_top), Vector2(r - 0.085 * k, sill - 0.06 * k),
	]), side_x * 2.0)
	var track_edge: float = _hw + 0.53 * k
	var fender_x: float = (side_x + track_edge) * 0.5
	var fender_w: float = track_edge - side_x
	for side in [-1.0, 1.0]:
		_running_gear(side)
		var a: float = f + 0.29 * k
		var b: float = r - 0.29 * k
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(side * fender_x, sill, (a + b) * 0.5))
		g.box(Vector3(fender_w + 0.06 * k, 0.045 * k, b - a))
		for edge: float in [-1.0, 1.0]:
			var z: float = (a if edge < 0.0 else b) + edge * 0.13 * k
			g.at(Vector3(side * fender_x, sill - 0.073 * k, z), Vector3(edge * 0.51, 0, 0))
			g.box(Vector3(fender_w + 0.055 * k, 0.038 * k, 0.33 * k))
		if _detail_quality >= 1:
			_p(PAINT_DARK, MeshKit.STEEL)
			for bracket: float in [-0.28, 0.0, 0.28]:
				g.at(Vector3(side * (side_x + fender_w * 0.30), sill + 0.035 * k, length * bracket))
				g.box(Vector3(fender_w * 0.58, 0.035 * k, 0.04 * k))
		if not _gallery_material:
			g.at(Vector3(side * (side_x + 0.012 * k), lerpf(sill, deck, 0.52), length * 0.12), Vector3(0, side * PI * 0.5, 0))
			_marking(0.37 * k)
	var visor := Vector3(-side_x * 0.43, lerpf(sill, deck, 0.67), driver_front - 0.019 * k)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(visor)
	g.box(Vector3(0.30, 0.15, 0.085) * k)
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(visor + Vector3(0, 0.02, -0.048) * k)
	g.box(Vector3(0.18, 0.028, 0.025) * k)
	g.at(Vector3(_turret_pos.x, deck + 0.02 * k, _turret_pos.z))
	g.tube(minf(_turret_size.x, _turret_size.z) * 0.4, minf(_turret_size.x, _turret_size.z) * 0.4, 0.06 * k, 14)
	var front_bulge := Vector3(side_x * 0.42, visor.y - 0.033 * k, visor.z - 0.015 * k)
	_p(PAINT, MeshKit.CAST)
	g.at(front_bulge)
	g.blob(Vector3(0.126, 0.115, 0.102) * k, 12, 6)


## Carrocería visual del M10 estadounidense de las fotografías de Ormoc y Dreux.
func _m10_reference_hull() -> void:
	var g := _g
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3.ZERO)
	g.prism(PackedVector2Array([
		Vector2(-2.31, 0.39) * k, Vector2(-2.55, 0.69) * k,
		Vector2(-2.45, 0.99) * k, Vector2(2.46, 1.00) * k,
		Vector2(2.58, 0.73) * k, Vector2(2.43, 0.42) * k,
	]), 1.80 * k)
	_p(PAINT, MeshKit.CAST)
	_tube_x(Vector3(0, 0.72, -2.37) * k, 0.30 * k, 1.78 * k, 16)
	_p(PAINT, MeshKit.ARMOR)
	g.at(Vector3.ZERO)
	g.hexa([
		Vector3(-1.35, 0.91, -2.52) * k, Vector3(1.35, 0.91, -2.52) * k,
		Vector3(1.37, 0.91, 2.67) * k, Vector3(-1.37, 0.91, 2.67) * k,
		Vector3(-1.01, deck / k, -1.42) * k, Vector3(1.01, deck / k, -1.42) * k,
		Vector3(1.00, deck / k, 2.28) * k, Vector3(-1.00, deck / k, 2.28) * k,
	])
	for side in [-1.0, 1.0]:
		_running_gear(side)
		var hatch := Vector3(side * 0.47, 1.54, -1.66) * k
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(hatch, Vector3(0.59, 0, 0))
		g.box(Vector3(0.57, 0.066, 0.47) * k)
		_p(PAINT, MeshKit.ARMOR)
		g.at(hatch + Vector3(0, 0.035, -0.02) * k, Vector3(0.59, 0, 0))
		g.box(Vector3(0.49, 0.041, 0.40) * k)
		if _detail_quality >= 1:
			for z in [-0.88, 0.22, 1.36]:
				for y in [1.12, 1.49]:
					var bx := lerpf(1.36, 1.01, (y - 0.91) / (deck / k - 0.91))
					_p(PAINT_DARK, MeshKit.CAST)
					_tube_x(Vector3(side * (bx + 0.02), y, z) * k, 0.052 * k, 0.035 * k, 8)
			var lamp := Vector3(side * 0.92, 1.29, -1.99) * k
			_p(PAINT_DARK, MeshKit.STEEL)
			_tube_z(lamp + Vector3.BACK * 0.025 * k, 0.068 * k, 0.16 * k, 8)
			_p(Color("76745f"), MeshKit.GLASS)
			_tube_z(lamp + Vector3.FORWARD * 0.06 * k, 0.048 * k, 0.01 * k, 8)
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(Vector3(0.0, deck + 0.026 * k, _turret_pos.z))
	g.tube(0.77 * k, 0.77 * k, 0.056 * k, 16)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(0, deck + 0.009 * k, 1.47 * k))
	g.box(Vector3(1.12, 0.036, 0.71) * k)
	if _detail_quality >= 1:
		_p(PAINT, MeshKit.STEEL)
		for i in 8:
			g.at(Vector3(0, deck + 0.029 * k, (1.17 + float(i) * 0.084) * k))
			g.box(Vector3(1.08, 0.012, 0.035) * k)


## Carrocería M26 a partir del Pershing de Bovington y la fotografía de 1945.
## Malla decorativa: no sustituye el volumen de colisión ni los puntos de giro.
func _pershing_hull() -> void:
	var g := _g
	g.at(Vector3.ZERO)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(-2.39, 0.39) * k, Vector2(-2.58, 0.72) * k,
		Vector2(-2.25, 0.91) * k, Vector2(2.42, 0.91) * k,
		Vector2(2.51, 0.65) * k, Vector2(2.26, 0.39) * k,
	]), 1.90 * k)
	_p(PAINT, MeshKit.CAST)
	g.at(Vector3.ZERO)
	g.hexa([
		Vector3(-0.88, 0.71, -2.57) * k, Vector3(0.88, 0.71, -2.57) * k,
		Vector3(1.07, 0.92, 2.49) * k, Vector3(-1.07, 0.92, 2.49) * k,
		Vector3(-1.04, 1.24, -1.49) * k, Vector3(1.04, 1.24, -1.49) * k,
		Vector3(1.08, 1.22, 2.27) * k, Vector3(-1.08, 1.22, 2.27) * k,
	])
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(Vector3(0, 1.245 * k, _turret_pos.z))
	g.tube(0.84 * k, 0.84 * k, 0.043 * k, 16)

	for side in [-1.0, 1.0]:
		_running_gear(side)
		# Aletas que cubren la parte superior de las orugas, con extremos caídos.
		var edge := PackedVector2Array([
			Vector2(-2.62, 0.90), Vector2(-2.52, 1.03), Vector2(-2.34, 1.13),
			Vector2(-1.93, 1.16), Vector2(1.86, 1.16), Vector2(2.23, 1.11),
			Vector2(2.54, 0.96),
		])
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3.ZERO)
		for i in edge.size() - 1:
			var a := edge[i]
			var b := edge[i + 1]
			var lip_a := 0.12 if i == 0 else 0.27
			var lip_b := 0.12 if i == edge.size() - 2 else 0.27
			var wi := 0.86 if i < 3 else 0.92
			var wo := 1.52
			g.hexa([
				Vector3(side * wi, a.y - (0.25 if i < 3 else 0.045), a.x) * k, Vector3(side * wo, a.y - lip_a, a.x) * k,
				Vector3(side * wo, b.y - lip_b, b.x) * k, Vector3(side * wi, b.y - (0.25 if i < 2 else 0.045), b.x) * k,
				Vector3(side * wi, a.y + 0.055, a.x) * k, Vector3(side * wo, a.y, a.x) * k,
				Vector3(side * wo, b.y, b.x) * k, Vector3(side * wi, b.y + 0.055, b.x) * k,
			])
		for panel in 3:
			var z := 0.22 + float(panel) * 0.68
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(Vector3(side * 1.20, 1.25, z) * k)
			g.box(Vector3(0.36, 0.15, 0.64) * k)
			_p(PAINT, MeshKit.ARMOR)
			g.at(Vector3(side * 1.20, 1.33, z) * k)
			g.box(Vector3(0.38, 0.034, 0.66) * k)
		if _detail_quality >= 1:
			for z in [-1.84, -1.63, -1.25, -0.62, 0.04, 0.71, 1.35, 1.79, 2.02]:
				_p(PAINT_DARK, MeshKit.CAST)
				_tube_x(Vector3(side * 1.522, 1.105 if z < 1.86 else 1.055, z) * k, 0.015 * k, 0.016 * k, 6)
			var nose_lug := Vector3(side * 0.50, 0.87, -2.34) * k
			_p(PAINT, MeshKit.CAST)
			g.at(nose_lug, Vector3(-0.45, 0, 0))
			g.box(Vector3(0.13, 0.15, 0.11) * k)
			_tube_x(nose_lug + Vector3(0, 0.065, -0.035) * k, 0.033 * k, 0.15 * k, 8)
			var lamp := Vector3(side * 0.81, 1.15, -1.97) * k
			_p(PAINT_DARK, MeshKit.CAST)
			_tube_z(lamp, 0.066 * k, 0.10 * k, 8)
			_p(Color("a7a48d"), MeshKit.GLASS)
			_tube_z(lamp + Vector3.FORWARD * 0.054 * k, 0.049 * k, 0.018 * k, 8)
			_p(PAINT, MeshKit.STEEL)
			for offset in [-0.08, 0.08]:
				g.at(lamp + Vector3(offset, 0.026, 0.014) * k)
				g.tube(0.014 * k, 0.014 * k, 0.15 * k, 6)
			_tube_x(lamp + Vector3(0, 0.10, 0.014) * k, 0.015 * k, 0.17 * k, 6)
	for x in [-0.46, 0.46]:
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(x, 1.27, -1.30) * k)
		g.box(Vector3(0.59, 0.055, 0.60) * k)
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(x, 1.30, -1.28) * k)
		g.box(Vector3(0.54, 0.038, 0.53) * k)
	if _gallery_material:
		_p(Color("e1e0cf"), MeshKit.DECAL)
		var slope := atan2(1.24 - 0.71, 2.57 - 1.49)
		g.at(Vector3(0, 1.007, -1.988) * k, Vector3(-PI * 0.5 - slope, 0, 0))
		g.star(0.23 * k)


## Cromwell IV Agamemnon, perfil de Normandía. Solo geometría exterior del juego.
func _cromwell_agamemnon_hull() -> void:
	var g := _g
	g.at(Vector3.ZERO)
	_p(PAINT, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(-2.87, 0.63) * k, Vector2(-2.56, 1.06) * k, Vector2(-1.88, 1.10) * k,
		Vector2(-1.60, 1.35) * k, Vector2(2.69, 1.35) * k, Vector2(2.86, 0.91) * k,
		Vector2(2.60, 0.59) * k, Vector2(-2.59, 0.59) * k,
	]), 2.26 * k)
	for side in [-1.0, 1.0]:
		var x: float = side * 1.18 * k
		g.at(Vector3.ZERO)
		_p(Color(0.31, 0.24, 0.20), MeshKit.TRACK)
		g.belt(PackedVector2Array([
			Vector2(-2.60, 0.38) * k, Vector2(-2.20, 0.20) * k,
			Vector2(-1.90, 0.056) * k, Vector2(1.78, 0.056) * k, Vector2(2.29, 0.26) * k,
			Vector2(2.65, 0.44) * k, Vector2(2.76, 0.72) * k, Vector2(2.52, 0.93) * k,
			Vector2(2.12, 0.92) * k, Vector2(1.82, 0.84) * k, Vector2(-1.88, 0.84) * k,
			Vector2(-2.34, 0.96) * k, Vector2(-2.66, 0.87) * k, Vector2(-2.76, 0.67) * k,
		]), 0.43 * k, x, 0.061 * k)
		_sprocket(Vector3(x, 0.63 * k, 2.49 * k), 0.268 * k, side, true)
		_sprocket(Vector3(x, 0.63 * k, -2.50 * k), 0.253 * k, side, false)
		for z in [-1.84, -1.02, -0.105, 0.77, 1.63]:
			_wheel(Vector3(x + side * 0.030 * k, 0.428 * k, z * k), 0.369 * k, 0.245 * k, side, true)
			if _display_detail:
				# Suciedad seca en el aro del buje, con el centro de acero aún legible.
				_p(Color(0.23, 0.17, 0.12), MeshKit.CAST)
				g.at(Vector3(x + side * 0.162 * k, 0.428 * k, z * k), Vector3(0, 0, -side * PI / 2.0))
				g.lathe(PackedVector2Array([
					Vector2(0.234, 0.0) * k, Vector2(0.226, 0.022) * k,
					Vector2(0.179, 0.032) * k, Vector2(0.173, 0.019) * k,
				]), 16, 1.0, 1.0, true)
		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(-2.92, 0.81) * k, Vector2(-2.70, 1.04) * k,
			Vector2(-2.41, 1.13) * k, Vector2(2.48, 1.13) * k, Vector2(2.89, 0.88) * k,
			Vector2(2.95, 0.73) * k, Vector2(2.70, 0.73) * k, Vector2(2.33, 0.95) * k,
			Vector2(-2.49, 0.95) * k, Vector2(-2.75, 0.76) * k,
		]), 0.47 * k, x)
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(side * 1.055, 1.245, 0.34) * k)
		g.box(Vector3(0.18, 0.19, 3.64) * k)
		if _detail_quality >= 1:
			_p(PAINT_DARK, MeshKit.STEEL)
			for z in [-1.11, 0.01, 1.36, 1.89]:
				g.at(Vector3(side * 1.158, 1.235, z) * k)
				g.box(Vector3(0.034, 0.043, 0.050) * k)
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(Vector3(side * 0.64, 1.35, 1.66) * k)
			g.box(Vector3(0.52, 0.071, 1.39) * k)
			_p(DARK_METAL, MeshKit.STEEL)
			for i in 6:
				g.at(Vector3(side * 0.63, 1.389, 1.23 + 0.161 * i) * k)
				g.box(Vector3(0.41, 0.010, 0.029) * k)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(-0.49, 1.132, -1.91) * k)
	g.taper(Vector2(0.78, 0.61) * k, Vector2(0.65, 0.48) * k, 0.14 * k)
	_p(DARK_METAL, MeshKit.GLASS)
	g.at(Vector3(-0.48, 1.210, -2.193) * k)
	g.box(Vector3(0.35, 0.049, 0.024) * k)
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(Vector3(0, 1.395, -0.23) * k)
	g.tube(0.81 * k, 0.78 * k, 0.12 * k, 18)


func _cromwell_agamemnon_turret() -> void:
	var g := _g
	var base := Vector3(0.0, 1.43, -0.34) * k - _turret_pos
	g.at(base)
	_p(PAINT, MeshKit.ARMOR)
	var plan: Array[Vector2] = [
		Vector2(0.415, -0.50), Vector2(0.50, -0.39), Vector2(0.50, 0.40), Vector2(0.425, 0.50),
	]
	g.plate_shell(plan, Vector3(1.96, 0.726, 1.95) * k, Vector2(0.97, 0.96), 0.008 * k)
	# Paneles oscuros y estrías exteriores del ejemplar de la ilustración.
	for side in [-1.0, 1.0]:
		_p(Color(0.145, 0.150, 0.123), MeshKit.MATTE)
		g.at(base + Vector3(side * 0.980, 0.358, 0.00) * k)
		g.box(Vector3(0.029, 0.620, 1.52) * k)
		for i in (27 if _display_detail else (16 if _detail_quality >= 1 else 0)):
			var count: float = 43.0 if _display_detail else 15.0
			var z: float = -0.717 + 1.433 * float(i) / count
			var shade: float = 0.125 + 0.022 * (1.0 + sin(i * 1.73))
			_p(Color(shade, shade * 1.03, shade * 0.88), MeshKit.MATTE)
			g.at(base + Vector3(side * 1.000, 0.355, z) * k)
			g.box(Vector3(0.016, 0.586 - (i % 3) * 0.013, 0.019) * k)
		if _detail_quality >= 1:
			_p(PAINT_DARK, MeshKit.CAST)
			for y in [0.115, 0.585]:
				for z in [-0.66, 0.02, 0.60]:
					_tube_x(base + Vector3(side * 1.016, y, z) * k, 0.036 * k, 0.043 * k, 7)
			_tube_x(base + Vector3(side * 1.017, 0.387, 0.32) * k, 0.106 * k, 0.043 * k, 15)
			_p(PAINT, MeshKit.CAST)
			_tube_x(base + Vector3(side * 1.052, 0.387, 0.32) * k, 0.079 * k, 0.039 * k, 15)
	_cromwell_circled_one(base + Vector3(-1.014, 0.365, -0.28) * k)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(base + Vector3(-0.33, 0.771, 0.19) * k)
	g.box(Vector3(0.58, 0.074, 0.53) * k)
	g.at(base + Vector3(0.36, 0.755, -0.09) * k)
	g.box(Vector3(0.52, 0.059, 0.47) * k)
	_p(PAINT, MeshKit.CAST)
	for side in [-1.0, 1.0]:
		_tube_x(base + Vector3(side * 0.34, 0.815, 0.32) * k, 0.024 * k, 0.26 * k, 8)


## Emblema blanco reproducido con trazos, no con píxeles de la ilustración.
func _cromwell_circled_one(pos: Vector3) -> void:
	var g := _g
	g.at(pos)
	_p(Color(0.83, 0.83, 0.76), MeshKit.DECAL)
	for i in 20:
		var a := TAU * float(i) / 20.0
		var b := TAU * float(i + 1) / 20.0
		var u := Vector3(0, cos(a), sin(a))
		var v := Vector3(0, cos(b), sin(b))
		g.face([u * 0.123 * k, v * 0.123 * k, v * 0.110 * k, u * 0.110 * k], Vector3.LEFT)
	g.face([
		Vector3(0, -0.076, -0.013) * k, Vector3(0, 0.071, -0.013) * k,
		Vector3(0, 0.071, 0.003) * k, Vector3(0, -0.076, 0.003) * k,
	], Vector3.LEFT)
	g.face([
		Vector3(0, 0.041, 0.021) * k, Vector3(0, 0.072, 0.002) * k,
		Vector3(0, 0.068, -0.015) * k, Vector3(0, 0.032, 0.018) * k,
	], Vector3.LEFT)



## El Crusader Mk III se reconoce por el perfil largo y bajo de sus faldones y cinco ruedas grandes.
func _crusader_hull() -> void:
	var g := _g
	g.at(Vector3.ZERO)
	_p(PAINT, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(-3.23, 0.67) * k, Vector2(-3.02, 1.07) * k,
		Vector2(-1.26, 1.50) * k, Vector2(1.99, 1.50) * k,
		Vector2(2.16, 1.33) * k, Vector2(3.05, 1.32) * k,
		Vector2(3.21, 0.82) * k, Vector2(2.92, 0.63) * k,
	]), 1.77 * k)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.99 * k
		_p(TRACK_METAL, MeshKit.TRACK)
		g.at(Vector3.ZERO)
		g.belt(PackedVector2Array([
			Vector2(-3.09, 0.57) * k, Vector2(-2.87, 0.35) * k,
			Vector2(-2.12, 0.085) * k, Vector2(2.03, 0.085) * k,
			Vector2(2.77, 0.33) * k, Vector2(3.04, 0.57) * k,
			Vector2(2.97, 0.86) * k, Vector2(2.59, 0.96) * k,
			Vector2(-2.66, 0.96) * k, Vector2(-3.02, 0.84) * k,
		]), 0.30 * k, x, 0.061 * k)
		_sprocket(Vector3(x, 0.59 * k, 2.69 * k), 0.34 * k, side, true)
		_sprocket(Vector3(x, 0.59 * k, -2.72 * k), 0.31 * k, side, false)
		for i in 5:
			_wheel(Vector3(x + side * 0.035 * k, 0.506 * k, (-1.82 + i * 0.91) * k), 0.431 * k, 0.242 * k, side, true)
		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(-3.20, 0.65) * k, Vector2(-2.96, 1.08) * k,
			Vector2(-1.29, 1.34) * k, Vector2(1.84, 1.34) * k,
			Vector2(2.25, 1.17) * k, Vector2(2.94, 1.16) * k,
			Vector2(3.22, 0.80) * k, Vector2(3.22, 0.65) * k,
		]), 0.11 * k, side * 1.13 * k)
		if _detail_quality >= 1:
			# Nervios en cada panel, no una hilera de cajas sobre las ruedas.
			for span: Vector2 in [Vector2(-2.72, -1.22), Vector2(-1.14, 0.10), Vector2(0.18, 1.61), Vector2(1.69, 2.79)]:
				for y in [0.76, 0.95, 1.08]:
					g.at(Vector3(side * 1.19, y, (span.x + span.y) * 0.5) * k)
					_p(PAINT, MeshKit.CAST)
					g.box(Vector3(0.038, 0.027, span.y - span.x) * k)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(0.46, 1.37, -1.58) * k)
	g.taper(Vector2(0.78, 0.83) * k, Vector2(0.64, 0.49) * k, 0.204 * k)
	g.at(Vector3(0, 1.50, 1.31) * k)
	g.box(Vector3(1.65, 0.076, 1.21) * k)
	_p(DARK_METAL, MeshKit.STEEL)
	for i in (6 if _detail_quality >= 1 else 0):
		g.at(Vector3(0.24, 1.543, 0.90 + 0.139 * i) * k)
		g.box(Vector3(0.86, 0.010, 0.028) * k)
	# Collar de la torreta sobre la cubierta, sin alterar el pivote del juego.
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(Vector3(0.0, 1.56, -0.26) * k)
	g.tube(0.89 * k, 0.87 * k, 0.15 * k, 16)


## El Puma tiene aletas corridas, cóncavas alrededor de las cuatro ruedas, y proa en cuña.
func _puma_hull() -> void:
	var g := _g
	var previous: Array[Vector3] = []
	g.at(Vector3.ZERO)
	for station: Vector4 in [
		Vector4(-3.80, 0.74, 1.45, 1.50), Vector4(-2.83, 1.05, 1.81, 1.87),
		Vector4(-2.38, 1.10, 1.89, 2.38), Vector4(-1.31, 1.17, 1.92, 2.43),
		Vector4(1.05, 1.14, 1.82, 2.39), Vector4(1.54, 1.13, 1.79, 2.11),
		Vector4(3.44, 1.07, 1.69, 2.02), Vector4(3.82, 0.95, 1.40, 1.67),
	]:
		var w := station.y
		var z := station.x
		var low_z := clampf(z, -3.35, 3.64)
		var ring: Array[Vector3] = [
			Vector3(-w * 0.68, 0.69, low_z) * k, Vector3(w * 0.68, 0.69, low_z) * k,
			Vector3(w, station.z, z) * k, Vector3(w * 0.72, station.w, z) * k,
			Vector3(-w * 0.72, station.w, z) * k, Vector3(-w, station.z, z) * k,
		]
		if previous.is_empty():
			_p(PAINT, MeshKit.ARMOR)
			g.face(ring, Vector3.FORWARD)
		else:
			var hints: Array[Vector3] = [Vector3.DOWN, Vector3.RIGHT, Vector3.RIGHT + Vector3.UP, Vector3.UP, Vector3.LEFT + Vector3.UP, Vector3.LEFT]
			for i in ring.size():
				var j := (i + 1) % ring.size()
				_p(PAINT_DARK if i in [0, 1, 5] else PAINT, MeshKit.ARMOR)
				g.face([previous[i], previous[j], ring[j], ring[i]], hints[i])
		previous = ring
	_p(PAINT, MeshKit.ARMOR)
	g.face(previous, Vector3.BACK)
	for side in [-1.0, 1.0]:
		for z in [-2.71, -0.88, 1.01, 2.76]:
			_recon_wheel(side, z, 0.73)
		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(-3.56, 1.47) * k, Vector2(-2.95, 1.67) * k,
			Vector2(-1.16, 2.02) * k, Vector2(1.27, 1.79) * k,
			Vector2(3.48, 1.64) * k, Vector2(3.82, 1.39) * k,
			Vector2(3.31, 1.46) * k, Vector2(2.55, 1.56) * k,
			Vector2(2.25, 1.55) * k, Vector2(2.01, 1.18) * k,
			Vector2(1.60, 1.18) * k, Vector2(1.31, 1.53) * k,
			Vector2(-1.26, 1.54) * k, Vector2(-1.53, 1.24) * k,
			Vector2(-1.90, 1.24) * k, Vector2(-2.34, 1.60) * k,
			Vector2(-3.04, 1.58) * k, Vector2(-3.38, 1.39) * k,
		]), 0.39 * k, side * 1.10 * k)
		if _detail_quality >= 1:
			for z in [-0.88, 0.02, 0.75]:
				_p(PAINT, MeshKit.ARMOR)
				g.at(Vector3(side * 1.304, 1.71, z) * k)
				g.box(Vector3(0.035, 0.24, 0.70) * k)
				_p(DARK_METAL, MeshKit.STEEL)
				g.at(Vector3(side * 1.327, 1.75, z) * k)
				g.box(Vector3(0.029, 0.050, 0.038) * k)
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(side * 0.47, 2.126, -2.62) * k, Vector3(-0.85, 0, 0))
		g.box(Vector3(0.38, 0.055, 0.26) * k)
		_p(DARK_METAL, MeshKit.GLASS)
		g.at(Vector3(side * 0.47, 2.146, -2.645) * k, Vector3(-0.85, 0, 0))
		g.box(Vector3(0.28, 0.029, 0.048) * k)
	_p(PAINT_DARK, MeshKit.CAST)
	_tube_x(Vector3(0, 1.40, -3.83) * k, 0.062 * k, 2.20 * k, 10)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(0, 2.12, 2.46) * k)
	g.box(Vector3(1.66, 0.105, 1.18) * k)


## Dos torretas cerradas, con contornos distintos en la vista lateral.
func _revised_recon_turret(crusader: bool) -> void:
	var g := _g
	var base := Vector3(0.0, 1.59, -0.13) * k - _turret_pos if crusader else Vector3(0.0, 2.37, 0.07) * k - _turret_pos
	g.at(base)
	_p(PAINT, MeshKit.ARMOR)
	if crusader:
		var plan: Array[Vector2] = [Vector2(0.35,-0.50), Vector2(0.50,-0.39), Vector2(0.50,0.27), Vector2(0.37,0.50)]
		g.plate_shell(plan, Vector3(1.91, 0.80, 2.32) * k, Vector2(0.78, 0.88), -0.04 * k)
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(base + Vector3(0, 0.49, 1.05) * k, Vector3(0.36, 0, 0))
		g.box(Vector3(1.12, 0.36, 0.41) * k)
	else:
		var plan: Array[Vector2] = [Vector2(0.29,-0.50), Vector2(0.45,-0.34), Vector2(0.50,-0.01), Vector2(0.48,0.36), Vector2(0.32,0.50)]
		g.plate_shell(plan, Vector3(1.87, 0.73, 2.29) * k, Vector2(0.73, 0.77), 0.02 * k)
	var roof: float = 0.80 if crusader else 0.73
	for side in [-1.0, 1.0]:
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(base + Vector3(side * 0.32, roof + 0.037, 0.07) * k)
		g.box(Vector3(0.44, 0.073, 0.46) * k)
		if _detail_quality >= 1:
			_p(PAINT, MeshKit.STEEL)
			_tube_x(base + Vector3(side * 0.32, roof + 0.089, 0.27) * k, 0.027 * k, 0.30 * k, 7)


## M8: casco, ruedas y cofre dibujados desde su perfil de costado.
## Este perfil solo cambia la malla; el volumen de colisión sigue en TankStats.
func _greyhound_hull() -> void:
	var g := _g
	# Estaciones de proa a popa: z, semiancho, cintura y techo.
	var stations: Array[Vector4] = [
		Vector4(-3.16, 0.81, 1.18, 1.23),
		Vector4(-2.58, 1.17, 1.55, 1.61),
		Vector4(-2.08, 1.25, 1.61, 1.83),
		Vector4(-1.37, 1.26, 1.61, 1.91),
		Vector4(1.34, 1.26, 1.61, 1.91),
		Vector4(2.93, 1.23, 1.59, 1.84),
		Vector4(3.12, 1.12, 1.55, 1.78),
	]
	var previous: Array[Vector3] = []
	g.at(Vector3.ZERO)
	for station in stations:
		var z := station.x
		var w := station.y
		var shoulder := station.z
		var top := station.w
		var low_z := lerpf(z, clampf(z, -2.67, 2.98), 0.93)
		var lower_x := w * 0.63
		var ring: Array[Vector3] = [
			Vector3(-lower_x, 0.68, low_z), Vector3(lower_x, 0.68, low_z),
			Vector3(w, shoulder, z), Vector3(w * 0.82, top, z),
			Vector3(-w * 0.82, top, z), Vector3(-w, shoulder, z),
		]
		for i in ring.size():
			ring[i] *= k
		if previous.is_empty():
			_p(PAINT, MeshKit.ARMOR)
			g.face(ring, Vector3.FORWARD)
		else:
			var hints: Array[Vector3] = [Vector3.DOWN, Vector3.RIGHT, Vector3.RIGHT + Vector3.UP, Vector3.UP, Vector3.LEFT + Vector3.UP, Vector3.LEFT]
			for i in ring.size():
				var j := (i + 1) % ring.size()
				_p(PAINT_DARK if i in [0, 1, 5] else PAINT, MeshKit.ARMOR)
				g.face([previous[i], previous[j], ring[j], ring[i]], hints[i])
		previous = ring
	_p(PAINT, MeshKit.ARMOR)
	g.face(previous, Vector3.BACK)

	var axles: Array[float] = [-2.04, 0.69, 2.31]
	for side in [-1.0, 1.0]:
		for z in axles:
			_recon_wheel(side, z)
		# Abertura amplia sobre el tándem: no son tres guardabarros independientes.
		g.at(Vector3.ZERO)
		_p(PAINT, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(-3.16, 1.17) * k, Vector2(-2.53, 1.62) * k,
			Vector2(2.99, 1.62) * k, Vector2(3.14, 1.04) * k,
			Vector2(2.99, 0.83) * k, Vector2(2.90, 1.52) * k,
			Vector2(-2.52, 1.52) * k, Vector2(-3.11, 1.08) * k,
		]), 0.40 * k, side * 1.055 * k)
		g.prism(PackedVector2Array([
			Vector2(-1.49, 1.59) * k, Vector2(0.13, 1.59) * k,
			Vector2(-0.31, 0.77) * k, Vector2(-1.23, 0.77) * k,
		]), 0.36 * k, side * 1.075 * k)
		# Cofre: tapa y nervios horizontales entre el primer eje y el tándem.
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(side * 1.245, 1.54, -0.69) * k)
		g.box(Vector3(0.046, 0.055, 1.47) * k)
		if _detail_quality >= 1:
			for band: Vector2 in [Vector2(1.38, 1.37), Vector2(1.22, 1.18), Vector2(1.06, 1.00), Vector2(0.91, 0.84)]:
				g.at(Vector3(side * 1.255, band.x, -0.72) * k)
				g.box(Vector3(0.035, 0.032, band.y) * k)
			for z in [0.73, 1.88, 2.65]:
				g.at(Vector3(side * 1.17, 1.71, z) * k)
				g.box(Vector3(0.052, 0.075, 0.044) * k)
		# Faros a media altura de la proa, con protector de arco.
		_p(PAINT_DARK, MeshKit.STEEL)
		var lamp := Vector3(side * 0.87, 1.51, -2.67) * k
		_tube_z(lamp, 0.055 * k, 0.12 * k, 10)
		_p(Color(0.60, 0.55, 0.36), MeshKit.GLASS)
		_tube_z(lamp + Vector3.FORWARD * 0.064 * k, 0.046 * k, 0.009 * k, 10)
		_p(PAINT_DARK, MeshKit.STEEL)
		g.at(lamp + Vector3.DOWN * 0.085 * k)
		g.box(Vector3(0.06, 0.16, 0.07) * k)
		if _display_detail or _detail_quality >= 1:
			_greyhound_loop(Vector3(side * 0.99, 1.53, -2.69) * k, 0.102 * k)
			_greyhound_loop(Vector3(side * 0.92, 1.82, 2.90) * k, 0.084 * k)
			_greyhound_loop(Vector3(side * 0.74, 0.93, 3.17) * k, 0.089 * k)
	# Visores bajos en proa y una tapa plana de motor en popa.
	for side in [-1.0, 1.0]:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(side * 0.38, 1.86, -1.64) * k)
		g.taper(Vector2(0.70, 0.94) * k, Vector2(0.56, 0.52) * k, 0.285 * k, Vector3(0, 0, 0.06) * k)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(side * 0.38, 2.00, -1.995) * k, Vector3(0.62, 0.0, 0.0))
		g.box(Vector3(0.25, 0.036, 0.021) * k)
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(0, 1.85, 2.16) * k)
	g.taper(Vector2(1.61, 1.13) * k, Vector2(1.45, 0.93) * k, 0.13 * k)
	for i in (5 if _detail_quality >= 1 else 0):
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(0, 1.981, 1.84 + i * 0.14) * k)
		g.box(Vector3(1.27, 0.014, 0.033) * k)
	# La antena nace en el casco detrás de la torreta, no gira con ella.
	var aerial := Vector3(-0.80, 1.90, 1.32) * k
	_p(PAINT_DARK, MeshKit.STEEL)
	g.at(aerial + Vector3.UP * 0.07 * k)
	g.tube(0.070 * k, 0.054 * k, 0.14 * k, 10)
	g.at(aerial + Vector3.UP * 0.28 * k)
	g.tube(0.035 * k, 0.025 * k, 0.31 * k, 8)
	g.at(aerial + Vector3.UP * 1.04 * k)
	g.tube(0.013 * k, 0.007 * k, 1.41 * k, 6)


func _greyhound_loop(base: Vector3, radius: float) -> void:
	var last := base + Vector3(0, 0, -radius)
	for i in range(1, 7):
		var a := PI * float(i) / 6.0
		var tip := base + Vector3(0, sin(a), -cos(a)) * radius
		var edge := tip - last
		_g.at((tip + last) * 0.5, Vector3(atan2(edge.z, edge.y), 0, 0))
		_g.tube(0.017 * k, 0.017 * k, edge.length() + 0.012 * k, 6)
		last = tip


func _recon_wheel(side: float, z: float, tire_radius: float = 0.675) -> void:
	var g := _g
	var wheel_k: float = k if tire_radius == 0.675 else k * tire_radius / 0.675
	var center := Vector3(side * 1.03, tire_radius, z) * k
	var count := 22 if _display_detail else (16 if _detail_quality >= 2 else (14 if _detail_quality == 1 else 12))
	var orient := Vector3(0, 0, -side * PI / 2.0)
	g.at(center, orient)
	if not _display_detail:
		_p(RUBBER, MeshKit.RUBBER)
		g.lathe(PackedVector2Array([
			Vector2(0.0, -0.19) * wheel_k, Vector2(0.60, -0.19) * wheel_k,
			Vector2(0.665, -0.10) * wheel_k, Vector2(0.665, 0.10) * wheel_k,
			Vector2(0.60, 0.18) * wheel_k, Vector2(0.42, 0.20) * wheel_k,
		]), count, 1.0, 1.0, true)
		_p(PAINT_DARK, MeshKit.CAST)
		g.lathe(PackedVector2Array([
			Vector2(0.42, 0.20) * wheel_k, Vector2(0.33, 0.18) * wheel_k,
			Vector2(0.23, 0.18) * wheel_k, Vector2(0.16, 0.27) * wheel_k,
			Vector2(0.0, 0.28) * wheel_k,
		]), count, 1.0, 1.0, true)
		return
	_p(RUBBER, MeshKit.RUBBER)
	g.lathe(PackedVector2Array([
		Vector2(0.00, -0.20) * wheel_k, Vector2(0.53, -0.20) * wheel_k,
		Vector2(0.64, -0.15) * wheel_k, Vector2(0.665, -0.095) * wheel_k,
		Vector2(0.665, 0.095) * wheel_k, Vector2(0.63, 0.166) * wheel_k,
		Vector2(0.52, 0.208) * wheel_k, Vector2(0.42, 0.208) * wheel_k,
	]), count, 1.0, 1.0, true)
	_p(PAINT_DARK, MeshKit.CAST)
	g.lathe(PackedVector2Array([
		Vector2(0.42, 0.208) * wheel_k, Vector2(0.415, 0.229) * wheel_k,
		Vector2(0.357, 0.213) * wheel_k, Vector2(0.299, 0.181) * wheel_k,
		Vector2(0.23, 0.181) * wheel_k, Vector2(0.198, 0.251) * wheel_k,
		Vector2(0.147, 0.283) * wheel_k, Vector2(0.075, 0.289) * wheel_k, Vector2(0, 0.283) * wheel_k,
	]), count, 1.0, 1.0, true)
	for i in 8:
		var a := TAU * float(i) / 8.0
		_p(PAINT_DARK, MeshKit.STEEL)
		_tube_x(center + Vector3(side * 0.20, sin(a) * 0.262, cos(a) * 0.262) * wheel_k, 0.023 * wheel_k, 0.043 * wheel_k, 6)
	_p(Color(0.098, 0.091, 0.077), MeshKit.RUBBER)
	for i in 34:
		var a := TAU * float(i) / 34.0
		for shoulder in [-1, 1]:
			var phi: float = a + shoulder * 0.034
			g.at(center + Vector3(shoulder * 0.117, cos(phi) * 0.648, sin(phi) * 0.648) * wheel_k, Vector3(phi, shoulder * 0.27, 0))
			g.box(Vector3(0.164, 0.044, 0.077) * wheel_k)


## El Ferdinand de Kursk: casamata trasera, cubierta delantera baja y seis ruedas en tres pares.
func _ferdinand_hull() -> void:
	var g := _g
	g.at(Vector3.ZERO)
	_p(PAINT, MeshKit.ARMOR)
	g.prism(PackedVector2Array([
		Vector2(-2.66, 0.62) * k, Vector2(2.61, 0.62) * k,
		Vector2(2.77, 0.93) * k, Vector2(2.67, 1.49) * k,
		Vector2(-1.85, 1.49) * k, Vector2(-2.09, 1.24) * k,
		Vector2(-2.77, 1.03) * k,
	]), 2.45 * k)
	_p(PAINT, MeshKit.ARMOR)
	g.at(Vector3(0, 0.94, -2.40) * k)
	g.taper(Vector2(2.30, 0.72) * k, Vector2(2.52, 0.54) * k, 0.25 * k, Vector3(0, 0, 0.09) * k, Vector2(0, 0.09) * k)
	var stations: Array[Vector2] = [
		Vector2(0.43, -0.5), Vector2(0.50, -0.43), Vector2(0.50, 0.43), Vector2(0.43, 0.5),
	]
	var body_center := Vector3(0, 1.42, 1.18) * k
	_p(PAINT, MeshKit.ARMOR)
	g.at(body_center)
	g.plate_shell(stations, Vector3(3.00, 1.12, 3.04) * k, Vector2(0.82, 0.85), -0.04 * k)
	for side in [-1.0, 1.0]:
		var x := 1.32 * k * float(side)
		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.STEEL)
		g.prism(PackedVector2Array([
			Vector2(-2.39, 0.53) * k, Vector2(-1.65, 0.29) * k,
			Vector2(1.65, 0.29) * k, Vector2(2.40, 0.51) * k,
			Vector2(2.18, 0.92) * k, Vector2(-2.18, 0.92) * k,
		]), 0.19 * k, side * 1.08 * k)
		_p(TRACK_METAL, MeshKit.TRACK)
		g.belt(PackedVector2Array([
			Vector2(-2.38, 0.23) * k, Vector2(-1.78, 0.05) * k,
			Vector2(1.81, 0.05) * k, Vector2(2.44, 0.25) * k,
			Vector2(2.72, 0.59) * k, Vector2(2.57, 0.91) * k,
			Vector2(2.26, 1.03) * k, Vector2(1.71, 0.72) * k,
			Vector2(-1.67, 0.72) * k, Vector2(-2.24, 1.02) * k,
			Vector2(-2.58, 0.91) * k, Vector2(-2.73, 0.61) * k,
		]), 0.59 * k, x, 0.061 * k)
		_sprocket(Vector3(x, 0.62 * k, 2.34 * k), 0.365 * k, side, true)
		_sprocket(Vector3(x, 0.62 * k, -2.35 * k), 0.365 * k, side, false)
		for z in [-1.54, -0.99, -0.28, 0.29, 1.01, 1.57]:
			_wheel(Vector3(x + side * 0.054 * k, 0.32 * k, z * k), 0.255 * k, 0.34 * k, side, false)
		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(-2.62, 1.02) * k, Vector2(-2.28, 1.125) * k, Vector2(-1.77, 0.92) * k,
			Vector2(1.79, 0.92) * k, Vector2(2.33, 1.11) * k, Vector2(2.67, 1.04) * k,
			Vector2(2.68, 0.96) * k, Vector2(2.34, 1.035) * k, Vector2(1.78, 0.84) * k,
			Vector2(-1.79, 0.84) * k, Vector2(-2.26, 1.04) * k, Vector2(-2.60, 0.94) * k,
		]), 0.55 * k, x)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(side * 0.52, 1.51, -0.96) * k)
		g.box(Vector3(0.80, 0.053, 0.83) * k)
		if _detail_quality >= 1:
			_p(DARK_METAL, MeshKit.STEEL)
			for i in 6:
				g.at(Vector3(side * 0.52, 1.541, -1.26 + 0.121 * i) * k)
				g.box(Vector3(0.64, 0.013, 0.028) * k)
			_p(PAINT_DARK, MeshKit.CAST)
			g.at(Vector3(side * 0.61, 1.56, -1.62) * k)
			g.box(Vector3(0.48, 0.075, 0.31) * k)
	# Escotillas planas: en el Ferdinand de 1943 no hay cúpula del Elefant posterior.
	_p(PAINT_DARK, MeshKit.ARMOR)
	for side in [-1.0, 1.0]:
		g.at(Vector3(side * 0.53, 2.56, 1.49) * k)
		g.box(Vector3(0.45, 0.041, 0.48) * k)
	var tilt: float = 0.225
	var rear_normal := Vector3(0, sin(tilt), cos(tilt))
	var rear_hatch := Vector3(0.0, 1.98, 2.59) * k
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(rear_hatch, Vector3(PI * 0.5 - tilt, 0, 0))
	g.tube(0.33 * k, 0.323 * k, 0.077 * k, 18)
	_p(PAINT, MeshKit.CAST)
	g.at(rear_hatch + rear_normal * 0.054 * k, Vector3(PI * 0.5 - tilt, 0, 0))
	g.tube(0.272 * k, 0.261 * k, 0.039 * k, 18)
	_p(DARK_METAL, MeshKit.STEEL)
	_tube_x(rear_hatch + rear_normal * 0.082 * k, 0.017 * k, 0.16 * k, 7)



## Churchill Mk VII: barcaza estrecha, orugas envolventes y tapas de acceso laterales.
func _churchill_hull() -> void:
	var g: MeshKit = _g
	var end: float = hull_size.z * 0.5
	var track_x: float = 1.34 * k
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
			if _detail_quality >= 1:
				_p(PAINT_DARK, MeshKit.CAST)
				g.at(Vector3(x + side * 0.185 * k, 0.536 * k, z + 0.10 * k), Vector3(-0.49, 0, 0))
				g.box(Vector3(0.095, 0.24, 0.096) * k)

		g.at(Vector3.ZERO)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.prism(PackedVector2Array([
			Vector2(nose + 0.38 * k, 0.70 * k), Vector2(tail - 0.36 * k, 0.70 * k),
			Vector2(tail - 0.45 * k, 1.38 * k), Vector2(nose + 0.50 * k, 1.38 * k),
		]), 0.07 * k, side * 1.54 * k)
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
		# La escotilla de escape circular distingue al Mk VII.
		var escape := Vector3(side * 1.585, 1.00, -0.74) * k
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_x(escape, 0.280 * k, 0.043 * k, 20)
		_p(PAINT, MeshKit.CAST)
		_tube_x(escape + Vector3.RIGHT * side * 0.031 * k, 0.248 * k, 0.037 * k, 20)
		_p(PAINT_DARK, MeshKit.STEEL)
		for y in [-0.105, 0.105]:
			g.at(escape + Vector3(side * 0.052, y, -0.115) * k)
			g.box(Vector3(0.046, 0.063, 0.245) * k)
		g.at(Vector3(side * 1.57, 1.30, 1.45) * k)
		_p(PAINT, MeshKit.ARMOR)
		g.box(Vector3(0.16, 0.25, 1.48) * k)
		g.at(Vector3(side * 1.57, 1.437, 1.45) * k)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.box(Vector3(0.19, 0.039, 1.51) * k)

	_p(PAINT, MeshKit.ARMOR)
	g.at(Vector3(0.0, 1.086, -end + 0.83 * k))
	g.taper(Vector2(1.72, 0.69) * k, Vector2(1.52, 0.52) * k, 0.31 * k, Vector3.ZERO, Vector2(0, 0.11) * k)
	if _detail_quality >= 1:
		_p(PAINT_DARK, MeshKit.STEEL)
		for i in 6:
			g.at(Vector3(0, 1.503, (1.39 + 0.148 * i) * k))
			g.box(Vector3(1.46, 0.025, 0.039) * k)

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
	var sprocket := Vector2(-half_len + rf + th, track_h - rf - th)
	var idler := Vector2(half_len - ri - th, track_h - ri - th - 0.02 * k)
	# El Churchill lleva la rueda motriz detrás y la tensora delante.
	if stats.id == "churchill":
		sprocket = Vector2(half_len - ri - th, track_h - ri - th - 0.02 * k)
		idler = Vector2(-half_len + rf + th, track_h - rf - th)

	var count: int = stats.road_wheels
	var rw: float = stats.road_wheel_radius * k
	if stats.id == "m26_pershing":
		rw = 0.35 * k
	elif stats.id == "m10_wolverine":
		rw = 0.30 * k
	elif stats.id == "panzer3":
		rw = minf(0.35 * k, maxf(rw, hull_size.z * 0.058))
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
	if stats.id == "m26_pershing":
		z_first += 0.11 * k
		z_last -= 0.035 * k
	var us_bogies := stats.id in ["m4_sherman", "m10_wolverine"]
	var path := PackedVector2Array()
	path.append(Vector2(z_first - rw * 0.3, 0.0))
	path.append(Vector2(z_last + rw * 0.3, 0.0))
	for i in 8:
		var a: float = deg_to_rad(-50.0 + 20.0 * i)
		path.append(idler + Vector2(cos(a), sin(a)) * (ri + th))
	for i in 8:
		var a: float = deg_to_rad(90.0 + 20.0 * i)
		path.append(sprocket + Vector2(cos(a), sin(a)) * (rf + th))
	_p(TRACK_METAL, MeshKit.TRACK)
	g.at(Vector3.ZERO)
	g.belt(path, track_w, track_x, th)

	# Ruedas de rodaje.
	var wheel_x: float = track_x + side * (track_w * 0.5 - 0.11 * k)
	for i in count:
		var z: float = lerpf(z_first, z_last, float(i) / float(count - 1))
		if us_bogies:
			var pair_fraction: float = (floorf(float(i) * 0.5) * 2.0 + 0.5) / float(count - 1)
			z = lerpf(z_first, z_last, pair_fraction) + (-1.0 if i % 2 == 0 else 1.0) * rw * 1.08
		var x: float = wheel_x
		if interleaved and i % 2 == 1:
			x -= side * 0.13 * k
		for layer in wheel_layers:
			var layer_x: float = x + side * (float(layer) - float(wheel_layers - 1) * 0.5) * 0.16 * k
			var layer_z: float = z + (0.045 * k if layer % 2 == 1 else 0.0)
			_wheel(Vector3(layer_x, rw + th, layer_z), rw, 0.16 * k, side, not (stats.nation == "SU" and stats.body_scale >= 1.2))
	# M4 y M10: tres conjuntos VVSS, cada uno vincula dos ruedas con su rodillo elevado.
	if us_bogies:
		for i in count / 2:
			var z: float = lerpf(z_first, z_last, (i * 2 + 0.5) / float(count - 1))
			_us_vvss_unit(side, wheel_x, z, rw, th, track_h)
	else:
		# Rodillos de retorno independientes en los otros trenes de rodaje.
		for i in rollers:
			var z: float = lerpf(z_first, z_last, (i + 0.5) / float(rollers))
			var return_radius := (0.123 if stats.id == "m26_pershing" else 0.10) * k
			_wheel(Vector3(wheel_x, track_h - th - return_radius, z), return_radius, 0.12 * k, side, true)
	# Las posiciones y radios de los extremos de la banda no cambian.
	# Solo se corrige qué rueda se dibuja en cada extremo de la malla.
	var front_wheel := Vector3(wheel_x, sprocket.y, sprocket.x)
	var rear_wheel := Vector3(wheel_x, idler.y, idler.x)
	if stats.id in ["t34_76", "t34_85", "su85"]:
		_sprocket(front_wheel, rf, side, false)
		_t34_rear_disc(rear_wheel, ri, side)
	elif stats.id in ["is2", "kv1", "m26_pershing"]:
		_sprocket(front_wheel, rf, side, false)
		_sprocket(rear_wheel, ri, side, true)
	else:
		_sprocket(front_wheel, rf, side, true)
		_sprocket(rear_wheel, ri, side, false)

	if stats.id in ["m26_pershing", "m10_wolverine", "panzer3"]:
		return # Perfil de aletas propio, dibujado en la carrocería.

	# Guardabarros delantero y trasero.
	_p(PAINT_DARK, MeshKit.ARMOR)
	var fender_x: float = side * (_hw + 0.24 * k)
	g.at(Vector3(fender_x, _mid - 0.02 * k, -half_len + 0.6 * k))
	g.box(Vector3(0.66 * k, 0.03 * k, 1.3 * k))
	g.at(Vector3(fender_x, _mid - 0.13 * k, -half_len - 0.1 * k), Vector3(deg_to_rad(-50.0), 0.0, 0.0))
	g.box(Vector3(0.66 * k, 0.03 * k, 0.32 * k))
	g.at(Vector3(fender_x, _mid - 0.11 * k, half_len + 0.02 * k), Vector3(deg_to_rad(40.0), 0.0, 0.0))
	g.box(Vector3(0.66 * k, 0.03 * k, 0.3 * k))

	# Guardabarros de los carros pesados y faldones bajos de las dos variantes sobre Panzer IV/III.
	if stats.id in ["tiger2", "panther", "panzer4", "stug3"]:
		_german_profile_skirts(side)
		return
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



## Disco trasero del T-34 y del SU-85. El borde visible es circular, no una corona de dientes.
func _t34_rear_disc(center: Vector3, radius: float, side: float) -> void:
	var g := _g
	var w := 0.11 * k
	var count := 20 if _detail_quality >= 1 else 12
	g.at(center, Vector3(0, 0, -side * PI * 0.5))
	_p(DARK_METAL, MeshKit.STEEL)
	g.lathe(PackedVector2Array([
		Vector2(0, -w), Vector2(radius * 0.84, -w), Vector2(radius * 0.98, -w * 0.64),
		Vector2(radius, w * 0.52), Vector2(radius * 0.89, w), Vector2(radius * 0.70, w),
	]), count, 1.0, 1.0, true)
	_p(PAINT_DARK, MeshKit.CAST)
	g.lathe(PackedVector2Array([
		Vector2(radius * 0.70, w), Vector2(radius * 0.59, w * 0.76),
		Vector2(radius * 0.31, w * 0.76), Vector2(radius * 0.26, w * 1.43),
		Vector2(radius * 0.13, w * 1.58), Vector2(0, w * 1.58),
	]), count, 1.0, 1.0, true)
	if _detail_quality >= 1:
		_p(DARK_METAL, MeshKit.STEEL)
		for i in 6:
			var a := TAU * float(i) / 6.0
			_tube_x(center + Vector3(side * w, cos(a) * radius * 0.55, sin(a) * radius * 0.55), 0.018 * k, 0.055 * k, 6)


## Vehículos de ruedas: neumáticos grandes con dibujo, bujes y guardabarros.
func _axle_z(index: int, per_side: int) -> float:
	return lerpf(_front * 0.7, _rear * 0.7, float(index) / maxf(per_side - 1, 1))


func _wheels() -> void:
	var g: MeshKit = _g
	var per_side: int = stats.wheels / 2
	var radius: float = (0.53 if stats.id == "ba64" else 0.59) * k
	for side in [-1.0, 1.0]:
		for i in per_side:
			var z: float = _axle_z(i, per_side)
			var center := Vector3(side * (_hw + 0.2 * k), radius, z)
			g.at(center, Vector3(0.0, 0.0, -side * PI * 0.5))
			var w: float = 0.17 * k
			_p(RUBBER, MeshKit.RUBBER)
			g.lathe(PackedVector2Array([
				Vector2(0.0, -w), Vector2(radius * 0.9, -w), Vector2(radius, -w * 0.6), Vector2(radius, w * 0.6),
				Vector2(radius * 0.9, w), Vector2(radius * 0.6, w),
			]), 14, 1.0, 1.0, true)
			_p(PAINT_DARK, MeshKit.CAST)
			g.lathe(PackedVector2Array([
				Vector2(radius * 0.6, w), Vector2(radius * 0.52, w * 0.4), Vector2(radius * 0.25, w * 0.4),
				Vector2(radius * 0.2, w * 1.2), Vector2(0.0, w * 1.2),
			]), 12)
			# Guardabarros.
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(Vector3(side * (_hw + 0.22 * k), radius * 2.0 + 0.08 * k, z))
			g.box(Vector3(0.42 * k, 0.035 * k, 0.8 * k))
			for end in [-1.0, 1.0]:
				g.at(Vector3(side * (_hw + 0.22 * k), radius * 2.0 - 0.04 * k, z + end * 0.52 * k), Vector3(end * deg_to_rad(40.0), 0.0, 0.0))
				g.box(Vector3(0.42 * k, 0.035 * k, 0.34 * k))
		if stats.id == "puma":
			var first := _axle_z(0, per_side)
			var last := _axle_z(per_side - 1, per_side)
			g.at(Vector3(side * (_hw + 0.22 * k), radius * 2.0 + 0.08 * k, (first + last) * 0.5))
			_p(PAINT, MeshKit.ARMOR)
			g.box(Vector3(0.42 * k, 0.065 * k, last - first))
	# Ejes.
	_p(DARK_METAL, MeshKit.STEEL)
	for i in per_side:
		var z: float = _axle_z(i, per_side)
		_tube_x(Vector3(0.0, radius, z), 0.07 * k, hull_size.x + 0.3 * k, 6)


## Superestructura fija de los cazacarros (el cañón apenas gira dentro de ella).
func _casemate() -> void:
	if stats.id == "su85":
		_soviet_su85_superstructure()
		return
	var g: MeshKit = _g
	var ts: Vector3 = _turret_size
	var base := Vector3(0.0, deck, _turret_pos.z)
	_p(PAINT, MeshKit.ARMOR)
	if stats.id == "marder3":
		_german_early_marder_casemate(base, ts)
		return
	if stats.open_top:
		# Escudo de tres caras, abierto por arriba y por detrás.
		var t: float = 0.05 * k
		g.at(base + Vector3(0.0, ts.y * 0.62, -ts.z * 0.36), Vector3(deg_to_rad(-18.0), 0.0, 0.0))
		g.box(Vector3(ts.x * 0.86, ts.y * 1.3, t))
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
		# Recámara del cañón y cajas de munición a la vista.
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(base + Vector3(0.0, ts.y * 0.6, -ts.z * 0.12))
		g.box(Vector3(0.3 * k, 0.3 * k, 0.8 * k))
		_p(Color(0.3, 0.3, 0.22), MeshKit.MATTE)
		for side in [-1.0, 1.0]:
			g.at(base + Vector3(side * ts.x * 0.28, 0.16 * k, ts.z * 0.05))
			g.box(Vector3(0.3 * k, 0.32 * k, 0.5 * k))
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
			"su85":
				g.plate_shell([Vector2(0.39, -0.53), Vector2(0.52, -0.31), Vector2(0.48, 0.38), Vector2(0.39, 0.47)], Vector3(bottom.x, ts.y, ts.z), Vector2(0.73, 0.77), ts.z * 0.09)
				g.at(base + Vector3(0.20 * k, ts.y * 0.52, -ts.z * 0.39))
				_p(PAINT, MeshKit.CAST)
				g.blob(Vector3(ts.x * 0.24, ts.y * 0.45, ts.z * 0.15), 16, 6)
			_:
				g.taper(bottom, top, ts.y, Vector3.ZERO, Vector2(0.0, ts.z * 0.07))
		match stats.id:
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

	if stats.id == "panzer3" or stats.id == "panther":
		# Visor cuadrado separado en la plancha, no un adorno dibujado.
		var visor: Vector3 = _glacis_point(0.82, 0.023 * k) + Vector3(-_top_half * 0.42, 0, 0)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(visor, slope)
		g.box(Vector3(0.27, 0.055, 0.20) * k)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(visor + Vector3.UP * 0.032 * k, slope)
		g.box(Vector3(0.17, 0.018, 0.035) * k)

	if stats.id == "churchill":
		_churchill_louvres(rear_top)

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
	if stats.id == "t34_76":
		# En el ejemplar de 1943 se aprecia una sola tapa grande del conductor.
		var hatch := _glacis_point(0.69, 0.029 * k) + Vector3(-_hw * 0.34, 0, 0)
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(hatch, slope)
		g.box(Vector3(0.81, 0.069, 0.57) * k)
		_p(PAINT, MeshKit.ARMOR)
		g.at(hatch + Vector3.UP * 0.031 * k, slope)
		g.box(Vector3(0.76, 0.042, 0.51) * k)
		_p(PAINT, MeshKit.CAST)
		g.at(_glacis_point(0.63, 0.030 * k) + Vector3(_hw * 0.40, 0, 0), slope)
		g.blob(Vector3(0.21, 0.105, 0.19) * k, 14, 6)
	elif stats.sloped:
		for side in [-1.0, 1.0]:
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
	if stats.bow_mg and stats.id != "t34_76":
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
			"SU":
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
			"DE" when stats.id == "panzer3" or stats.id == "marder3":
				pass # Dejar libre el perfil de las dos cubiertas de referencia.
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
			_ when stats.id != "stug3":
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



## Churchill Mk VII: louvers laterales de refrigeración que definen la anchura total.
## Anchura exterior 3,25 m; el tren de rodaje queda en 2,74 m.
func _churchill_louvres(rear_top: float) -> void:
	var g: MeshKit = _g
	var outer_x: float = 1.30 * k
	var center_x: float = 1.20 * k
	var center_z: float = rear_top - 0.95 * k
	var center_y: float = deck + 0.08 * k
	for side in [-1.0, 1.0]:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(side * center_x, center_y, center_z))
		g.box(Vector3(0.20 * k, 0.28 * k, 1.5 * k))
		_p(DARK_METAL, MeshKit.STEEL)
		for i in 9:
			var z: float = center_z - 0.64 * k + float(i) * 0.16 * k
			g.at(Vector3(side * outer_x, center_y, z))
			g.box(Vector3(0.018 * k, 0.20 * k, 0.105 * k))
		# Tapa superior y bisel de la carcasa de refrigeración.
		_p(PAINT, MeshKit.ARMOR)
		g.at(Vector3(side * center_x, center_y + 0.15 * k, center_z))
		g.box(Vector3(0.22 * k, 0.025 * k, 1.55 * k))


func _jerrycan(base: Vector3) -> void:
	var g: MeshKit = _g
	g.at(base + Vector3(0.0, 0.2 * k, 0.0))
	g.box(Vector3(0.15 * k, 0.4 * k, 0.3 * k))
	g.at(base + Vector3(0.0, 0.43 * k, 0.0))
	g.box(Vector3(0.05 * k, 0.06 * k, 0.16 * k))


## Distintivos nacionales en los costados y en la cubierta trasera (identificación aérea).
func _hull_markings() -> void:
	if stats.id == "su85" or (_gallery_material and _soviet_gallery_colors() != Vector2i.ZERO):
		return
	var g: MeshKit = _g
	if _gallery_material and stats.id == "marder3":
		var tilt: float = atan2(_out - _top_half, deck - _mid)
		for side in [-1.0, 1.0]:
			g.at(Vector3(side * ((_out + _top_half) * 0.5 + 0.014 * k), (deck + _mid) * 0.5, hull_size.z * 0.16), Vector3(-tilt, side * PI * 0.5, 0.0))
			_marking(0.25 * k)
		return
	if _gallery_material and stats.id in ["tiger1", "tiger2", "panther", "panzer4"]:
		return
	var side_height: float = deck - _mid
	if _gallery_material and _us_reference_hull_markings(side_height):
		return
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
	elif side_height >= 0.36 * k and not stats.skirts:
		var tilt: float = atan2(_out - _top_half, side_height)
		for side in [-1.0, 1.0]:
			g.at(Vector3(side * ((_out + _top_half) * 0.5 + 0.012 * k), (_mid + deck) * 0.5, hull_size.z * 0.12), Vector3(-tilt, side * PI * 0.5, 0.0))
			_marking(side_height * 0.8)
	# Sobre la cubierta trasera, entre las rejillas.
	var rear_top: float = _rear - (0.5 * k if stats.sloped else 0.15 * k)
	var free: float = rear_top - (_turret_pos.z + _turret_size.z * 0.5 + (0.42 * k if stats.nation == "DE" else 0.2 * k))
	if free > 0.5 * k and not stats.casemate:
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
		_g.xf = Transform3D(frame, origin + (lower + upper) * 0.5 + normal * 0.008 * k)
		_marking(minf(0.7 * k, minf(size.y, a.distance_to(b)) * 0.78))


## Dibuja el distintivo de la nación en el plano XY local (mirando a +Z).
func _marking(size: float) -> void:
	var g: MeshKit = _g
	var lift: float = 0.004 * k
	match stats.nation:
		"DE":
			if _gallery_material and stats.id in GERMAN_EXHIBIT_REFS:
				size *= 0.58 if stats.id != "marder3" else 0.84
			# Balkenkreuz: cruz negra con bordes blancos.
			_p(Color(0.93, 0.93, 0.9), MeshKit.DECAL)
			g.rect(Vector2(size * 0.4, size))
			g.rect(Vector2(size, size * 0.4))
			_p(Color(0.04, 0.04, 0.04), MeshKit.DECAL)
			g.rect(Vector2(size * 0.24, size * 0.94), Vector3(0.0, 0.0, lift))
			g.rect(Vector2(size * 0.94, size * 0.24), Vector3(0.0, 0.0, lift))
		"SU":
			_p(Color(0.8, 0.07, 0.05), MeshKit.DECAL)
			g.star(size * 0.55)
		"UK":
			_p(Color(0.1, 0.2, 0.55), MeshKit.DECAL)
			g.disc(size * 0.5, 18)
			_p(Color(0.93, 0.93, 0.9), MeshKit.DECAL)
			g.disc(size * 0.34, 16, lift)
			_p(Color(0.75, 0.08, 0.06), MeshKit.DECAL)
			g.disc(size * 0.18, 14, lift * 2.0)
		_:
			_p(Color(0.93, 0.93, 0.9), MeshKit.DECAL)
			g.star(size * 0.55)


# ---------------------------------------------------------------- torreta

func _turret_geometry() -> void:
	if stats.id in ["t34_76", "t34_85", "is2", "kv1", "ba64"]:
		_soviet_turret_profile()
		return
	if stats.id == "cromwell":
		_cromwell_agamemnon_turret()
		return
	if stats.id in ["crusader", "puma"]:
		_revised_recon_turret(stats.id == "crusader")
		return
	if stats.id == "m8_greyhound":
		_greyhound_turret()
		return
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
			_us_m10_open_turret(ts, h)
		else:
			g.lathe(PackedVector2Array([
				Vector2(0.56, -h), Vector2(0.5, h), Vector2(0.45, h), Vector2(0.49, -h + 0.06 * k), Vector2(0.0, -h + 0.06 * k),
			]), 8, ts.x, ts.z, false, true, octagon)
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(0.0, 0.0, -ts.z * 0.2))
		g.box(Vector3(0.26 * k, 0.26 * k, ts.z * 0.5))
		if not _player and not _display_detail:
			_crewman(Vector3(ts.x * 0.2, -h + 0.06 * k - 0.05 * k, ts.z * 0.1))
			_crewman(Vector3(-ts.x * 0.22, -h + 0.06 * k - 0.12 * k, ts.z * 0.18))
	elif stats.id == "churchill":
		# Fundición más alta, de hombros casi verticales y nuca ancha.
		_side_r = Vector2(0.52, 0.50)
		roof_r = 0.45
		_p(PAINT, MeshKit.CAST)
		g.lathe(PackedVector2Array([
			Vector2(0.0, -h), Vector2(0.45, -h), Vector2(0.515, -h * 0.72),
			Vector2(0.52, h * 0.43), Vector2(0.51, h + 0.08 * k),
			Vector2(0.465, h + 0.18 * k), Vector2(0.42, h + 0.205 * k),
			Vector2(0.0, h + 0.205 * k),
		]), 24 if _detail_quality >= 1 else 16, ts.x * 1.04, ts.z * 1.05, true, false, 0.0, 1.13)
		if _detail_quality >= 1:
			for side in [-1.0, 1.0]:
				_p(PAINT_DARK, MeshKit.STEEL)
				for z in [-0.41, 0.16, 0.51]:
					_tube_z(Vector3(side * 0.99, h * 0.72, z * k) * Vector3(k, 1, 1), 0.018 * k, 0.151 * k, 7)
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
	elif stats.id == "m26_pershing":
		_us_t26e3_turret(ts, h)
		_side_r = Vector2(0.52, 0.48)
		roof_r = 0.40
	elif stats.round_turret:
		# Torreta de fundición: redondeada, con nuca.
		_side_r = Vector2(0.52, 0.5)
		roof_r = 0.3
		_p(PAINT, MeshKit.CAST)
		var shoulder := 0.48 if stats.id == "is2" else 0.52
		g.lathe(PackedVector2Array([
			Vector2(0.0, -h), Vector2(0.40, -h), Vector2(shoulder, -h * 0.56), Vector2(0.52, h * 0.25),
			Vector2(0.46, h * 0.73), Vector2(0.34, h), Vector2(0.0, h),
		]), 24 if _detail_quality >= 1 else 16, ts.x, ts.z, true, false, 0.0, 1.27)
	elif stats.id in ["tiger1", "tiger2", "panther", "panzer3", "panzer4", "t34_76", "kv1", "puma"]:
		_welded_turret(ts)

	elif stats.id == "crusader":
		_side_r = Vector2(0.54, 0.37) * facet
		roof_r = 0.37
		_p(PAINT, MeshKit.ARMOR)
		g.lathe(PackedVector2Array([Vector2(0, -h), Vector2(0.46, -h), Vector2(0.54, -0.3 * h), Vector2(0.37, h), Vector2(0, h)]), 8, ts.x, ts.z, false, true, octagon)
	elif stats.nation == "UK" or stats.nation == "US":
		# Torreta de planchas atornilladas, casi vertical.
		_side_r = Vector2(0.5, 0.47)
		_p(PAINT, MeshKit.ARMOR)
		g.taper(Vector2(ts.x, ts.z), Vector2(ts.x * 0.94, ts.z * 0.92), ts.y, Vector3(0.0, -h, 0.0))
		g.at(Vector3(0.0, -h * 0.1, -ts.z * 0.5))
		g.taper(Vector2(ts.x * 0.8, 0.3 * k), Vector2(ts.x * 0.7, 0.16 * k), ts.y * 0.8, Vector3(0.0, -h * 0.8, 0.0))
	else:
		# Torreta soldada de ocho caras.
		var top: float = 0.5 if (stats.nation == "DE" and stats.body_scale >= 1.3 and not stats.sloped) else 0.42
		_side_r = Vector2(0.52, top) * facet
		roof_r = top * 0.95
		_p(PAINT, MeshKit.ARMOR)
		g.lathe(PackedVector2Array([Vector2(0.0, -h), Vector2(0.52, -h), Vector2(top, h), Vector2(0.0, h)]), 8, ts.x, ts.z, false, true, octagon)

	var roof: float = h + (0.205 * k if stats.id == "churchill" else 0.0)
	if stats.id == "tiger2":
		roof = ts.y * 0.32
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
		g.at(Vector3(-ts.x * roof_r * 0.5, roof + 0.015 * k, ts.z * 0.12))
		g.box(Vector3(0.46 * k, 0.03 * k, 0.42 * k))
		_p(DARK_METAL, MeshKit.STEEL)
		g.at(Vector3(-ts.x * roof_r * 0.5, roof + 0.04 * k, ts.z * 0.12 + 0.22 * k))
		g.box(Vector3(0.3 * k, 0.03 * k, 0.04 * k))
		_p(Color(0.08, 0.1, 0.12), MeshKit.GLASS)
		for i in 2:
			g.at(Vector3((0.5 - i) * ts.x * roof_r * 0.9, roof + 0.05 * k, -ts.z * roof_r * 0.55))
			g.box(Vector3(0.16 * k, 0.1 * k, 0.1 * k))
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0.0, roof - (0.024 * k if stats.id == "m26_pershing" else 0.0), ts.z * roof_r * (0.28 if stats.id == "m26_pershing" else 0.75)))
		g.blob(Vector3(0.14 * k, 0.07 * k, 0.14 * k), 8, 3)
		var hatch := Vector3(ts.x * roof_r * 0.5, roof, ts.z * (0.29 if stats.id in ["tiger1", "panther"] else 0.14))
		if stats.id == "m4_sherman" and (_player or _display_detail):
			_sherman_hatch(hatch)
		elif stats.id in ["tiger1", "panther"]:
			_german_profile_cupola(hatch)
		elif stats.has_dome:
			_cupola(hatch)
		else:
			_p(PAINT_DARK, MeshKit.ARMOR)
			g.at(hatch + Vector3(0.0, 0.02 * k, 0.0))
			g.tube(0.25 * k, 0.25 * k, 0.04 * k, 10)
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
	if stats.has_antenna and stats.id != "m26_pershing":
		_p(DARK_METAL, MeshKit.STEEL)
		var foot := Vector3(-ts.x * _side_r.y * 0.75, roof, ts.z * 0.3)
		g.at(foot + Vector3(0.0, 0.06 * k, 0.0))
		g.tube(0.04 * k, 0.03 * k, 0.12 * k, 6)
		g.at(foot + Vector3(0.0, 1.4 * k, 0.0))
		g.tube(0.014 * k, 0.005 * k, 2.6 * k, 4)


# Lectura de silueta y acabados de los tres ejemplares estadounidenses de referencia.
# No altera estadísticas, colisiones, posición de la torreta/pivote ni la pintura de partida.
func _us_reference_livery(dust: Color) -> Color:
	match stats.id:
		"m10_wolverine":
			# Las fotos de campaña no documentan el tono: oliva neutro, sin inventar emblema.
			paint = plain_paint(Color(0.275, 0.286, 0.190))
			return Color(0.25, 0.22, 0.16)
		"m26_pershing":
			# Oliva apagado contrastado con el vehículo conservado en Bovington.
			paint = plain_paint(Color("66694f"))
			return Color("655646")
	return dust


func _us_reference_hull_markings(side_height: float) -> bool:
	match stats.id:
		"m10_wolverine", "m26_pershing":
			# No trasladar la estrella genérica a zonas donde no la muestra la foto.
			return true
		"m4_sherman":
			# M4 del 32.º Batallón: conservar material y usar un estarcido de baja visibilidad.
			var tilt := atan2(_out - _top_half, side_height)
			_p(Color(0.29, 0.28, 0.19), MeshKit.DECAL)
			for side in [-1.0, 1.0]:
				_g.at(Vector3(side * ((_out + _top_half) * 0.5 + 0.012 * k), (_mid + deck) * 0.5, hull_size.z * 0.05), Vector3(-tilt, side * PI * 0.5, 0.0))
				_g.star(side_height * 0.37)
			return true
	return false


func _us_vvss_unit(side: float, x: float, z: float, rw: float, th: float, track_h: float) -> void:
	var g := _g
	var y := rw + th + 0.18 * k
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(Vector3(x, y, z))
	g.prism(PackedVector2Array([
		Vector2(-0.15, -0.02) * k, Vector2(0.15, -0.02) * k, Vector2(0.18, 0.30) * k,
		Vector2(0.12, 0.39) * k, Vector2(-0.12, 0.39) * k, Vector2(-0.18, 0.30) * k,
	]), 0.18 * k)
	for end in [-1.0, 1.0]:
		g.at(Vector3(x + side * 0.03 * k, rw + th + 0.04 * k, z + end * 0.15 * k), Vector3(-end * 0.60, 0, 0))
		g.box(Vector3(0.14, 0.23, 0.16) * k)
		if _detail_quality >= 1:
			_p(PAINT, MeshKit.ARMOR)
			g.at(Vector3(x + side * 0.10 * k, y + 0.15 * k, z + end * 0.07 * k))
			g.box(Vector3(0.028, 0.24, 0.035) * k)
			_p(PAINT_DARK, MeshKit.CAST)
	_wheel(Vector3(x, track_h - th - 0.09 * k, z + 0.23 * k), 0.09 * k, 0.12 * k, side, true)


func _us_m10_open_turret(ts: Vector3, h: float) -> void:
	var g := _g
	var outer: Array[Vector3] = []
	# Mejillas inclinadas, bordes abiertos y contrapeso posterior en cola de pato.
	# La altura del borde no es uniforme: no parece un cajón de paredes verticales.
	var contour: Array[Vector4] = [
		Vector4(0.25, -0.53, 0.53, 0.78),
		Vector4(0.39, -0.39, 0.44, 0.93),
		Vector4(0.45, 0.17, 0.44, 0.93),
		Vector4(0.29, 0.49, 0.62, 0.81),
		Vector4(0.17, 0.58, 0.62, 0.69),
	]
	var low: Array[Vector3] = []
	for row in contour:
		outer.append(Vector3(row.x * ts.x, row.w * h, row.y * ts.z))
		low.append(Vector3(row.x * row.z * ts.x + 0.12 * ts.x, -h, row.y * ts.z * 0.80))
	for i in range(outer.size() - 1, -1, -1):
		outer.append(Vector3(-outer[i].x, outer[i].y, outer[i].z))
		low.append(Vector3(-low[i].x, low[i].y, low[i].z))
	var lip: Array[Vector3] = []
	var floor_ring: Array[Vector3] = []
	for i in outer.size():
		lip.append(outer[i] * Vector3(0.94, 1.0, 0.95))
		floor_ring.append(low[i] * Vector3(0.92, 1.0, 0.92) + Vector3.UP * 0.045 * k)
	g.at(Vector3.ZERO)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		var e: Vector3 = low[j] - low[i]
		var normal := Vector3(e.z, 0, -e.x)
		_p(PAINT, MeshKit.ARMOR)
		g.face([low[i], outer[i], outer[j], low[j]], normal)
		g.face([outer[i], lip[i], lip[j], outer[j]], Vector3.UP)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.face([lip[i], floor_ring[i], floor_ring[j], lip[j]], -normal)
	_p(PAINT_DARK, MeshKit.STEEL)
	g.face(floor_ring, Vector3.UP)
	g.face(low, Vector3.DOWN)
	# Acabado del vuelo trasero visible en la foto de Ormoc; no es una tapa.
	for side in [-1.0, 1.0]:
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3.ZERO)
		g.hexa([
			Vector3(side * 0.12 * ts.x, -0.63 * h, 0.35 * ts.z), Vector3(side * 0.24 * ts.x, -0.63 * h, 0.35 * ts.z),
			Vector3(side * 0.20 * ts.x, 0.33 * h, 0.60 * ts.z), Vector3(side * 0.09 * ts.x, 0.34 * h, 0.60 * ts.z),
			Vector3(side * 0.13 * ts.x, 0.75 * h, 0.43 * ts.z), Vector3(side * 0.30 * ts.x, 0.76 * h, 0.43 * ts.z),
			Vector3(side * 0.21 * ts.x, 0.71 * h, 0.64 * ts.z), Vector3(side * 0.08 * ts.x, 0.71 * h, 0.64 * ts.z),
		])


func _us_t26e3_turret(ts: Vector3, h: float) -> void:
	var g := _g
	_p(PAINT, MeshKit.CAST)
	# Costados casi verticales, hombros anchos y nuca corta. Techo legible y
	# transición inferior corta para que el perfil no vuelva a ser una cápsula.
	var bands: Array[Vector4] = [
		# z, semiancho, base, altura de techo.
		Vector4(-0.44, 0.32, -0.52, 0.80),
		Vector4(-0.38, 0.43, -0.53, 0.96),
		Vector4(-0.26, 0.50, -0.55, 1.00),
		Vector4(-0.10, 0.50, -0.55, 1.00),
		Vector4(0.08, 0.48, -0.55, 0.99),
		Vector4(0.18, 0.45, -0.54, 0.95),
		Vector4(0.26, 0.38, -0.48, 0.86),
		Vector4(0.30, 0.27, -0.34, 0.71),
	]
	var loops: Array[PackedVector3Array] = []
	for band in bands:
		var contour := PackedVector2Array([
			Vector2(-0.83, 0.0), Vector2(-0.96, 0.08), Vector2(-1.0, 0.25),
			Vector2(-0.99, 0.71), Vector2(-0.92, 0.91), Vector2(-0.78, 1.0),
			Vector2(0.78, 1.0), Vector2(0.92, 0.91), Vector2(0.99, 0.71),
			Vector2(1.0, 0.25), Vector2(0.96, 0.08), Vector2(0.83, 0.0),
		])
		var ring := PackedVector3Array()
		for q in contour:
			ring.append(Vector3(q.x * ts.x * band.y, lerpf(band.z, band.w, q.y) * h, band.x * ts.z))
		loops.append(ring)
	g.at(Vector3.ZERO)
	var normals: Array[PackedVector3Array] = []
	for i in loops.size():
		var ring := loops[i]
		var normal_ring := PackedVector3Array()
		for j in ring.size():
			var tangent: Vector3 = ring[(j + 1) % ring.size()] - ring[posmod(j - 1, ring.size())]
			var run: Vector3 = loops[mini(i + 1, loops.size() - 1)][j] - loops[maxi(i - 1, 0)][j]
			normal_ring.append(run.cross(tangent).normalized())
		normals.append(normal_ring)
	for i in loops.size() - 1:
		var lo: PackedVector3Array = loops[i]
		var hi: PackedVector3Array = loops[i + 1]
		for j in lo.size():
			var n := (j + 1) % lo.size()
			var u := float(j) * 0.26 * k
			var un := float(j + 1) * 0.26 * k
			var v := bands[i].x * ts.z
			var vn := bands[i + 1].x * ts.z
			g._tri(lo[j], lo[n], hi[n], normals[i][j], normals[i][n], normals[i + 1][n], Vector2(u, v), Vector2(un, v), Vector2(un, vn), Vector2.ZERO)
			g._tri(lo[j], hi[n], hi[j], normals[i][j], normals[i + 1][n], normals[i + 1][j], Vector2(u, v), Vector2(un, vn), Vector2(u, vn), Vector2.ZERO)
	var front: PackedVector3Array = loops.front()
	var back: PackedVector3Array = loops.back()
	g.face(Array(front), Vector3.FORWARD)
	g.face(Array(back), Vector3.BACK)
	_turret_badges_fitted = true
	for side in [-1.0, 1.0]:
		var bracket := Vector3(side * ts.x * 0.493, -0.035 * k, -0.030 * ts.z)
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(bracket)
		g.box(Vector3(0.045, 0.12, 0.61) * k)
		_p(PAINT, MeshKit.ARMOR)
		for dz in [-0.27, 0.27]:
			g.at(bracket + Vector3(side * 0.035, 0, dz) * k)
			g.box(Vector3(0.058, 0.11, 0.075) * k)
		if _gallery_material:
			_p(Color("e1e0cf"), MeshKit.DECAL)
			g.at(Vector3(side * ts.x * 0.501, 0.135 * k, -0.035 * ts.z), Vector3(0, side * PI * 0.5, 0))
			g.star(0.15 * k)


func _us_t26e3_front_casting(ts: Vector3) -> void:
	# Carcasa exterior, más ancha que alta, con frente aplanado y dos hombros.
	_p(PAINT, MeshKit.CAST)
	_g.at(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
	_g.lathe(PackedVector2Array([
		Vector2(0.0, -0.34 * k), Vector2(0.76, -0.34 * k), Vector2(0.91, -0.27 * k),
		Vector2(1.0, -0.11 * k), Vector2(1.0, 0.08 * k), Vector2(0.91, 0.24 * k),
		Vector2(0.72, 0.35 * k), Vector2(0.0, 0.35 * k),
	]), 28 if _detail_quality >= 1 else 16, ts.x * 0.357, ts.y * 0.368, true)
	_p(PAINT_DARK, MeshKit.CAST)
	_tube_z(Vector3(0, 0, -0.34) * k, 0.135 * k, 0.11 * k, 12)


## Silueta de fundición: hombro delantero redondeado y pared trasera inclinada.
func _greyhound_turret() -> void:
	var g := _g
	var base := Vector3(0, 1.91, 0.078) * k - _turret_pos
	var size := Vector3(1.78, 0.755, 2.11) * k
	var plan: Array[Vector2] = [
		Vector2(0.20, -0.50), Vector2(0.34, -0.47), Vector2(0.43, -0.41),
		Vector2(0.485, -0.31), Vector2(0.50, -0.15), Vector2(0.50, 0.26),
		Vector2(0.455, 0.40), Vector2(0.38, 0.48), Vector2(0.27, 0.50),
	]
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(base + Vector3.UP * 0.035 * k)
	g.lathe(PackedVector2Array([
		Vector2(0, -0.043) * k, Vector2(0.87, -0.043) * k,
		Vector2(0.91, 0.015) * k, Vector2(0.86, 0.056) * k,
	]), 24, 1.0, 1.17, true)
	_p(PAINT, MeshKit.CAST)
	g.at(base + Vector3.UP * 0.048 * k)
	g.plate_shell(plan, size, Vector2(0.83, 0.83), -0.020 * k, true)
	for side in [-1.0, 1.0]:
		_p(PAINT_DARK, MeshKit.CAST)
		var rail := base + Vector3(side * 0.823, 0.40, 0.07) * k
		_tube_z(rail + Vector3.RIGHT * side * 0.048 * k, 0.022 * k, 1.23 * k, 8)
		for z in [-0.53, 0.53]:
			_tube_x(rail + Vector3(0.021 * side, 0, z) * k, 0.019 * k, 0.11 * k, 8)
	# Es una pieza de atrezo de la malla, no añade un arma de juego.
	var pedestal := base + Vector3(-0.50, 0.63, 0.83) * k
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(pedestal)
	g.prism(PackedVector2Array([
		Vector2(-0.13, 0.0) * k, Vector2(0.12, 0.02) * k,
		Vector2(0.19, 0.37) * k, Vector2(0.07, 0.70) * k,
		Vector2(-0.11, 0.72) * k, Vector2(-0.15, 0.54) * k,
		Vector2(-0.035, 0.31) * k,
	]), 0.13 * k)
	_roof_mg(pedestal + Vector3(0.0, 0.43, -0.01) * k)
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(base + Vector3(0, 0.19, -0.44) * k)
	g.box(Vector3(0.26, 0.23, 0.53) * k)
	if not _player and not _display_detail:
		_crewman(base + Vector3(0.30, -0.01, 0.02) * k)
		_crewman(base + Vector3(-0.33, -0.09, 0.31) * k)



## Contornos en planta del cuerpo, sin cajones ni pantallas desmontables.
func _welded_turret(ts: Vector3) -> void:
	var plan: Array[Vector2]
	var roof := Vector2(0.82, 0.84)
	match stats.id:
		"tiger1":
			plan = [Vector2(0.37, -0.48), Vector2(0.47, -0.34), Vector2(0.505, -0.18), Vector2(0.516, 0.02), Vector2(0.50, 0.17), Vector2(0.45, 0.30), Vector2(0.36, 0.42), Vector2(0.25, 0.49), Vector2(0.13, 0.53), Vector2(0.0, 0.54)]
			roof = Vector2(0.99, 0.98)
		"tiger2":
			plan = [Vector2(0.26, -0.55), Vector2(0.47, -0.17), Vector2(0.49, 0.28), Vector2(0.44, 0.65), Vector2(0.27, 0.70)]
			roof = Vector2(0.82, 0.87)
		"panther":
			plan = [Vector2(0.39, -0.50), Vector2(0.52, -0.19), Vector2(0.39, 0.60)]
		"t34_76":
			plan = [Vector2(0.32, -0.49), Vector2(0.53, -0.05), Vector2(0.34, 0.51)]
		"kv1":
			# Torreta soldada de 1941, con caras laterales largas y zaga plana.
			plan = [Vector2(0.31, -0.50), Vector2(0.49, -0.27), Vector2(0.47, 0.40), Vector2(0.34, 0.52)]
			roof = Vector2(0.89, 0.88)
		"panzer3":
			plan = [Vector2(0.34, -0.49), Vector2(0.50, -0.16), Vector2(0.46, 0.20), Vector2(0.27, 0.50)]
		"panzer4":
			plan = [Vector2(0.38, -0.49), Vector2(0.52, -0.25), Vector2(0.46, 0.24), Vector2(0.22, 0.51)]
		_: # Puma
			plan = [Vector2(0.32, -0.50), Vector2(0.52, -0.17), Vector2(0.39, 0.45), Vector2(0.20, 0.52)]
	_side_r = Vector2(0.50, roof.x * 0.50)
	_p(PAINT, MeshKit.ARMOR)
	var origin: Vector3 = Vector3.DOWN * ts.y * 0.5
	var shell_size := ts
	if stats.id == "tiger2":
		shell_size.y *= 0.82
	_g.at(origin)
	_g.plate_shell(plan, shell_size, roof)
	_turret_badges_fitted = true
	if _gallery_material and stats.id == "tiger2":
		_german_exhibit_number(origin, shell_size, roof, plan[2], plan[3], "222", Color("e6c63c"), 0.46)
	elif _gallery_material and stats.id == "panther":
		_german_exhibit_number(origin, shell_size, roof, plan[1], plan[2], "142", Color("1d2116"), 0.24)
	elif not (_gallery_material and stats.id == "tiger1") and stats.id != "panzer4":
		_panel_badges(origin, shell_size, roof, 0.0, plan[1], plan[2])
	if stats.id == "panzer4":
		# Pantalla abierta por delante y separada de la torreta.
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
		var decal_origin := Vector3(0, -0.385 * ts.y, 0)
		var decal_size := Vector3(ts.x, ts.y * 0.83, ts.z)
		var decal_offset := Vector2(0.019 * k / ts.x, 0)
		if _gallery_material:
			_german_exhibit_number(decal_origin, decal_size, Vector2.ONE, outline[0] + decal_offset, outline[1] + decal_offset, "333", Color("e0d9b8"))
		else:
			_panel_badges(decal_origin, decal_size, Vector2.ONE, 0.0, outline[0] + decal_offset, outline[1] + decal_offset)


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

const GERMAN_EXHIBIT_REFS := ["tiger1", "tiger2", "panther", "panzer3", "panzer4", "stug3", "marder3"]


func _german_exhibit_scheme() -> Dictionary:
	match stats.id:
		"tiger1": # Kursk: fine serpentine green and umber over dark yellow.
			return {"base": Color("716348"), "a": Color("4a4b30"), "b": Color("594533"), "mode": 4, "scale": 0.79}
		"tiger2": # 222: dark, broad interrupted bands.
			return {"base": Color("615845"), "a": Color("3b452f"), "b": Color("493426"), "mode": 2, "scale": 1.09}
		"panther": # 142: olive-grey with diffuse brown and green patches.
			return {"base": Color("69634c"), "a": Color("4d5437"), "b": Color("504132"), "mode": 1, "scale": 0.86}
		"panzer3":
			# Gris oscuro observado en la fotografía de 1941, no un tono medido.
			return plain_paint(Color("4a4b46"))
		"panzer4": # 333: looping olive spray on an ochre field.
			return {"base": Color("867851"), "a": Color("5b5e3b"), "b": Color("746847"), "mode": 5, "scale": 0.76}
		"stug3": # Kursk: hard-edged angled fields, not identical to the Panther.
			return {"base": Color("877550"), "a": Color("624d39"), "b": Color("716449"), "mode": 6, "scale": 1.00}
		"marder3":
			return plain_paint(Color("9a8658"))
	return {}


func _german_profile_cupola(base: Vector3) -> void:
	var g := _g
	var radius: float = (0.32 if stats.id == "tiger1" else 0.28) * k
	var height: float = (0.34 if stats.id == "tiger1" else 0.29) * k
	_p(PAINT, MeshKit.CAST)
	g.at(base + Vector3.UP * height * 0.5)
	g.tube(radius, radius * 0.98, height, 16)
	g.at(base + Vector3.UP * (height + 0.019 * k))
	g.tube(radius * 1.05, radius * 1.04, 0.038 * k, 16)
	_p(Color("252823"), MeshKit.MATTE)
	for i in 6:
		var az: float = TAU * float(i) / 6.0
		g.at(base + Vector3(sin(az) * radius * 0.97, height * 0.7, cos(az) * radius * 0.97), Vector3(0, az, 0))
		g.box(Vector3(0.103, 0.032, 0.027) * k)


func _german_early_marder_casemate(base: Vector3, ts: Vector3) -> void:
	var g := _g
	var ry: float = ts.y * 1.19
	var zf: float = -ts.z * 0.35
	var xf: float = ts.x * 0.29
	_p(PAINT, MeshKit.ARMOR)
	# Two front facets taper independently into the narrower upper shield.
	for side: int in [-1, 1]:
		g.at(base + Vector3(side * xf * 0.52, ry * 0.73, zf), Vector3(-0.15, side * -0.19, side * 0.13))
		g.box(Vector3(xf * 1.12, ry * 0.53, 0.045 * k))
		g.at(base + Vector3(side * xf, ry * 0.53, 0), Vector3(0.0, side * 0.19, side * -0.12))
		g.prism(PackedVector2Array([
			Vector2(-ts.z * 0.36, -ry * 0.23), Vector2(ts.z * 0.30, -ry * 0.44),
			Vector2(ts.z * 0.29, -ry * 0.11), Vector2(ts.z * 0.11, ry * 0.27),
			Vector2(-ts.z * 0.22, ry * 0.50), Vector2(-ts.z * 0.37, ry * 0.48),
		]), 0.045 * k)
		g.at(base + Vector3(side * ts.x * 0.29, 0.07 * k, ts.z * 0.24))
		g.box(Vector3(ts.x * 0.22, 0.14 * k, ts.z * 0.47))
	# Lower tapered body volume; the floor is visible from behind, with no roof.
	g.at(base + Vector3(0, 0.013 * k, -ts.z * 0.18))
	g.taper(Vector2(ts.x * 0.79, ts.z * 0.84), Vector2(ts.x * 0.54, ts.z * 0.63), ry * 0.36)
	g.at(base + Vector3(0, ry * 0.08, ts.z * 0.26))
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.box(Vector3(ts.x * 0.73, ry * 0.10, ts.z * 0.55))
	_p(DARK_METAL, MeshKit.STEEL)
	g.at(base + Vector3(0, ry * 0.40, ts.z * 0.10))
	g.box(Vector3(0.24, 0.21, 0.56) * k)


## Side apron art; no change to wheels, ground contacts or collision.
func _german_profile_skirts(side: float) -> void:
	var g := _g
	_p(PAINT, MeshKit.ARMOR)
	var edge: float = _hw + (0.55 if stats.id != "stug3" else 0.47) * k
	if stats.id == "tiger2" or stats.id == "panther":
		var depth: float = (0.17 if stats.id == "tiger2" else 0.25) * k
		var length: float = hull_size.z * (0.84 if stats.id == "tiger2" else 0.79)
		var unit: float = length / 4.0
		for i in 4:
			var z: float = (float(i) - 1.5) * unit
			g.at(Vector3(side * edge, _mid + 0.08 * k - depth * 0.5, z))
			g.box(Vector3(0.034 * k, depth, unit - 0.023 * k))
			g.at(Vector3(side * (edge - 0.08 * k), _mid + 0.08 * k, z))
			g.box(Vector3(0.19 * k, 0.025 * k, unit - 0.014 * k))
		return
	var depth: float = (0.82 if stats.id == "panzer4" else 0.68) * k
	var length: float = hull_size.z * (0.83 if stats.id == "panzer4" else 0.73)
	var span: float = length / 5.0
	var top: float = _mid + 0.20 * k
	for i in 5:
		var z: float = (float(i) - 2.0) * span
		var s: float = span * 0.494
		var end_drop: float = depth * (0.28 if i == 0 or i == 4 else 0.0)
		g.at(Vector3(side * edge, top, z))
		g.prism(PackedVector2Array([
			Vector2(-s, -depth + (end_drop if i == 0 else 0.0)),
			Vector2(s, -depth + (end_drop if i == 4 else 0.0)), Vector2(s, 0), Vector2(-s, 0),
		]), 0.031 * k)
	_p(PAINT_DARK, MeshKit.STEEL)
	g.at(Vector3(side * (edge - 0.045 * k), top + 0.028 * k, 0))
	g.box(Vector3(0.065 * k, 0.045 * k, length * 0.99))
	for i in [-2, 0, 2]:
		g.at(Vector3(side * (_out + edge - 0.02 * k) * 0.5, top + 0.025 * k, float(i) * span))
		g.box(Vector3(maxf(edge - _out, 0.09 * k), 0.042 * k, 0.075 * k))


## Locally drawn numerals, not a downloaded decal. The panel basis is right-facing on either flank.
func _german_exhibit_number(origin: Vector3, size: Vector3, taper: Vector2, start: Vector2, end: Vector2, serial: String, ink: Color, panel_pos: float = 0.55) -> void:
	const STROKES := {
		"1": [Vector4(-0.21, 0.24, 0.12, 0.49), Vector4(0.12, 0.49, 0.12, -0.49)],
		"2": [Vector4(-0.23, 0.50, 0.27, 0.50), Vector4(0.27, 0.50, 0.27, 0.18), Vector4(0.27, 0.18, -0.23, -0.22), Vector4(-0.23, -0.22, -0.23, -0.49), Vector4(-0.23, -0.49, 0.29, -0.49)],
		"3": [Vector4(-0.24, 0.49, 0.27, 0.49), Vector4(0.27, 0.49, 0.27, -0.49), Vector4(-0.12, 0.00, 0.27, 0.00), Vector4(-0.24, -0.49, 0.27, -0.49)],
		"4": [Vector4(-0.22, 0.49, -0.22, -0.02), Vector4(-0.22, -0.02, 0.28, -0.02), Vector4(0.20, 0.49, 0.20, -0.49)],
		"0": [Vector4(-0.22, 0.49, 0.22, 0.49), Vector4(-0.22, -0.49, 0.22, -0.49), Vector4(-0.22, 0.49, -0.22, -0.49), Vector4(0.22, 0.49, 0.22, -0.49)],
	}
	var height: float = minf(size.y * 0.29, 0.31 * k)
	for side: int in [-1, 1]:
		var a := Vector3(side * size.x * start.x, 0, size.z * start.y)
		var b := Vector3(side * size.x * end.x, 0, size.z * end.y)
		var lower: Vector3 = a.lerp(b, panel_pos)
		var upper := Vector3(lower.x * taper.x, size.y, lower.z * taper.y)
		var normal: Vector3 = ((upper - lower).cross(b - a)).normalized() * side
		var horizontal: Vector3 = Vector3.UP.cross(normal).normalized()
		var frame := Basis(horizontal, normal.cross(horizontal), normal)
		var center: Vector3 = origin + lower.lerp(upper, 0.61) + normal * 0.010 * k
		_p(ink, MeshKit.DECAL)
		for j in serial.length():
			var strokes: Array = STROKES.get(serial.substr(j, 1), [])
			var x: float = (float(j) - float(serial.length() - 1) * 0.5) * height * 0.72
			for stroke: Vector4 in strokes:
				var p := Vector2(stroke.x * height + x, stroke.y * height)
				var q := Vector2(stroke.z * height + x, stroke.w * height)
				var mid: Vector2 = (p + q) * 0.5
				_g.xf = Transform3D(frame * Basis(Vector3.BACK, (q - p).angle()), center + frame * Vector3(mid.x, mid.y, 0))
				_g.rect(Vector2(p.distance_to(q) + height * 0.055, height * 0.095))


func _gun_geometry() -> void:
	var g: MeshKit = _g
	var ts: Vector3 = _turret_size
	# Mantelete.
	if stats.id == "m26_pershing":
		_us_t26e3_front_casting(ts)
	elif stats.id == "m10_wolverine":
		_p(PAINT, MeshKit.CAST)
		_tube_x(Vector3(0, -0.005, 0.05) * k, 0.30 * k, 0.79 * k, 16)
		_p(PAINT_DARK, MeshKit.CAST)
		_tube_z(Vector3(0, 0, -0.21) * k, 0.125 * k, 0.20 * k, 12)
	elif stats.id in ["panther", "tiger1", "kv1"]:
		_p(PAINT, MeshKit.CAST)
		g.at(Vector3(0, 0, 0.07 * k))
		if stats.id == "panther":
			_tube_x(Vector3(0, 0, 0.05 * k), ts.y * 0.42, ts.x * 0.77, 20)
		else:
			g.blob(Vector3(ts.x * 0.41, ts.y * 0.44, 0.29 * k), 20, 7)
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
	elif stats.id == "puma":
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0, -0.02, -0.27) * k)
		g.blob(Vector3(0.39, 0.29, 0.22) * k, 18, 8)
	elif stats.id == "cromwell":
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0, -0.02, -0.075) * k)
		g.blob(Vector3(0.33, 0.19, 0.16) * k, 14, 6)
	elif stats.id == "crusader":
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(0, -0.07, -0.12) * k)
		g.box(Vector3(0.63, 0.25, 0.30) * k)
	elif stats.id == "m8_greyhound":
		# Perfil exterior del mantelete en la malla, sin tocar el pivote.
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0, -0.035, -0.105) * k)
		g.blob(Vector3(0.41, 0.31, 0.16) * k, 18, 8)
		_p(PAINT, MeshKit.CAST)
		_tube_z(Vector3(0, 0, -0.24) * k, 0.095 * k, 0.24 * k, 14)
	elif stats.id == "ba64":
		# La silueta del blindado ligero no lleva un gran bloque de carro medio.
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(0, -0.02, 0.015) * k)
		g.blob(Vector3(0.13, 0.095, 0.085) * k, 12, 4)
	elif stats.open_top:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(0.0, 0.0, -0.06 * k), Vector3(deg_to_rad(-12.0), 0.0, 0.0))
		g.box(Vector3(ts.x * 0.55, ts.y * 0.7, 0.07 * k))
	else:
		_p(PAINT_DARK, MeshKit.ARMOR)
		g.at(Vector3(0.0, 0.0, -0.05 * k))
		g.taper(Vector2(ts.x * 0.62, 0.34 * k), Vector2(ts.x * 0.62, 0.22 * k), ts.y * 0.66, Vector3(0.0, -ts.y * 0.33, 0.0), Vector2(0.0, -0.03 * k))

	var profile_width: float = 0.5
	if stats.id == "m8_greyhound":
		profile_width = 0.22
	elif stats.id in ["crusader", "puma", "cromwell", "m26_pershing", "m10_wolverine", "panzer3", "t34_76"]:
		profile_width = 0.26
	if stats.id == "ba64":
		profile_width = 0.19
	var radius: float = _barrel.x * profile_width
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
	if not stats.casemate and not stats.open_top and stats.id != "m26_pershing":
		_p(DARK_METAL, MeshKit.STEEL)
		_tube_z(Vector3(ts.x * 0.16, 0.02 * k, -0.4 * k), 0.025 * k, 0.5 * k, 6)


## Profiles based on the single museum/artist plate selected for each Soviet vehicle.
## All meshes are original; the player scheme and national battle markings stay intact.
func _soviet_gallery_colors() -> Vector2i:
	match stats.id:
		"t34_76": return Vector2i(0x51583aff, 0x4a3c28ff)
		"t34_85": return Vector2i(0x464d2eff, 0x53432cff)
		"is2": return Vector2i(0x3e4630ff, 0x494130ff)
		"kv1": return Vector2i(0x545939ff, 0x564028ff)
		"su85": return Vector2i(0x626548ff, 0x51472bff)
		"ba64": return Vector2i(0x5b5940ff, 0x50442eff)
	return Vector2i.ZERO


func _soviet_turret_profile() -> void:
	var g := _g
	var ts := _turret_size
	var h := ts.y * 0.5
	var outline: Array[Vector2]
	var roof := Vector2(0.90, 0.91)
	var shift := 0.0
	var center := Vector3.DOWN * h
	var shape := ts
	match stats.id:
		"t34_76":
			# 1943 AHM exhibit: compact cast hexagon and rounded cheeks.
			outline = [Vector2(0.19, -0.52), Vector2(0.34, -0.44), Vector2(0.51, -0.20), Vector2(0.49, 0.24), Vector2(0.32, 0.48), Vector2(0.15, 0.49)]
			roof = Vector2(0.91, 0.93)
			shape.y *= 1.06
		"t34_85":
			# Cast cheek, wide middle and the extension under a long, flatter roof.
			outline = [Vector2(0.18, -0.54), Vector2(0.33, -0.48), Vector2(0.46, -0.30), Vector2(0.53, -0.10), Vector2(0.53, 0.21), Vector2(0.46, 0.42), Vector2(0.27, 0.54), Vector2(0, 0.55)]
			roof = Vector2(0.90, 0.95)
			shape.y *= 1.16
			shape.z *= 1.07
			shift = ts.z * 0.04
		"is2":
			# Full cheek and a distinctly short, tucked-in rear.
			outline = [Vector2(0.25, -0.53), Vector2(0.40, -0.45), Vector2(0.50, -0.28), Vector2(0.53, -0.09), Vector2(0.51, 0.16), Vector2(0.47, 0.29), Vector2(0.28, 0.44), Vector2(0, 0.48)]
			roof = Vector2(0.79, 0.88)
			shape.y *= 1.18
			shift = -ts.z * 0.055
		"kv1":
			# Welded 1941 model: broad planar side face and square rear.
			outline = [Vector2(0.32, -0.52), Vector2(0.49, -0.27), Vector2(0.49, 0.40), Vector2(0.38, 0.52)]
			roof = Vector2(0.93, 0.91)
		_: # BA-64: the eight-sided open top is a real feature, not a missing face.
			outline = [Vector2(0.31, -0.50), Vector2(0.51, -0.24), Vector2(0.50, 0.24), Vector2(0.30, 0.49)]
			roof = Vector2(0.76, 0.82)
	g.at(center)
	_p(PAINT, MeshKit.CAST if stats.id in ["t34_76", "t34_85", "is2"] else MeshKit.ARMOR)
	if stats.id in ["t34_76", "t34_85", "is2"]:
		g.soviet_cast_shell(outline, shape, roof, shift)
	else:
		g.plate_shell(outline, shape, roof, shift, stats.id == "ba64")
	var top := center.y + shape.y
	match stats.id:
		"t34_76":
			for side: int in [-1, 1]:
				_soviet_roof_lid(Vector3(side * ts.x * 0.205, top, ts.z * 0.10), 0.255, 0.10)
		"t34_85":
			_cupola(Vector3(-ts.x * 0.25, top, ts.z * 0.19))
			_soviet_roof_lid(Vector3(ts.x * 0.24, top, ts.z * 0.09), 0.23, 0.060)
			_soviet_roof_lid(Vector3(ts.x * 0.05, top, ts.z * 0.38), 0.16, 0.070)
		"is2":
			_cupola(Vector3(-ts.x * 0.31, top, ts.z * 0.09))
			_soviet_roof_lid(Vector3(ts.x * 0.25, top, ts.z * 0.25), 0.25, 0.075)
			_soviet_roof_lid(Vector3(ts.x * 0.08, top, -ts.z * 0.15), 0.15, 0.070)
		"kv1":
			_soviet_roof_lid(Vector3(-ts.x * 0.11, top, ts.z * 0.13), 0.30, 0.080)
			for side: int in [-1, 1]:
				var side_port := Vector3(side * ts.x * 0.477, -h * 0.04, ts.z * 0.24)
				_p(PAINT_DARK, MeshKit.CAST)
				_tube_x(side_port, 0.075 * k, 0.037 * k)
				_p(DARK_METAL, MeshKit.STEEL)
				_tube_x(side_port + Vector3(side * 0.023 * k, 0, 0), 0.031 * k, 0.014 * k)
		"ba64":
			_p(DARK_METAL, MeshKit.STEEL)
			g.at(Vector3(0, -h * 0.82, 0))
			g.box(Vector3(ts.x * 0.73, 0.06 * k, ts.z * 0.65))
			if not _player and not _display_detail:
				_crewman(Vector3(0, -h, ts.z * 0.10))
	var station := 3 if stats.id in ["t34_85", "is2"] else (2 if stats.id == "t34_76" else 1)
	if not (_gallery_material and stats.id == "t34_76"):
		_soviet_panel_insignia(center, shape, roof, shift, outline[station], outline[station + 1])


func _soviet_roof_lid(pos: Vector3, radius: float, height: float) -> void:
	_p(PAINT_DARK, MeshKit.ARMOR)
	_g.at(pos + Vector3.UP * 0.018 * k)
	_g.tube(radius * 1.10 * k, radius * k, 0.04 * k, 14)
	_p(PAINT, MeshKit.CAST)
	_g.at(pos + Vector3.UP * height * 0.62 * k)
	_g.tube(radius * k, radius * 0.91 * k, height * k, 14)
	_p(PAINT_DARK, MeshKit.STEEL)
	_tube_x(pos + Vector3(0, height, radius * 0.79) * k, 0.032 * k, radius * 1.42 * k)


func _soviet_su85_superstructure() -> void:
	var g := _g
	var ts := _turret_size
	# Widen the lower casemate to the deck shoulders, and bring it below the
	# deck line. The front facet is now continuous with the bow rather than
	# an isolated block sitting over the middle of the hull.
	var size := Vector3(_top_half * 2.08, ts.y * 1.18, ts.z * 1.19)
	var origin := Vector3(0.0, deck - ts.y * 0.25, _turret_pos.z - ts.z * 0.05)
	var plan: Array[Vector2] = [Vector2(0.35, -0.55), Vector2(0.53, -0.23), Vector2(0.53, 0.35), Vector2(0.42, 0.48)]
	var roof := Vector2(0.85, 0.80)
	var shift := ts.z * 0.11
	_p(PAINT, MeshKit.ARMOR)
	g.at(origin)
	g.plate_shell(plan, size, roof, shift)
	var roof_y := origin.y + size.y
	_soviet_roof_lid(Vector3(-size.x * 0.23, roof_y, origin.z - 0.03 * ts.z), 0.25, 0.055)
	_soviet_roof_lid(Vector3(size.x * 0.12, roof_y, origin.z + 0.29 * ts.z), 0.24, 0.055)
	# The fixed visual fairing aligns to the original pivot; no weapon node moves.
	_p(PAINT_DARK, MeshKit.CAST)
	g.at(Vector3(0.20 * k, _turret_pos.y + 0.05 * k, _turret_pos.z - ts.z * 0.49))
	g.blob(Vector3(ts.x * 0.16, ts.y * 0.35, ts.z * 0.14), 14, 6)
	_soviet_panel_insignia(origin, size, roof, shift, plan[1], plan[2])


func _soviet_ba64_body() -> void:
	var g := _g
	var w := hull_size.x * 0.49
	var z := hull_size.z
	var f := _front
	var r := _rear
	# Low bonnet, distinct rising windscreen and the high narrow crew shoulder.
	_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3.ZERO)
	g.prism(PackedVector2Array([Vector2(f + 0.18 * k, 0.89 * k), Vector2(f + 0.40 * k, 0.64 * k), Vector2(f + z * 0.36, 0.64 * k), Vector2(r - z * 0.28, 0.64 * k), Vector2(r - 0.15 * k, 0.88 * k), Vector2(r - 0.14 * k, _mid), Vector2(f + 0.24 * k, _mid)]), w * 1.45)
	_p(PAINT, MeshKit.ARMOR)
	g.hexa([
		Vector3(-w * 0.72, _mid - 0.12 * k, f), Vector3(w * 0.72, _mid - 0.12 * k, f), Vector3(w, _mid, r - 0.16 * k), Vector3(-w, _mid, r - 0.16 * k),
		Vector3(-w * 0.65, _mid + 0.18 * k, f + z * 0.22), Vector3(w * 0.65, _mid + 0.18 * k, f + z * 0.22), Vector3(w * 0.84, _mid + 0.20 * k, r - 0.12 * k), Vector3(-w * 0.84, _mid + 0.20 * k, r - 0.12 * k),
	])
	g.at(Vector3(0, _mid + 0.11 * k, f + z * 0.64))
	g.plate_shell([Vector2(0.40, -0.54), Vector2(0.51, -0.25), Vector2(0.50, 0.37), Vector2(0.36, 0.53)], Vector3(w * 1.94, deck - _mid - 0.11 * k, z * 0.67), Vector2(0.71, 0.74), z * 0.058)
	_wheels()
	_p(PAINT_DARK, MeshKit.ARMOR)
	for side: int in [-1, 1]:
		var station := _axle_z(1, 2)
		for j: int in [-1, 0, 1]:
			g.at(Vector3(side * w * 0.89, (1.13 if j == 0 else 1.04) * k, station + j * 0.38 * k), Vector3(j * 0.32, 0, side * -0.16))
			g.box(Vector3(w * 0.49, 0.055 * k, 0.42 * k))
		_p(PAINT_DARK, MeshKit.CAST)
		g.at(Vector3(side * w * 0.31, _mid + (deck - _mid) * 0.59, f + z * 0.44), Vector3(-0.49, 0, 0))
		g.box(Vector3(w * 0.44, 0.17 * k, 0.08 * k))
		_p(Color(0.055, 0.067, 0.065), MeshKit.GLASS)
		g.at(Vector3(side * w * 0.31, _mid + (deck - _mid) * 0.61, f + z * 0.43))
		g.box(Vector3(w * 0.31, 0.04 * k, 0.025 * k))
		_p(PAINT_DARK, MeshKit.ARMOR)
	g.at(Vector3(0, deck, _turret_pos.z))
	g.tube(_turret_size.x * 0.39, _turret_size.x * 0.39, 0.06 * k, 14)
	if not _gallery_material:
		_hull_markings()


func _soviet_panel_insignia(origin: Vector3, size: Vector3, taper: Vector2, shift: float, start: Vector2, end: Vector2) -> void:
	for side: int in [-1, 1]:
		var a := Vector3(side * size.x * start.x, 0, size.z * start.y)
		var b := Vector3(side * size.x * end.x, 0, size.z * end.y)
		var lower := (a + b) * 0.5
		var upper := Vector3(lower.x * taper.x, size.y, lower.z * taper.y + shift)
		var normal := (upper - lower).cross(b - a).normalized() * side
		var horizontal := Vector3.UP.cross(normal).normalized()
		var base := origin + lower.lerp(upper, 0.62) + normal * (0.054 if stats.id == "t34_76" else 0.011) * k
		_g.xf = Transform3D(Basis(horizontal, normal.cross(horizontal), normal), base)
		var scale := minf(a.distance_to(b), size.y)
		if not _gallery_material:
			_marking(scale * 0.57)
			continue
		match stats.id:
			"t34_76":
				_p(Color(0.72, 0.10, 0.065), MeshKit.DECAL)
				_g.star(scale * 0.28)
			"t34_85":
				_soviet_gallery_motto(scale)
			"is2":
				_soviet_karelia_paint_panel(scale)
			"kv1":
				_soviet_gallery_digits("25", scale * 0.63, Vector2(0.18, 0) * scale, Color(0.79, 0.54, 0.17))
			"su85":
				_soviet_gallery_digits("173", scale * 0.42, Vector2.ZERO, Color(0.83, 0.82, 0.70))
			"ba64":
				_p(Color(0.86, 0.86, 0.77), MeshKit.DECAL)
				var d := scale * 0.34
				_soviet_gallery_stroke(Vector2(-d, 0), Vector2(0, d), d * 0.10)
				_soviet_gallery_stroke(Vector2(0, d), Vector2(d, 0), d * 0.10)
				_soviet_gallery_stroke(Vector2(d, 0), Vector2(0, -d), d * 0.10)
				_soviet_gallery_stroke(Vector2(0, -d), Vector2(-d, 0), d * 0.10)
				_soviet_gallery_digits("6", scale * 0.36, Vector2.ZERO, Color(0.86, 0.86, 0.77))


## Outline glyphs composed of plain strokes on the selected face, never sourced pixels.
func _soviet_gallery_digits(label: String, height: float, offset: Vector2, ink: Color) -> void:
	const SEGMENTS = ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgecd", "abc", "abcdefg", "abfgcd"]
	var points := [
		Vector2(-0.25, 0.48), Vector2(0.25, 0.48), Vector2(0.25, 0), Vector2(0.25, -0.48),
		Vector2(-0.25, -0.48), Vector2(-0.25, 0),
	]
	var pairs := [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 5), Vector2i(5, 0), Vector2i(5, 2)]
	_p(ink, MeshKit.DECAL)
	for i in label.length():
		var segments: String = SEGMENTS[label.substr(i, 1).to_int()]
		var mid := offset + Vector2((i - (label.length() - 1) * 0.5) * height * 0.66, 0)
		for j in 7:
			if "abcdefg".substr(j, 1) in segments:
				var p: Vector2i = pairs[j]
				_soviet_gallery_stroke(mid + points[p.x] * height, mid + points[p.y] * height, height * 0.075)


func _soviet_gallery_motto(scale: float) -> void:
	# Hand-painted Debrecen inscription as a compact set of Cyrillic strokes.
	_p(Color(0.88, 0.87, 0.77), MeshKit.DECAL)
	var star_frame := _g.xf
	_g.xf = star_frame * Transform3D(Basis.IDENTITY, Vector3(-scale * 0.56, 0, 0))
	_g.star(scale * 0.09)
	_g.xf = star_frame
	_soviet_gallery_letters("ОТ ОТЦА ШУЛЬГИ", Vector2(0.07, 0.15) * scale, scale * 0.225)
	_soviet_gallery_letters("СЫНУ КИСЕНКО", Vector2(0.08, -0.15) * scale, scale * 0.225)


func _soviet_karelia_paint_panel(scale: float) -> void:
	# The Karelia illustration carries a broad irregular off-white panel.
	_p(Color(0.77, 0.77, 0.71), MeshKit.DECAL)
	for i in 7:
		var x := (-0.50 + i * 0.105) * scale
		var variation := float((i * 3) % 4) * 0.013
		_soviet_gallery_stroke(Vector2(x, -0.15 * scale), Vector2(x + 0.008 * scale, (0.03 + variation) * scale), 0.116 * scale)


func _soviet_gallery_letters(label: String, origin: Vector2, height: float) -> void:
	const GLYPHS = {
		"О": "abcda", "Т": "ab ef", "Ц": "adcb ci", "А": "deb gh", "Ш": "adcb ef", "У": "afx bc",
		"Л": "deb bc", "Ь": "adgchd", "Г": "dab", "И": "adbc", "С": "badc", "Ы": "adgfd bc",
		"Н": "ad gh bc", "К": "ad bg gc", "Е": "badc gh",
	}
	const POINTS = {
		"a": Vector2(-0.25, 0.5), "b": Vector2(0.25, 0.5), "c": Vector2(0.25, -0.5), "d": Vector2(-0.25, -0.5),
		"e": Vector2(0, 0.50), "f": Vector2(0, -0.50), "g": Vector2(-0.25, 0), "h": Vector2(0.25, 0),
		"i": Vector2(0.33, -0.60), "x": Vector2(0.06, 0.05),
	}
	for i in label.length():
		var glyph: String = GLYPHS.get(label.substr(i, 1), "")
		var mid := origin + Vector2((i - (label.length() - 1) * 0.5) * height * 0.38, 0)
		var prev := ""
		for j in glyph.length():
			var next := glyph.substr(j, 1)
			if prev != "" and next != " ":
				var a: Vector2 = POINTS[prev]
				var b: Vector2 = POINTS[next]
				_soviet_gallery_stroke(mid + a * Vector2(height * 0.60, height), mid + b * Vector2(height * 0.60, height), height * 0.055)
			prev = "" if next == " " else next


func _soviet_gallery_stroke(a: Vector2, b: Vector2, width: float) -> void:
	var saved := _g.xf
	var direction := b - a
	var middle := (a + b) * 0.5
	var rot := Basis(Vector3.BACK, direction.angle())
	_g.xf = saved * Transform3D(rot, Vector3(middle.x, middle.y, 0.002 * k))
	_g.rect(Vector2(direction.length(), width))
	_g.xf = saved

static func trim_caches() -> void:
	PerformanceProfile.trim_cache(_cache, 16)
