extends Node
const PLANNER := preload("res://ui/kursk_planning_map.gd")
func _ready() -> void:
	run.call_deferred()

func _setup_mission(front: int, kind: String, plan: Dictionary, host: Node = null) -> Node3D:
	GameSession.front_choice = front
	GameSession.mission_index = GameSession.missions().find_custom(func(m: Dictionary) -> bool: return m.get("plan_map") == kind)
	assert(GameSession.mission_index >= 0)
	GameSession.set_mission_plan(plan)
	var arena := preload("res://levels/arena.tscn").instantiate()
	(self if host == null else host).add_child(arena)
	while not arena._mounted:
		await get_tree().process_frame
	for i in 4:
		await get_tree().physics_frame
	return arena

func _drop(arena: Node) -> void:
	arena.queue_free()
	await get_tree().process_frame

func _check_zoom_rect(hud: Hud, slider: VSlider, power: Label) -> void:
	var rect := slider.get_global_rect()
	var label_rect := power.get_global_rect()
	var lens_right := hud.size.x * 0.5 + 1.55 * Hud.zoom_lens_radius_x(hud.size)
	assert(rect.position.x >= lens_right + 8.0 and label_rect.position.x >= lens_right + 8.0)
	assert(Rect2(Vector2.ZERO, hud.size).encloses(rect) and Rect2(Vector2.ZERO, hud.size).encloses(label_rect))
	assert(power.get_combined_minimum_size().x <= label_rect.size.x)
	assert(hud.touch.exclusions.has(slider))
	var fire_top := hud.touch.fire_center().y - TouchControls.FIRE_RADIUS * 1.25
	assert(rect.end.y <= fire_top and label_rect.end.y <= fire_top)
	for control in hud.touch.exclusions:
		if control is Radar or (control is HudIcon and control != hud._release):
			assert(not rect.intersects(control.get_global_rect()) and not label_rect.intersects(control.get_global_rect()))
	var mask := hud._binocular_mask.material as ShaderMaterial
	assert(is_equal_approx(float(mask.get_shader_parameter("radius_x")), Hud.zoom_lens_radius_x(hud.size)))


func _check_zoom_layout() -> void:
	var canvas := SubViewport.new()
	canvas.size = Vector2i(1600,720)
	canvas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(canvas)
	var arena := await _setup_mission(Fronts.Id.NORMANDY,"recon",{"flank":1,"sign":0},canvas)
	var story: StoryMode = arena._mode
	var hud: Hud = arena._hud
	var screens := [Vector2i(1600,720),Vector2i(1280,720),Vector2i(1280,960),Vector2i(1800,720)]
	for resolution in screens:
		canvas.size = resolution
		for frame in 4:
			await get_tree().process_frame
		assert(hud.size == Vector2(resolution))
		hud._scope_zoom.value = 24
		await get_tree().process_frame
		assert(hud._scope_zoom.visible and story.recon_tower.magnification == 24)
		_check_zoom_rect(hud,hud._scope_zoom,hud._scope_power)
	# Switch back to the tank optics and check the same actual controls on all formats.
	story.recon_tower.optics.look_at(story._commander.global_position + Vector3.UP*1.6)
	await get_tree().physics_frame
	story.mark_recon()
	assert(story.recon_marked)
	arena._player.set_binoculars(true)
	for resolution in screens:
		canvas.size = resolution
		for frame in 4:
			await get_tree().process_frame
		hud._tank_zoom.value = 10
		await get_tree().process_frame
		assert(hud._tank_zoom.visible and not hud._scope_zoom.visible)
		assert(is_equal_approx(arena._player.camera.fov, arena._player.binocular_fov))
		_check_zoom_rect(hud,hud._tank_zoom,hud._tank_power)
		print("ZOOM_LAYOUT_OK ",resolution)
	await _drop(arena)
	canvas.queue_free()
	await get_tree().process_frame

func run() -> void:
	GameSettings.ensure_loaded()
	GameSettings.difficulty = 1
	Loc.apply("es")
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.skip_intro = true
	GameSession.debug_seed = 1073
	var arena: Node3D
	for entry in [0,1]:
		arena = await _setup_mission(Fronts.Id.AFRICA,"desert",{"entry":entry})
		assert((arena._player.global_position.x < 0) == (entry == 0))
		assert(Water.courses().any(func(c: Water.Course) -> bool: return c.kind == Water.Kind.WADI))
		print("DESERT_WORLD_OK ",entry," ",arena._player.global_position)
		await _drop(arena)
	for front in [Fronts.Id.NORMANDY,Fronts.Id.AFRICA,Fronts.Id.KURSK]:
		for side in [-1,1]:
			arena = await _setup_mission(front,"recon",{"flank":side,"sign":front})
			var story: StoryMode = arena._mode
			assert(story.recon_sign == front and signf(story._commander.position.x) == side)
			assert(story.recon_tower.get_parent() == arena._player.turret and story.observing())
			assert(story._commander.position.z < -45 and story._recon_guards.size() == 4)
			assert(story._commander.health.invulnerable and not arena._player.weapon.authorized)
			assert(story._commander.stats.max_speed == 3.0 and story._commander.concealed_from_instruments)
			var decoys := 0
			for guard in story._recon_guards:
				assert(guard.get_node("AIBrain").process_mode == Node.PROCESS_MODE_DISABLED and guard.concealed_from_instruments)
				if guard.has_meta(&"recon_sign"):
					decoys += 1
					assert(guard.get_meta(&"recon_sign") != story.recon_sign)
			assert(decoys == 2)
			assert(not story.can_mark_recon())
			story.recon_tower.set_zoom(12)
			var cam: Camera3D = story.recon_tower.optics
			var nearby_decoy: Tank = story._recon_guards[2]
			cam.look_at(nearby_decoy.global_position + Vector3.UP*1.6)
			await get_tree().physics_frame
			assert(not story.can_mark_recon())
			cam.look_at(story._commander.global_position + Vector3.UP*1.6)
			await get_tree().physics_frame
			print("RECON_WORLD ",front," ",side," can mark=",story.can_mark_recon()," cam=",cam.global_position)
			if not story.can_mark_recon():
				var ray := PhysicsRayQueryParameters3D.create(cam.global_position,story._commander.global_position+Vector3.UP*1.6,Tank.LAYER_WORLD | Terrain.LAYER)
				print("OCCLUSION ", arena.get_world_3d().direct_space_state.intersect_ray(ray))
			assert(story.can_mark_recon())
			story.mark_recon()
			assert(story.recon_marked and not story.observing())
			assert(not story._commander.health.invulnerable and arena._player.weapon.authorized)
			assert(story._commander.get_node("AIBrain").focus_objective)
			assert(story._recon_exit.z < story._commander.position.z)
			for guard in story._recon_guards:
				assert(guard.get_node("AIBrain").process_mode == Node.PROCESS_MODE_INHERIT and not guard.concealed_from_instruments)
			await _drop(arena)
	# Simulate the opening of the pursuit, not only the order being assigned.
	arena = await _setup_mission(Fronts.Id.NORMANDY,"recon",{"flank":1,"sign":1})
	var pursuit: StoryMode = arena._mode
	pursuit.recon_tower.set_zoom(12)
	pursuit.recon_tower.optics.look_at(pursuit._commander.global_position + Vector3.UP*1.6)
	await get_tree().physics_frame
	pursuit.mark_recon()
	assert(pursuit.recon_marked)
	var initial_distance := pursuit._commander.position.distance_to(pursuit._recon_exit)
	for frame in 360:
		await get_tree().physics_frame
	assert(pursuit._commander.position.distance_to(pursuit._recon_exit) < initial_distance - 3.0)
	print("RECON_PURSUIT_OK")
	await _drop(arena)
	# Easy retains its original distance and guard count; harder modes do not
	# become easier than normal. Verify a second seed on each difficulty.
	GameSession.debug_seed = 2049
	for difficulty in [0,2,3]:
		GameSettings.difficulty = difficulty
		arena = await _setup_mission(Fronts.Id.NORMANDY,"recon",{"flank":1,"sign":0})
		var story: StoryMode = arena._mode
		assert(story._recon_guards.size() == (2 if difficulty == 0 else 5))
		assert(story._commander.position.z == (-12.0 if difficulty == 0 else -54.0))
		story.recon_tower.set_zoom(12)
		story.recon_tower.optics.look_at(story._commander.global_position + Vector3.UP*1.6)
		await get_tree().physics_frame
		assert(story.can_mark_recon())
		print("RECON_DIFFICULTY_OK ",difficulty)
		await _drop(arena)
	GameSettings.difficulty = 1
	arena = await _setup_mission(Fronts.Id.NORMANDY,"signs",{"marked":true})
	arena._mode.night.signs_read = 2
	arena._hud._open_orders()
	arena._hud._open_night_map(arena._mode)
	var overlay: CanvasLayer = arena._hud._orders_overlay.get_node("MissionPlanningMap")
	assert(get_tree().paused and overlay.board.illuminated == 2 and overlay.launch.disabled)
	overlay._cancel()
	assert(get_tree().paused)
	arena._hud._close_orders()
	assert(not get_tree().paused)
	await _drop(arena)
	await _check_zoom_layout()
	print("MISSION_MAPS_WORLD_OK")
	get_tree().quit()
