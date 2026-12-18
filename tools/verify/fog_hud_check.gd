extends Node

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.skip_intro = true
	GameSession.debug_seed = 69
	GameSession.menu_page = "briefing"
	var missions := GameSession.missions()
	assert(missions.size() > 1)
	GameSession.mission_index = missions.find_custom(func(mission: Dictionary) -> bool: return mission.type == "night_route")
	assert(GameSession.mission_index >= 0)
	Premium.set_premium(true)
	var menu := preload("res://levels/main_menu.tscn").instantiate()
	add_child(menu)
	assert(GameSession.missions().size() > 1 and GameSession.current_mission().type == "night_route")
	var start: Button
	for button: Button in menu._mission_desk.find_children("*","Button",true,false):
		if button.text == Loc.t("▶ COMENZAR").trim_prefix("▶ "):
			start = button
	assert(is_instance_valid(start))
	get_tree().current_scene = null
	start.pressed.emit()
	# The fixture remains in the tree to assert against the newly loaded arena.
	# Its embedded menu must not paint over the arena in rendered checks.
	menu.hide()
	while not get_tree().current_scene or not get_tree().current_scene._mounted or Loading.current != null or get_tree().paused:
		await get_tree().process_frame
	var arena := get_tree().current_scene
	var mode: StoryMode = arena._mode
	var hud: Hud = arena._hud
	var night := mode.night
	var guide := hud._mission_guidance
	assert(mode.kind == "night_route" and night.enhanced_patrols() and mode.has_next_mission())
	await get_tree().process_frame
	await get_tree().process_frame
	assert(guide.visible and guide.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	for frame in 12:
		await get_tree().process_frame
	var bounds := guide.get_global_rect()
	print("FOG_GUIDE_BOUNDS viewport=",hud.size," box=",bounds," aim=",_drawn_aim(hud))
	if not OS.get_environment("FOG_HUD_SHOT").is_empty():
		assert(_reticle_clear(hud,guide))
	await _capture("inicio")
	if not _compact_and_clear(hud,guide):
		push_error("FOG_LAYOUT_FAIL: panel too tall or obstructing the center")
		get_tree().quit(4)
		return
	if "--layout-only" in OS.get_cmdline_user_args():
		print("FOG_LAYOUT_OK")
		get_tree().quit()
		return
	assert(guide._goal.text == night.objective() and guide._distance.text.ends_with(" m"))
	assert(guide._sector == night.bearing().x and guide.position.y > 103 and guide.position.y < 140)
	assert(guide.size.x <= 418 and guide._goal.get_theme_font_size("font_size") == 17)
	assert(guide._distance.get_theme_font_size("font_size") == 26 and guide._box.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(not guide.confirming() and not guide._cue.playing)
	if "--complete" in OS.get_cmdline_user_args():
		await check_completion(mode, hud)
		print("FOG_GOALS_OK: real sign triggers, tick, chime, order sheet, next goal, victory")
		get_tree().quit()
		return
	var label: Label3D = night.signs[1]
	var at := label.global_position
	night.signs_read = 1
	mode.player.global_position = at + Vector3(-30,0,55)
	mode.player.rotation = Vector3.ZERO
	var facing := night.bearing()
	assert(facing == Vector2i(1,63))
	mode.player.rotation.y = PI
	assert(night.bearing() == Vector2i(5,63))
	mode.player.rotation.y = 0.0
	for language: String in Loc.LANGUAGES:
		Loc.apply(language)
		hud._guidance_sample = 0
		await get_tree().process_frame
		await get_tree().process_frame
		assert(guide._goal.text == Loc.t("ILUMINA EL CARTEL DEL PUENTE"))
		assert(guide._caption.text == Loc.t("OBJETIVO"))
		assert(_compact_and_clear(hud,guide))
		for key: String in night.ROUTE_HINTS + ["LLEGA AL PUESTO ALIADO"]:
			guide.update_guidance(Loc.t(key),Vector2i(1,63))
			assert(guide._goal.get_line_count() <= 2)
			assert(_compact_and_clear(hud,guide))
		assert(guide._goal.get_global_rect().end.x < guide._distance.get_global_rect().position.x)
		assert(guide._distance.get_global_rect().end.x <= guide.get_global_rect().end.x)
	Loc.apply("es")
	hud._orders_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(get_tree().paused and not guide.visible)
	var orders := hud._orders_overlay
	var map_button: Button
	for btn: Button in orders.find_children("*","Button",true,false):
		if btn.text == Loc.t("ABRIR MAPA"):
			map_button = btn
	assert(is_instance_valid(map_button))
	map_button.pressed.emit()
	assert(orders.has_node("MissionPlanningMap"))
	hud._close_orders()
	hud._headlight_button.pressed.emit()
	assert(night.headlights)
	for guard in night.patrols:
		guard.get_node("TankMovement").set_physics_process(false)
	var shooter: Tank = night.patrols[0]
	shooter.position = Vector3(0,0,81)
	shooter.rotation.y = PI
	mode.player.position = Vector3(0,0,120)
	assert(not night._illuminates(shooter.turret.get_node("PatrolLamp"),mode.player.position + Vector3.UP*1.35))
	await get_tree().physics_frame
	night.tick(.01)
	assert(night.caught and night.reveal.current and night.reveal.detector == shooter)
	var deadline := Time.get_ticks_msec() + 5500
	while not hud._end_panel.visible and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert(hud._end_panel.visible and not guide.visible)
	var note: Control = hud._end_panel.find_child("DefeatNote",true,false)
	assert(is_instance_valid(note) and note.visible and note.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var details := note.find_children("*","Label",true,false)
	assert(details[0].text == "CAUSA DE LA DERROTA" and details[1].text == "Tus faros te han delatado")
	var actions := hud._end_panel.find_children("*","Button",true,false)
	assert(actions.size() >= 2 and note.get_global_rect().end.y <= actions[0].get_global_rect().position.y)
	print("FOG_HUD_OK: coordinates, 10 locales, map, lights, attacker camera, defeat note")
	get_tree().quit()


func check_completion(mode: StoryMode, hud: Hud) -> void:
	var night := mode.night
	var guide := hud._mission_guidance
	mode.set_process(false)
	mode.player.get_node("TankMovement").set_physics_process(false)
	mode.player.health.invulnerable = true
	for guard in night.patrols:
		guard.get_node("TankMovement").set_physics_process(false)
	assert(mode.player.health.invulnerable and not mode.is_over)
	hud._headlight_button.pressed.emit()
	for i in 3:
		var old_goal := night.objective()
		mode.player.position = night.signs[i].global_position + Vector3(0,-2.2,20)
		mode.player.rotation = Vector3.ZERO
		await get_tree().physics_frame
		night.tick(.3)
		assert(night.signs_read == i and not guide.confirming() and not guide._cue.playing)
		night.tick(.4)
		assert(night.signs_read == i+1 and guide.confirming())
		assert(guide._goal.text == old_goal and guide._distance.modulate.a == 0.0)
		assert(guide._cue.playing and guide._cue.bus == AudioSetup.SFX)
		assert(_compact_and_clear(hud,guide))
		if i == 0 and not OS.get_environment("FOG_HUD_SHOT").is_empty():
			assert(_reticle_clear(hud,guide))
			await _capture("marcado")
		hud._guidance_sample = 0
		await get_tree().process_frame
		await get_tree().process_frame
		assert(guide._goal.text == old_goal)
		if i == 0:
			assert(is_equal_approx(guide.CONFIRM_SECONDS,2.7))
			guide.advance_confirmation(2.0)
			assert(guide.confirming() and guide._goal.text == old_goal)
		guide.advance_confirmation(guide.CONFIRM_SECONDS)
		assert(not guide.confirming() and guide._goal.text == night.objective())
		assert(guide._distance.modulate.a == 1.0)
		assert(_compact_and_clear(hud,guide))
		if i == 0 and not OS.get_environment("FOG_HUD_SHOT").is_empty():
			assert(_reticle_clear(hud,guide))
			await _capture("siguiente")
		guide._cue.stop()
		var rows := preload("res://levels/modes/mission_objectives.gd").rows(mode.mission,mode.recon_sign,mode)
		assert(rows[i].done and not rows[i+1].done)
	var post := night.exit_position(mode.front)
	var third := night.THIRD_SIGN
	var field: Rect2 = mode.world.get_meta(&"playable_field")
	var map := TacticalMap.of(get_tree())
	assert(field.has_point(Vector2(post.x,post.z)))
	assert((Rect2(map.origin,Vector2.ONE*map.size)).has_point(Vector2(post.x,post.z)))
	assert(post - third == Vector3(0,0,-150))
	assert(night._exit_marker.is_in_group(&"radar_marks"))
	mode.player.position = third
	night.tick(.05)
	assert(not mode.is_over and night.bearing() == Vector2i(0,150))
	await check_exit_route(mode,third,post)
	if "--drive-exit" in OS.get_cmdline_user_args():
		await drive_to_exit(mode,hud,third,post)
	else:
		mode.player.position = post + Vector3(0,0,10)
		night.tick(.05)
		assert(not mode.is_over)
		mode.player.position = post
		night.tick(.05)
	assert(mode.is_over and guide.confirming() and not hud._end_panel.visible)
	assert(guide._goal.text == Loc.t("LLEGA AL PUESTO ALIADO") and guide._cue.playing)
	var started := Time.get_ticks_msec()
	while not hud._end_panel.visible and Time.get_ticks_msec() - started < 6500:
		await get_tree().process_frame
	assert(not guide.confirming() and not guide.visible and hud._end_panel.visible)


func _compact_and_clear(hud: Hud, guide: Control) -> bool:
	var box := guide.get_global_rect()
	return is_equal_approx(box.size.x,416) and is_equal_approx(box.size.y,74) and box.end.y <= 182.01 and box.end.y < hud.size.y*.5 - 35


func _capture(stage: String) -> void:
	var prefix := OS.get_environment("FOG_HUD_SHOT")
	if prefix.is_empty():
		return
	# Also capture on a software renderer with the automatic render loop disabled.
	RenderingServer.force_draw()
	await get_tree().process_frame
	var view := get_viewport().get_texture().get_image()
	assert(view != null and not view.is_empty())
	assert(view.save_png(prefix + "-" + stage + ".png") == OK)


# Match Hud._draw_sight and the clamp in Hud._draw_reticle, not the viewport center.
func _drawn_aim(hud: Hud) -> Vector2:
	var raw := hud._reticle_at if hud._reticle_set else hud._aim_screen_point(hud.size * .5)
	var top := 192.0 if hud._message_time > 0.0 and hud._message.text != "" else 150.0
	var bounds := hud._mission_guidance.get_global_rect()
	if raw.x >= bounds.position.x - 26.0 and raw.x <= bounds.end.x + 26.0:
		top = maxf(top,bounds.end.y + 26.0)
	return raw.clamp(Vector2(46,top),hud.size - Vector2(46,46))


func _reticle_clear(hud: Hud, guide: Control) -> bool:
	var aim := _drawn_aim(hud)
	var clear := not guide.get_global_rect().grow(25.0).has_point(aim)
	print("FOG_AIM_CLEAR ",clear," aim=",aim," box=",guide.get_global_rect())
	return clear


func check_exit_route(mode: StoryMode, third: Vector3, post: Vector3) -> void:
	await get_tree().physics_frame
	var state := mode.world.get_world_3d().direct_space_state
	var barrier_mask := Tank.LAYER_BOUNDARY | Tank.LAYER_WORLD | Tank.LAYER_WATER | Terrain.LAYER
	for height in [.65,1.5]:
		for side in [-1.4,0.0,1.4]:
			var offset := Vector3(side,height,0)
			var lane := PhysicsRayQueryParameters3D.create(third+offset,post+offset,barrier_mask)
			assert(state.intersect_ray(lane).is_empty())
	var north_wall := PhysicsRayQueryParameters3D.create(post+Vector3.UP,post+Vector3(0,1,-80),Tank.LAYER_BOUNDARY)
	assert(not state.intersect_ray(north_wall).is_empty())
	for z in [-180.0,-205.0,-228.0]:
		var probe := PhysicsRayQueryParameters3D.create(Vector3(post.x,2,z),Vector3(post.x,-2,z),Tank.LAYER_WORLD)
		assert(not state.intersect_ray(probe).is_empty())
	print("FOG_EXIT_OK: 150 m due north, no old wall, road corridor clear, new edge and ground verified")


func drive_to_exit(mode: StoryMode, hud: Hud, third: Vector3, post: Vector3) -> void:
	var player := mode.player
	player.position = third + Vector3.UP*.15
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	hud.input_source.set_process(false)
	player.get_node("TankMovement").set_physics_process(true)
	player.drive_input = Vector2(0,1)
	var original_scale := Engine.time_scale
	Engine.time_scale = 3.0
	for frame in 1750:
		await get_tree().physics_frame
		mode.night.tick(.01)
		if mode.is_over:
			break
	Engine.time_scale = original_scale
	player.drive_input = Vector2.ZERO
	assert(mode.is_over and absf(player.position.z - post.z) < 9.0)
	print("FOG_DRIVE_OK: tank drove the full exit route and won on arrival at ",player.position)
