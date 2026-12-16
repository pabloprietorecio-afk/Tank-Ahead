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
	await capture("normandia-juego")
	arena._hud.get_parent().visible = false
	var pivot := tank.global_position
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 48.0
	cam.cull_mask = tank.camera.cull_mask
	cam.global_position = pivot + Vector3(-3.7, 3.5, 6.4)
	cam.look_at(pivot + Vector3.UP * 1.15)
	cam.current = true
	await capture("sherman-lateral")
	print("SUN_SHADOW ", arena._sun.shadow_enabled)
	arena._sun.shadow_enabled = false
	await capture("control-sin-sombra")
	arena._sun.shadow_enabled = true
	var cottage: Node3D = arena.get_node("BeachLaneCottage")
	cam.global_position = cottage.global_position + Vector3(12, 5, 16)
	cam.look_at(cottage.global_position + Vector3.UP * 3)
	await capture("caserio")
	get_tree().quit()

func capture(label: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	frame.save_png("res://" + label + ".png")
