extends SpotLight3D
## Proyector de torreta. La lente, la luz sobre el terreno y la bruma comparten eje.
const OPTICS := preload("res://shaders/patrol_lamp.gdshader")
const REACH := 34.0
var shaft: MeshInstance3D
var sample_time := 0.0

func _ready() -> void:
	position = Vector3(0.68,0.44,-0.65)
	rotation.x = deg_to_rad(-5.0)
	light_color = Color("#ffdeaa")
	light_energy = 9.0
	light_cull_mask &= ~preload("res://levels/modes/barracks.gd").INDOOR_LAYER
	spot_range = REACH
	spot_angle = rad_to_deg(atan(0.19)) # Apertura del haz visible en patrol_lamp.gdshader.
	spot_attenuation = 0.65
	shadow_enabled = GameSettings.active_shadows
	var housing := CylinderMesh.new()
	housing.top_radius = 0.19
	housing.bottom_radius = 0.16
	housing.height = 0.28
	housing.radial_segments = 16
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#42433a")
	metal.roughness = 0.66
	metal.metallic = 0.45
	var shell := MeshInstance3D.new()
	shell.mesh = housing
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.material_override = metal
	shell.rotation.x = -PI/2
	add_child(shell)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.147
	glass.bottom_radius = 0.147
	glass.height = 0.012
	glass.radial_segments = 20
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("#ffeac3")
	lit.emission_enabled = true
	lit.emission = Color("#ffe1a3")
	lit.emission_energy_multiplier = 3.2
	var lens := MeshInstance3D.new()
	lens.mesh = glass
	lens.rotation.x = -PI/2
	lens.position.z = -0.145
	lens.material_override = lit
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)
	shaft = _scatter(false)
	shaft.scale.z = spot_range
	_scatter(true)

func _scatter(halo: bool) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (1.8 if halo else 1.0)
	mesh_instance.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = OPTICS
	material.set_shader_parameter("lens_halo",halo)
	mesh_instance.material_override = material
	mesh_instance.position.z = -0.16
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not halo:
		mesh_instance.custom_aabb = AABB(Vector3(-7,-7,-1),Vector3(14,14,1.1))
	add_child(mesh_instance)
	return mesh_instance

func _physics_process(delta: float) -> void:
	sample_time -= delta
	if sample_time > 0.0:
		return
	sample_time = 0.15
	var start := shaft.global_position
	var ray := PhysicsRayQueryParameters3D.create(start,start - global_basis.z * spot_range,Tank.LAYER_WORLD | Terrain.LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	shaft.scale.z = maxf(0.05,start.distance_to(hit.position)) if not hit.is_empty() else spot_range

## Detection uses the same axis, aperture and reach as the illuminated patch.
func lights_point(point: Vector3, exclude: Array[RID] = []) -> bool:
	var ray := point - global_position
	if not is_visible_in_tree() or ray.length_squared() > spot_range * spot_range:
		return false
	if (-global_basis.z).angle_to(ray) > deg_to_rad(spot_angle):
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position,point,Tank.LAYER_WORLD | Tank.LAYER_TANK | Terrain.LAYER,exclude)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
