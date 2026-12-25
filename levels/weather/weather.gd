class_name Weather
extends Node3D
## Clima de la partida: día soleado, sol y nubes, atardecer, niebla (tormenta de arena en el
## desierto), tormenta (lluvia y rayos) o nieve.
## Ajusta cielo, sol, niebla y lo que cae: lluvia con sus salpicaduras, nieve o arena, que se
## pintan solo alrededor de la cámara (más lejos las tapa la niebla).

## CLEAR es el atardecer despejado (el clima «despejado» original). Los valores no cambian de
## sitio: el clima elegido se guarda por su número en los ajustes del jugador.
enum Kind { CLEAR, FOG, RAIN, SNOW, SUNNY, CLOUDS }

const NAMES: Array[String] = ["ATARDECER", "NIEBLA", "LLUVIA", "NIEVE", "SOLEADO", "NUBES Y CLAROS"]
## Orden en que se ofrecen en el selector de clima: primero los días claros.
const MENU_ORDER: Array[int] = [Kind.SUNNY, Kind.CLOUDS, Kind.CLEAR, Kind.FOG, Kind.RAIN, Kind.SNOW]
## Parte de las gotas o copos que se pintan con efectos bajos, medios y altos.
## Segundos del fundido a negro y de vuelta al cambiar de clima en partida.
const FADE_OUT: float = 0.7
const FADE_IN: float = 1.0
const AMOUNT_SCALE: Array[float] = [0.4, 0.7, 1.0]

var kind: Kind = Kind.CLEAR
var environment: Environment
var sky_material: ProceduralSkyMaterial
var sun: DirectionalLight3D
var follow: Node3D
var ground_material: ShaderMaterial
var sky: SkyDome
var clouds: CloudDome

var _particles: GPUParticles3D
var _splashes: GPUParticles3D
## Desde dónde se sueltan respecto a la cámara, para que la crucen a media caída.
var _emit_offset: Vector3
var _amount_timer: float = 0.0
var _rain_loop: AudioStreamPlayer
var _lightning_timer: float = 10.0
var _flash: float = 0.0
var _sun_energy: float = 1.0
## Luz ambiente del clima (el relámpago la sube un instante y vuelve a ella).
var _ambient_energy: float = 0.6
var _front: int = 0
## Luz ambiente que reciben el humo y el polvo (lineal), para devolverla tras un relámpago.
var _fx_sun: Color
var _fx_ambient: Color
var _fx_fog: float = 0.0
## Cómo estaban el entorno y el sol antes de aplicar ningún clima, para poder cambiar de clima
## en plena partida (supervivencia) sin que se arrastre nada del anterior.
var _base_taken: bool = false
var _base_glow: float = 0.0
var _base_bloom: float = 0.0
var _base_contrast: float = 1.0
var _base_saturation: float = 1.0
var _base_sun: Transform3D
var _fade: CanvasLayer


func setup(env: Environment, sky_mat: ProceduralSkyMaterial, sun_light: DirectionalLight3D, target: Node3D, ground: ShaderMaterial, forced: int = -1, front: int = 0) -> void:
	environment = env
	_front = front
	sky_material = sky_mat
	sun = sun_light
	follow = target
	ground_material = ground
	if not _base_taken:
		_base_taken = true
		_base_glow = env.glow_intensity
		_base_bloom = env.glow_bloom
		_base_contrast = env.adjustment_contrast
		_base_saturation = env.adjustment_saturation
		_base_sun = sun_light.transform
	add_to_group(&"weather")
	kind = (randi() % Kind.size()) as Kind if forced < 0 else forced as Kind
	ground_material.set_shader_parameter("tint", 0.0)
	ground_material.set_shader_parameter("wet", 0.0)
	# Con lluvia y niebla basta el gradiente del cielo y la bruma de distancia.
	if kind != Kind.FOG and kind != Kind.RAIN:
		clouds = CloudDome.new()
		clouds.name = "CloudDome"
		add_child(clouds)
	if kind == Kind.CLEAR:
		sky = SkyDome.new()
		sky.follow = target
		add_child(sky)
	var desert: bool = front == Fronts.Id.AFRICA
	match kind:
		Kind.SUNNY:
			# Mediodía despejado: sol alto y blanco, cielo azul y casi nada de bruma. Todo se ve
			# nítido, con sombras cortas y marcadas.
			# Cada frente tiene su luz. Desierto: sol casi a plomo, blanco y duro, cielo desvaído y
			# calima de polvo en el horizonte. Estepa: luz dorada de verano y aire polvoriento.
			# Normandía: sol más tibio, cielo lavado y bruma azulada y húmeda.
			match front:
				Fronts.Id.AFRICA:
					_aim_sun(64.0, -35.0)
					_apply(Color(0.14, 0.4, 0.86), Color(0.78, 0.82, 0.84), Color(1.0, 0.97, 0.9), 1.55, 0.00065, Color(0.8, 0.77, 0.7), 0.8)
				Fronts.Id.KURSK:
					_aim_sun(44.0, -35.0)
					_apply(Color(0.1, 0.3, 0.74), Color(0.78, 0.8, 0.76), Color(1.0, 0.94, 0.8), 1.65, 0.00055, Color(0.76, 0.77, 0.72), 0.9)
				_:
					_aim_sun(36.0, 78.0)
					_apply(Color(0.2, 0.4, 0.74), Color(0.7, 0.8, 0.9), Color(1.0, 0.96, 0.89), 1.65, 0.0008, Color(0.68, 0.78, 0.88), 0.55)
		Kind.CLOUDS:
			# Sol y nubes: día luminoso con cúmulos que pasan; luz algo más suave.
			match front:
				Fronts.Id.AFRICA:
					_aim_sun(52.0, -52.0)
					_apply(Color(0.18, 0.4, 0.8), Color(0.78, 0.8, 0.8), Color(1.0, 0.95, 0.86), 1.4, 0.0009, Color(0.8, 0.76, 0.68), 0.8)
				Fronts.Id.KURSK:
					_aim_sun(38.0, -52.0)
					_apply(Color(0.12, 0.32, 0.72), Color(0.74, 0.78, 0.78), Color(1.0, 0.93, 0.8), 1.45, 0.0008, Color(0.72, 0.75, 0.74), 0.9)
				_:
					_aim_sun(40.0, -52.0)
					_apply(Color(0.24, 0.4, 0.68), Color(0.7, 0.77, 0.84), Color(0.97, 0.97, 0.95), 1.25, 0.0012, Color(0.68, 0.75, 0.82), 0.9)
		Kind.CLEAR:
			# Atardecer: cielo azul profundo, horizonte cálido, sol bajo.
			_apply(Color(0.05, 0.08, 0.2), Color(0.85, 0.45, 0.25), Color(1.0, 0.75, 0.5), 1.3, 0.004, Color(0.55, 0.4, 0.35))
		Kind.FOG:
			if front == Fronts.Id.AFRICA:
				# Tormenta de arena: niebla ocre y arena volando en horizontal.
				_apply(Color(0.55, 0.42, 0.25), Color(0.75, 0.58, 0.35), Color(1.0, 0.8, 0.55), 0.6, 0.02, Color(0.7, 0.55, 0.35))
				var gale: Vector3 = Fx.on(self).wind.normalized() * 24.0 + Vector3.DOWN * 1.5
				_make_drops(240, Vector2(0.03, 0.8), Color(1.0, 0.9, 0.68), 0.5, gale, 1.3, Vector3(20.0, 3.0, 20.0), false)
			else:
				_apply(Color(0.35, 0.38, 0.4), Color(0.55, 0.58, 0.58), Color(0.85, 0.88, 0.9), 0.5, 0.025, Color(0.55, 0.58, 0.58))
		Kind.RAIN:
			_apply(Color(0.08, 0.09, 0.11), Color(0.22, 0.25, 0.28), Color(0.6, 0.7, 0.8), 0.35, 0.012, Color(0.2, 0.23, 0.26))
			_make_drops(720, Vector2(0.018, 0.8), Color(0.75, 0.82, 0.95), 0.42, Fx.on(self).wind * 1.6 + Vector3.DOWN * 26.0, 0.7, Vector3(10.0, 0.5, 10.0), false)
			_make_splashes(48)
			ground_material.set_shader_parameter("wet", 1.0)
			_dress_strips(1.0, 0.0)
			_rain_loop = AudioStreamPlayer.new()
			_rain_loop.stream = load("res://assets/audio/rain.wav")
			_rain_loop.volume_db = -12.0
			_rain_loop.bus = AudioSetup.SFX
			add_child(_rain_loop)
			_rain_loop.play()
		Kind.SNOW:
			_apply(Color(0.45, 0.5, 0.58), Color(0.75, 0.78, 0.82), Color(0.9, 0.93, 1.0), 0.7, 0.014, Color(0.72, 0.75, 0.8))
			ground_material.set_shader_parameter("tint", 0.8)
			_dress_strips(0.0, 0.8)
			# Contra el cielo y la nieve, los copos se ven grises; contra lo oscuro, blancos.
			_make_drops(1800, Vector2(0.1, 0.1), Color(0.6, 0.62, 0.66), 0.9, Fx.on(self).wind + Vector3.DOWN * 1.9, 5.0, Vector3(14.0, 4.5, 14.0), true)


## Caminos, orillas y agua (cintas a ras de suelo) con el mismo tiempo que el terreno: mojados
## con la lluvia; nevados, y el agua helada, con la nieve.
func _dress_strips(wet: float, snow: float) -> void:
	for node in get_tree().get_nodes_in_group(&"ground_strips"):
		var strip := node as MeshInstance3D
		if strip == null or not strip.material_override is ShaderMaterial:
			continue
		var material: ShaderMaterial = strip.material_override
		if strip.is_in_group(&"water_surfaces"):
			material.set_shader_parameter("frozen", snow)
		else:
			material.set_shader_parameter("wet", wet)
			material.set_shader_parameter("tint", snow)


## Dice a los efectos cómo es la luz de esta partida (para que el humo y el polvo se iluminen
## como el resto de la escena), de qué color es el polvo del frente, cuánto se levanta con
## este tiempo y hacia dónde sopla el viento.
func _setup_effects(top: Color, horizon: Color, light: Color, energy: float, fog: float) -> void:
	_fx_sun = light.srgb_to_linear() * energy
	_fx_ambient = top.lerp(horizon, 0.55).srgb_to_linear() * 0.6 + Color(0.015, 0.015, 0.015)
	_fx_fog = fog
	Fx.set_lighting(sun.global_basis.z, _fx_sun, _fx_ambient, fog)
	var fx: Fx = Fx.on(self)
	var dirt: Color = Fronts.ground_colors(_front)[2]
	var desert: bool = _front == Fronts.Id.AFRICA
	fx.soil = dirt.darkened(0.3).srgb_to_linear()
	fx.dust = dirt.lerp(Color(0.56, 0.53, 0.48), 0.4).srgb_to_linear()
	fx.dustiness = 1.4 if desert else 1.0
	var gust: float = 2.0
	match kind:
		Kind.FOG:
			fx.dustiness = 1.6 if desert else 0.8
			gust = 6.0 if desert else 0.8
		Kind.RAIN:
			# Suelo mojado: apenas hay polvo, y el poco que salta es barro oscuro.
			fx.dust = dirt.darkened(0.35).srgb_to_linear()
			fx.dustiness = 0.15
			gust = 3.5
		Kind.SNOW:
			fx.dust = Color(0.78, 0.81, 0.86).srgb_to_linear()
			fx.dustiness = 0.7
			gust = 1.5
	var heading: float = randf() * TAU
	fx.set_wind(Vector3(cos(heading), 0.0, sin(heading)) * gust * randf_range(0.7, 1.2))
	# Nubes: encendidas por el sol poniente si está despejado; un techo plomizo con mal tiempo.
	var haze: Color = horizon.srgb_to_linear()
	match kind:
		Kind.SUNNY:
			# Cielo raso en el desierto, unos pocos cúmulos en la estepa, más nubes en Normandía.
			clouds.setup(Color(1.0, 1.0, 1.0), Color(0.5, 0.56, 0.68), haze, [0.36, 0.1, 0.27][_front], 0.75, fx.wind)
		Kind.CLOUDS:
			# Velos altos en el desierto, cúmulos de verano en la estepa, cielo medio cubierto y
			# de panza gris en Normandía.
			clouds.setup(Color(1.0, 0.99, 0.96), [Color(0.34, 0.38, 0.46), Color(0.5, 0.52, 0.56), Color(0.4, 0.45, 0.56)][_front], haze, [0.6, 0.24, 0.46][_front], 0.95, fx.wind)
		Kind.CLEAR:
			clouds.setup(Color(0.85, 0.34, 0.17), Color(0.1, 0.055, 0.1), haze, 0.42, 0.8, fx.wind)
			# El agua refleja el cielo del atardecer como se ve: malva arriba (las nubes encendidas
			# sobre el azul oscuro) y fuego en el horizonte, no el cenit casi negro del cielo de fondo.
			RenderingServer.global_shader_parameter_set(&"water_sky", Color(1.0, 0.58, 0.34))
			RenderingServer.global_shader_parameter_set(&"water_sky_top", Color(0.4, 0.31, 0.43))
		Kind.SNOW:
			clouds.setup(Color(0.62, 0.66, 0.72), Color(0.3, 0.33, 0.38), haze, 0.92, 0.85, fx.wind)
	fx.sky = clouds


## Cambia de clima en plena partida: la pantalla se funde a negro, se rehace el cielo (nubes,
## lluvia, nieve, niebla, luz) y vuelve la imagen. Con el fundido no se nota el tirón.
func transition_to(new_kind: int) -> void:
	if _fade != null or new_kind == kind:
		return
	_fade = CanvasLayer.new()
	_fade.name = "Fade"
	# Por debajo de la interfaz (que va en la capa 1), por encima del mundo.
	_fade.layer = 0
	var cover := ColorRect.new()
	cover.color = Color(0.0, 0.0, 0.0, 1.0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.modulate.a = 0.0
	_fade.add_child(cover)
	add_child(_fade)
	var tween: Tween = create_tween()
	tween.tween_property(cover, "modulate:a", 1.0, FADE_OUT)
	tween.tween_callback(change_to.bind(new_kind))
	tween.tween_property(cover, "modulate:a", 0.0, FADE_IN)
	tween.tween_callback(func() -> void:
		_fade.queue_free()
		_fade = null)


## El cambio en sí, de golpe (ver `transition_to`).
func change_to(new_kind: int) -> void:
	for child in get_children():
		if child != _fade:
			remove_child(child)
			child.queue_free()
	clouds = null
	sky = null
	_particles = null
	_splashes = null
	_rain_loop = null
	Fx.on(self).sky = null
	_dress_strips(0.0, 0.0)
	environment.glow_intensity = _base_glow
	environment.glow_bloom = _base_bloom
	environment.adjustment_contrast = _base_contrast
	environment.adjustment_saturation = _base_saturation
	sun.transform = _base_sun
	_flash = 0.0
	_lightning_timer = 10.0
	setup(environment, sky_material, sun, follow, ground_material, new_kind, _front)
	var ambience: Node = get_tree().get_first_node_in_group(&"ambience")
	if ambience != null and ambience.has_method("set_weather"):
		ambience.set_weather(kind)


func display_name() -> String:
	return name_of(kind, _front)


## Nombre (ya traducido) de un clima en un frente: en el desierto la niebla es tormenta de arena.
static func name_of(weather: int, front: int) -> String:
	if weather == Kind.FOG and front == Fronts.Id.AFRICA:
		return Loc.t("TORMENTA DE ARENA")
	return Loc.t(NAMES[weather])


## ¿Es un clima de día claro? (Sol alto y nada que tape la vista.)
static func is_bright(weather: int) -> bool:
	return weather == Kind.SUNNY or weather == Kind.CLOUDS


## Coloca el sol: `elevation` grados sobre el horizonte y `heading` grados de rumbo.
func _aim_sun(elevation: float, heading: float) -> void:
	sun.rotation = Vector3(deg_to_rad(-elevation), deg_to_rad(heading), 0.0)


## `ambient` es la luz que llega del cielo a lo que está en sombra (más alta en los días claros,
## para que las sombras no sean un pozo negro).
func _apply(top: Color, horizon: Color, light: Color, energy: float, fog: float, fog_color: Color, ambient: float = 0.6) -> void:
	sky_material.sky_top_color = top
	sky_material.sky_horizon_color = horizon
	# Bajo el horizonte, el color de la bruma: allí donde acaba el paisaje no se ve el corte.
	sky_material.ground_horizon_color = fog_color
	sky_material.ground_bottom_color = fog_color.darkened(0.2)
	sky_material.sun_angle_max = 20.0
	# Lo que refleja el agua del río (ver water.gdshader): el horizonte a lo lejos y, cerca, el
	# cielo de más arriba, algo aclarado por las nubes.
	RenderingServer.global_shader_parameter_set(&"water_sky", horizon.lerp(fog_color, 0.2))
	RenderingServer.global_shader_parameter_set(&"water_sky_top", top.lerp(horizon, 0.3))
	sun.light_color = light
	sun.light_energy = energy
	_sun_energy = energy
	_ambient_energy = ambient
	var clear_normandy := kind == Kind.SUNNY and _front == Fronts.Id.NORMANDY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if clear_normandy else Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color(0.73, 0.71, 0.65)
	environment.ambient_light_sky_contribution = 0.32 if clear_normandy else 1.0
	environment.ambient_light_energy = ambient
	environment.fog_density = fog
	environment.fog_light_color = fog_color
	if is_bright(kind):
		# A pleno sol el resplandor de lo muy iluminado estorba más que adorna, y la escena
		# admite un punto más de contraste y de color.
		environment.glow_intensity = 0.35
		environment.glow_bloom = 0.0
		environment.adjustment_contrast = [1.1, 1.14, 1.1][_front]
		# Verdes jugosos en Normandía, color quemado por el sol en el desierto.
		environment.adjustment_saturation = [1.05, 1.04, 1.12][_front]
	_setup_effects(top, horizon, light, energy, fog)


## Lo que cae cerca de la cámara: `amount` gotas, granos o copos de `size` metros (ancho y
## largo del trazo) que se mueven a `velocity` durante `lifetime` segundos y se sueltan dentro
## de una caja de medio lado `extents`. Con `flake` son copos redondos que revolotean.
func _make_drops(amount: int, size: Vector2, tint: Color, opacity: float, velocity: Vector3, lifetime: float, extents: Vector3, flake: bool) -> void:
	_particles = GPUParticles3D.new()
	_particles.amount = amount
	_particles.amount_ratio = AMOUNT_SCALE[GameSettings.active_effects]
	_particles.lifetime = lifetime
	_particles.preprocess = lifetime
	_particles.local_coords = false
	_particles.visibility_aabb = AABB(Vector3(-70.0, -50.0, -70.0), Vector3(140.0, 100.0, 140.0))
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.direction = velocity.normalized()
	process.spread = 10.0 if flake else 0.0
	process.initial_velocity_min = velocity.length() * 0.85
	process.initial_velocity_max = velocity.length() * 1.15
	process.gravity = Vector3.ZERO
	process.scale_min = 0.7
	process.scale_max = 1.35
	_particles.process_material = process
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/weather_drop.gdshader")
	var linear: Color = tint.srgb_to_linear()
	material.set_shader_parameter("tint", Vector3(linear.r, linear.g, linear.b))
	material.set_shader_parameter("opacity", opacity)
	material.set_shader_parameter("size", size)
	material.set_shader_parameter("fall_dir", velocity.normalized())
	material.set_shader_parameter("flake", flake)
	# Por delante del humo lejano y por detrás de los fogonazos.
	material.render_priority = 3
	var quad := QuadMesh.new()
	quad.material = material
	_particles.draw_pass_1 = quad
	_emit_offset = -velocity * lifetime * 0.5
	add_child(_particles)


## Salpicaduras de la lluvia en el suelo, alrededor de la cámara.
func _make_splashes(amount: int) -> void:
	_splashes = GPUParticles3D.new()
	_splashes.amount = amount
	_splashes.amount_ratio = AMOUNT_SCALE[GameSettings.active_effects]
	_splashes.lifetime = 0.3
	_splashes.preprocess = 0.3
	_splashes.local_coords = false
	_splashes.visibility_aabb = AABB(Vector3(-40.0, -2.0, -40.0), Vector3(80.0, 4.0, 80.0))
	_splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(13.0, 0.0, 13.0)
	process.gravity = Vector3.ZERO
	process.scale_min = 0.7
	process.scale_max = 1.3
	_splashes.process_material = process
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/weather_splash.gdshader")
	material.render_priority = 1
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = material
	_splashes.draw_pass_1 = quad
	add_child(_splashes)


func _process(delta: float) -> void:
	if _particles != null:
		_follow_camera(delta)
	if kind != Kind.RAIN:
		return
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = randf_range(8.0, 20.0)
		strike()
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 4.0, 0.0)
		var strength: float = _flash * (0.6 + 0.4 * sin(_flash * 40.0))
		sun.light_energy = _sun_energy + strength * 3.0
		environment.ambient_light_energy = _ambient_energy + strength * 2.0
		# El relámpago alumbra también el humo, el polvo y la propia lluvia.
		Fx.set_lighting(sun.global_basis.z, _fx_sun, _fx_ambient + Color(0.5, 0.55, 0.65) * strength, _fx_fog)


## La lluvia, la nieve y la arena solo existen alrededor de la cámara, algo adelantadas hacia
## donde mira, que es donde se ven.
func _follow_camera(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var center: Vector3 = Vector3.ZERO
	if camera != null:
		var ahead: Vector3 = -camera.global_basis.z
		ahead.y = 0.0
		center = camera.global_position + ahead.normalized() * 6.0 if ahead.length_squared() > 0.01 else camera.global_position
	elif follow != null and is_instance_valid(follow):
		center = follow.global_position + Vector3.UP * 3.0
	_particles.global_position = center + _emit_offset
	if _splashes != null:
		_splashes.global_position = Vector3(center.x, 0.04, center.z)
	# Menos gotas con los efectos bajos (o si el juego los ha bajado por ir justo).
	_amount_timer -= delta
	if _amount_timer <= 0.0:
		_amount_timer = 1.0
		var ratio: float = AMOUNT_SCALE[Fx.on(self).level()]
		_particles.amount_ratio = ratio
		if _splashes != null:
			_splashes.amount_ratio = ratio


## Cae un rayo: el trazo, el fogonazo que enciende las nubes y el paisaje y, al rato (el
## sonido va a 343 m/s), el trueno. `aside` es el ángulo respecto a donde mira la cámara.
func strike(aside: float = NAN) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = camera.global_position if camera != null else Vector3.ZERO
	var heading: float = randf() * TAU
	if camera != null and (not is_nan(aside) or randf() < 0.7):
		# Casi siempre hacia donde se mira, para que se vea caer.
		var forward: Vector3 = -camera.global_basis.z
		heading = atan2(forward.x, forward.z) + (aside if not is_nan(aside) else randf_range(-0.8, 0.8))
	var distance: float = randf_range(180.0, 420.0)
	var foot := Vector3(eye.x + sin(heading) * distance, 0.0, eye.z + cos(heading) * distance)
	var top: Vector3 = foot + Vector3(randf_range(-70.0, 70.0), 300.0, randf_range(-70.0, 70.0))
	LightningBolt.strike(self, top, foot)
	if clouds != null:
		clouds.flash(top, Color(0.72, 0.8, 1.0), 2.4, 480.0, 0.5)
	_flash = 1.0
	get_tree().create_timer(distance / 343.0).timeout.connect(func() -> void:
		if is_inside_tree():
			Sfx.play_2d(self, Sfx.THUNDER, lerpf(-3.0, -9.0, (distance - 180.0) / 240.0)))
