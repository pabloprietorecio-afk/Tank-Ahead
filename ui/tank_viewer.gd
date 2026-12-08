class_name TankViewer
extends SubViewportContainer
## Visor 3D de un tanque: el modelo se gira con el dedo sobre un fondo neutro, con luz de estudio.
## Funciona aunque el juego esté en pausa.

var _finger: int = -1
var _mouse_dragging: bool = false
var _holder: Node3D
var _viewport: SubViewport


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(500.0, 320.0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.09, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.5)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0.0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(150.0), 0.0)
	rim.light_energy = 0.6
	rim.light_color = Color(0.7, 0.8, 1.0)
	_viewport.add_child(rim)
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 7.0
	floor_mesh.bottom_radius = 7.0
	floor_mesh.height = 0.1
	floor_mesh.radial_segments = 32
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.material_override = VectorMaterials.paint(Color(0.2, 0.21, 0.19))
	floor.position.y = -0.05
	_viewport.add_child(floor)
	var camera := Camera3D.new()
	camera.fov = 40.0
	# Orientación calculada a mano: el visor aún no está en el árbol al crearse.
	var eye := Vector3(7.0, 3.3, -7.3)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0.0, 1.2, 0.0) - eye, Vector3.UP), eye)
	_viewport.add_child(camera)
	_holder = Node3D.new()
	_viewport.add_child(_holder)


func show_tank(stats: TankStats, paint: Dictionary) -> void:
	for child in _holder.get_children():
		child.queue_free()
	var model_root := Node3D.new()
	_holder.add_child(model_root)
	_holder.rotation.y = 0.0
	_finger = -1
	_mouse_dragging = false
	if not stats.historical_model_path.is_empty():
		var scene := load(stats.historical_model_path) as PackedScene
		if scene:
			var exhibit := scene.instantiate() as Node3D
			if exhibit:
				model_root.add_child(exhibit)
				_fit_exhibit(model_root)
				return
	model_root.scale = Vector3.ONE / maxf(stats.body_scale, 0.8)
	TankModel.build(model_root, stats, paint, false, true)


## Encuadra los modelos importados aunque usen otra escala u origen.
func _fit_exhibit(root: Node3D) -> void:
	var bounds := AABB()
	var inverse := root.global_transform.affine_inverse()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh and part.is_visible_in_tree():
			var box: AABB = (inverse * part.global_transform) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	var span := bounds.size[bounds.size.max_axis_index()]
	if span > 0.0:
		root.scale = Vector3.ONE * (6.2 / span)
		var center := bounds.get_center()
		root.position = -Vector3(center.x, bounds.position.y, center.z) * root.scale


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
