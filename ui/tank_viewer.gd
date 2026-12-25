class_name TankViewer
extends SubViewportContainer
## Visor 3D de un tanque: el modelo se gira con el dedo sobre un fondo neutro, con luz de estudio.
## Funciona aunque el juego esté en pausa.

var auto_rotate := false
var static_preview := false
var _finger: int = -1
var _mouse_dragging: bool = false
var _holder: Node3D
var _viewport: SubViewport
var _camera: Camera3D
var _floor := MeshInstance3D.new()
var _projection_size := Vector3.ZERO
var _mission_bounds := AABB()
static var _studio: Environment


func _init() -> void:
	GameSettings.ensure_loaded()
	var economical := OS.get_name() == "Android" and GameSettings.graphics_auto and GameSettings.active_scenery < 2
	stretch = true
	stretch_shrink = 2 if economical else 1
	custom_minimum_size = Vector2(500.0, 320.0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if economical else Viewport.MSAA_4X
	add_child(_viewport)
	var world_env := WorldEnvironment.new()
	world_env.environment = _studio_environment()
	_viewport.add_child(world_env)
	var key := DirectionalLight3D.new()
	key.transform.basis = Basis.looking_at(Vector3(-0.48, -0.82, 0.31))
	key.light_color = Color(1.0, 0.94, 0.85)
	key.light_energy = 1.5
	key.shadow_enabled = not economical and GameSettings.active_shadows
	key.shadow_opacity = 0.72
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 23.0
	key.shadow_blur = 1.6
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.transform.basis = Basis.looking_at(Vector3(0.25, -0.57, -0.78))
	rim.light_energy = 0.9
	rim.light_color = Color(0.75, 0.84, 1.0)
	_viewport.add_child(rim)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(256.0, 256.0)
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.13, 0.15, 0.17)
	floor_material.roughness = 0.9
	_floor.mesh = floor_mesh
	_floor.material_override = floor_material
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.position.y = -0.025
	_viewport.add_child(_floor)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_viewport.add_child(_camera)
	_holder = Node3D.new()
	_viewport.add_child(_holder)


## En la sala se proyecta solo el vehículo para dejar visible la tela detrás.
func project_on_canvas() -> void:
	custom_minimum_size = Vector2.ZERO
	_floor.hide()
	_viewport.transparent_bg = true
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	self_modulate = Color(0.94, 0.91, 0.83, 0.96)


static func _studio_environment() -> Environment:
	if _studio == null:
		var sky_material := ShaderMaterial.new()
		sky_material.shader = preload("res://shaders/historical_studio.gdshader")
		var lights := Sky.new()
		lights.sky_material = sky_material
		lights.radiance_size = Sky.RADIANCE_SIZE_128
		_studio = Environment.new()
		_studio.background_mode = Environment.BG_COLOR
		_studio.background_color = Color(0.16, 0.17, 0.18)
		_studio.sky = lights
		_studio.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_studio.ambient_light_energy = 0.9
		_studio.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		_studio.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return _studio


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if _projection_size != Vector3.ZERO:
			_frame_projection()
		elif _mission_bounds.has_volume():
			_frame_mission_tank()
			if static_preview:
				_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _frame_projection() -> void:
	# La diagonal horizontal cubre cualquier giro con el dedo; la altura incluye antenas.
	var diameter := Vector2(_projection_size.x, _projection_size.z).length()
	var direction := Vector3(7.8, 3.8, -7.65).normalized()
	var vertical := _projection_size.y * Vector2(direction.x, direction.z).length() + diameter * direction.y
	var aspect := size.x / maxf(size.y, 1.0)
	_camera.size = maxf(vertical, diameter / maxf(aspect, 0.1)) * 1.06
	var center := Vector3.UP * _projection_size.y * 0.5
	_camera.transform = Transform3D(Basis.looking_at(-direction), center + direction * 16.0)


func _frame_mission_tank() -> void:
	var aspect := size.x / maxf(size.y, 1.0)
	var radius := Vector2(_mission_bounds.size.x, _mission_bounds.size.z).length() * 0.5
	var half_fov := tan(deg_to_rad(_camera.fov * 0.5))
	var distance := maxf(7.7, radius * sqrt(1.0 + 1.0 / pow(half_fov * aspect, 2.0)) * 1.06)
	var target := Vector3.UP * minf(_mission_bounds.size.y * 0.43, 1.45)
	var offset := Vector3(0, 0.22, -1).normalized() * distance
	_camera.transform = Transform3D(Basis.looking_at(-offset), target + offset)


func show_tank(stats: TankStats, paint: Dictionary, mission_vehicle: bool = false) -> void:
	_mission_bounds = AABB()
	# El carro es informativo; la nave decorativa no necesita geometría ni materiales.
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	var model_root := Node3D.new()
	_holder.add_child(model_root)
	_holder.rotation.y = 0.0
	_finger = -1
	_mouse_dragging = false
	if not mission_vehicle and not stats.historical_model_path.is_empty():
		var scene := load(stats.historical_model_path) as PackedScene
		if scene:
			var exhibit := scene.instantiate() as Node3D
			if exhibit:
				model_root.add_child(exhibit)
				_fit_exhibit(model_root)
				return
	TankModel.build(model_root, stats, paint, mission_vehicle, not mission_vehicle)
	_fit_exhibit(model_root, mission_vehicle)
	if static_preview:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Encuadra los modelos importados aunque usen otra escala u origen.
func _fit_exhibit(root: Node3D, mission_vehicle: bool = false) -> void:
	var bounds := AABB()
	var inverse := root.global_transform.affine_inverse()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh and part.is_visible_in_tree():
			var box: AABB = (inverse * part.global_transform) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	var span := bounds.size[bounds.size.max_axis_index()]
	if span > 0.0:
		# La cota vertical deja aire también sobre las antenas largas.
		var model_scale: float = minf(6.8 / span, 4.15 / maxf(bounds.size.y, 0.01))
		if mission_vehicle:
			model_scale = 6.8 / maxf(bounds.size.x, bounds.size.z)
		root.scale = Vector3.ONE * model_scale
		var center := bounds.get_center()
		root.position = -Vector3(center.x, bounds.position.y, center.z) * root.scale
		if _camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
			_projection_size = bounds.size * model_scale
			_frame_projection()
			return
		if mission_vehicle or auto_rotate:
			_mission_bounds = AABB(Vector3.ZERO, bounds.size * model_scale)
			_holder.rotation.y = deg_to_rad(50.0)
			_frame_mission_tank()
			return
		var target := Vector3(0.0, maxf(1.15, bounds.size.y * model_scale * 0.49), 0.0)
		var camera_offset := Vector3(7.8, 3.8, -7.65)
		_camera.transform = Transform3D(Basis.looking_at(-camera_offset), target + camera_offset)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
		elif not event.pressed and _finger == event.index:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_rotate_model(event.relative.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_dragging = event.pressed
	elif event is InputEventMouseMotion and _mouse_dragging:
		_rotate_model(event.relative.x)
	else:
		return
	accept_event()


func _rotate_model(distance: float) -> void:
	_holder.rotation.y += TAU * distance / maxf(size.x, 1.0)
	if static_preview:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if auto_rotate and is_visible_in_tree() and _finger == -1 and not _mouse_dragging:
		_holder.rotation.y += delta * 0.34
