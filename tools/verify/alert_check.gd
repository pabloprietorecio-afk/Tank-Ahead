extends Node

const Alert := preload("res://levels/modes/base_alert.gd")
var alert: Alert
var arena: Node
var mode: StoryMode
var framed_sources: Array[Node3D] = []

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(alert):
		return
	var camera := alert.reveal
	if camera.detector == null:
		return
	if camera.elapsed < camera.APPROACH or camera.elapsed > camera.APPROACH+camera.HOLD:
		return
	assert(camera.current and not mode.is_over)
	assert(not alert.radar.visible and not alert.take_button.visible)
	assert((-camera.global_basis.z).dot(camera.global_position.direction_to(camera.subject()))>.99)
	assert(camera.global_position.distance_to(camera.subject()) < 9.0)
	assert(camera.global_position.distance_to(camera.origin.origin) > 1.0)
	if not framed_sources.has(camera.detector):
		framed_sources.append(camera.detector)


func _ready() -> void:
	run.call_deferred()

func _at() -> Vector2:
	return Vector2(alert.runner.position.x,alert.runner.position.z)

func _walk(point: Vector2, frames := 360) -> bool:
	var active_frames := 0
	while active_frames < frames:
		if alert.reveal.detector != null:
			await get_tree().physics_frame
			continue
		active_frames += 1
		if _at().distance_to(point) < .24 or alert.climbing>=0.0:
			alert.touch.move_vector = Vector2.ZERO
			return true
		if mode.is_over or not alert.on_foot:
			break
		var heading := _at().direction_to(point)
		alert.touch.move_vector = Vector2(heading.x,-heading.y)
		await get_tree().physics_frame
	alert.touch.move_vector = Vector2.ZERO
	print("Walk ended at ",_at()," heading for ",point," exposure ",alert.lit_time," over ",mode.is_over," detector ",framed_sources)
	return false

func _spawn_and_patrols() -> void:
	var minimum := PackedFloat32Array([INF,INF,INF])
	var maximum := PackedFloat32Array([-INF,-INF,-INF])
	var progressed := [0,0,0]
	var last_waypoint := [0,0,0]
	var previous: Array[Vector3] = []
	for tank in alert.patrols:
		previous.append(tank.position)
	for tick in 1620:
		await get_tree().physics_frame
		assert(not mode.is_over and alert.lit_time == 0)
		if tick%12 == 0:
			for i in alert.patrols.size():
				var tank := alert.patrols[i]
				minimum[i] = minf(minimum[i],tank.position.x)
				maximum[i] = maxf(maximum[i],tank.position.x)
				if alert.lookouts[i].waypoint != last_waypoint[i]:
					progressed[i] += 1
				last_waypoint[i] = alert.lookouts[i].waypoint
				assert(not alert.lookouts[i].sees(alert.eyes.global_position))
				assert((alert.lookouts[i].lamp.light_cull_mask & alert.Office.INDOOR_LAYER)==0)
			for tower in alert.towers:
				assert(not tower.lamp.lights_point(alert.eyes.global_position,[tower.get_rid()]))
		if tick==900:
			for i in alert.patrols.size():
				print("Patrol ",i," from ",previous[i]," to ",alert.patrols[i].position)
	assert(absf(alert.runner.position.y-alert.Office.FLOOR)<.08)
	for point: Vector2 in [Vector2(.9,97),Vector2(-1,94),Vector2(.3,89),Vector2(2.2,86.8)]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x,.5,point.y),Vector3(point.x,-.1,point.y),Tank.LAYER_WORLD)
		var floor_hit := alert.get_world_3d().direct_space_state.intersect_ray(ray)
		assert(not floor_hit.is_empty() and absf(floor_hit.position.y-alert.Office.FLOOR)<.015)
	for i in alert.patrols.size():
		print("Lane ",i," x=",minimum[i]," to ",maximum[i]," turns ",progressed[i])
		assert(maximum[i]-minimum[i] > 28 and progressed[i]>=5)
	print("PASS safe rear spawn, solid floor and three circuits")

func _cross() -> void:
	# Isolate collision and the tank handoff here. The gun/loss cases test real detection.
	for tower in alert.towers:
		tower.lamp.hide()
	for lookout in alert.lookouts:
		lookout.lamp.hide()
	assert(await _walk(Vector2(-10, 82)))
	var path := [Vector2(-10,76),Vector2(-10,69),Vector2(-21,64),Vector2(-24,52),
		Vector2(-17,42),Vector2(-17,36),Vector2(-23,32),Vector2(-24,18),
		Vector2(-5,11),Vector2(-4,1),Vector2(-15,-4),Vector2(-16,-17),Vector2(0,-23)]
	for point in path:
		assert(await _walk(point),"Courtyard route blocked")
	await _walk(Vector2(0,-30))
	for i in 65:
		await get_tree().physics_frame
	assert(not mode.is_over and not alert.on_foot)
	assert(mode.player.camera.current and mode.player.weapon.authorized and not alert.breath.playing)
	assert(alert.radar.observer == null and not alert.hangar_mark.is_in_group(&"radar_marks"))
	assert(alert.leaving_hangar and mode.player.health.invulnerable)
	for tick in 150:
		await get_tree().physics_frame
		assert(alert.leaving_hangar)
		for enemy in alert.patrols:
			assert(not enemy.weapon.fire() and not enemy.trigger_held)
	alert.touch.move_vector = Vector2(0,1)
	var crossed_nose_first := false
	for tick in 450:
		await get_tree().physics_frame
		var hull := mode.player.global_transform * mode.player.collision_bounds
		if mode.player.position.z > -20 and hull.position.z < -20:
			crossed_nose_first = true
			assert(alert.leaving_hangar)
			for enemy in alert.patrols:
				assert(not enemy.weapon.authorized)
		if not alert.leaving_hangar:
			assert(hull.position.z > -20)
			break
	alert.touch.move_vector = Vector2.ZERO
	assert(crossed_nose_first and not alert.leaving_hangar and not mode.player.health.invulnerable)
	for enemy in alert.patrols:
		assert(enemy.weapon.authorized)
	for enemy in alert.patrols:
		assert(enemy.get_node("AIBrain").can_process())
		enemy.health.apply_damage(100000, mode.player)
	assert(mode.is_over and mode.alive == 0)
	print("PASS theft, physical crossing, boarding and battle")

func _reminder() -> void:
	var locale := Loc.language
	for code in Loc.LANGUAGES:
		Loc.apply(code)
		var clip := load("%s/plans_reminder.ogg" % Loc.voice_dir()) as AudioStreamOggVorbis
		assert(clip and clip.get_length()>1.4 and not clip.loop)
		assert(code=="es" or Loc.t(alert.PLANS_REMINDER)!=alert.PLANS_REMINDER)
		assert(code=="es" or Loc.t("SACA EL TANQUE DEL HANGAR")!="SACA EL TANQUE DEL HANGAR")
	Loc.apply(locale)
	assert(alert.radio.stream.resource_path == "%s/plans_reminder.ogg" % Loc.voice_dir())
	assert(await _walk(Vector2(2.2,90.8)))
	assert(await _walk(Vector2(2.2,86.6)))
	assert(alert.reminder_time==0 and not alert.radio.playing)
	assert(await _walk(Vector2(2.2,85.2)))
	assert(alert.radio.playing and alert.orders.text==Loc.t(alert.PLANS_REMINDER))
	var first := alert.reminder_time
	for tick in 30:
		await get_tree().physics_frame
	assert(alert.reminder_time<first-.35)
	assert(await _walk(Vector2(2.2,90.8)))
	assert(await _walk(Vector2(-1.65,90.85)))
	alert.take_plans()
	assert(alert.has_plans and not alert.radio.playing)
	assert(await _walk(Vector2(2.2,90.85)))
	assert(await _walk(Vector2(2.2,85.2)))
	assert(not alert.radio.playing and alert.reminder_time==0)
	print("PASS doorway reminder plays in ",locale," and stops after theft; ten radio assets and captions validated")

func _capture() -> void:
	for view in ["interior","planos","patio"]:
		if view == "planos":
			alert.runner.position = Vector3(-1.41,alert.Office.FLOOR,91.10)
			alert.runner.rotation.y = .45
			alert.eyes.rotation.x = -.35
		elif view == "patio":
			alert.take_plans()
			assert(alert.has_plans and alert.radar.visible)
			alert.runner.position = Vector3(8,0,76)
			alert.runner.rotation.y = .32
			alert.eyes.rotation.x = 0
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		assert(shot.save_png("/tmp/despacho-%s.png" % view)==OK)
	# Sample the same patch of parquet while the eye moves a centimetre each frame.
	# A disappearing slab would replace the warm wood with the dark outdoor ground.
	var prior := Color.BLACK
	alert.runner.rotation.y = 0
	alert.eyes.rotation.x = -.87
	for i in 6:
		alert.runner.position = Vector3(-1.30+i*.01,alert.Office.FLOOR,94.0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		var middle := frame.get_size()/2
		var sample := Color(0,0,0)
		for y in range(-16,17,4):
			for x in range(-16,17,4):
				sample += frame.get_pixelv(middle+Vector2i(x,y))/81.0
		assert(sample.r > sample.b*1.12 and sample.r > .12)
		if i>0:
			assert(absf(prior.get_luminance()-sample.get_luminance())<.06)
		prior = sample
	print("PASS first-person render and stable parquet during movement")

func run() -> void:
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.mission_index = GameSession.missions().size()-1
	GameSession.debug_seed = 69
	var args := OS.get_cmdline_user_args()
	if args.size()>1:
		GameSettings.ensure_loaded()
		GameSettings.set_language(args[1])
	arena = preload("res://levels/arena.tscn").instantiate()
	add_child(arena)
	mode = arena._mode
	assert(mode.kind == "base_alert")
	while mode.base_alert == null or mode.base_alert.mode == null:
		await get_tree().process_frame
	alert = mode.base_alert
	await get_tree().physics_frame
	var scenario := OS.get_cmdline_user_args()[0]
	if scenario == "capture":
		await _capture()
		get_tree().quit()
		return
	assert(alert.eyes.current and mode.alive == 3 and not mode.player.weapon.fire() and not alert.breath.playing)
	alert.pause_button.pressed.emit()
	assert(get_tree().paused and arena._hud.visible)
	arena._hud._set_paused(false)
	assert(not alert.has_plans and not alert.radar.visible)
	alert.take_plans()
	assert(not alert.has_plans)
	if scenario == "reminder":
		await _reminder()
	elif scenario == "breath":
		var stream := alert.breath.stream as AudioStreamOggVorbis
		assert(stream.loop and stream.get_length()>14)
		assert(await _walk(Vector2(.8,91.0)))
		assert(alert.breath.playing and alert.breath.volume_db>-14 and alert.breath.pitch_scale==1.0)
		var under_load := alert.breath.volume_db
		for i in 45:
			await get_tree().physics_frame
		assert(alert.breath.playing and alert.breath.volume_db<under_load)
		for i in 230:
			await get_tree().physics_frame
		assert(not alert.breath.playing)
		assert(await _walk(Vector2(.9,95.0)))
		assert(alert.breath.playing)
		print("PASS recorded breathing starts, recovers, stops and restarts")
	elif scenario == "patrol":
		await _spawn_and_patrols()
	else:
		assert(await _walk(Vector2(-1.65,90.85)))
		assert(alert.take_button.visible and alert.exertion > .1 and alert.breath.volume_db > -30)
		alert.take_button.pressed.emit()
		assert(alert.has_plans and not alert.plans.visible and alert.radar.visible)
		assert(alert.radar.center_position == alert.runner.global_position)
		assert(alert.hangar_mark.is_in_group(&"radar_marks") and alert.hangar_mark.position.distance_to(mode.player.position)<1)
		var scope := alert.radar.toggle_scope()
		assert(scope.center_position == alert.runner.global_position)
		alert.radar.toggle_scope()
		assert(mode.player.stats.nation == Fronts.player_stats(GameSession.front,Fronts.Faction.AXIS).nation)
		assert(await _walk(Vector2(2.2,90.85)))
		assert(await _walk(Vector2(2.2,84.8)))
		assert(await _walk(Vector2(6.6,84.8)))
		assert(await _walk(Vector2(6.6,82)))
		if scenario in ["left","right"]:
			var x := -30.5 if scenario == "left" else 30.5
			assert(await _walk(Vector2(x,82)))
			assert(not await _walk(Vector2(x,60),185))
			assert(alert.runner.position.z > 70 and alert.runner.position.z < 71.2 and not mode.is_over)
			print("PASS physical perimeter ",scenario)
		elif scenario == "gun":
			# Put the runner in the first patrol's open lane while keeping the real beam,
			# acquisition timer and sight ray. Freeze the hull to make this fixture repeatable.
			var lookout := alert.lookouts[0]
			for tower in alert.towers:
				tower.lamp.hide()
			for i in range(1, alert.lookouts.size()):
				alert.lookouts[i].lamp.hide()
			lookout.tank.get_node("TankMovement").set_physics_process(false)
			lookout.tank.position = Vector3(-8, 0, 63)
			alert.runner.position = Vector3(-3.8, 0, 67.5)
			lookout.scan_phase = -.55
			lookout.tank.turret_controller.aim_at(alert.eyes.global_position)
			lookout.lamp.look_at(alert.eyes.global_position)
			for i in 200:
				if mode.is_over:
					break
				await get_tree().physics_frame
				if alert.reveal.detector == null:
					lookout.lamp.look_at(alert.eyes.global_position)
			assert(mode.is_over and not mode.player.weapon.authorized)
			assert(framed_sources == [alert.patrols[0]] and alert.reveal.current)
			print("PASS the first confirmed tank sighting frames the detector and ends the attempt")
		elif scenario == "loss":
			alert.runner.position = Vector3(-10,0,69)
			alert.towers[0].phase = -1.1
			for i in 580:
				if mode.is_over:
					break
				await get_tree().physics_frame
			print("Loss result ",mode.is_over," tower ",alert.lit_time)
			assert(mode.is_over and alert.lit_time>=alert.TOWER_ALARM_TIME and not mode.player.weapon.authorized)
			assert(framed_sources==[alert.towers[0]] and alert.reveal.current)
			print("PASS camera identifies the detecting tower before defeat")
		elif scenario == "cross":
			await _cross()
		else:
			assert(false,"Unknown scenario")
	set_physics_process(false)
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
