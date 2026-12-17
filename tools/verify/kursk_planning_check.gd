extends Node

const MAP_NAME := "MissionPlanningMap"

func _ready() -> void:
	run.call_deferred()

func _mouse(p: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = p
	event.pressed = pressed
	get_viewport().push_input(event, true)

func _click(p: Vector2) -> void:
	_mouse(p, true)
	_mouse(p, false)

func _drag_to(p: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = p
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(event, true)

func _button(root: Node, words: String) -> Button:
	if root is Button and root.text == words:
		return root
	for child: Node in root.get_children():
		var found := _button(child, words)
		if found != null:
			return found
	return null

func run() -> void:
	assert(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"))
	get_tree().root.size = Vector2i(1280,720)
	GameSettings.ensure_loaded()
	Loc.apply("es")
	GameSession.mode = GameSession.Mode.STORY
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.KURSK
	var count := 0
	for front: int in Campaign.DATA:
		for faction: int in Campaign.DATA[front]:
			for mission: Dictionary in Campaign.missions(faction, front):
				if mission.has("plan_map"):
					count += 1
					assert(faction == Fronts.Faction.ALLIES)
	assert(count == 6)
	for locale: String in Loc.LANGUAGES:
		Loc.apply(locale)
		for key: String in Loc.MISSION_MAP_TEXT:
			assert(Loc.MISSION_MAP_TEXT[key].size() == Loc.LANGUAGES.size() - 1 and not Loc.t(key).is_empty())
	Loc.apply("es")
	_test_variants()
	var menu := preload("res://levels/main_menu.tscn").instantiate()
	get_tree().root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var index := GameSession.missions().find_custom(func(m: Dictionary) -> bool: return m.get("plan_map") == "hq")
	assert(index >= 0)
	GameSession.grant_reward_unlock(index)
	menu._page_briefing(index)
	await get_tree().process_frame
	var open := _button(menu, "ABRIR MAPA")
	assert(open != null)
	open.pressed.emit()
	await get_tree().process_frame
	var planning := menu.get_node(MAP_NAME)
	var board: Control = planning.board
	var points: Array[Vector2] = []
	for p: Vector2 in board.points:
		points.append(board.global_position + board._pos(p))
	assert(Loading.current == null and planning.launch.disabled)
	_click(board.global_position + board._pos(Vector2(.8,.8)))
	assert(not board.target_found and planning.launch.disabled)
	_click(points[2])
	assert(board.target_found and planning.launch.disabled)
	_click(points[1])
	assert(board.route.is_empty())
	_click(points[0])
	_click(points[2])
	assert(board.route.size() == 1 and planning.launch.disabled)
	_click(points[1])
	_click(points[2])
	assert(board.route_ready() and not planning.launch.disabled)
	planning.clear_route.pressed.emit()
	assert(board.target_found and board.route.is_empty() and planning.launch.disabled)
	_mouse(points[0], true)
	_drag_to(points[1])
	_drag_to(points[2])
	_mouse(points[2], false)
	assert(board.route_ready() and not planning.launch.disabled)
	_button(planning, "VOLVER").pressed.emit()
	await get_tree().process_frame
	assert(not menu.has_node(MAP_NAME) and Loading.current == null)
	open.pressed.emit()
	await get_tree().process_frame
	planning = menu.get_node(MAP_NAME)
	assert(planning.launch.disabled and not planning.board.target_found)
	_click(points[2])
	for p in points:
		_click(p)
	assert(not planning.launch.disabled)
	get_tree().current_scene = menu
	planning.launch.pressed.emit()
	assert(Loading.current != null)
	await get_tree().scene_changed
	assert(get_tree().current_scene.scene_file_path == "res://levels/arena.tscn")
	while Loading.current != null:
		await get_tree().process_frame
	print("KURSK_PLANNING_OK: briefing, wrong target, ordered taps, drag, erase, cancel, launch, locales")
	get_tree().quit()


func _test_variants() -> void:
	const Board := preload("res://ui/kursk_planning_map.gd").Board
	for front in [Fronts.Id.NORMANDY,Fronts.Id.AFRICA,Fronts.Id.KURSK]:
		var recon := Board.new()
		recon.size = Vector2(1500,480)
		recon.setup({"plan_map":"recon", "front":front}, 2, -1 if front == Fronts.Id.KURSK else 1, -1)
		var wrong: Vector2 = recon._pos(recon.points[1])
		recon._try_point(wrong, wrong)
		assert(not recon.route_ready())
		var correct: Vector2 = recon._pos(recon.points[recon.target_sector])
		recon._try_point(correct, correct)
		assert(recon.route_ready() and recon.result().sign == 2)
		assert(recon.result().flank == (-1 if front == Fronts.Id.KURSK else 1))
		recon.free()
	var board := Board.new()
	board.size = Vector2(1200,480)
	board.setup({"plan_map":"signs","front":Fronts.Id.NORMANDY},0,1,-1)
	var end: Vector2 = board._pos(board.points[2])
	board._try_point(end,end)
	assert(board.route.is_empty())
	for coord: Vector2 in board.points:
		var point: Vector2 = board._pos(coord)
		board._try_point(point,point)
	assert(board.route_ready())
	board.clear_route()
	assert(not board.route_ready())
	board.setup({"plan_map":"signs","front":Fronts.Id.NORMANDY},0,1,2)
	board._try_point(board._pos(board.points[0]),board._pos(board.points[0]))
	assert(board.route.is_empty() and board.illuminated == 2)
	board.setup({"plan_map":"desert","front":Fronts.Id.AFRICA},0,1,-1)
	for i in board.points.size():
		var entry: Vector2 = board._pos(board.points[i])
		board._try_point(entry,entry)
		assert(board.route_ready() and board.result().entry == i)
		GameSession.front_choice = Fronts.Id.AFRICA
		GameSession.mission_index = 0
		GameSession.set_mission_plan(board.result())
		var story := StoryMode.new()
		assert(is_equal_approx(story.player_spawn().origin.x, -70.0 if i == 0 else 66.0))
		story.free()
	board.free()
	GameSession.set_mission_plan({})
	GameSession.front_choice = Fronts.Id.KURSK
