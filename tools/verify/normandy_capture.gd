extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func run() -> void:
	GameSettings.ensure_loaded()
	GameSettings.camera_view = 1
	GameSettings.camera_tilt = 0.0
	GameSettings.graphics_auto = false
	GameSettings.shadows = true
	GameSettings.scenery = 2
	GameSettings.effects = 2
	GameSession.debug_seed = 69
	GameSession.skip_intro = true
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.mission_index = 0
	GameSession.debug_weather = Weather.Kind.SUNNY
	Fx.governor = false
	var arena := preload("res://levels/arena.tscn").instantiate()
	add_child(arena)
	while arena._hud == null:
		await get_tree().process_frame
	for i in 12:
		await get_tree().process_frame
	var tank: Tank = arena._player
	get_tree().paused = true
	tank.camera.global_transform = tank._chase_transform()
	await capture("normandia-juego")
	for yaw in [0.0, 0.6, 1.57]:
		tank.turret_controller.world_yaw = yaw
		tank.camera.global_transform = tank._chase_transform()
		var bottom := 0.0
		for point in tank._chase_hull:
			bottom = maxf(bottom, tank.camera.unproject_position(tank.chassis.global_transform * point).y)
		print("FRAMING ", yaw, " ", bottom / tank.get_viewport().get_visible_rect().size.y)
		assert(absf(bottom / tank.get_viewport().get_visible_rect().size.y - 1.0) < 0.02)
	tank.turret_controller.world_yaw = 0.0
	var space := tank.get_world_3d().direct_space_state
	var cross := PhysicsRayQueryParameters3D.create(Vector3(22, 2, 12), Vector3(53, 2, 12), Tank.LAYER_WORLD)
	var hit := space.intersect_ray(cross)
	print("BLOCK_COVER ", hit.get("collider"))
	if hit.is_empty():
		get_tree().quit(1)
		return
	var route := PackedVector2Array([Vector2(18,24),Vector2(53,24),Vector2(53,-15),Vector2(18,-15)])
	for i in range(1,route.size()):
		var normal := (route[i]-route[i-1]).normalized().orthogonal()
		for offset in [-1.7,0.0,1.7]:
			var a := route[i-1]+normal*float(offset)
			var b := route[i]+normal*float(offset)
			var obstruction := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x,1.2,a.y),Vector3(b.x,1.2,b.y),Tank.LAYER_WORLD))
			if not obstruction.is_empty():
				print("BLOCK_OBSTRUCTION ", obstruction)
				get_tree().quit(1)
				return
	print("BLOCK_ROUTE_CLEAR")
	tank.global_position = Vector3(53, tank.global_position.y, 23)
	tank.camera.global_transform = tank._chase_transform()
	await capture("calle")
	tank.global_position = Vector3(37, tank.global_position.y, 51)
	tank.camera.global_transform = tank._chase_transform()
	tank.global_position = Vector3(34, tank.global_position.y, 43)
	tank.camera.global_position = Vector3(46, 5, 47)
	tank.camera.look_at(Vector3(35, 0.9, 38), Vector3.UP)
	await capture("obra")
	tank.global_position = Vector3(64, tank.global_position.y, 22)
	tank.camera.global_transform = tank._chase_transform()
	tank.global_position = Vector3(74, tank.global_position.y, 10)
	tank.camera.global_position = Vector3(82, 6, 18)
	tank.camera.look_at(Vector3(64, 2, 5), Vector3.UP)
	await capture("taller")
	tank.global_position = Vector3(12, tank.global_position.y, 53)
	tank.camera.global_transform = tank._chase_transform()
	await capture("prado")
	# Mismo avance recto a 30 Hz con ambos seguimientos, sin depender de la IA.
	var old_eye := tank.camera.global_position
	for tick in 45:
		tank.global_position.z -= 9.0 / 30.0
		var goal := tank._chase_transform()
		old_eye = old_eye.lerp(goal.origin, 1.0 - exp(-8.0 / 30.0))
		tank._process(1.0 / 30.0)
	var new_eye := tank.camera.global_position
	for origin: Vector3 in [new_eye, old_eye]:
		tank.camera.global_position = origin
		var bottom := 0.0
		for point in tank._chase_hull:
			bottom = maxf(bottom, tank.camera.unproject_position(tank.chassis.global_transform * point).y)
		print("MOVING_GAP ", 1.0 - bottom / tank.get_viewport().get_visible_rect().size.y)
	get_tree().quit()

func capture(label: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	frame.save_png("res://" + label + ".png")
