extends Node

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	assert(GameSession.test_fog_only())
	var menu := preload("res://levels/main_menu.tscn").instantiate()
	add_child(menu)
	assert(GameSession.missions().size() == 1 and GameSession.current_mission().type == "night_route")
	var start: Button
	for button: Button in menu._mission_desk.find_children("*","Button",true,false):
		if button.text == Loc.t("▶ COMENZAR").trim_prefix("▶ "):
			start = button
	assert(is_instance_valid(start))
	get_tree().current_scene = null
	start.pressed.emit()
	while not get_tree().current_scene or not get_tree().current_scene._mounted or Loading.current != null or get_tree().paused:
		await get_tree().process_frame
	var arena := get_tree().current_scene
	var mode: StoryMode = arena._mode
	var hud: Hud = arena._hud
	var night := mode.night
	var guide := hud._mission_guidance
	assert(mode.kind == "night_route" and night.enhanced_patrols() and not mode.has_next_mission())
	await get_tree().process_frame
	await get_tree().process_frame
	assert(guide.visible and guide.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(guide._goal.text == night.objective() and guide._distance.text.ends_with(" m"))
	assert(guide._sector == night.bearing().x and guide.position.y > 103 and guide.position.y < 140)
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
	for frame in 200:
		if hud._end_panel.visible:
			break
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
