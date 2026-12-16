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
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.35
	for filename in DirAccess.get_files_at("res://data/tanks"):
		if not filename.ends_with(".tres"):
			continue
		var root := Node3D.new()
		add_child(root)
		var stats: TankStats = load("res://data/tanks/" + filename)
		var faction := Fronts.Faction.AXIS if stats.nation == "DE" else Fronts.Faction.ALLIES
		TankModel.build(root, stats, Fronts.paint(Fronts.Id.NORMANDY, faction, stats.nation), false)
		for rear in [false, true]:
			camera.position = Vector3(9, 5.3, -9) if not rear else Vector3(-3.2, 5.2, 11)
			camera.look_at(Vector3(0, 1.35, -0.5), Vector3.UP)
			await get_tree().process_frame
			RenderingServer.force_draw()
			var img := get_viewport().get_texture().get_image()
			var view := "trasera" if rear else "frontal"
			img.save_png("res://flota-%s-%s.png" % [stats.id, view])
		root.free()
	get_tree().quit()
