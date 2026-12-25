class_name Loading
extends CanvasLayer
## Pantalla de carga siempre activa; la escena se lee en segundo plano y el montaje
## que necesita el hilo principal cede cuadros. Nunca recurrir a una lectura síncrona.

const MENU := "res://levels/main_menu.tscn"
const ARENA := "res://levels/arena.tscn"
const REPORT_PATH := "user://last_loading.txt"
const FAILURE_PATH := "user://last_loading_failure.txt"
const FADE := 0.4
const BUDGET_MS := 6
const STALL_MS := 45000
const MAX_SAMPLES := 9000
static var _pending: Dictionary = {}
static var _tutorial_recovery := false
static var current: Loading
static var last_report := ""
static var last_failure := ""

var warm_retry := false
var title := ""
var _path := ""
var _art: LoadingArt
var _fading := -1.0
var _mark := 0
var _trace := false
var _frame_at := 0
var _work_at := 0
var _heartbeat_at := 0
var _started_at := 0
var _last_checkpoint := -2000
var _gaps := PackedInt32Array()
var _stage := ""
var _phases := PackedStringArray()
var _longest := 0
var _slow := 0
var _frames := 0
var _failed := false
var _recovering := false
var _background := false
var _error_panel: Control


static func _request(path: String) -> bool:
	if _pending.has(path):
		return true
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return false
	_pending[path] = true
	return true


static func prepare_menu() -> void:
	if last_report.is_empty() and FileAccess.file_exists(REPORT_PATH):
		last_report = FileAccess.get_file_as_string(REPORT_PATH)
	if last_failure.is_empty() and FileAccess.file_exists(FAILURE_PATH):
		last_failure = FileAccess.get_file_as_string(FAILURE_PATH)
	if last_report.begins_with("EN CURSO"):
		# La sesión anterior terminó sin finalizar el cargador; no presupone un crash.
		last_failure = "INTERRUMPIDA | " + last_report
		# Si se cerró la app en el primer dibujo 3D del tutorial, un nuevo intento AUTO
		# puede entrar con el presupuesto mínimo sin tocar las preferencias manuales.
		_tutorial_recovery = last_report.contains("arena.tscn | preparar gráficos") and last_report.contains("modo=%d |" % GameSession.Mode.TUTORIAL)
		var interrupted := FileAccess.open(FAILURE_PATH, FileAccess.WRITE)
		if interrupted:
			interrupted.store_string(last_failure)
	_request(MENU)


## Preleer solamente al llegar a la ficha de misión y solo en terminales con margen.
## En móviles de poca RAM no retenemos una segunda escena y sus dependencias.
static func prepare_arena() -> void:
	if OS.get_name() != "Android" or GameSettings.performance_tier < PerformanceProfile.UPPER:
		return
	GameSettings.poll_hardware()
	if not GameSettings.memory_pressure and GameSettings.thermal_status < 3:
		_request(ARENA)


static func open(tree: SceneTree, path: String, heading: String = "", restart: Callable = Callable()) -> void:
	if current != null:
		return
	if _tutorial_recovery and path == ARENA and GameSession.mode == GameSession.Mode.TUTORIAL:
		_tutorial_recovery = false
		GameSettings.ensure_loaded()
		if OS.get_name() == "Android" and GameSettings.graphics_auto:
			GameSettings.set_performance_stage(PerformanceProfile.MAX_STAGE)
	var screen := Loading.new()
	screen.title = heading
	screen._path = path
	screen.warm_retry = restart.is_valid()
	tree.root.add_child(screen)
	tree.paused = true
	tree.root.disable_3d = true
	screen._note(0.0, "leer la escena")
	# Dibujar antes de cualquier montaje o petición de recursos.
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(screen) or current != screen or screen._failed:
		return
	# Ocultar cualquier visor 3D independiente del menú anterior, también durante I/O.
	if tree.current_scene is CanvasItem:
		(tree.current_scene as CanvasItem).hide()
	if restart.is_valid():
		restart.call_deferred()
		return
	if not _request(path):
		screen._fail("request_failed")
		return
	var progress: Array = []
	while is_instance_valid(screen) and current == screen and not screen._failed:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(path) as PackedScene
			_pending.erase(path)
			if packed == null:
				screen._fail("not_a_scene")
				return
			screen._note(0.22, "montar la escena")
			await tree.process_frame
			if not is_instance_valid(screen) or screen._failed or current != screen:
				return
			var result := tree.change_scene_to_packed(packed)
			if result != OK:
				screen._fail("change_scene_%d" % result)
			return
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.erase(path)
			screen._fail("threaded_load_%d" % status)
			return
		if not progress.is_empty():
			var value := clampf(float(progress[0]), 0.0, 1.0) * 0.20
			if value > screen._art.goal:
				screen._note(value, "leer la escena")
		await tree.process_frame


static func step(progress: float, what: String = "") -> void:
	var screen := current
	if screen == null or screen._failed:
		return
	screen._note(progress, what)
	if screen.warm_retry:
		await breathe()
	else:
		await screen.get_tree().process_frame
		if is_instance_valid(screen):
			screen._work_at = Time.get_ticks_msec()


static func breathe() -> void:
	var screen := current
	if screen == null or screen._failed:
		return
	var now := Time.get_ticks_msec()
	screen._heartbeat_at = now
	if now - screen._work_at < BUDGET_MS:
		return
	await screen.get_tree().process_frame
	if is_instance_valid(screen):
		screen._work_at = Time.get_ticks_msec()


static func close(wait_for_fade: bool = false) -> void:
	var screen := current
	if screen == null or screen._failed:
		return
	screen._note(0.98, "preparar gráficos")
	# Guardar y pintar la fase real antes del primer cuadro 3D, incluso si el driver se bloquea.
	screen._checkpoint()
	screen._art.snap_progress()
	if not screen.warm_retry:
		await screen.get_tree().process_frame
		await screen.get_tree().process_frame
		if not is_instance_valid(screen) or current != screen or screen._failed:
			return
	screen.get_tree().root.disable_3d = false
	for i in (1 if screen.warm_retry else 3):
		await screen.get_tree().process_frame
		if not is_instance_valid(screen) or screen._failed or current != screen:
			return
	screen._note(1.0, "fin")
	screen._report("OK")
	current = null
	screen._fading = 0.0
	if wait_for_fade:
		await screen.tree_exited


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	if current == null and get_tree() != null:
		get_tree().root.disable_3d = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_trace = OS.get_environment("LOAD_TIMES") != ""
	_started_at = Time.get_ticks_msec()
	_mark = _started_at
	_work_at = _started_at
	_heartbeat_at = _started_at
	_art = LoadingArt.new()
	_art.title = title
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_art)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_background = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_background = false
		_heartbeat_at = Time.get_ticks_msec()
		_frame_at = 0


func _note(progress: float, what: String) -> void:
	var now := Time.get_ticks_msec()
	_art.goal = maxf(_art.goal, clampf(progress, 0.0, 1.0))
	_heartbeat_at = now
	if what == _stage:
		return
	if not _stage.is_empty():
		_phases.append("%s=%dms" % [_stage, now - _mark])
	_stage = what
	_mark = now
	_art.phase = what
	if now - _last_checkpoint >= 2000:
		_checkpoint()
	if _trace:
		print("CARGA fase «%s» %.2f" % [what, progress])


func _checkpoint() -> void:
	var now := Time.get_ticks_msec()
	_last_checkpoint = now
	var checkpoint := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if checkpoint:
		checkpoint.store_string("EN CURSO | %s | %s | %dms | modo=%d | %s" % [_path.get_file(), _stage, now - _started_at, GameSession.mode, GameSettings.performance_diagnostics()])


func _fail(reason: String) -> void:
	if _failed:
		return
	_failed = true
	_report(reason)
	# Dejar la escena incompleta en pausa hasta que el jugador elija cómo recuperar.
	get_tree().root.disable_3d = true
	var panel := ColorRect.new()
	panel.color = Color(0.025, 0.035, 0.025, 1.0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	_error_panel = panel
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(430, 0)
	column.add_theme_constant_override("separation", 20)
	center.add_child(column)
	var label := Label.new()
	label.text = Loc.t("No se ha podido completar la carga.")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 26)
	column.add_child(label)
	var retry := Button.new()
	retry.text = Loc.t("REINTENTAR")
	retry.custom_minimum_size.y = 68
	retry.pressed.connect(_recover.bind(_path))
	column.add_child(retry)
	var back := Button.new()
	back.text = Loc.t("MENÚ PRINCIPAL") if _path != MENU else Loc.t("CERRAR")
	back.custom_minimum_size.y = 68
	if _path != MENU:
		back.pressed.connect(_recover.bind(MENU))
	else:
		back.pressed.connect(func() -> void: get_tree().quit())
	column.add_child(back)


func _recover(path: String) -> void:
	if _recovering:
		return
	_recovering = true
	# Segundo intento del tutorial: si AUTO está activo, priorizar poder entrar al campo.
	if path == ARENA and _path == ARENA and GameSession.mode == GameSession.Mode.TUTORIAL and OS.get_name() == "Android" and GameSettings.graphics_auto:
		GameSettings.set_performance_stage(PerformanceProfile.MAX_STAGE)
	var tree := get_tree()
	var old := tree.current_scene
	# Cancelar cualquier montaje suspendido antes de abrir otra pantalla.
	if is_instance_valid(old):
		tree.current_scene = null
		old.queue_free()
	await tree.process_frame
	if current != self:
		return
	current = null
	queue_free()
	open(tree, path, title if path == _path else "A TANK STORY")


func frame_times() -> PackedInt32Array:
	return _gaps


func _report(result: String) -> void:
	var phases := _phases.duplicate()
	phases.append("%s=%dms" % [_stage, Time.get_ticks_msec() - _mark])
	var sorted := Array(_gaps)
	sorted.sort()
	var median: int = int(sorted[sorted.size() / 2]) if not sorted.is_empty() else 0
	last_report = "%s | %s | %.1fs | %d cuadros | máximo %dms | mediana %dms | >50ms: %d | %s" % [
		result, _path.get_file(), (Time.get_ticks_msec() - _started_at) / 1000.0,
		_frames, _longest, median, _slow, " / ".join(phases)]
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file:
		file.store_string(last_report)
	if result != "OK":
		last_failure = last_report
		var failure := FileAccess.open(FAILURE_PATH, FileAccess.WRITE)
		if failure:
			failure.store_string(last_failure)
	print("CARGA ", last_report)


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _fading < 0.0 and not _failed and _frame_at > 0:
		var gap := now - _frame_at
		_frames += 1
		_longest = maxi(_longest, gap)
		_slow += int(gap > 50)
		if _gaps.size() < MAX_SAMPLES:
			_gaps.append(gap)
		if _trace and gap > 50:
			print("CARGA cuadro largo: %dms (%s)" % [gap, _stage])
	_frame_at = now
	if _fading < 0.0:
		if not _failed and not _background and now - _heartbeat_at > STALL_MS:
			_fail("timeout:" + _stage)
		return
	_fading += delta
	_art.modulate.a = 1.0 - clampf(_fading / (0.12 if warm_retry else FADE), 0.0, 1.0)
	if _art.modulate.a <= 0.0:
		queue_free()
