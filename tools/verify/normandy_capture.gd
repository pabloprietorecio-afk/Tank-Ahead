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
	var spot := tank.global_position - tank.global_basis.z * 24.0
	var enemy: Tank = arena._mode.spawn_tank(Fronts.tank("stug3"), GameMode.ENEMY_TEAM, Vector2(spot.x, spot.z), tank.rotation.y + 1.0)
	get_tree().paused = true
	for zoom in [false, true]:
		tank.set_binoculars(zoom)
		tank.camera.look_at(enemy.global_position + Vector3.UP, Vector3.UP)
		await get_tree().process_frame
		RenderingServer.force_draw()
		var frame := get_viewport().get_texture().get_image()
		frame.save_png("res://stug-prismaticos.png" if zoom else "res://stug-normal.png")
	get_tree().quit()
