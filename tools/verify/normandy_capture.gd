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
	inspection.global_position = Vector3(43.2, 2.65, 44.5)
	inspection.look_at(Vector3(36.8, 0.9, 40.1), Vector3.UP)
	await capture("obra")
	inspection.global_position = Vector3(47, 4.5, 29)
	inspection.look_at(Vector3(36, 4.6, 12), Vector3.UP)
	await capture("taller")
	get_tree().quit()

func capture(label: String) -> void:
	print("CAPTURE ", label)
	await get_tree().process_frame
	RenderingServer.force_draw()
	var frame := get_viewport().get_texture().get_image()
	print("SAVED ", label, " ", frame.save_png("res://" + label + ".png"))
