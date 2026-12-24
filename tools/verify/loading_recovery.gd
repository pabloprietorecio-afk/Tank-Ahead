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
	if not check(FileAccess.file_exists(Loading.REPORT_PATH), "local loading report saved"):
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
