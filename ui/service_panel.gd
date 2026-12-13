class_name ServicePanel
extends ColorRect

const GOLD = RankPanel.GOLD
const TEXT = RankPanel.TEXT
const MUTED = RankPanel.MUTED
var body: VBoxContainer
var tabs: HBoxContainer
var stats: Dictionary
var earned: Array[int]
var scroll: ScrollContainer
var menu: Control

static func open(host: Control) -> ServicePanel:
	var view := ServicePanel.new()
	view.menu = host
	host.add_child(view)
	return view

func _button(title: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 56
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", RankPanel._box(Color("20291f"), 12))
	b.pressed.connect(action)
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("10150ffb")
	stats = ServiceRecord.data()
	earned = ServiceRecord.medals(stats)
	var page := VBoxContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 26)
	page.add_theme_constant_override("separation", 14)
	var head := HBoxContainer.new()
	page.add_child(head)
	head.add_child(RankBadge.create(Ranks.rank(), 76))
	var heading := RankPanel._label("  " + Ranks.name_of(Ranks.rank()), 29, GOLD)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(heading)
	head.add_child(RankPanel._label(Loc.t("TUS MÉRITOS: %d") % Ranks.merits() + "     ", 21, TEXT))
	head.add_child(_button(ServiceRecord.tr2("CERRAR","CLOSE"), queue_free))
	tabs = HBoxContainer.new()
	page.add_child(tabs)
	var names := [ServiceRecord.tr2("EXPEDIENTE","SERVICE RECORD"), ServiceRecord.tr2("MEDALLAS","MEDALS") + "  %d/40" % earned.size(), Loc.t("ESCALAFÓN"), ServiceRecord.tr2("HISTORIAL","HISTORY"), ServiceRecord.tr2("RETO SEMANAL","WEEKLY CHALLENGE")]
	for i in names.size():
		var tab := _button(names[i], _show_tab.bind(i))
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(tab)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	_show_tab(0)

func _row(parent: Container, title: String, value: String, icon: Control = null, bright := true) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var bg := RankPanel._box(Color("253024") if bright else Color("1b211a"), 10)
	bg.set_border_width_all(0)
	bg.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", bg)
	parent.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	panel.add_child(line)
	if icon:
		line.add_child(icon)
	var label := RankPanel._label(title, 20, TEXT if bright else MUTED)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(label)
	line.add_child(RankPanel._label(value, 20, GOLD if bright else MUTED))

func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	return grid

func _show_tab(index: int) -> void:
	for node in body.get_children():
		body.remove_child(node)
		node.queue_free()
	for tab in tabs.get_children():
		tab.add_theme_color_override("font_color", GOLD if tab.get_index() == index else MUTED)
	scroll.scroll_vertical = 0
	match index:
		0:
			if PlayLink.available():
				body.add_child(_button("Google Play Games", _connect_games))
			var alias := LineEdit.new()
			alias.placeholder_text = ServiceRecord.tr2("Nombre del comandante", "Commander name")
			alias.max_length = 22
			alias.text = str(stats.get("alias",""))
			alias.custom_minimum_size.y = 48
			alias.add_theme_font_size_override("font_size", 22)
			alias.text_changed.connect(_save_alias)
			body.add_child(alias)
			var grid := _grid()
			var duration: int = stats.get("seconds", 0)
			var favorite := "—"
			var vehicles: Dictionary = stats.get("vehicles", {})
			for tank in vehicles:
				if vehicles[tank] > vehicles.get(favorite, 0):
					favorite = tank
			_row(grid, ServiceRecord.tr2("Misiones","Missions"), "%d / 48" % stats.missions)
			_row(grid, ServiceRecord.tr2("Mejor oleada","Best wave"), str(stats.wave))
			_row(grid, ServiceRecord.tr2("Batallas","Battles"), str(stats.games))
			_row(grid, ServiceRecord.tr2("Tiempo de servicio","Time served"), "%dh %02dm" % [floori(duration / 3600.0), floori(duration / 60.0) % 60])
			_row(grid, ServiceRecord.tr2("Victorias","Wins"), str(stats.wins))
			_row(grid, ServiceRecord.tr2("Victorias en historia y CTF","Story & CTF win rate"), "%.1f%%" % (100.0 * stats.wins / stats.matches) if stats.get("matches",0) else "—")
			_row(grid, ServiceRecord.tr2("Mejor racha","Best win streak"), str(stats.streak))
			_row(grid, ServiceRecord.tr2("Capturas del equipo","Team captures"), str(stats.flags))
			_row(grid, ServiceRecord.tr2("Vehículo favorito","Favorite vehicle"), favorite)
			_row(grid, ServiceRecord.tr2("Medallas","Medals"), "%d / 40" % earned.size())
			body.add_child(RankPanel._label(ServiceRecord.tr2("Las estadísticas nuevas cuentan desde la actualización.","New statistics count from this update onward."), 17, MUTED))
		1:
			var grid := _grid()
			for i in 40:
				var k := floori(i / 5.0)
				var target: int = ServiceRecord.TARGETS[k][i % 5]
				var icon := RankBadge.create(i % 5 + 11, 52)
				icon.dim = not earned.has(i)
				icon.ribbon = k
				_row(grid, ServiceRecord.title(i), "%d / %d" % [mini(stats[ServiceRecord.KEYS[k]],target),target], icon, not icon.dim)
		2:
			var how := RankPanel._label(Loc.t("MÉRITOS: MISIÓN DE LA HISTORIA GANADA 100 · TUTORIAL 50 · CADA OLEADA QUE BATE TU RÉCORD DE SUPERVIVENCIA 10 · VICTORIA EN CAPTURA LA BANDERA 40"), 17, MUTED)
			how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_child(how)
			var grid := _grid()
			var rank := Ranks.rank()
			for i in Ranks.NAMES.size():
				var cost := str(Ranks.MERITS[i])
				if i >= 10:
					cost = Loc.t("%d + 48 MISIONES") % Ranks.MERITS[i]
				if i > 10:
					cost += " + %d " % Ranks.REQUIRED[i-10] + ServiceRecord.tr2("MEDALLAS","MEDALS")
				_row(grid, Ranks.name_of(i), cost, RankBadge.create(i, 42), i <= rank)
		3:
			if not stats.get("history", []).size():
				body.add_child(RankPanel._label(ServiceRecord.tr2("Completa tu primera partida.","Finish your first game."), 22, TEXT))
			for item in stats.get("history", []):
				var result := ServiceRecord.tr2("Victoria","Victory") if item[1] else ServiceRecord.tr2("Sin victoria","No win")
				_row(body, Loc.t(GameSession.MODE_NAMES[item[0]]) + "   /   " + item[3], str(item[2]) if item[0] == GameSession.Mode.SURVIVAL else result)
		5:
			_cloud_page()
		4:
			var week := ServiceRecord.week()
			_row(body, Loc.t("SUPERVIVENCIA"), Loc.t(Fronts.NAMES[week % 3]) + "   /   " + Loc.t(Fronts.FACTION_NAMES[week % 2]))
			_row(body, ServiceRecord.tr2("Récord semanal local","Local weekly best"), str(stats.best if stats.get("week",0) == week else 0))
			body.add_child(RankPanel._label(ServiceRecord.tr2("Nuevo reto cada lunes a las 00:00 UTC. Consigue puntos para sumar una semana.","New challenge every Monday at 00:00 UTC. Score points to earn a week."), 18, MUTED))
			body.add_child(_button(ServiceRecord.tr2("JUGAR","PLAY"), _challenge.bind(week)))

func _challenge(week: int) -> void:
	if week != ServiceRecord.week():
		_show_tab(4)
		return
	ServiceRecord.challenge = week
	GameSession.mode = GameSession.Mode.SURVIVAL
	GameSession.front_choice = week % 3
	GameSession.faction = week % 2
	GameSession.tank_choice = ""
	GameSession.clear_reward_unlock()
	queue_free()
	menu.call("_play")

var games: Object
var remote := ""

func _connect_games() -> void:
	games = Engine.get_singleton("TankGames")
	if not games.is_connected("games_result", _games_result):
		games.connect("games_result", _games_result)
	games.login()

func _games_result(event: String, value: String) -> void:
	if not is_inside_tree() or not games:
		return
	if event == "ready":
		PlayLink.publish(games)
		games.snapshot("", "")
		return
	if event == "preview":
		remote = value
		_show_tab(5)
		return
	var status := ServiceRecord.tr2("No se pudo sincronizar. Tu partida local sigue disponible.","Sync failed. Your local save is still available.")
	if event == "saved":
		status = ServiceRecord.tr2("Partida guardada en la nube.","Game saved to the cloud.")
	if event == "conflict":
		status = ServiceRecord.tr2("Hay dos partidas en conflicto. Se conservan ambas.","Two cloud saves conflict. Both have been kept.")
	_notice(status)

func _notice(message: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.dialog_text = message
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.popup_centered()

func _cloud_page() -> void:
	body.add_child(_button(ServiceRecord.tr2("Logros","Achievements"), func(): games.showGames(false)))
	body.add_child(_button(ServiceRecord.tr2("Clasificaciones","Leaderboards"), func(): games.showGames(true)))
	var parsed := PlayLink.unpack(remote)
	if remote != "" and parsed.is_empty():
		body.add_child(RankPanel._label(ServiceRecord.tr2("Copia incompatible","Incompatible save"),20,TEXT))
		return
	_row(body, ServiceRecord.tr2("Méritos locales","Local merits"), str(Ranks.merits()))
	_row(body, ServiceRecord.tr2("Méritos en la nube","Cloud merits"), "—" if parsed.is_empty() else str(parsed.ranks.merits))
	body.add_child(_button(ServiceRecord.tr2("Guardar en la nube","Save to cloud"),_confirm.bind(false, remote)))
	if not parsed.is_empty():
		body.add_child(_button(ServiceRecord.tr2("Restaurar desde la nube","Restore from cloud"),_confirm.bind(true, remote)))

func _confirm(download: bool, preview: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = ServiceRecord.tr2("¿Reemplazar la partida local?","Replace local progress?") if download else ServiceRecord.tr2("¿Reemplazar la copia de la nube?","Replace cloud progress?")
	add_child(dialog)
	dialog.confirmed.connect(func():
		if download:
			if PlayLink.restore(preview):
				Ranks.pending = -1
				ServiceRecord.awards.clear()
				get_tree().reload_current_scene()
			else:
				_games_result("error","")
		else:
			games.snapshot(preview, PlayLink.pack())
		dialog.queue_free())
	dialog.popup_centered()

func _save_alias(value: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GameSession.PROGRESS_PATH) == OK:
		stats.alias = value
		cfg.set_value("service","stats",stats)
		cfg.save(GameSession.PROGRESS_PATH)
