class_name Ship
extends Destructible
## Barco pequeño en la rada: un transporte costero o una cañonera. Se le dispara como a
## cualquier objetivo; cuando zarpa sigue su derrota hacia mar abierto y, si llega al final,
## escapa. Al destruirlo arde, se escora y se hunde de popa. La cañonera responde con su
## cañón automático cuando tiene al jugador a tiro.

signal escaped(ship: Ship)
## Una parte del buque de guerra ha quedado destruida (torreta, chimenea…).
signal part_destroyed(part_name: String)

enum Kind { TRANSPORT, GUNBOAT, MERCHANT, WARSHIP }

const MerchantModel := preload("res://entities/props/merchant_model.gd")
## Buque de guerra 3D detallado (MerchantModel.build_warship): dos mallas
## fusionadas + una por torreta, construido una sola vez al crearlo.

const HULL_DARK := Color(0.14, 0.15, 0.17)
const HULL_RED := Color(0.38, 0.12, 0.1)
const GREY := Color(0.44, 0.47, 0.5)
const WHITE := Color(0.78, 0.78, 0.74)
const WOOD := Color(0.42, 0.32, 0.2)
const SINK_TIME: float = 17.0
## Cañón automático de la cañonera: alcance (m), segundos entre ráfagas y disparos por ráfaga.
const GUN_RANGE: float = 300.0
const GUN_PAUSE: float = 3.6
const GUN_BURST: int = 5
const GUN_DAMAGE: float = 3.0
const SHELL := preload("res://entities/projectiles/shell.tscn")

var kind: int = Kind.TRANSPORT
## Derrota: puntos (x, z) por los que pasa hasta salir a mar abierto.
var course: PackedVector2Array = PackedVector2Array()
var speed: float = 3.0
var sailing: bool = false
## A quién dispara la cañonera.
var target: Tank
var has_escaped: bool = false
var hold_for_retry := false
var berth_pose := Transform3D.IDENTITY

var _model: Node3D
var _turrets: Array[Node3D] = []
var _turret_yaw: float = 0.0
var _searchlights: Array[Node3D] = []
var _night: bool = false
var _damage_smoke_due: float = 0.0
## Daño por partes del buque de guerra (Pablo: barco grande, que se note ir
## destruyendo sus partes). La vida total (2400) se reparte entre torretas,
## superestructura, chimeneas, mástiles y casco por zonas; cada impacto cae
## en la parte más cercana al punto de impacto, se ennegrece, arde y al
## perder su vida se deforma o cae. Sin torretas no hay salva.
var _parts: Array[Dictionary] = []
var _part_smoke_due: float = 0.0
var _hull_list: float = 0.0
var _wake: MeshInstance3D
var _moorings: Node3D
var _leg: int = 0
var _leg_from: Vector2 = Vector2.INF
var _clock: float = 0.0
var _sink: float = -1.0
var _list_side: float = 1.0
var _smoke_due: float = 0.0
var _gun_wait: float = 2.0
var _burst_left: int = 0
var _burst_due: float = 0.0
var _muzzle: Vector3
var _length: float = 38.0


static func make(ship_kind: int) -> Ship:
	var ship := Ship.new()
	ship.kind = ship_kind
	ship._build()
	return ship


func _build() -> void:
	_model = Node3D.new()
	add_child(_model)
	debris_color = Color(0.4, 0.42, 0.45)
	if kind == Kind.WARSHIP:
		# Buque de guerra de Supervivencia Puerto: acorazado 3D detallado fondeado
		# de costado. Su amenaza es la salva naval del modo, no el cañón
		# automático: target queda nulo. Se construye UNA vez, aquí.
		_length = 74.0
		max_health = 2400.0
		size_hint = 9.0
		_turrets = MerchantModel.build_warship(_model)
		# Lejos en la rada: sin sombras propias, que no se leen y cuestan en móvil.
		for node in _model.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_build_searchlights()
		_build_parts()
		_muzzle = Vector3(19.0, 7.2, 8.0)
		_hit_box(Vector3(72.0, 6.5, 10.5), Vector3(0.0, -1.2, 0.0))
		_hit_box(Vector3(36.0, 11.0, 9.0), Vector3(-2.0, 3.4, 0.0))
	elif kind == Kind.GUNBOAT:
		_length = 46.0
		max_health = 240.0
		size_hint = 7.0
		_piece(Vector3(46.0, 3.4, 6.6), Vector3(0.0, -0.9, 0.0), GREY.darkened(0.12))
		_piece(Vector3(5.0, 3.0, 4.4), Vector3(25.0, -0.7, 0.0), GREY.darkened(0.12))
		_piece(Vector3(13.0, 2.6, 5.0), Vector3(-2.0, 2.5, 0.0), GREY)
		_piece(Vector3(5.0, 2.2, 4.2), Vector3(1.5, 5.1, 0.0), GREY.lightened(0.06))
		_tube(1.0, 3.6, Vector3(-5.0, 5.1, 0.0), GREY.darkened(0.25))
		_piece(Vector3(0.3, 9.0, 0.3), Vector3(2.5, 7.3, 0.0), HULL_DARK)
		# Cañón de proa y montaje automático a popa.
		_piece(Vector3(2.6, 1.5, 2.6), Vector3(13.0, 2.5, 0.0), GREY.darkened(0.2))
		_piece(Vector3(4.6, 0.36, 0.36), Vector3(16.0, 3.2, 0.0), HULL_DARK)
		_piece(Vector3(2.0, 1.2, 2.0), Vector3(-14.0, 2.5, 0.0), GREY.darkened(0.2))
		_piece(Vector3(2.4, 0.3, 0.9), Vector3(-15.4, 3.4, 0.0), HULL_DARK)
		_muzzle = Vector3(-15.0, 3.8, 0.0)
		_hit_box(Vector3(50.0, 5.0, 6.8), Vector3(1.0, 0.0, 0.0))
		_hit_box(Vector3(14.0, 5.0, 5.0), Vector3(-1.0, 4.8, 0.0))
	elif kind == Kind.MERCHANT:
		_length = 52.0
		max_health = 260.0
		size_hint = 6.0
		MerchantModel.build(_model)
		_merchant_collision()
	else:
		_length = 38.0
		max_health = 150.0
		size_hint = 6.0
		_piece(Vector3(36.0, 4.4, 7.4), Vector3(0.0, -1.2, 0.0), HULL_DARK)
		_piece(Vector3(36.2, 1.0, 7.5), Vector3(0.0, -1.3, 0.0), HULL_RED)
		_piece(Vector3(4.0, 3.8, 5.0), Vector3(19.6, -0.8, 0.0), HULL_DARK)
		# Bodega con su escotilla y los puntales de carga; puente y chimenea a popa.
		_piece(Vector3(11.0, 0.7, 4.6), Vector3(4.0, 3.2, 0.0), WOOD)
		_piece(Vector3(0.35, 8.0, 0.35), Vector3(11.5, 3.2, 0.0), WOOD.darkened(0.3))
		_piece(Vector3(8.0, 0.25, 0.25), Vector3(8.0, 8.4, 0.0), WOOD.darkened(0.3))
		_piece(Vector3(8.0, 3.0, 6.0), Vector3(-11.0, 3.2, 0.0), WHITE)
		_piece(Vector3(4.6, 2.2, 4.6), Vector3(-10.0, 6.2, 0.0), WHITE.darkened(0.06))
		_tube(1.2, 4.4, Vector3(-13.5, 6.2, 0.0), HULL_DARK)
		_tube(1.25, 0.9, Vector3(-13.5, 8.6, 0.0), HULL_RED)
		_hit_box(Vector3(40.0, 5.6, 7.6), Vector3(1.0, 0.0, 0.0))
		_hit_box(Vector3(9.0, 5.4, 6.2), Vector3(-11.0, 5.4, 0.0))
	# Estela: una lengua de espuma a popa que solo se ve cuando navega.
	var foam := PlaneMesh.new()
	foam.size = Vector2(_length * 0.9, 5.0)
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.9, 0.95, 0.96, 0.45)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wake = MeshInstance3D.new()
	_wake.mesh = foam
	_wake.material_override = foam_mat
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.position = Vector3(-_length * 0.85, 0.12, 0.0)
	_wake.visible = false
	add_child(_wake)
	_list_side = 1.0 if randf() < 0.5 else -1.0


## Tres focos de noche hacia la orilla, barriendo despacio. Conos translúcidos
## baratos + SpotLight3D sin sombras; de día, apagados y ocultos.
func _build_searchlights() -> void:
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = preload("res://shaders/searchlight_cone.gdshader")
	cone_mat.set_shader_parameter("strength", 0.07)
	# Lentes sobre los tambores de foco del modelo: puente, caseta y mástil de popa.
	var lens_at := [Vector3(10.5, 12.6, 3.6), Vector3(-1.0, 9.6, 4.3), Vector3(-13.9, 16.95, 1.5)]
	for i in 3:
		var pivot := Node3D.new()
		pivot.name = "FocoBuque%d" % i
		pivot.position = lens_at[i]
		pivot.set_meta("phase", float(i) * 2.1)
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.94, 0.78)
		spot.light_energy = 9.0  # tenues (Pablo): que no molesten
		spot.spot_range = 210.0
		spot.spot_angle = 6.5
		spot.spot_attenuation = 0.55
		spot.shadow_enabled = false
		pivot.add_child(spot)
		var cone := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.55
		shape.bottom_radius = 11.0
		shape.height = 150.0
		shape.radial_segments = 20
		shape.rings = 4
		shape.cap_top = false
		shape.cap_bottom = false
		cone.mesh = shape
		cone.material_override = cone_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Eje del cilindro (Y) alineado con el eje del foco (-Z local).
		cone.rotation.x = PI * 0.5
		cone.position.z = -75.0
		pivot.add_child(cone)
		# Núcleo interior más estrecho y denso: caída suave, sin bloque amarillo.
		var core := MeshInstance3D.new()
		var core_shape := CylinderMesh.new()
		core_shape.top_radius = 0.3
		core_shape.bottom_radius = 5.5
		core_shape.height = 150.0
		core_shape.radial_segments = 20
		core_shape.rings = 4
		core_shape.cap_top = false
		core_shape.cap_bottom = false
		core.mesh = core_shape
		var core_mat := ShaderMaterial.new()
		core_mat.shader = preload("res://shaders/searchlight_cone.gdshader")
		core_mat.set_shader_parameter("strength", 0.10)
		core.material_override = core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.rotation.x = PI * 0.5
		core.position.z = -75.0
		pivot.add_child(core)
		# Lente brillante: se ve de dónde sale cada haz.
		var lens := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.6
		ball.height = 1.2
		ball.radial_segments = 12
		ball.rings = 6
		lens.mesh = ball
		var lens_mat := StandardMaterial3D.new()
		lens_mat.albedo_color = Color(1.0, 0.93, 0.74)
		lens_mat.emission_enabled = true
		lens_mat.emission = Color(1.0, 0.9, 0.66)
		lens_mat.emission_energy_multiplier = 1.2
		lens.material_override = lens_mat
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(lens)
		pivot.visible = false
		_model.add_child(pivot)
		_searchlights.append(pivot)


## Partes dañables con su vida (suman los 2400 del buque), centro local para
## atribuir impactos y nodo visual que se ennegrece/deforma al caer.
func _build_parts() -> void:
	_parts.clear()
	var turret_names := ["TORRETA DE PROA", "TORRETA DE PROA ALTA",
		"TORRETA DE POPA ALTA", "TORRETA DE POPA"]
	for i in _turrets.size():
		_add_part("turret_%d" % i, turret_names[i], 225.0,
			_turrets[i].position + Vector3(0.0, 1.6, 1.5), 6.5, _turrets[i])
	_add_part("super", "SUPERESTRUCTURA", 375.0, Vector3(2.0, 8.2, 0.0), 11.0,
		_model.get_node_or_null("WarshipSuper"))
	_add_part("funnel_a", "CHIMENEA DE PROA", 185.0, Vector3(0.2, 10.2, 0.0), 6.0,
		_model.get_node_or_null("WarshipFunnelA"))
	_add_part("funnel_b", "CHIMENEA DE POPA", 185.0, Vector3(-7.8, 10.2, 0.0), 6.0,
		_model.get_node_or_null("WarshipFunnelB"))
	_add_part("mast_a", "MÁSTIL DE PROA", 145.0, Vector3(14.2, 14.5, 0.0), 9.0,
		_model.get_node_or_null("WarshipMastA"))
	_add_part("mast_b", "MÁSTIL DE POPA", 145.0, Vector3(-13.8, 14.5, 0.0), 9.0,
		_model.get_node_or_null("WarshipMastB"))
	_add_part("hull_bow", "CASCO DE PROA", 155.0, Vector3(24.0, 2.0, 3.5), 13.0, null)
	_add_part("hull_mid", "CASCO CENTRAL", 155.0, Vector3(0.0, 2.0, 4.5), 13.0, null)
	_add_part("hull_stern", "CASCO DE POPA", 155.0, Vector3(-24.0, 2.0, 3.5), 13.0, null)


func _add_part(id: String, part_name: String, hp: float, center: Vector3,
		radius: float, node: Node3D) -> void:
	_parts.append({"id": id, "name": part_name, "max": hp, "hp": hp,
		"center": center, "radius": radius, "node": node, "gone": false})


func part_health(id: String) -> float:
	for part in _parts:
		if part["id"] == id:
			return float(part["hp"])
	return 0.0


func parts_alive() -> int:
	var n: int = 0
	for part in _parts:
		if not bool(part["gone"]):
			n += 1
	return n


func turrets_alive() -> int:
	var n: int = 0
	for part in _parts:
		if str(part["id"]).begins_with("turret") and not bool(part["gone"]):
			n += 1
	return n


## Sin torretas vivas el buque ya no puede soltar la salva naval.
func can_salvo() -> bool:
	return kind != Kind.WARSHIP or turrets_alive() > 0


## Impacto en el buque: el daño cae en la parte más cercana al punto dado
## (o en una viva al azar si no hay punto), con desbordamiento a la siguiente
## parte viva. La vida total la sigue llevando Destructible.
func _damage_part(amount: float, point: Vector3) -> void:
	if _parts.is_empty() or amount <= 0.0:
		return
	var local: Vector3 = global_transform.affine_inverse() * point \
		if point != Vector3.ZERO else Vector3.INF
	var order: Array[Dictionary] = _parts.duplicate()
	if local == Vector3.INF:
		order.shuffle()
	else:
		order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return local.distance_to(a["center"]) / float(a["radius"]) \
				< local.distance_to(b["center"]) / float(b["radius"]))
	var left: float = amount
	for part in order:
		if left <= 0.0:
			break
		if bool(part["gone"]):
			continue
		var dealt: float = minf(left, float(part["hp"]))
		part["hp"] = float(part["hp"]) - dealt
		left -= dealt
		_refresh_part_look(part)
		if float(part["hp"]) <= 0.0 and not bool(part["gone"]):
			part["gone"] = true
			_wreck_part(part)
			part_destroyed.emit(str(part["name"]))


## Ennegrecido progresivo de la parte tocada (overlay oscuro sobre su malla).
func _refresh_part_look(part: Dictionary) -> void:
	var node: Node3D = part["node"]
	if node == null or not is_instance_valid(node):
		return
	var frac: float = clampf(float(part["hp"]) / float(part["max"]), 0.0, 1.0)
	if frac >= 0.85:
		return
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.03, 0.03, lerpf(0.72, 0.18, frac))
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh_node in node.find_children("*", "MeshInstance3D", true, false):
		(mesh_node as MeshInstance3D).material_overlay = dark
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = dark


## Parte destruida: se deforma o cae, con explosión y fuego localizado.
func _wreck_part(part: Dictionary) -> void:
	var at: Vector3 = global_transform * (part["center"] as Vector3)
	Fx.on(self).fuel_blast(at, 1.1)
	Fx.on(self).flame(at, Vector3.ZERO, 4.5, 2.2)
	Fx.on(self).black_smoke(at, Vector3(0.3, 5.5, 0.0), 5.0, 7.0)
	Sfx.play_at(self, Sfx.EXPLOSION, at, 7.0, 0.85)
	var id: String = str(part["id"])
	var node: Node3D = part["node"]
	if id.begins_with("turret") and node != null and is_instance_valid(node):
		# Torreta reventada: torcida, hundida y con los cañones caídos.
		node.rotation.z = 0.22
		node.rotation.x = 0.30
		node.scale.y = 0.68
		node.position.y -= 0.5
	elif id.begins_with("funnel") and node != null and is_instance_valid(node):
		# Chimenea caída: queda el tocón ennegrecido echando humo.
		node.visible = false
		_wreck_stump((part["center"] as Vector3) + Vector3(0.0, -3.4, 0.0), 1.35, 2.6)
	elif id.begins_with("mast") and node != null and is_instance_valid(node):
		# Mástil partido: desaparece la celosía y queda el muñón inclinado.
		node.visible = false
		_wreck_stump(Vector3((part["center"] as Vector3).x, 3.7, 0.0), 0.32, 5.5, 0.5)
	elif id == "super" and node != null and is_instance_valid(node):
		node.scale.y = 0.84
		node.rotation.z = 0.035
	elif id.begins_with("hull"):
		# Boquete en el casco: mancha negra en el costado y escora creciente.
		_hull_list = minf(_hull_list + 0.035, 0.11)
		var patch := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(11.0, 4.2)
		patch.mesh = quad
		var patch_mat := StandardMaterial3D.new()
		patch_mat.albedo_color = Color(0.02, 0.02, 0.02, 0.82)
		patch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		patch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		patch.material_override = patch_mat
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center: Vector3 = part["center"]
		patch.position = Vector3(center.x, 2.1, 5.65)
		_model.add_child(patch)
	_refresh_part_look(part)


func _wreck_stump(base: Vector3, radius: float, height: float, tilt: float = 0.14) -> void:
	var stump := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius * 0.82
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 10
	stump.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.09)
	mat.roughness = 0.95
	stump.material_override = mat
	stump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stump.position = base + Vector3(0.0, height * 0.5, 0.0)
	stump.rotation.z = tilt
	_model.add_child(stump)


func set_night(on: bool) -> void:
	_night = on
	for pivot in _searchlights:
		pivot.visible = on and not is_destroyed


## Fogonazos en las bocas de las torretas cuando sale la salva naval, y las
## torretas giran hacia la zona marcada.
func salvo_flash(target: Vector3 = Vector3.INF) -> void:
	if target != Vector3.INF:
		var local: Vector3 = global_transform.affine_inverse() * target
		_turret_yaw = clampf(atan2(local.x, local.z), -1.15, 1.15)
	var fx: Fx = Fx.on(self)
	for i in _turrets.size():
		var turret: Node3D = _turrets[i]
		if not is_instance_valid(turret) or part_health("turret_%d" % i) <= 0.0:
			continue
		for dx in [-1.05, 1.05]:
			var at: Vector3 = turret.global_transform * Vector3(dx, 2.45, 10.2)
			fx.pop(at, 2.4)
		fx.light(turret.global_transform * Vector3(0.0, 2.45, 10.2),
			Color(1.0, 0.72, 0.38), 6.0, 42.0, 0.35)


func take_hit(amount: float, source: Node = null, point: Vector3 = Vector3.ZERO) -> void:
	if kind == Kind.WARSHIP and not is_destroyed:
		_damage_part(amount, point)
	super.take_hit(amount, source, point)
	if kind == Kind.WARSHIP and not is_destroyed:
		# Humo negro donde le han dado: el daño se ve en el casco.
		var at: Vector3 = point if point != Vector3.ZERO else global_position + Vector3.UP * 6.0
		Fx.on(self).black_smoke(at, Vector3(0.4, 5.0, 0.0), 4.5, 6.0)
		Fx.on(self).flame(at, Vector3.ZERO, 3.0, 1.4)


func _update_warship(delta: float) -> void:
	# Las torretas vivas siguen despacio el rumbo de la última salva.
	for i in _turrets.size():
		var turret: Node3D = _turrets[i]
		if is_instance_valid(turret) and part_health("turret_%d" % i) > 0.0:
			turret.rotation.y = rotate_toward(turret.rotation.y, _turret_yaw, delta * 0.55)
	# Humo y llamas localizados en las partes tocadas: se ve el progreso.
	_part_smoke_due += delta
	if _part_smoke_due >= 0.45:
		_part_smoke_due = 0.0
		for part in _parts:
			var frac: float = clampf(float(part["hp"]) / float(part["max"]), 0.0, 1.0)
			if frac < 0.65 and randf() < 0.75:
				var at: Vector3 = global_transform * ((part["center"] as Vector3)
					+ Vector3(randf_range(-1.5, 1.5), randf_range(0.0, 1.5), 1.0))
				Fx.on(self).black_smoke(at, Vector3(randf_range(-0.4, 0.4), randf_range(4.0, 6.0), 0.0),
					randf_range(2.8, 4.6), randf_range(4.0, 6.5))
				if frac < 0.35:
					Fx.on(self).flame(at, Vector3.ZERO, randf_range(2.4, 3.8), 1.3)
	# Humo continuo cuando va tocado (menos del 60 % de vida).
	if health < max_health * 0.6:
		_damage_smoke_due += delta * 1.6
		while _damage_smoke_due >= 1.0:
			_damage_smoke_due -= 1.0
			var at: Vector3 = global_transform * Vector3(randf_range(-18.0, 16.0), randf_range(6.0, 11.0), 1.5)
			Fx.on(self).black_smoke(at, Vector3(randf_range(-0.5, 0.5), randf_range(4.0, 6.5), 0.0), randf_range(3.5, 5.5), randf_range(5.0, 7.0))
	if not _night:
		return
	# Barrido lento de los focos sobre la orilla (+Z local, hacia la costa).
	for pivot in _searchlights:
		var phase: float = float(pivot.get_meta("phase", 0.0))
		var sweep: float = sin(_clock * 0.16 + phase) * 46.0
		# El SpotLight3D apunta a -Z: giro de media vuelta para mirar a la costa
		# (+Z local), inclinado hacia abajo y barriendo en horizontal.
		pivot.rotation = Vector3(-atan2(13.0, 150.0), PI + atan2(sweep, 150.0), 0.0)


func _piece(size: Vector3, base: Vector3, color: Color) -> void:
	var mesh := VectorMaterials.make_box(size, color, 0, 2.0)
	mesh.position = base + Vector3(0.0, size.y * 0.5, 0.0)
	_model.add_child(mesh)


func _tube(radius: float, height: float, base: Vector3, color: Color) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 10
	shape.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.material_override = mat
	mesh.position = base + Vector3(0.0, height * 0.5, 0.0)
	_model.add_child(mesh)


func _hit_box(size: Vector3, base: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = base + Vector3(0.0, size.y * 0.5, 0.0)
	add_child(shape)


## The anchors are in ship-local coordinates; ropes release when the merchant sinks.
func tie_to_quay(stern_bollard: Vector3, bow_bollard: Vector3) -> void:
	_moorings = Node3D.new()
	add_child(_moorings)
	MerchantModel.mooring_lines(_moorings, stern_bollard, bow_bollard)


## Docked freighter: a tapered, low hull instead of an invisible blocking cuboid.
func _merchant_collision() -> void:
	var vertices := PackedVector3Array()
	for station in MerchantModel.STATIONS:
		for side in [-1.0, 1.0]:
			vertices.append(Vector3(station.x * 0.94, -1.95, station.y * side * 0.47))
			vertices.append(Vector3(station.x, 0.0, station.y * side))
			vertices.append(Vector3(station.x, station.z, station.w * side))
	var convex := ConvexPolygonShape3D.new()
	convex.points = vertices
	var hit := CollisionShape3D.new()
	hit.shape = convex
	add_child(hit)
	_hit_box(Vector3(8.7, 1.8, 6.35), Vector3(-3.0, 2.95, 0.0))
	_hit_box(Vector3(5.5, 1.0, 5.8), Vector3(-2.2, 4.66, 0.0))


func refresh_highlight() -> void:
	if kind != Kind.MERCHANT and kind != Kind.WARSHIP:
		super.refresh_highlight()
		return
	var hull := _model.get_node_or_null(
		"WarshipHull" if kind == Kind.WARSHIP else "MerchantHull") as MeshInstance3D
	if hull != null:
		hull.material_overlay = VectorMaterials.outline(VectorMaterials.OBJECTIVE_OUTLINE, 0.04, 1.35) 			if objective_name != "" and GameSettings.highlight_objectives and not is_destroyed else null


## Proa hacia `heading` (x, z). El modelo tiene la proa en +X.
func face(heading: Vector2) -> void:
	if heading.length_squared() > 0.0001:
		rotation.y = atan2(-heading.y, heading.x)


func _process(delta: float) -> void:
	_clock += delta
	if _sink >= 0.0:
		_go_down(delta)
		return
	if kind == Kind.MERCHANT:
		return
	# Cabeceo y balanceo de la mar.
	_model.position.y = sin(_clock * 0.9 + position.x * 0.05) * 0.12
	_model.rotation.x = sin(_clock * 0.7 + position.z * 0.03) * 0.025 + _hull_list
	_model.rotation.z = sin(_clock * 0.55) * 0.012
	if sailing:
		_sail(delta)
	if kind == Kind.WARSHIP:
		_update_warship(delta)
	elif kind == Kind.GUNBOAT:
		_shoot(delta)


func return_to_berth() -> void:
	transform = berth_pose
	_leg = 0
	_leg_from = Vector2.INF
	has_escaped = false
	sailing = true
	collision_layer = Tank.LAYER_WORLD
	add_to_group(&"radar_marks")
	show()
	set_process(true)


func _sail(delta: float) -> void:
	_wake.visible = true
	if _leg >= course.size():
		sailing = false
		has_escaped = true
		collision_layer = 0
		remove_from_group(&"radar_marks")
		escaped.emit(self)
		if hold_for_retry:
			hide()
			set_process(false)
		else:
			queue_free()
		return
	var here := Vector2(position.x, position.z)
	if _leg_from == Vector2.INF:
		_leg_from = here
	var to: Vector2 = course[_leg] - here
	# Punto alcanzado: al llegar a él o al rebasarlo (vira despacio y puede pasar de largo).
	if to.length() < 6.0 or to.dot(course[_leg] - _leg_from) <= 0.0:
		_leg_from = course[_leg]
		_leg += 1
		return
	var heading: Vector2 = to.normalized()
	# Vira despacio hacia el rumbo.
	var bow := Vector2(cos(rotation.y), -sin(rotation.y))
	face(bow.slerp(heading, clampf(delta * 0.35, 0.0, 1.0)))
	bow = Vector2(cos(rotation.y), -sin(rotation.y))
	position += Vector3(bow.x, 0.0, bow.y) * speed * delta


## Ráfagas del cañón automático contra el jugador, con mucha dispersión: hostigan, no fulminan.
func _shoot(delta: float) -> void:
	if _burst_left > 0:
		_burst_due -= delta
		if _burst_due <= 0.0:
			_burst_due = 0.24
			_burst_left -= 1
			_fire()
		return
	_gun_wait -= delta
	if _gun_wait > 0.0:
		return
	_gun_wait = GUN_PAUSE * randf_range(0.8, 1.3)
	if is_instance_valid(target) and not target.is_destroyed and target.global_position.distance_to(global_position) < GUN_RANGE:
		_burst_left = GUN_BURST
		# Una ráfaga del cañón automático (dura lo que tardan en salir los disparos).
		Sfx.play_at(self, Sfx.AA_BURST, global_transform * _muzzle, 7.0, 1.0)


func _fire() -> void:
	if not is_instance_valid(target):
		return
	var from: Vector3 = global_transform * _muzzle
	var aim: Vector3 = target.global_position + Vector3.UP * 1.4 + Vector3(randf_range(-5.0, 5.0), randf_range(-1.0, 2.5), randf_range(-5.0, 5.0))
	var scene: Node = get_tree().current_scene
	var shell: Projectile = Projectile.acquire(SHELL, scene if scene != null else get_tree().root)
	shell.launch(from, (aim - from).normalized() * 190.0, GUN_DAMAGE, self, [], GameMode.ENEMY_TEAM)
	Fx.on(self).pop(from, 0.7)


func _destroy() -> void:
	is_destroyed = true
	set_night(false)
	refresh_highlight()
	collision_layer = 0
	sailing = false
	_wake.visible = false
	if is_instance_valid(_moorings):
		_moorings.hide()
	var center: Vector3 = global_position + Vector3.UP * 3.0
	Fx.on(self).fuel_blast(center, 2.2)
	Sfx.play_at(self, Sfx.EXPLOSION, center, 9.0, 0.75)
	destroyed.emit(self)
	remove_from_group(&"radar_marks")
	_sink = 0.0


## Arde, se escora y se va a pique de popa.
func _go_down(delta: float) -> void:
	_sink += delta
	var t: float = _sink / SINK_TIME
	var fx: Fx = Fx.on(self)
	_smoke_due += delta * lerpf(6.0, 2.0, t)
	while _smoke_due >= 1.0:
		_smoke_due -= 1.0
		var at: Vector3 = global_transform * Vector3(randf_range(-_length * 0.35, _length * 0.3), randf_range(2.0, 5.0), randf_range(-2.0, 2.0))
		fx.black_smoke(at, Vector3(randf_range(-0.6, 0.6), randf_range(4.0, 7.0), randf_range(-0.6, 0.6)), randf_range(3.5, 6.5), randf_range(5.0, 8.0))
		if t < 0.7:
			fx.flame(at, Vector3.ZERO, randf_range(2.5, 4.5), 1.2)
	var lean: float = smoothstep(0.0, 0.55, t)
	if kind == Kind.WARSHIP:
		# Acorazado: escora fuerte y se hunde de popa bajo el agua.
		_model.rotation.x = _list_side * lean * 0.42
		_model.rotation.z = lean * 0.24
		_model.position.y = -smoothstep(0.2, 1.0, t) * 16.0
	else:
		_model.rotation.x = _list_side * lean * 0.5
		_model.rotation.z = lean * 0.26
		_model.position.y = -smoothstep(0.25, 1.0, t) * (19.0 if kind == Kind.MERCHANT else 9.5)
	if _sink >= SINK_TIME:
		# Lo último, un borbollón de espuma donde estaba.
		fx.shell_water(global_position, 2.2)
		Sfx.play_at(self, Sfx.SPLASH, global_position, 8.0, 0.8)
		queue_free()
