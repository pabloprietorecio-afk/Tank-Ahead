class_name Ship
extends Destructible
## Barco pequeño en la rada: un transporte costero o una cañonera. Se le dispara como a
## cualquier objetivo; cuando zarpa sigue su derrota hacia mar abierto y, si llega al final,
## escapa. Al destruirlo arde, se escora y se hunde de popa. La cañonera responde con su
## cañón automático cuando tiene al jugador a tiro.

signal escaped(ship: Ship)

enum Kind { TRANSPORT, GUNBOAT, MERCHANT, WARSHIP }

const MerchantModel := preload("res://entities/props/merchant_model.gd")
## Buque de guerra como imagen (impostor): acorazado de costado recortado, fondo
## transparente. A la distancia de la rada se lee mejor que el modelo de cajas y
## cuesta un solo plano. Proa a la derecha (+X), como el resto de barcos.
## La imagen va en base64 en warship_image_data.gd (ver ese archivo).
const WARSHIP_SIZE := Vector2(74.0, 21.6)
## Sin preload: el script de la imagen (base64 grande) se carga solo al crear
## el buque, para que el arranque de la app no lo toque.
static var _warship_texture: ImageTexture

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
var _impostor: MeshInstance3D
var _searchlights: Array[Node3D] = []
var _night: bool = false
var _damage_smoke_due: float = 0.0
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
		# Buque de guerra de Supervivencia Puerto: imagen de acorazado de costado
		# (un plano mirando a la costa). Su amenaza es la salva naval del modo, no
		# el cañón automático: target queda nulo. Se construye UNA vez, aquí.
		_length = 74.0
		max_health = 2400.0
		size_hint = 9.0
		_build_warship_impostor()
		_muzzle = Vector3(15.0, 5.2, 1.5)
		_hit_box(Vector3(70.0, 6.0, 9.0), Vector3(0.0, -1.0, 0.0))
		_hit_box(Vector3(34.0, 10.0, 7.0), Vector3(-4.0, 3.0, 0.0))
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


static func _get_warship_texture() -> ImageTexture:
	if _warship_texture == null:
		var data_script: GDScript = load("res://entities/props/warship_image_data.gd")
		var img := Image.new()
		var err: Error = img.load_png_from_buffer(
			Marshalls.base64_to_raw(String(data_script.get_script_constant_map().get("PNG_B64", ""))))
		if err != OK or img.is_empty():
			push_error("Buque-imagen: no se pudo decodificar el PNG (%s)" % err)
			return null
		img.generate_mipmaps()
		_warship_texture = ImageTexture.create_from_image(img)
	return _warship_texture


## Plano con la imagen del acorazado, mirando a la costa (+Z local). Material
## sombreado para que la noche lo oscurezca como al resto de la escena; recorte
## alfa para no pelearse en orden de dibujo con el mar ni la espuma.
func _build_warship_impostor() -> void:
	var quad := QuadMesh.new()
	quad.size = WARSHIP_SIZE
	quad.orientation = PlaneMesh.FACE_Z
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_warship_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.32
	mat.roughness = 0.92
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_impostor = MeshInstance3D.new()
	_impostor.name = "BuqueImagen"
	_impostor.mesh = quad
	_impostor.material_override = mat
	_impostor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Línea de flotación en el agua: la base de la imagen queda a ras del mar.
	_impostor.position = Vector3(0.0, WARSHIP_SIZE.y * 0.5 - 0.7, 0.0)
	_model.add_child(_impostor)
	_build_searchlights()


## Tres focos de noche hacia la orilla, barriendo despacio. Conos translúcidos
## baratos + SpotLight3D sin sombras; de día, apagados y ocultos.
func _build_searchlights() -> void:
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = preload("res://shaders/searchlight_cone.gdshader")
	for i in 3:
		var pivot := Node3D.new()
		pivot.name = "FocoBuque%d" % i
		pivot.position = Vector3(-14.0 + float(i) * 14.0, 13.5 + (2.5 if i == 1 else 0.0), 1.2)
		pivot.set_meta("phase", float(i) * 2.1)
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.94, 0.78)
		spot.light_energy = 38.0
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
		shape.rings = 1
		shape.cap_top = false
		shape.cap_bottom = false
		cone.mesh = shape
		cone.material_override = cone_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Eje del cilindro (Y) alineado con el eje del foco (-Z local).
		cone.rotation.x = PI * 0.5
		cone.position.z = -75.0
		pivot.add_child(cone)
		# Lente brillante: se ve de dónde sale cada haz.
		var lens := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.85
		ball.height = 1.7
		ball.radial_segments = 12
		ball.rings = 6
		lens.mesh = ball
		var lens_mat := StandardMaterial3D.new()
		lens_mat.albedo_color = Color(1.0, 0.93, 0.74)
		lens_mat.emission_enabled = true
		lens_mat.emission = Color(1.0, 0.9, 0.66)
		lens_mat.emission_energy_multiplier = 3.5
		lens.material_override = lens_mat
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(lens)
		pivot.visible = false
		_model.add_child(pivot)
		_searchlights.append(pivot)


func set_night(on: bool) -> void:
	_night = on
	for pivot in _searchlights:
		pivot.visible = on and not is_destroyed


## Fogonazos en las torretas cuando sale la salva naval.
func salvo_flash() -> void:
	var fx: Fx = Fx.on(self)
	for at in [Vector3(15.0, 5.2, 1.5), Vector3(20.0, 4.6, 1.5), Vector3(-20.0, 5.0, 1.5)]:
		fx.pop(global_transform * at, 2.6)
		fx.light(global_transform * at, Color(1.0, 0.72, 0.38), 6.0, 42.0, 0.35)


func take_hit(amount: float, source: Node = null, point: Vector3 = Vector3.ZERO) -> void:
	super.take_hit(amount, source, point)
	if kind == Kind.WARSHIP and not is_destroyed:
		# Humo negro donde le han dado: el daño se ve en la imagen.
		var at: Vector3 = point if point != Vector3.ZERO else global_position + Vector3.UP * 6.0
		Fx.on(self).black_smoke(at, Vector3(0.4, 5.0, 0.0), 4.5, 6.0)
		Fx.on(self).flame(at, Vector3.ZERO, 3.0, 1.4)


func _update_warship(delta: float) -> void:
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
	var hull := _model.get_node_or_null("MerchantHull") as MeshInstance3D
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
	_model.rotation.x = sin(_clock * 0.7 + position.z * 0.03) * 0.025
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
		# Imagen plana: se hunde de popa inclinándose en su propio plano (Z) y
		# bajando bajo el agua; escora lateral mínima para no delatar el plano.
		_model.rotation.x = _list_side * lean * 0.07
		_model.rotation.z = lean * 0.30
		_model.position.y = -smoothstep(0.2, 1.0, t) * 17.0
	else:
		_model.rotation.x = _list_side * lean * 0.5
		_model.rotation.z = lean * 0.26
		_model.position.y = -smoothstep(0.25, 1.0, t) * (19.0 if kind == Kind.MERCHANT else 9.5)
	if _sink >= SINK_TIME:
		# Lo último, un borbollón de espuma donde estaba.
		fx.shell_water(global_position, 2.2)
		Sfx.play_at(self, Sfx.SPLASH, global_position, 8.0, 0.8)
		queue_free()
