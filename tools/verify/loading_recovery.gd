extends Node
## Comprobaciones de los errores que antes podían dejar CARGANDO... indefinidamente.
var checks := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("LOADING_RECOVERY: " + message)
		get_tree().quit(1)
		return false
	checks += 1
	return true

func until(test: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while not test.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return test.call()

func run() -> void:
	var tree := get_tree()
	tree.current_scene = null # test fixture survives scene transitions
	Loading.open(tree, "res://levels/does_not_exist.tscn", "TEST")
	if not check(await until(func() -> bool: return Loading.current != null and Loading.current._failed), "missing scene is recoverable"):
		return
	if not check(tree.paused and Loading.current._error_panel != null and Loading.last_report.contains("request_failed"), "failure visible and reported"):
		return
	Loading.current._recover(Loading.MENU)
	if not check(await until(func() -> bool: return Loading.current == null and not tree.paused and is_instance_valid(tree.current_scene)), "return to menu after failure"):
		return
	var menu := tree.current_scene
	if not check(menu.desk_screen.texture != null and menu.find_children("*", "SubViewport", true, false).is_empty(), "home monitor is a static texture"):
		return
	menu._page_front()
	if not check(menu.atlas != null and menu.atlas.find_children("*", "SubViewport", true, false).is_empty(), "atlas has no 3D viewport"):
		return
	var original: Texture2D = menu.desk_screen.texture
	menu.atlas.turn(1)
	if not check(menu.desk_screen.texture != original, "monitor changes with the selected front"):
		return
	menu._page_mode()
	if not check(menu.desk_screen.texture == menu.MONITOR_MAP, "home monitor is restored"):
		return
	# Simulate a mount coroutine which never finishes (watchdog without waiting 45s).
	Loading.open(tree, Loading.MENU, "WATCHDOG", func() -> void: pass)
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	Loading.current._heartbeat_at = Time.get_ticks_msec() - Loading.STALL_MS - 1
	if not check(await until(func() -> bool: return Loading.current != null and Loading.current._failed), "watchdog displays recovery"):
		return
	if not check(Loading.last_report.contains("timeout"), "timeout diagnosed"):
		return
	Loading.current._recover(Loading.MENU)
	if not check(await until(func() -> bool: return Loading.current == null and not tree.paused and is_instance_valid(tree.current_scene)), "retry restores usable menu"):
		return
	# Reproducir la primera entrada al tutorial con calidad manual baja y pantalla de carga real.
	var previous := [GameSettings.graphics_auto, GameSettings.scenery, GameSettings.effects, GameSettings.shadows]
	GameSettings.graphics_auto = false
	GameSettings.scenery = 0
	GameSettings.effects = 0
	GameSettings.shadows = false
	GameSession.mode = GameSession.Mode.TUTORIAL
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	Loading.open(tree, Loading.ARENA, "TUTORIAL")
	var heard_early := false
	var pending_seen := false
	var deadline := Time.get_ticks_msec() + 30000
	while tree.paused and Time.get_ticks_msec() < deadline:
		var arena := tree.current_scene
		if is_instance_valid(arena):
			var tutorial := arena.get_node_or_null("GameMode") as TutorialMode
			var voice := arena.get_node_or_null("VoiceManager") as VoiceManager
			if tutorial != null and not tutorial._pending_instruction.is_empty():
				pending_seen = true
			if voice != null and voice.is_talking():
				heard_early = true
		await tree.process_frame
	var mode := tree.current_scene.get_node_or_null("GameMode") as TutorialMode if is_instance_valid(tree.current_scene) else null
	var completed := mode != null and mode.lesson_index == 0 and mode._pending_instruction.is_empty() and not tree.paused and not tree.root.disable_3d and Loading.current == null
	GameSettings.graphics_auto = previous[0]
	GameSettings.scenery = previous[1]
	GameSettings.effects = previous[2]
	GameSettings.shadows = previous[3]
	GameSettings.apply_graphics_profile()
	if not check(FileAccess.file_exists(Loading.REPORT_PATH) and Loading.last_report.begins_with("OK") and Loading.last_report.contains("preparar gráficos") and pending_seen and not heard_early and completed, "tutorial low graphics: checkpoint, voice deferred until fade, first lesson ready"):
		return
	_finish_test.call_deferred()


func _finish_test() -> void:
	var tree := get_tree()
	# Dejar desaparecer las capas de carga y completar los trabajos del menú.
	var deadline := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
	if not check(Loading._pending.is_empty(), "no outstanding threaded load"):
		return
	if is_instance_valid(tree.current_scene):
		var old := tree.current_scene
		tree.current_scene = null
		old.queue_free()
	deadline = Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
	print("LOADING_RECOVERY checks=%d failures=0" % checks)
	tree.quit.call_deferred()
