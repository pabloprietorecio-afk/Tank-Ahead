class_name ServicePanel
extends ColorRect

const D := preload("res://ui/dossier.gd")
const Portrait := preload("res://ui/service_portrait.gd")
const GOLD := D.RED
const TEXT := D.INK
const MUTED := D.FADED
var current := -1
var signature: Label
var rustle: AudioStreamPlayer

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
	D.button(b)
	b.pressed.connect(action)
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("46432a")
	D.sheet(self, 78)
	theme = Theme.new()
	theme.default_font = D.font(D.TYPE)
	rustle = AudioStreamPlayer.new()
	rustle.stream = preload("res://assets/dossier/turn.wav")
	add_child(rustle)
	if Engine.has_singleton("TankGames"):
		var plugin := Engine.get_singleton("TankGames")
		if plugin.has_signal("portrait_result"):
			plugin.connect("portrait_result",_photo_result)
	stats = ServiceRecord.data()
	earned = ServiceRecord.medals(stats)
	var page := VBoxContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 26)
	page.add_theme_constant_override("separation", 16)
	tabs = HBoxContainer.new()
	var names := [Loc.t("EXPEDIENTE"), Loc.t("MEDALLAS") + "  %d/40" % earned.size(), Loc.t("ESCALAFÓN"), Loc.t("HISTORIAL"), Loc.t("RETO SEMANAL")]
	for i in names.size():
		var tab := _button(names[i], _show_tab.bind(i))
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(tab)
	var close := _button("×",queue_free)
	close.tooltip_text = Loc.t("CERRAR")
	close.custom_minimum_size.x = 64
	close.add_theme_font_size_override("font_size",32)
	D.button(close,true)
	var bar := HBoxContainer.new()
	page.add_child(bar)
	bar.add_child(tabs)
	tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(close)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7)
	scroll.add_child(body)
	_show_tab(0)

func _row(parent: Container, title: String, value: String, icon: Control = null, bright := true) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var bg := D.box(Color("fcebc82a") if bright else Color("62442510"), 7)
	bg.set_border_width_all(0)
	bg.border_width_bottom = 1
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

func _grid(parent: Container = body) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	parent.add_child(grid)
	return grid

func _show_tab(index: int) -> void:
	for node in body.get_children():
		body.remove_child(node)
		node.queue_free()
	for tab in tabs.get_children():
		D.button(tab,tab.get_index() == (0 if index == 5 else index),true)
	if current >= 0 and index != current and DisplayServer.get_name() != "headless":
		rustle.volume_db = linear_to_db(GameSettings.sfx_volume * GameSettings.master_volume * 0.6)
		rustle.play()
		var tween := body.create_tween()
		tween.tween_property(body,"modulate:a",1.0,0.18).from(0.25)
		tween.parallel().tween_property(body,"scale:x",1.0,0.2).from(0.94)
	current = index
	scroll.scroll_vertical = 0
	match index:
		0:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",36)
			body.add_child(row)
			var left := VBoxContainer.new()
			left.custom_minimum_size.x = 320
			row.add_child(left)
			var portrait := Portrait.new()
			portrait.pressed.connect(_pick_photo)
			left.add_child(portrait)
			var actions := HBoxContainer.new()
			left.add_child(actions)
			var choose := _button(Loc.t("Cambiar foto"),_pick_photo)
			choose.size_flags_horizontal = SIZE_EXPAND_FILL
			actions.add_child(choose)
			if FileAccess.file_exists(Portrait.PATH):
				var reset := _button(Loc.t("Quitar foto"),_remove_photo)
				reset.size_flags_horizontal = SIZE_EXPAND_FILL
				actions.add_child(reset)
			var rank := HBoxContainer.new()
			left.add_child(rank)
			rank.add_child(RankBadge.create(Ranks.rank(),72))
			var grade := RankPanel._label(Ranks.name_of(Ranks.rank())+"\n"+Loc.t("TUS MÉRITOS: %d") % Ranks.merits(),20,TEXT)
			grade.add_theme_font_override("font", D.font(D.BOLD))
			grade.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			grade.size_flags_horizontal = SIZE_EXPAND_FILL
			rank.add_child(grade)
			var record := VBoxContainer.new()
			record.size_flags_horizontal = SIZE_EXPAND_FILL
			record.add_theme_constant_override("separation",9)
			row.add_child(record)
			var heading := RankPanel._label(Loc.t("HOJA DE SERVICIOS"),38,TEXT,true)
			heading.add_theme_font_override("font",D.font(D.BOLD))
			heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			record.add_child(heading)
			var rule := ColorRect.new()
			rule.custom_minimum_size.y = 2
			rule.color = TEXT
			record.add_child(rule)
			var name_row := HBoxContainer.new()
			record.add_child(name_row)
			name_row.add_child(RankPanel._label(Loc.t("Nombre del comandante")+"  ",20,TEXT))
			var alias := LineEdit.new()
			alias.max_length = 22
			alias.text = str(stats.get("alias",""))
			alias.size_flags_horizontal = SIZE_EXPAND_FILL
			alias.custom_minimum_size.y = 52
			alias.add_theme_font_override("font",D.font(D.PEN))
			alias.add_theme_font_size_override("font_size",34)
			for key in ["font_color","caret_color"]:
				alias.add_theme_color_override(key,TEXT)
			var line := D.box(Color("fff3db40"),2)
			line.set_border_width_all(0)
			line.border_width_bottom = 2
			alias.add_theme_stylebox_override("normal",line)
			alias.text_changed.connect(_save_alias)
			name_row.add_child(alias)
			var grid := _grid(record)
			var duration: int = stats.get("seconds", 0)
			var favorite := "—"
			var vehicles: Dictionary = stats.get("vehicles", {})
			for tank in vehicles:
				if vehicles[tank] > vehicles.get(favorite, 0):
					favorite = tank
			_row(grid, Loc.t("Misiones"), "%d / 48" % stats.missions)
			_row(grid, Loc.t("Mejor oleada"), str(stats.wave))
			_row(grid, Loc.t("Batallas"), str(stats.games))
			_row(grid, Loc.t("Tiempo de servicio"), Loc.t("%d h %02d min") % [floori(duration / 3600.0), floori(duration / 60.0) % 60])
			_row(grid, Loc.t("Victorias"), str(stats.wins))
			_row(grid, Loc.t("Victorias en historia y CTF"), "%.1f%%" % (100.0 * stats.wins / stats.matches) if stats.get("matches",0) else "—")
			_row(grid, Loc.t("Mejor racha"), str(stats.streak))
			_row(grid, Loc.t("Capturas del equipo"), str(stats.flags))
			_row(grid, Loc.t("Vehículo favorito"), favorite)
			_row(grid, Loc.t("Medallas"), "%d / 40" % earned.size())
			var footer := HBoxContainer.new()
			record.add_child(footer)
			for id in earned.slice(0,4):
				footer.add_child(D.MedalRibbon.new(id))
			signature = RankPanel._label(alias.text,36,TEXT,true)
			signature.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
			signature.clip_text = true
			signature.size_flags_horizontal = SIZE_EXPAND_FILL
			signature.add_theme_font_override("font",D.font(D.PEN))
			footer.add_child(signature)
			var note := RankPanel._label(Loc.t("Las estadísticas nuevas cuentan desde la actualización."),16,MUTED)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			record.add_child(note)
			if CloudSave.available():
				var cloud := HBoxContainer.new()
				body.add_child(cloud)
				var toggle := CheckButton.new()
				toggle.text = Loc.t("Guardado automático en Google Play Games")
				toggle.button_pressed = CloudSave.enabled()
				toggle.toggled.connect(CloudSave.set_enabled)
				toggle.size_flags_horizontal = SIZE_EXPAND_FILL
				toggle.add_theme_font_size_override("font_size",19)
				for key in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:
					toggle.add_theme_color_override(key,TEXT)
				cloud.add_child(toggle)
				var connect_button := _button("Google Play Games",_connect_games)
				connect_button.custom_minimum_size.x = 270
				cloud.add_child(connect_button)
				_add_sync_status()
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
					cost += " + %d " % Ranks.REQUIRED[i-10] + Loc.t("MEDALLAS")
				_row(grid, Ranks.name_of(i), cost, RankBadge.create(i, 42), i <= rank)
		3:
			if not stats.get("history", []).size():
				body.add_child(RankPanel._label(Loc.t("Completa tu primera partida."), 22, TEXT))
			for item in stats.get("history", []):
				var result := Loc.t("Victoria") if item[1] else Loc.t("Sin victoria")
				_row(body, Loc.t(GameSession.MODE_NAMES[item[0]]) + "   /   " + item[3], str(item[2]) if item[0] == GameSession.Mode.SURVIVAL else result)
		5:
			_cloud_page()
		4:
			var now := int(Time.get_unix_time_from_system())
			var week := ServiceRecord.week_at(now)
			body.add_child(RankPanel._label(Loc.t("COMPETICIÓN MUNDIAL"),30,TEXT,true))
			_row(body,Loc.t(Fronts.NAMES[week % 3]),Loc.t(Fronts.FACTION_NAMES[week % 2]))
			body.add_child(RankPanel._label(Loc.t("Mejor puntuación en este dispositivo: %d") % (stats.best if stats.get("week",0)==week else 0),21,GOLD,true))
			body.add_child(_button(Loc.t("COMPETICIÓN MUNDIAL"), _open_competition))

func _open_competition() -> void:
	queue_free()
	menu.add_child(WorldCompetition.new())

var games: Object
var remote := ""

func _add_sync_status() -> void:
	var status := RankPanel._label("", 18, GOLD, true)
	body.add_child(status)
	var refresh := _refresh_status.bind(status)
	CloudSave.status_changed.connect(refresh)
	status.tree_exiting.connect(CloudSave.status_changed.disconnect.bind(refresh))
	_refresh_status(status)

func _refresh_status(label: Label) -> void:
	if is_instance_valid(label):
		label.text = CloudSave.status_text()
		label.visible = not label.text.is_empty()

func _connect_games() -> void:
	games = Engine.get_singleton("TankGames")
	if not CloudSave.result.is_connected(_games_result):
		CloudSave.result.connect(_games_result)
	CloudSave.preview()

func _games_result(event: String, value: String) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not games:
		return
	if event == "preview":
		PlayLink.publish(games)
		remote = value
		_show_tab(5)
		return
	if event == "saved":
		remote = value
		_show_tab(5)
	var status := Loc.t("No se pudo sincronizar. Tu partida local sigue disponible.")
	if event == "saved":
		status = Loc.t("Partida guardada en la nube.")
	if event == "conflict":
		status = Loc.t("Hay dos partidas en conflicto. Se conservan ambas.")
	_notice(status)

func _notice(message: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.ok_button_text = Loc.t("Aceptar")
	dialog.dialog_text = message
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.popup_centered()

func _cloud_page() -> void:
	_add_sync_status()
	body.add_child(_button(Loc.t("Logros"), func(): games.showGames(false)))
	body.add_child(_button(Loc.t("Clasificaciones"), func(): games.showGames(true)))
	var parsed := PlayLink.unpack(remote)
	if remote != "" and parsed.is_empty():
		body.add_child(RankPanel._label(Loc.t("Copia incompatible"),20,TEXT))
		return
	_row(body, Loc.t("Méritos locales"), str(Ranks.merits()))
	_row(body, Loc.t("Méritos en la nube"), "—" if parsed.is_empty() else str(parsed.ranks.merits))
	body.add_child(_button(Loc.t("Guardar en la nube"),_confirm.bind(false, remote)))
	if not parsed.is_empty():
		body.add_child(_button(Loc.t("Restaurar desde la nube"),_confirm.bind(true, remote)))

func _confirm(download: bool, preview: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.ok_button_text = Loc.t("Aceptar")
	dialog.cancel_button_text = Loc.t("Cancelar")
	dialog.dialog_text = Loc.t("¿Reemplazar la partida local?") if download else Loc.t("¿Reemplazar la copia de la nube?")
	add_child(dialog)
	dialog.confirmed.connect(func():
		if download:
			if CloudSave.restore(preview):
				Ranks.pending = -1
				ServiceRecord.awards.clear()
				get_tree().reload_current_scene()
			else:
				_games_result("error","")
		else:
			CloudSave.save_manual(preview)
		dialog.queue_free())
	dialog.popup_centered()

func _save_alias(value: String) -> void:
	var cfg := ConfigFile.new()
	signature.text = value
	if cfg.load(GameSession.PROGRESS_PATH) in [OK,ERR_FILE_NOT_FOUND]:
		stats.alias = value
		cfg.set_value("service","stats",stats)
		if cfg.save(GameSession.PROGRESS_PATH) == OK:
			CloudSave.queue_save()

# Godot 4.7 registra los métodos @UsedByGodot en la tabla de JNI.
static func _can_pick_photo(plugin: Object) -> bool:
	return plugin != null and plugin.has_signal("portrait_result") \
		and plugin.has_method("has_java_method") and plugin.has_java_method("pickPortrait")

func _pick_photo() -> void:
	if OS.get_name() == "Android":
		var plugin := Engine.get_singleton("TankGames") if Engine.has_singleton("TankGames") else null
		if _can_pick_photo(plugin):
			plugin.pickPortrait()
		else:
			_notice(Loc.t("No se pudo cargar la foto."))
		return
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.jpg,*.jpeg,*.png,*.webp"])
	add_child(picker)
	picker.file_selected.connect(func(path: String):
		_apply_photo(Image.load_from_file(path))
		picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_ratio(0.85)

func _photo_result(encoded: String) -> void:
	var img := Image.new()
	if encoded.is_empty() or img.load_jpg_from_buffer(Marshalls.base64_to_raw(encoded)) != OK:
		_notice(Loc.t("No se pudo cargar la foto."))
		return
	_apply_photo(img)

func _apply_photo(img: Image) -> void:
	if not Portrait.save(img):
		_notice(Loc.t("No se pudo cargar la foto."))
		return
	_update_portraits()

func _remove_photo() -> void:
	if DirAccess.remove_absolute(Portrait.PATH) != OK:
		_notice(Loc.t("No se pudo cargar la foto."))
		return
	_update_portraits()

func _update_portraits() -> void:
	get_tree().set_group(Portrait.THUMBNAILS, "texture", Portrait.current_photo())
	if current == 0:
		_show_tab(0)
