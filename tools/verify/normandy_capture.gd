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
	var inspection := Camera3D.new()
	add_child(inspection)
	inspection.make_current()
	inspection.global_position = Vector3(12.3, 2.45, 59.0)
	inspection.look_at(Vector3(6, 1.50, 54.0), Vector3.UP)
	await get_tree().process_frame
	RenderingServer.force_draw()
	var img := get_viewport().get_texture().get_image()
	print("SAVE ", img.save_png("res://seto.png"))
	get_tree().quit()
