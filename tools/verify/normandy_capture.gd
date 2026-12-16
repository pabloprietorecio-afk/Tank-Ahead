extends Node3D

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	GameSettings.ensure_loaded()
	GameSettings.graphics_auto = false
	GameSettings.scenery = 2
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#64717a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.65
	world.environment = env
	add_child(world)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#716d61")
	floor_mesh.material_override = floor_mat
	add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.3
	add_child(sun)
	for i in 2:
		var root := Node3D.new()
		add_child(root)
		root.position.x = -2.35 if i == 0 else 2.35
		var stats := Fronts.tank("m4_sherman" if i == 0 else "stug3")
		var faction := Fronts.Faction.ALLIES if i == 0 else Fronts.Faction.AXIS
		TankModel.build(root, stats, Fronts.paint(Fronts.Id.NORMANDY, faction, stats.nation), false)
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.65
	for elevated in [false, true]:
		camera.position = Vector3(0, 7.2 if elevated else 3.2, 11)
		camera.look_at(Vector3(0, 1.05, 0), Vector3.UP)
		for frame in 5:
			await get_tree().process_frame
		RenderingServer.force_draw()
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://stug-cubierta.png" if elevated else "res://stug-trasera.png")
	get_tree().quit()
