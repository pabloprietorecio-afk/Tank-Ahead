extends Node
## Un tanque del juego en grande, de tres cuartos y con luz de atardecer, sobre fondo transparente
## (para montar el gráfico destacado). Uso:
##   HERO_OUT=/ruta.png HERO_TANK=m4_sherman HERO_FRONT=0 HERO_FACTION=0 HERO_YAW=35 \
##   godot --path . res://tools/store/hero_tank.tscn
## HERO_YAW: grados que gira la cámara alrededor del carro desde el frente (positivo, a su derecha).

const SIZE := Vector2i(2400, 1500)


func _ready() -> void:
	var out: String = OS.get_environment("HERO_OUT")
	var id: String = _env("HERO_TANK", "m4_sherman")
	var front: int = int(_env("HERO_FRONT", "0"))
	var faction: int = int(_env("HERO_FACTION", "0"))
	var yaw: float = deg_to_rad(float(_env("HERO_YAW", "35")))
	var height: float = float(_env("HERO_HEIGHT", "1.3"))
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.42, 0.45)
	env.ambient_light_energy = float(_env("HERO_AMB", "0.55"))
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	view.add_child(world_env)
	# Sol bajo de atardecer, de lado y algo por detrás: perfila el carro en naranja.
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(_env("HERO_SUN_C", "#ff9e5c"))
	sun.light_energy = float(_env("HERO_SUN_E", "2.2"))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	view.add_child(sun)
	var sun_dir: PackedFloat64Array = _vec(_env("HERO_SUN", "0.6,-0.32,0.9"))
	sun.global_transform = Transform3D(Basis.looking_at(Vector3(sun_dir[0], sun_dir[1], sun_dir[2]).normalized(), Vector3.UP), Vector3.ZERO)
	# Relleno frío del cielo por el lado de la cámara.
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.6, 0.85)
	fill.light_energy = float(_env("HERO_FILL", "0.55"))
	view.add_child(fill)
	var fill_dir: PackedFloat64Array = _vec(_env("HERO_FILL_DIR", "-0.4,-0.5,0.7"))
	fill.global_transform = Transform3D(Basis.looking_at(Vector3(fill_dir[0], fill_dir[1], fill_dir[2]).normalized(), Vector3.UP), Vector3.ZERO)
	var holder := Node3D.new()
	view.add_child(holder)
	var stats: TankStats = Fronts.tank(id)
	holder.scale = Vector3.ONE / maxf(stats.body_scale, 0.8)
	TankModel.build(holder, stats, Fronts.paint(front, faction, stats.nation), false)
	var camera := Camera3D.new()
	camera.fov = float(_env("HERO_FOV", "30"))
	view.add_child(camera)
	var distance: float = float(_env("HERO_DIST", "11"))
	var eye := Vector3(sin(yaw), 0.0, -cos(yaw)) * distance + Vector3.UP * height
	camera.global_transform = Transform3D(Basis.looking_at(Vector3(0.0, 1.0, 0.0) - eye, Vector3.UP), eye)
	for i in 6:
		await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out)
	print("HERO ", out)
	get_tree().quit()


func _env(key: String, fallback: String) -> String:
	var value: String = OS.get_environment(key)
	return value if value != "" else fallback


func _vec(text: String) -> PackedFloat64Array:
	return PackedFloat64Array(Array(text.split(",")).map(func(v: String) -> float: return float(v)))
