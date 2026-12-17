extends Node
const PLANNER := preload("res://ui/kursk_planning_map.gd")
func _ready() -> void:
	run.call_deferred()

func _setup_mission(front: int, kind: String, plan: Dictionary) -> Node3D:
	GameSession.front_choice = front
	GameSession.mission_index = GameSession.missions().find_custom(func(m: Dictionary) -> bool: return m.get("plan_map") == kind)
	assert(GameSession.mission_index >= 0)
	GameSession.set_mission_plan(plan)
	var arena := preload("res://levels/arena.tscn").instantiate()
	add_child(arena)
	while not arena._mounted:
		await get_tree().process_frame
	for i in 4:
		await get_tree().physics_frame
	return arena

func _drop(arena: Node) -> void:
	arena.queue_free()
	await get_tree().process_frame

func run() -> void:
	GameSettings.ensure_loaded()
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
			story.recon_tower.set_zoom(12)
			var cam: Camera3D = story.recon_tower.optics
			cam.look_at(story._commander.global_position + Vector3.UP*1.6)
			await get_tree().physics_frame
			print("RECON_WORLD ",front," ",side," can mark=",story.can_mark_recon()," cam=",cam.global_position)
			if not story.can_mark_recon():
				var ray := PhysicsRayQueryParameters3D.create(cam.global_position,story._commander.global_position+Vector3.UP*1.6,Tank.LAYER_WORLD | Terrain.LAYER)
				print("OCCLUSION ", arena.get_world_3d().direct_space_state.intersect_ray(ray))
			assert(story.can_mark_recon())
			story.mark_recon()
			assert(story.recon_marked and not story.observing())
			await _drop(arena)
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
	print("MISSION_MAPS_WORLD_OK")
	get_tree().quit()
