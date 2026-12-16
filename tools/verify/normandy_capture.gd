extends Node

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	GameSettings.ensure_loaded()
	GameSession.skip_intro = true
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.mode = GameSession.Mode.STORY
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.mission_index = 0
	GameSession.menu_page = "briefing"
	var menu := preload("res://levels/main_menu.tscn").instantiate()
	add_child(menu)
	for i in 12:
		await RenderingServer.frame_post_draw
	var viewer: TankViewer = menu._mission_viewer
	var bounds := viewer.get_global_rect()
	var yaw := viewer._holder.rotation.y
	for event in [InputEventScreenTouch.new(), InputEventScreenDrag.new(), InputEventScreenTouch.new()]:
		event.index = 0
		event.position = bounds.get_center()
		if event is InputEventScreenDrag:
			event.relative = Vector2(70, 0)
			event.position.x += 70
		else:
			event.pressed = viewer._finger == -1
		get_viewport().push_input(event, true)
	if is_equal_approx(yaw, viewer._holder.rotation.y) or bounds.end.x > menu.size.x + 1 or bounds.position.x < menu._content.get_global_rect().end.x:
		push_error("Mission preview did not rotate or fit: %s / %s" % [bounds, menu.size])
		get_tree().quit(1)
		return
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://parte.png")
	print("BRIEFING_PASS ", bounds)
	get_tree().quit()
