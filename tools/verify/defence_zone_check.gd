extends Node
## Exercises the actual story arena rather than simulating a separate objective.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	var bridge := "--bridge" in OS.get_cmdline_user_args()
	GameSession.front_choice = Fronts.Id.NORMANDY if bridge else Fronts.Id.AFRICA
	var title := "EL PUENTE" if bridge else "ALAM EL HALFA"
	GameSession.debug_seed = 69
	GameSession.skip_intro = true
	GameSession.mission_index = GameSession.missions().find_custom(
		func(mission: Dictionary) -> bool: return mission.title == title)
	assert(GameSession.mission_index >= 0)
	Loading.open(tree, "res://levels/arena.tscn", "test")
	while Loading.current != null or tree.paused or tree.current_scene == null or not tree.current_scene._mounted:
		await tree.process_frame
	var arena := tree.current_scene
	var mode: StoryMode = arena._mode
	assert(mode.kind == "defend" and mode.goals_ready and mode.mission.time == (150 if bridge else 180))
	var victory_case := "--victory" in OS.get_cmdline_user_args()
	mode.set_process(false)
	mode._spawn_timer = 100000.0
	var at := mode.player.global_position
	assert(mode._in_defence_zone(mode.player))
	mode.time_left = 3.0
	mode.player.global_position = Vector3(80, at.y, 0)
	mode._process(10.0)
	assert(mode.time_left == 3.0 and not mode.is_over and mode._zone_capture == 0.0)
	assert(mode.status_text() == Loc.t("REGRESA A LA ZONA DE DEFENSA"))
	assert(mode.goal_bearing(0).y == 80)
	var enemy := mode._spawn_enemy(Vector2(0, -90))
	var brain := enemy.get_node("AIBrain") as AIBrain
	mode._process(1.0)
	assert(brain.focus_objective and brain.objective == Vector3.ZERO and mode._zone_capture == 0.0)
	enemy.global_position = Vector3(0, at.y, -9)
	mode._process(7.0)
	assert(not mode.is_over and mode._zone_capture == 7.0 and mode.time_left == 3.0)
	assert(mode.status_text() == Loc.t("EL ENEMIGO ESTÁ TOMANDO LA POSICIÓN · %d s") % 1)
	mode.player.global_position = at
	mode._process(1.0)
	assert(mode._zone_capture == 0.0 and mode.time_left == 2.0 and not brain.focus_objective)
	if victory_case:
		mode._process(2.0)
		assert(mode.is_over and not mode._pending_loss and mode.time_left == 0.0)
	else:
		mode.player.global_position = Vector3(80, at.y, 0)
		mode._process(1.0)
		# Removing the occupier clears capture, even if the player is still out.
		enemy.global_position = Vector3(0, at.y, -90)
		mode._process(20.0)
		assert(not mode.is_over and mode._zone_capture == 0.0)
		enemy.global_position = Vector3(0, at.y, -9)
		mode._process(8.0)
		assert(mode.is_over and mode._pending_loss and mode._zone_lost and not mode.can_continue())
		assert(mode.status_text() == Loc.t("EL ENEMIGO HA TOMADO LA POSICIÓN"))
	var deadline := Time.get_ticks_msec() + 8000
	while not arena._hud._end_panel.visible and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	assert(arena._hud._end_panel.visible and not is_instance_valid(arena._hud._continue_overlay))
	tree.current_scene = null
	arena.queue_free()
	await tree.process_frame
	await tree.process_frame
	print("DEFENCE_ZONE_OK ", title, " · ", "victory" if victory_case else "capture defeat")
	tree.quit()
