extends Node
## Medición de rendimiento de Supervivencia Puerto mirando al buque con el mar
## en pantalla. Uso:
##   godot --path . res://tools/verify/puerto_perf.tscn -- --label=antes [--freeze-ship] [--shot=nombre]
## Deja correr la partida unos segundos (como jugando), pausa el juego y mide
## el render de esa vista fija: ms/frame, draw calls y primitivas.
## OJO: en un PC de escritorio las cifras absolutas no valen para el móvil;
## sirve la comparación entre estados y los draw calls.

var _label := "sin-etiqueta"
var _freeze_ship := false
var _shot := ""
var _night := false
var _cam_city := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--label="):
			_label = arg.trim_prefix("--label=")
		elif arg == "--freeze-ship":
			_freeze_ship = true
		elif arg.begins_with("--shot="):
			_shot = arg.trim_prefix("--shot=")
		elif arg == "--night":
			_night = true
		elif arg == "--cam=ciudad":
			_cam_city = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	run.call_deferred()


func run() -> void:
	GameSession.mode = GameSession.Mode.SURVIVAL
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	GameSession.skip_intro = true
	GameSession.debug_seed = 20261220
	Loc.apply("es")
	var tree := get_tree()
	tree.current_scene = null
	Loading.open(tree, "res://levels/arena.tscn", "Puerto")
	var guard: int = 0
	while (tree.current_scene == null or Loading.current != null or not tree.current_scene._mounted) and guard < 3600:
		await tree.process_frame
		guard += 1
	var arena: Node = tree.current_scene
	var mode: SurvivalMode = arena._mode
	# Esperar a la oleada 1 y saltar el cine de entrada.
	guard = 0
	while mode.wave < 1 and guard < 1800:
		await tree.process_frame
		guard += 1
	await tree.create_timer(0.5).timeout
	for node in arena.get_children():
		if node is PuertoCine:
			(node as PuertoCine).finish()
	await tree.process_frame
	var ship: Ship = mode._ship
	if _night:
		mode._make_night()
	if _freeze_ship and ship != null:
		ship.set_process(false)
	# Cámara fija al sur del buque, mirándolo con el mar llenando media pantalla,
	# como cuando Pablo gira hacia el barco desde la costa.
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 4000.0
	arena.add_child(cam)
	if _cam_city:
		cam.global_position = Vector3(0.0, 14.0, 95.0)
		cam.look_at(Vector3(0.0, 6.0, -120.0), Vector3.UP)
	else:
		cam.global_position = ship.global_position + Vector3(6.0, 9.0, 125.0)
		cam.look_at(ship.global_position + Vector3(0.0, 4.0, 0.0), Vector3.UP)
	cam.current = true
	# Cinco segundos de partida real antes de medir.
	await tree.create_timer(5.0).timeout
	cam.current = true
	var ship_children: int = ship._model.get_child_count() if ship != null else -1
	var ship_nodes: int = _count_nodes(ship) if ship != null else -1
	tree.paused = true
	# Calentamiento y medición de 180 fotogramas de render de la vista fija.
	for i in 30:
		await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var draw_calls: float = 0.0
	var primitives: float = 0.0
	var objects: float = 0.0
	var last: int = Time.get_ticks_usec()
	for i in 180:
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
		draw_calls = maxf(draw_calls, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives = maxf(primitives, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		objects = maxf(objects, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	samples.sort()
	var total: float = 0.0
	for s in samples:
		total += s
	var mean: float = total / samples.size()
	var median: float = samples[samples.size() / 2]
	print("PERF %s ms_media=%.3f ms_mediana=%.3f fps_media=%.1f draw_calls=%d primitivas=%d objetos=%d hijos_modelo_buque=%d nodos_buque=%d resolucion=%s" % [
		_label, mean, median, 1000.0 / mean, int(draw_calls), int(primitives), int(objects),
		ship_children, ship_nodes, str(get_viewport().get_visible_rect().size)])
	if _shot != "":
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://capturas"))
		img.save_png(ProjectSettings.globalize_path("res://capturas/" + _shot + ".png"))
		print("PERF SHOT ", _shot)
	tree.paused = false
	tree.quit(0)


func _count_nodes(node: Node) -> int:
	var n: int = 1
	for child in node.get_children():
		n += _count_nodes(child)
	return n
