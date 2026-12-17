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
	assert(not alert.has_plans and not alert.radar.visible)
	alert.take_plans()
	assert(not alert.has_plans)
	alert.runner.position = mode.player.position + Vector3(3.9,0,0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(alert.climbing < 0 and alert.on_foot)
	alert.runner.position = alert.PLAN_TABLE + Vector3(0,0,1.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(alert.take_button.visible)
	alert.take_button.pressed.emit()
	assert(alert.has_plans and not alert.plans.visible and alert.radar.visible)
	assert(alert.radar.center_position == alert.runner.global_position)
	assert(alert.hangar_mark.is_in_group(&"radar_marks") and alert.hangar_mark.position.distance_to(mode.player.position)<1)
	var scope := alert.radar.toggle_scope()
	assert(scope.center_position == alert.runner.global_position)
	alert.radar.toggle_scope()
	assert(mode.player.stats.nation == Fronts.player_stats(GameSession.front,Fronts.Faction.AXIS).nation)
	alert.runner.position = alert.START
	var capture := "capture" in OS.get_cmdline_user_args()
	if capture:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/cuartel-interior.png")
		alert.runner.position = Vector3(7,0,82)
		await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/cuartel-entrada.png")
		get_tree().quit()
		return
	var initial := alert.patrols[0].position
	var fail_route := "loss" in OS.get_cmdline_user_args()
	var route := [Vector2(0,82),Vector2(-28,83),Vector2(-28,-13),Vector2(0,-16),Vector2(0,-30)]
	if fail_route:
		route = [Vector2(0,-30)]
	var waypoint := 0
	for i in 2700:
		if alert.on_foot:
			var spot := Vector2(alert.runner.position.x,alert.runner.position.z)
			if spot.distance_to(route[waypoint]) < .5 and waypoint < route.size()-1:
				waypoint += 1
			var heading: Vector2 = spot.direction_to(route[waypoint])
			alert.touch.move_vector = Vector2(heading.x,-heading.y)
		await get_tree().physics_frame
		if i == 30:
			assert(alert.exertion > .1 and alert.breath.volume_db > -30)
		if mode.is_over or not alert.on_foot:
			break
	print("Position ",alert.runner.position," tower exposure ",alert.lit_time," hits ",alert.hits)
	assert(initial.distance_to(alert.patrols[0].position) > 1)
	if fail_route:
		assert(mode.is_over and alert.lit_time >= .48 and not mode.player.weapon.authorized)
		print("PASS center intercepted by searchlight")
	else:
		assert(not mode.is_over and not alert.on_foot)
		assert(mode.player.camera.current and mode.player.weapon.authorized and not alert.breath.playing)
		assert(alert.radar.observer == null and not alert.hangar_mark.is_in_group(&"radar_marks"))
		for enemy in alert.patrols:
			enemy.health.apply_damage(100000, mode.player)
		assert(mode.is_over and mode.alive == 0)
		print("PASS theft, evasion, radar, captured tank and battle")
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
