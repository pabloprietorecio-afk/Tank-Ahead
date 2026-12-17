class_name WorldCompetition
extends ColorRect

const D := preload("res://ui/dossier.gd")
var _week: int
var _clock: Label
var _front: Label
var _best: Label
var _status: Label
var _pending := ""
var _timeout: Timer
var _games: Object
var _online_buttons: Array[Button] = []

func _label(parent: Container, title: String, pixels: int, color: Color) -> Label:
	var item := RankPanel._label(title, pixels, color, true)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

func _button(parent: Container, title: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 74 if primary else 59
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	if title == Loc.t("◀ VOLVER"):
		button.custom_minimum_size.x = 206
	button.add_theme_font_size_override("font_size", 25 if primary else 21)
	D.button(button,primary)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _ready() -> void:
	color = Color("46432a")
	theme = Theme.new()
	theme.default_font = D.font(D.TYPE)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	add_child(page)
	var board := preload("res://ui/campaign_art.gd").Noticeboard.new()
	add_child(board)
	board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.z_index = 1
	move_child(page,0)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 32)
	page.offset_top = 79
	page.offset_bottom = -63
	page.offset_left = 52
	page.offset_right = -49
	page.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	page.add_child(top)
	top.add_child(WorldTrophy.new())
	var header := _label(top,Loc.t("COMPETICIÓN MUNDIAL"),34,D.RED)
	D.style_heading(header)
	page.add_child(D.heading_rule())
	header.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(top, Loc.t("◀ VOLVER"), queue_free).size_flags_horizontal = SIZE_SHRINK_END
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",24)
	page.add_child(row)
	var left := _column(row, 1.65)
	var right := _column(row, 1.0)
	_label(left,Loc.t("RETO SEMANAL"),22,D.RED)
	_front = _label(left,"",29,D.INK)
	_clock = _label(left,"",21,D.INK)
	_best = _label(left,"",21,D.RED)
	_label(left,Loc.t("Dificultad difícil para todos. Cada oleada es más difícil. Juega en solitario y supera tu mejor puntuación."),20,D.INK)
	_online_buttons.append(_button(left,Loc.t("PARTICIPAR Y JUGAR"),_request.bind("play"),true))
	_button(left,Loc.t("Practicar sin enviar puntuación"),_start.bind(false))
	_label(right,"GOOGLE PLAY GAMES",21,D.RED)
	for item in [["weekly","Clasificación semanal"],["rank","Mi posición semanal"],["all","Todas las clasificaciones"],["achievements","Logros"]]:
		_online_buttons.append(_button(right,Loc.t(item[1]),_request.bind(item[0])))
	if PlayLink.competing:
		_button(right,Loc.t("Dejar de competir"), _stop)
	_status = _label(page,"",19,D.INK)
	_status.custom_minimum_size.y = 56
	_timeout = Timer.new()
	_timeout.one_shot = true
	add_child(_timeout)
	_timeout.timeout.connect(_failed)
	if PlayLink.available():
		_games = Engine.get_singleton("TankGames")
		_games.connect("games_result",_result)
		_status.text = Loc.t("Al participar, Google Play Games recibirá tus resultados y logros al terminar cada partida durante esta sesión.")
	else:
		_status.text = Loc.t("Google Play Games no está disponible. Puedes practicar sin conexión.")
		_busy(true)
	_refresh()

func _column(parent: Container, ratio: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	panel.add_theme_stylebox_override("panel",D.box(Color("fff3df44"),16))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	return column

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var now := int(Time.get_unix_time_from_system())
	var week := ServiceRecord.week_at(now)
	if week != _week:
		_week = week
		var d := ServiceRecord.data()
		_front.text = Loc.t(Fronts.NAMES[week % 3]) + "  ·  " + Loc.t(Fronts.FACTION_NAMES[week % 2])
		_best.text = Loc.t("Mejor puntuación en este dispositivo: %d") % (d.best if d.get("week",0) == week else 0)
	var remaining := ServiceRecord.seconds_left(now)
	_clock.text = Loc.t("Termina en %d d %s") % [floori(remaining/86400.0), "%02d:%02d:%02d" % [floori(remaining/3600.0)%24, floori(remaining/60.0)%60, remaining%60]]

func _busy(active: bool) -> void:
	for button in _online_buttons:
		button.disabled = active

func _request(action: String) -> void:
	if not _games or not _pending.is_empty():
		return
	_pending = action
	_busy(true)
	_timeout.start(30)
	_status.text = Loc.t("Conectando con Google Play Games…")
	_games.login()

func _failed() -> void:
	_pending = ""
	_busy(false)
	_timeout.stop()
	_status.text = Loc.t("No se pudo conectar. Reintenta o practica sin conexión.")

func _result(event: String, value: String) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if event in ["error","weekly_rank_error"]:
		_failed()
	elif event == "weekly_rank" and _pending == "loading_rank":
		_pending = ""
		_timeout.stop()
		_busy(false)
		_status.text = PlayLink.rank_text(value)
	elif event == "ready" and _pending in ["play","rank","weekly","all","achievements"]:
		var action := _pending
		_pending = ""
		_busy(false)
		_timeout.stop()
		_status.text = Loc.t("Conectado a Google Play Games")
		match action:
			"play":
				_start(true)
			"rank":
				_pending = "loading_rank"
				_busy(true)
				_timeout.start(15)
				_status.text = Loc.t("Consultando posición…")
				_games.weeklyRank(PlayLink.BOARDS.weekly)
			"weekly":
				_games.showWeekly(PlayLink.BOARDS.weekly)
			_:
				_games.showGames(action == "all")

func _stop() -> void:
	PlayLink.competing = false
	queue_free()

func _start(compete: bool) -> void:
	if is_queued_for_deletion():
		return
	PlayLink.competing = compete
	ServiceRecord.begin_challenge()
	queue_free()
	get_parent().call("_play")
