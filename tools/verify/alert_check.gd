extends Node
func _ready() -> void:
	run.call_deferred()

func run() -> void:
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.mission_index = GameSession.missions().size()-1
	GameSession.debug_seed = 69
	var arena := preload("res://levels/arena.tscn").instantiate()
	add_child(arena)
	var mode: StoryMode = arena._mode
	assert(mode.kind == "base_alert")
	while mode.base_alert == null or mode.base_alert.mode == null:
		await get_tree().process_frame
	var alert := mode.base_alert
	assert(alert.eyes.current and mode.alive == 3 and not mode.player.weapon.fire())
	assert(alert.breath.playing)
	alert.pause_button.pressed.emit()
	assert(get_tree().paused and arena._hud.visible)
	arena._hud._set_paused(false)
	var loss := "loss" in OS.get_cmdline_user_args()
	if loss:
		alert.runner.position.z = 78
	else:
		alert.touch.move_vector = Vector2(0,1)
	var route := [Vector2(0,82),Vector2(28,78),Vector2(28,-12),Vector2(0,-16),Vector2(0,-30)]
	var waypoint := 0
	for i in 2700:
		if not loss and alert.on_foot:
			var spot := Vector2(alert.runner.position.x,alert.runner.position.z)
			if spot.distance_to(route[waypoint]) < .5 and waypoint < route.size()-1:
				waypoint += 1
			var heading: Vector2 = spot.direction_to(route[waypoint])
			alert.touch.move_vector = Vector2(heading.x,-heading.y)
		await get_tree().physics_frame
		if i == 30 and not loss:
			assert(alert.exertion > .1 and alert.breath.volume_db > -30)
		if mode.is_over or not alert.on_foot:
			break
	if loss:
		assert(mode.is_over and alert.hits == 2)
	else:
		print("Final position ",alert.runner.position," hits ",alert.hits)
		assert(not mode.is_over and not alert.on_foot)
		assert(mode.player.camera.current and mode.player.weapon.authorized and not alert.breath.playing)
		for enemy in alert.patrols:
			enemy.health.apply_damage(100000, mode.player)
		assert(mode.is_over and mode.alive == 0)
	print("PASS base alert ", "failure" if loss else "crossing, boarding and victory")
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
