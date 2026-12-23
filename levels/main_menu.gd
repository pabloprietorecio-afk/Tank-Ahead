extends Control
## Menú principal: modo de juego → bando → frente → (misión) → combate.

const GOLD := Color(0.96, 0.82, 0.5)
const AMBER := Color(1.0, 0.75, 0.35)
const GREEN := GOLD

## Color de cada categoría del menú principal.
const TINT_PLAY := Color(0.45, 0.72, 0.38)
const TINT_TUTORIAL := Color(0.36, 0.64, 0.95)
const TINT_OPTIONS := Color(0.72, 0.6, 0.9)
const TINT_HISTORY := Color(0.92, 0.55, 0.32)
## «◀ VOLVER»: color arena, distinto de todas las categorías, para que se vea a la primera.
const TINT_BACK := Color(0.86, 0.78, 0.56)

## Alto de fila normal y mínimo al que se encoge una página que no cabe en la pantalla.
const ROW_HEIGHT: float = 68.0
const ROW_MIN: float = 54.0
const ROW_GAP: int = 10
const FEATURE_WIDTH: float = 720.0

## Órdenes por voz: aquí solo para el ajuste «micro siempre abierto» de las opciones (en el menú
## no escucha: eso es cosa de la partida).
var _voice: VoiceOrders = null
var _voice_toggle: CheckButton = null
## Hueco que debe quedar bajo la última fila.
const BOTTOM_MARGIN: float = 12.0

## Alto de pantalla con el que se ajustan las páginas (0 = el de verdad; lo fijan las pruebas).
var fit_height: float = 0.0

var _content: VBoxContainer
var _page_columns: HBoxContainer
var _vehicle_gallery: VehicleGallery
var _mission_desk: Control
var _mission_viewer: TankViewer
## Bandera de idioma (arriba a la derecha): lleva a la pantalla del título a elegirlo.
var _flag: FlagButton
## Chapa con la graduación del jugador (RankPanel), junto a la bandera.
var _rank_chip: Button
var _on_options: bool = false
var _showing_premium: bool = false
## Anuncio recompensado en curso / terminado sin premio (pantalla premium).
var _reward_busy: bool = false
var _reward_failed: bool = false
var _showing_support: bool = false
var _support_tank: String = ""
var _support_notice: String = ""
var _recorded_offers: Dictionary = {}
## Hay una pausa publicitaria en curso antes de empezar una misión (un solo toque en COMENZAR).
var _start_ad_busy: bool = false
const CampaignArt := preload("res://ui/campaign_art.gd")
var atlas: Control
var desk_screen := TextureRect.new()
var desk_art: TextureRect
var _center: MarginContainer
var _title: Label
var _paper_heading := VBoxContainer.new()
var _heading_prefix := Label.new()
var _heading_title := Label.new()
var _subtitle: Label
var _era: Label
var _version: Label
## Estado de los anuncios (oculto): se enseña con TITLE_TAPS toques seguidos en el título.
const TITLE_TAPS: int = 5
const TITLE_TAP_GAP_MS: int = 1200
var _title_taps: int = 0
var _title_tap_ms: int = 0
var _ads_overlay: Label
var _diag_layer: CanvasLayer
var _radio: AudioStreamPlayer
var _radio_timer: Timer
## Partes de radio por bando: [aliados, alemanes].
var _bulletins: Array = []
var _radio_side: int = 0
## Grabaciones de época por bando (ver assets/audio/CREDITS.md). Aliados: Churchill,
## Eisenhower, Roosevelt, Chamberlain, la BBC y Levitán. Alemanes: cuatro partes militares
## (locutados para el juego) y cuatro extractos de discursos de Hitler.
const ALLIED_CLIPS: int = 9
const GERMAN_CLIPS: int = 8
## Volumen de la radio de fondo por bando: unos 7 dB por debajo de la música.
const RADIO_DB: Array[float] = [-4.0, -4.0]
## Cuánto aire de película antigua lleva el menú (1 entero, 0 nada).
const FILM_STRENGTH: float = 0.28


const FolderInk := preload("res://ui/dossier.gd")
var menu_sheet := Control.new()
var sheet_surface := Control.new()
var menu_scroll: ScrollContainer
var cover_viewport := SubViewport.new()

func _build_menu_sheet() -> void:
	add_child(menu_sheet)
	menu_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_sheet.add_child(sheet_surface)
	sheet_surface.size = Vector2(1600,720)
	desk_art = CampaignArt.photo(preload("res://assets/dossier/service_desk.jpg"))
	sheet_surface.add_child(desk_art)
	var compass := TextureRect.new()
	compass.texture = preload("res://assets/campaign_art/desk_compass.webp")
	compass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	compass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.position = Vector2(1111,517)
	compass.size = Vector2(182,122)
	sheet_surface.add_child(compass)
	var screen := desk_screen
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.position = Vector2(1178,141)
	screen.size = Vector2(285,204)
	var crt := ShaderMaterial.new()
	crt.shader = preload("res://shaders/desk_crt.gdshader")
	screen.material = crt
	cover_viewport.size = Vector2i(570,408)
	cover_viewport.own_world_3d = true
	sheet_surface.add_child(cover_viewport)
	cover_viewport.add_child(CoverDiorama.new())
	screen.texture = cover_viewport.get_texture()
	sheet_surface.add_child(screen)
	_build_film()
	resized.connect(_size_menu_sheet)
	_size_menu_sheet()

func _size_menu_sheet() -> void:
	var factor := minf(size.x/1600.0,size.y/720.0)
	sheet_surface.scale = Vector2.ONE*factor
	sheet_surface.position = (size-sheet_surface.size*factor)*0.5

func _use_menu_sheet() -> void:
	menu_sheet.show()
	menu_scroll.reparent(sheet_surface,false)
	menu_scroll.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	menu_scroll.position = Vector2(122,126)
	menu_scroll.size = Vector2(852,450)
	_center.add_theme_constant_override("margin_left",0)
	_center.add_theme_constant_override("margin_top",0)
	_cover_active(true)
	_era.hide()
	_version.hide()
	_title.hide()
	_heading_title.add_theme_color_override("font_color", FolderInk.INK)




func _cover_active(active: bool) -> void:
	cover_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	cover_viewport.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED

func _ready() -> void:
	ServiceRecord.challenge = 0
	preload("res://ui/mission_hangar.gd").prepare()
	GameSettings.ensure_loaded()
	# Hasta aquí no sale la ventana de consentimiento de los anuncios (ver Ads.menu_reached).
	Ads.menu_reached()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.is_debug_build() and OS.get_name() == "Android" and not GameSession.test_missions_only():
		_toggle_ads_overlay.call_deferred()
	add_child(CampaignArt.photo(preload("res://assets/campaign_art/front_desk.jpg")))
	_build_menu_sheet()
	var scroll := ScrollContainer.new()
	menu_scroll = scroll
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var center := MarginContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("margin_left", 50)
	center.add_theme_constant_override("margin_top", 14)
	scroll.add_child(center)
	_center = center
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_theme_constant_override("separation", 8)
	_page_columns = HBoxContainer.new()
	_page_columns.add_theme_constant_override("separation", 20)
	center.add_theme_constant_override("margin_right", 16)
	center.add_child(_page_columns)
	_page_columns.add_child(column)
	_title = _label("A TANK STORY", 72, GOLD)
	_title.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04))
	_title.add_theme_constant_override("outline_size", 14)
	_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	_title.add_theme_constant_override("shadow_offset_x", 4)
	_title.add_theme_constant_override("shadow_offset_y", 5)
	# Cinco toques seguidos en el título enseñan (o quitan) el estado de los anuncios: sirve para
	# ver, también en la versión de Google Play, por qué no sale publicidad.
	_title.mouse_filter = Control.MOUSE_FILTER_PASS
	_title.gui_input.connect(_on_title_input)
	column.add_child(_title)
	_era = _label("", 22, Color(0.9, 0.88, 0.8))
	_era.add_theme_color_override("font_outline_color", Color.BLACK)
	_era.add_theme_constant_override("outline_size", 6)
	column.add_child(_era)
	_subtitle = _label("", 26, AMBER)
	column.add_child(_subtitle)
	column.add_child(_paper_heading)
	_paper_heading.custom_minimum_size.x = 828
	_paper_heading.hide()
	_paper_heading.add_theme_constant_override("separation", 8)
	var heading_row := HBoxContainer.new()
	heading_row.alignment = BoxContainer.ALIGNMENT_CENTER
	heading_row.add_theme_constant_override("separation", 0)
	_paper_heading.add_child(heading_row)
	for part in [_heading_prefix, _heading_title]:
		heading_row.add_child(part)
		part.add_theme_color_override("font_color", FolderInk.INK)
		part.add_theme_font_override("font", FolderInk.font(FolderInk.TYPE))
	_heading_prefix.add_theme_font_size_override("font_size", 26)
	_heading_prefix.text = "A Tank Story  ·  "
	FolderInk.style_heading(_heading_title)
	_heading_prefix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_heading_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_paper_heading.add_child(FolderInk.heading_rule())
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", ROW_GAP)
	column.add_child(_content)
	_version = _label("", 16, Color(0.5, 0.6, 0.5))
	column.add_child(_version)
	_retranslate()
	_build_flag()
	_build_rank_chip()
	if not ServiceRecord.awards.is_empty():
		RankPanel.show_pending_promotion.call_deferred(self)
	_start_audio()
	PremiumStore.changed.connect(_on_store_changed)
	Ads.changed.connect(_on_store_changed)
	Ads.rewarded_result.connect(_on_rewarded_result)
	var page: String = GameSession.menu_page
	GameSession.menu_page = ""
	if GameSession.boss_preview_only() and page == "":
		# SOLO PRUEBA (preset «Jefes prueba»): directo al parte del jefe de Normandía,
		# desbloqueado, para probarlo sin superar la campaña ni ver premium/anuncio.
		GameSession.mode = GameSession.Mode.STORY
		GameSession.faction = Fronts.Faction.ALLIES
		GameSession.front_choice = Fronts.Id.NORMANDY
		_page_briefing(Campaign.front_boss_index(Fronts.Faction.ALLIES, Fronts.Id.NORMANDY))
	elif GameSession.test_missions_only():
		GameSession.mode = GameSession.Mode.STORY
		if not GameSession.boss_preview_only():
			GameSession.faction = Fronts.Faction.ALLIES
		if page == "briefing" and GameSession.mission_index >= 0 and GameSession.mission_index < GameSession.missions().size():
			_page_briefing(GameSession.mission_index)
		else:
			_page_front()
	elif page == "story":
		# Viene del final del tutorial: directo a la campaña (falta elegir bando y frente).
		_choose_mode(GameSession.Mode.STORY)
	elif page == "premium":
		# Viene del final de una misión cuya siguiente exige premium.
		_page_premium()
	elif page == "briefing":
		# Viene del final de una misión: repetirla (con otro tanque, si es premium).
		_page_briefing(GameSession.mission_index)
	elif not GameSession.tutorial_offered():
		_page_tutorial_offer()
	else:
		_page_mode()
	# La pantalla de carga se mantiene por encima del cambio de escena. Se retira solo cuando
	# el menú ya ha construido su portada, sus controles y la primera página.
	if Loading.current != null:
		_finish_menu_loading.call_deferred()


func _finish_menu_loading() -> void:
	await Loading.close()
	get_tree().paused = false


## El menú entero (portada en 3D, textos y botones) se ve como una película de guerra antigua,
## igual que el vídeo de introducción y la pantalla del título: casi en blanco y negro tirando a
## sepia, con grano, rayas y parpadeo. Sin apenas baile de la imagen, para leer y tocar a gusto.
func _build_film() -> void:
	var reel := CanvasLayer.new()
	reel.name = "Pelicula"
	reel.layer = 40
	cover_viewport.add_child(reel)
	var view := ColorRect.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var film := ShaderMaterial.new()
	film.shader = load("res://shaders/film_view.gdshader")
	film.set_shader_parameter("strength", FILM_STRENGTH)
	film.set_shader_parameter("contrast", 1.08)
	film.set_shader_parameter("brightness", 0.025)
	film.set_shader_parameter("grain", 0.014)
	film.set_shader_parameter("weave_amount", 0.04)
	view.material = film
	reel.add_child(view)


## Música del menú y, de fondo y sin parar, la radio: partes aliados y alemanes intercalados,
## bajitos, como una emisora que alguien se ha dejado encendida.
func _start_audio() -> void:
	AudioSetup.ensure()
	add_child(AudioSetup.music_player("res://assets/music/menu_theme.ogg"))
	for side in [["al", ALLIED_CLIPS], ["de", GERMAN_CLIPS]]:
		var list: Array[String] = []
		for i in side[1]:
			list.append("res://assets/radio/radio_%s_%d.ogg" % [side[0], i])
		list.shuffle()
		_bulletins.append(list)
	_radio = AudioStreamPlayer.new()
	# Va por el bus de la música: es ambiente, no una orden, y así no hace bajar la música.
	_radio.bus = AudioSetup.MUSIC
	add_child(_radio)
	_radio_timer = Timer.new()
	_radio_timer.one_shot = true
	_radio_timer.timeout.connect(_play_bulletin)
	add_child(_radio_timer)
	_radio.finished.connect(func() -> void: _radio_timer.start(randf_range(1.5, 3.5)))
	_radio_timer.start(2.5)


## Siguiente parte: alterna bando (aliados, alemanes, aliados...) y no repite hasta agotarlos.
func _play_bulletin() -> void:
	var list: Array = _bulletins[_radio_side]
	_radio.volume_db = RADIO_DB[_radio_side]
	_radio_side = 1 - _radio_side
	var path: String = list.pop_front()
	list.append(path)
	_radio.stream = load(path)
	_radio.play()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("outline_size", 3)
	return label


func _clear(subtitle: String) -> void:
	if is_instance_valid(_vehicle_gallery):
		_vehicle_gallery.hide()
		_vehicle_gallery.queue_free()
		_vehicle_gallery = null
		menu_scroll.show()
	if menu_scroll.get_parent() == sheet_surface:
		menu_scroll.reparent(self,false)
		move_child(menu_scroll,menu_sheet.get_index()+1)
		menu_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_sheet.hide()
	_paper_heading.show()
	_heading_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heading_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading_prefix.hide()
	_heading_title.add_theme_color_override("font_color", AMBER)
	_cover_active(false)
	_center.add_theme_constant_override("margin_left",50)
	_subtitle.remove_theme_font_override("font")
	_subtitle.add_theme_color_override("font_color",AMBER)
	_subtitle.add_theme_constant_override("outline_size",3)
	_version.show()
	_subtitle.hide()
	(_center.get_parent() as ScrollContainer).scroll_vertical = 0
	if is_instance_valid(atlas):
		atlas.hide()
		atlas.queue_free()
		atlas = null
		desk_screen.texture = cover_viewport.get_texture()
		desk_art.texture = preload("res://assets/dossier/service_desk.jpg")
		menu_scroll.show()
	_center.add_theme_constant_override("margin_top", 14)
	_page_columns.alignment = BoxContainer.ALIGNMENT_BEGIN
	_title.show()
	_era.hide()
	_subtitle.add_theme_font_size_override("font_size", 26)
	if is_instance_valid(_mission_desk):
		_mission_desk.hide()
		_mission_desk.queue_free()
		_mission_desk = null
		_mission_viewer = null
		_center.get_parent().show()
	_subtitle.text = subtitle
	_heading_title.text = subtitle
	_on_options = false
	_showing_premium = false
	_showing_support = false
	if not _reward_busy:
		_reward_failed = false
	for child in _content.get_children():
		# Oculta deja de contar para el tamaño de la página ya, aunque se borre al acabar el fotograma.
		(child as Control).visible = false
		child.queue_free()
	_content.add_theme_constant_override("separation", ROW_GAP)
	# Cuando termine de montarse la página nueva (en este mismo fotograma), se ajusta.
	_fit.call_deferred()


## Alto que necesita la página que se está mostrando (título, filas y márgenes).
func needed_height() -> float:
	return _center.get_combined_minimum_size().y + BOTTOM_MARGIN


## Ajusta la página recién montada para que quepa entera en la pantalla sin desplazarla: si no
## cabe, junta las filas y las hace más bajas, lo justo y hasta un mínimo cómodo para el dedo.
## Las listas largas (las misiones de una campaña) siguen pudiendo desplazarse.
func _fit() -> void:
	var screen: float = menu_scroll.size.y if menu_sheet.visible else (fit_height if fit_height > 0.0 else size.y)
	var over: float = needed_height() - screen
	if over <= 0.0:
		return
	# Cada fila es un botón o varios puestos en horizontal (que se encogen a la vez).
	var rows: Array[Array] = []
	var shown: int = 0
	for child in _content.get_children():
		if not (child as Control).visible:
			continue
		shown += 1
		if child is Button:
			rows.append([child])
		elif child is HBoxContainer:
			var group: Array = child.get_children().filter(func(item: Node) -> bool: return item is Button)
			if not group.is_empty():
				rows.append(group)
	var gap: int = _content.get_theme_constant("separation")
	while gap > 5 and over > 0.0:
		gap -= 1
		over -= maxi(shown - 1, 0)
	_content.add_theme_constant_override("separation", gap)
	# Se reparte el recorte entre las filas que aún pueden encogerse (varias pasadas: las que
	# llegan al mínimo dejan su parte a las demás).
	for step in 4:
		var loose: Array[Array] = rows.filter(func(row: Array) -> bool: return _row_height(row) > ROW_MIN)
		if over <= 0.0 or loose.is_empty():
			break
		var cut: float = ceilf(over / loose.size())
		for row in loose:
			var before: float = _row_height(row)
			var height: float = maxf(before - cut, ROW_MIN)
			over -= before - height
			for button: Button in row:
				button.custom_minimum_size.y = minf(button.custom_minimum_size.y, height)
				if not menu_sheet.visible and height < 62.0 and button.get_theme_font_size("font_size") > 24:
					button.add_theme_font_size_override("font_size", 24)


## Alto de una fila de botones (el del más alto).
func _row_height(row: Array) -> float:
	var height: float = 0.0
	for button: Button in row:
		height = maxf(height, button.custom_minimum_size.y)
	return height


## Fila de la categoría `tint`: fondo y borde izquierdo del color, y letra clara del mismo tono.
func _tint_button(button: Button, tint: Color) -> void:
	# Superficie mate: el color identifica la sección sin convertir el botón en una chapa.
	var states := {"normal": 0.0, "hover": 0.08, "pressed": 0.15, "focus": 0.05, "disabled": -0.08}
	for state in states:
		var box := StyleBoxFlat.new()
		var base := Color(0.055, 0.07, 0.065, 0.96)
		box.bg_color = base.lerp(tint.darkened(0.55), 0.28 + float(states[state]))
		box.border_color = tint.lightened(0.08 if state == "hover" else 0.0)
		box.set_border_width_all(1)
		box.border_width_left = 4
		box.set_corner_radius_all(10)
		box.content_margin_left = 20.0
		box.content_margin_right = 18.0
		box.content_margin_top = 8.0
		box.content_margin_bottom = 8.0
		button.add_theme_stylebox_override(state, box)
	var text_color: Color = tint.lerp(Color.WHITE, 0.72)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, text_color)


func _neutral_button(button: Button) -> void:
	var states := {"normal": 0.0, "hover": 0.08, "pressed": 0.14, "focus": 0.05, "disabled": -0.08}
	for state in states:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.075, 0.085, 0.08, 0.96 + float(states[state]) * 0.2)
		box.border_color = Color(0.68, 0.68, 0.62, 0.34 if state != "hover" else 0.72)
		box.set_border_width_all(1)
		box.set_corner_radius_all(10)
		box.content_margin_left = 18.0
		box.content_margin_right = 18.0
		box.content_margin_top = 8.0
		box.content_margin_bottom = 8.0
		button.add_theme_stylebox_override(state, box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, Color(0.94, 0.94, 0.9))


## Separación entre grupos de categorías.
func _group_gap() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 6.0
	_content.add_child(gap)


func _paper_button(button: Button, inset: int = 16) -> void:
	button.add_theme_font_override("font",FolderInk.font(FolderInk.TYPE))
	for state in ["normal","pressed","hover","focus","disabled"]:
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("7a491819") if state != "normal" else Color.TRANSPARENT
		ink.border_width_bottom = 1
		ink.border_color = Color("72471d55")
		ink.content_margin_left = inset
		ink.content_margin_right = 10
		button.add_theme_stylebox_override(state,ink)
	for key in ["font_color","font_focus_color","font_pressed_color","font_hover_color"]:
		button.add_theme_color_override(key,FolderInk.INK)

func _button(text: String, action: Callable, enabled: bool = true, tint: Color = Color(0.0, 0.0, 0.0, 0.0)) -> Button:
	var button := Button.new()
	button.text = text
	if tint.a > 0.0:
		_tint_button(button, tint)
	else:
		_neutral_button(button)
	button.custom_minimum_size = Vector2(620.0, ROW_HEIGHT)
	button.add_theme_font_size_override("font_size", 28)
	button.disabled = not enabled
	button.modulate = Color(1.0, 1.0, 1.0, 0.92)
	button.pressed.connect(action)
	_content.add_child(button)
	if menu_sheet.visible:
		_paper_button(button)
	return button

## Botón principal de portada: icono reconocible, jerarquía clara y relieve discreto.
func _feature_button(title: String, action: Callable, tint: Color, marker: String) -> Button:
	var button := Button.new()
	button.text = marker + "   " + title if marker != "" else title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(FEATURE_WIDTH, 68.0)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color(0.98, 0.97, 0.92))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.91, 0.72))
	var states := {"normal": 0.0, "hover": 0.08, "pressed": 0.15, "focus": 0.05, "disabled": -0.08}
	for state in states:
		var style := StyleBoxFlat.new()
		var base := Color(0.055, 0.07, 0.065, 0.97)
		style.bg_color = base.lerp(tint.darkened(0.45), 0.32 + float(states[state]))
		style.border_color = tint.lightened(0.1 if state == "hover" else 0.0)
		style.set_border_width_all(1)
		style.border_width_left = 4
		style.set_corner_radius_all(12)
		style.content_margin_left = 82.0 if marker.is_empty() else 18.0
		style.content_margin_right = 18.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		button.add_theme_stylebox_override(state, style)
	if menu_sheet.visible:
		_paper_button(button,75 if marker.is_empty() else 16)
		button.custom_minimum_size = Vector2(828,56)
		button.add_theme_font_size_override("font_size",32)
	button.pressed.connect(action)
	_content.add_child(button)
	return button


func _back(action: Callable) -> void:
	var button := _button(Loc.t("◀ VOLVER"), action, true, TINT_BACK)
	button.add_theme_font_size_override("font_size", 22)
	button.custom_minimum_size.y = 56.0


## Fila de controles en horizontal dentro de la página.
func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_GAP)
	_content.add_child(row)
	return row


## Pie de página: «volver» estrecho a la izquierda y la acción principal ocupando el resto.
func _footer(back_action: Callable, text: String, action: Callable) -> void:
	var footer := _row()
	var back: Button = _button(Loc.t("◀ VOLVER"), back_action, true, TINT_BACK)
	back.reparent(footer)
	back.add_theme_font_size_override("font_size", 22)
	back.custom_minimum_size = Vector2(210.0, ROW_HEIGHT)
	var main: Button = _button(text, action, true, TINT_PLAY)
	main.reparent(footer)
	main.custom_minimum_size = Vector2(400.0, ROW_HEIGHT)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Desplegable del clima de la partida: «aleatorio» o uno de los del frente. Lo elegido se guarda
## y vale también para las partidas siguientes, mientras ese clima exista en su frente.
func _weather_picker(front: int) -> OptionButton:
	GameSettings.ensure_loaded()
	var kinds: Array[int] = Fronts.weather_choices(front)
	var names: Array = [Loc.t("ALEATORIO")]
	for kind in kinds:
		names.append(Weather.name_of(kind, front))
	var picker: OptionButton = UiKit.dropdown(names, kinds.find(GameSettings.weather) + 1, func(index: int) -> void:
		GameSettings.weather = -1 if index == 0 else kinds[index - 1]
		GameSettings.save(), 26, Loc.t("CLIMA: %s"))
	picker.custom_minimum_size = Vector2(370.0, ROW_HEIGHT)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return picker


## Tanque con el que repetir una misión ya superada: los del bando en ese frente. Premium los
## da todos; sin premium, cada tanque se desbloquea para siempre viendo un anuncio recompensado
## (o venciendo al jefe de frente, que regala el suyo). `note` muestra los datos del elegido.
var _unlock_tank: String = ""

func _tank_picker(index: int, note: Label) -> Control:
	if GameSession.current_mission().has("vehicle_faction") or not GameSession.mission_completed(index):
		return null
	var front: int = GameSession.front_choice
	var faction: int = GameSession.faction
	var ids: Array = Fronts.ROSTERS[front][faction]
	var standard: String = Fronts.PLAYER_TANK[front][faction]
	var premium: bool = Premium.is_premium()
	var names: Array = []
	for id: String in ids:
		var label: String = Fronts.tank(id).display_name
		if not premium and id != standard and not GameSession.tank_unlocked(id):
			label += "  ★"
		names.append(label)
	var describe: Callable = func(id: String) -> void:
		var stats: TankStats = Fronts.player_stats(front, faction, id)
		note.text = Loc.t("BLINDAJE %d   ATAQUE %d   VELOCIDAD %d km/h") % [roundi(stats.max_armor), roundi(stats.damage), roundi(stats.max_speed * 3.6)]
	var current: String = GameSession.tank_choice if GameSession.tank_choice in ids else standard
	if not premium and current != standard and not GameSession.tank_unlocked(current):
		current = standard
	describe.call(current)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var unlock := Button.new()
	unlock.add_theme_font_size_override("font_size", 22)
	unlock.custom_minimum_size = Vector2(370.0, 52.0)
	unlock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var refresh_unlock: Callable = func(id: String) -> void:
		_unlock_tank = id
		var locked: bool = not premium and id != standard and not GameSession.tank_unlocked(id)
		unlock.visible = locked
		if locked:
			unlock.text = Loc.t("VER UN ANUNCIO Y DESBLOQUEAR %s") % Fronts.tank(id).display_name
			unlock.disabled = _reward_busy or not Ads.rewarded_ready()
			if Ads.rewarded_offered():
				_note_offer("tank_unlock")
	refresh_unlock.call(current)
	var picker: OptionButton = UiKit.dropdown(names, ids.find(current), func(choice: int) -> void:
		var id: String = ids[choice]
		describe.call(id)
		refresh_unlock.call(id)
		if premium or id == standard or GameSession.tank_unlocked(id):
			GameSession.tank_choice = "" if id == standard else id
			_refresh_mission_vehicle(), 26, Loc.t("TANQUE: %s"))
	picker.custom_minimum_size = Vector2(370.0, ROW_HEIGHT)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(picker)
	unlock.pressed.connect(func() -> void:
		if _reward_busy or not Ads.rewarded_ready() or _unlock_tank == "":
			return
		_reward_busy = true
		unlock.disabled = true
		var chosen: String = _unlock_tank
		Ads.show_rewarded("tank_unlock", func(ok: bool) -> void:
			if not is_inside_tree():
				return
			_reward_busy = false
			if ok:
				GameSession.grant_tank_unlock(chosen)
				GameSession.tank_choice = chosen
			_page_briefing(index)))
	box.add_child(unlock)
	if not premium:
		var premium_link := Button.new()
		premium_link.text = Loc.t("★ OTRO TANQUE (PREMIUM)")
		premium_link.add_theme_font_size_override("font_size", 20)
		premium_link.custom_minimum_size = Vector2(370.0, 44.0)
		premium_link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		premium_link.modulate = Color(1.0, 1.0, 1.0, 0.92)
		premium_link.pressed.connect(_page_premium.bind(index))
		box.add_child(premium_link)
	return box


## Portada principal con toda la superficie de cada tarjeta clicable.
## Los modos de combate se agrupan en JUGAR; las fichas históricas quedan como sección propia.
func _page_mode() -> void:
	if GameSession.test_missions_only():
		_page_missions()
		return
	_clear(Loc.t("MENÚ PRINCIPAL"))
	_use_menu_sheet()
	_heading_prefix.show()
	_heading_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_heading_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_feature_button(Loc.t("JUGAR"), _page_play, TINT_PLAY, "▶")
	_content.add_theme_constant_override("separation", 6)
	var world := _feature_button(Loc.t("COMPETICIÓN MUNDIAL"), _open_competition, GOLD, "")
	world.name = "WorldCompetitionButton"
	world.add_theme_color_override("font_color", FolderInk.RED)
	_menu_icon(world, WorldTrophy.new())
	var record := _feature_button(Loc.t("MI HISTORIAL MILITAR"), _open_service_record, Color("64bfb7"), "")
	record.name = "ServiceRecordButton"
	var medal := RankBadge.create(13, 52.0)
	medal.ribbon = 0
	_menu_icon(record, medal)
	_feature_button(Loc.t("TUTORIAL") + ("  ✔" if GameSession.tutorial_completed() else ""), _play_tutorial, TINT_TUTORIAL, "◎")
	_feature_button(Loc.t("OPCIONES"), _page_options, TINT_OPTIONS, "⚙")
	_feature_button(Loc.t("VEHÍCULOS"), _page_vehicles, TINT_HISTORY, "▣")


func _menu_icon(card: Button, icon: Control) -> void:
	card.add_child(icon)
	icon.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	icon.offset_left = 16.0
	icon.offset_right = 68.0
	icon.offset_top = -26.0
	icon.offset_bottom = 26.0


func _open_competition() -> void:
	add_child(WorldCompetition.new())


func _open_service_record() -> void:
	RankPanel.show_ladder(self)


## Selección de modo: segunda pantalla dentro de JUGAR.
func _page_play() -> void:
	_clear(Loc.t("ELIGE MODO DE JUEGO"))
	_use_menu_sheet()
	_button(Loc.t("HISTORIA — campañas con misiones"), func() -> void: _choose_mode(GameSession.Mode.STORY), true, TINT_PLAY)
	_button(Loc.t("CAPTURA LA BANDERA — 4 contra 4"), func() -> void: _choose_mode(GameSession.Mode.CTF), true, TINT_PLAY)
	var best: int = GameSession.best_wave()
	_button(Loc.t("SUPERVIVENCIA — oleadas sin fin%s") % (Loc.t("  (récord: oleada %d)") % best if best > 0 else ""), func() -> void: _choose_mode(GameSession.Mode.SURVIVAL), true, TINT_PLAY)
	_back(_page_mode)


## Primera vez que se abre el juego: se ofrece el tutorial (solo una vez).
func _page_tutorial_offer() -> void:
	_clear(Loc.t("¿QUIERES APRENDER A MANEJAR EL TANQUE?"))
	_use_menu_sheet()
	_button(Loc.t("SÍ — tutorial de prácticas"), func() -> void:
		GameSession.mark_tutorial("offered")
		_play_tutorial())
	_button(Loc.t("AHORA NO"), func() -> void:
		GameSession.mark_tutorial("offered")
		_page_mode())
	_content.add_child(_label(Loc.t("Podrás hacerlo cuando quieras desde el menú: TUTORIAL"), 20, Color(0.85, 0.9, 0.85)))


## El tutorial se juega siempre con el Sherman en Normandía.
func _play_tutorial() -> void:
	GameSession.mode = GameSession.Mode.TUTORIAL
	GameSession.faction = Fronts.Faction.ALLIES
	GameSession.front_choice = Fronts.Id.NORMANDY
	_play()


## Bandera vieja arriba a la derecha: al tocarla se va a la pantalla del título «A TANK STORY»,
## donde se elige idioma entre las banderas (la misma del primer arranque).
func _build_flag() -> void:
	_flag = FlagButton.create(GameSettings.language, true)
	_flag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_flag.offset_right = -16.0
	_flag.offset_left = -16.0 - _flag.custom_minimum_size.x
	_flag.offset_top = 14.0
	_flag.offset_bottom = 14.0 + _flag.custom_minimum_size.y
	_flag.pressed.connect(_choose_language)
	add_child(_flag)


## La chapa de la graduación, arriba a la derecha junto a la bandera (se rehace al cambiar de
## idioma).
func _build_rank_chip() -> void:
	if is_instance_valid(_rank_chip):
		_rank_chip.queue_free()
	_rank_chip = RankPanel.chip()
	_rank_chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_rank_chip.offset_right = _flag.offset_left - 14.0
	_rank_chip.offset_left = _rank_chip.offset_right - _rank_chip.custom_minimum_size.x
	_rank_chip.offset_top = 14.0
	_rank_chip.offset_bottom = 14.0 + _rank_chip.custom_minimum_size.y
	add_child(_rank_chip)


## A la pantalla del título a elegir idioma; de allí se vuelve a este menú.
func _choose_language() -> void:
	Intro.pick_only = true
	get_tree().change_scene_to_file("res://ui/intro/intro.tscn")


## Pone el menú en otro idioma sin salir de él (lo usan las pruebas, que lo recorren en todos):
## si se estaba en Opciones se vuelve a pintar esa página y, si no, la primera.
func _pick_language(code: String) -> void:
	if code == GameSettings.language:
		return
	GameSettings.set_language(code)
	_flag.set_code(code)
	_retranslate()
	_build_rank_chip()
	if _on_options:
		_page_options()
	else:
		_page_mode()


## Vuelve a poner los textos fijos de la portada en el idioma activo.
func _retranslate() -> void:
	_era.text = Loc.t("SEGUNDA GUERRA MUNDIAL  ·  1941 — 1945")
	_version.text = Loc.t("versión %s") % str(ProjectSettings.get_setting("application/config/version", "dev"))


func _page_options() -> void:
	_clear(Loc.t("OPCIONES"))
	_use_menu_sheet()
	_on_options = true
	GameSettings.ensure_loaded()
	_button(Loc.t("Dificultad y ayudas"), _page_assists)
	_button(Loc.t("Sonido y voz"), _page_sound)
	_button(Loc.t("Gráficos"), _page_graphics)
	_button(Loc.t("IDIOMA: %s") % Loc.LANGUAGE_NAMES[GameSettings.language], _choose_language)
	if Ads.privacy_options_available():
		_button(Loc.t("PRIVACIDAD DE LOS ANUNCIOS"), Ads.show_privacy_options)
	_back(_page_mode)


func _page_assists() -> void:
	_clear(Loc.t("Dificultad y ayudas"))
	var difficulty: Button = _button("", func() -> void: pass)
	var refresh: Callable = func() -> void:
		difficulty.text = Loc.t("DIFICULTAD: %s\n%s") % [Loc.t(GameSettings.DIFFICULTY_NAMES[GameSettings.difficulty]), Loc.t(GameSettings.DIFFICULTY_HINTS[GameSettings.difficulty])]
	difficulty.custom_minimum_size.y = 96.0
	difficulty.pressed.connect(func() -> void:
		GameSettings.difficulty = (GameSettings.difficulty + 1) % 4
		GameSettings.save()
		refresh.call())
	refresh.call()
	_content.add_child(UiKit.toggle(Loc.t("Destacar enemigos (borde amarillo)"), GameSettings.highlight_enemies, func(on: bool) -> void:
		GameSettings.highlight_enemies = on
		GameSettings.save(), 26))
	_content.add_child(UiKit.toggle(Loc.t("Destacar objetivos (borde azul)"), GameSettings.highlight_objectives, func(on: bool) -> void:
		GameSettings.highlight_objectives = on
		GameSettings.save(), 26))
	_back(_page_options)


func _page_graphics() -> void:
	_clear(Loc.t("Gráficos"))
	var effects: Button
	var scenery: Button
	var auto_graphics: Button = _button("", func() -> void: pass)
	auto_graphics.custom_minimum_size.y = 58.0
	var refresh_auto_graphics: Callable = func() -> void:
		auto_graphics.text = Loc.t("GRÁFICOS AUTOMÁTICOS: %s") % Loc.t("ACTIVADOS" if GameSettings.graphics_auto else "DESACTIVADOS")
	refresh_auto_graphics.call()
	effects = _button("", func() -> void: pass)
	var refresh_effects: Callable = func() -> void:
		effects.text = Loc.t("EFECTOS GRÁFICOS: %s") % Loc.t(GameSettings.EFFECTS_NAMES[GameSettings.effects])
	effects.pressed.connect(func() -> void:
		# ALTOS → MEDIOS → BAJOS → ALTOS.
		GameSettings.effects = (GameSettings.effects + 2) % 3
		GameSettings.save()
		GameSettings.apply_graphics_profile()
		if not GameSettings.graphics_auto:
			Fx.on(self).set_level(GameSettings.active_effects)
		refresh_effects.call())
	refresh_effects.call()
	# Detalle del paisaje (Scenery): ALTO → MEDIO → BAJO → ALTO.
	scenery = _button("", func() -> void: pass)
	var refresh_scenery: Callable = func() -> void:
		scenery.text = Loc.t("PAISAJE: %s") % Loc.t(Scenery.NAMES[GameSettings.scenery])
	scenery.pressed.connect(func() -> void:
		GameSettings.scenery = (GameSettings.scenery + 2) % 3
		GameSettings.save()
		refresh_scenery.call())
	refresh_scenery.call()
	auto_graphics.pressed.connect(func() -> void:
		GameSettings.graphics_auto = not GameSettings.graphics_auto
		GameSettings.apply_graphics_profile()
		GameSettings.save()
		effects.disabled = GameSettings.graphics_auto
		scenery.disabled = GameSettings.graphics_auto
		refresh_auto_graphics.call())
	effects.disabled = GameSettings.graphics_auto
	scenery.disabled = GameSettings.graphics_auto
	# Efectos y paisaje, uno al lado del otro (así la página cabe en pantallas bajas).
	var graphics_row := HBoxContainer.new()
	graphics_row.add_theme_constant_override("separation", ROW_GAP)
	_content.add_child(graphics_row)
	_content.move_child(graphics_row, effects.get_index())
	for half: Button in [effects, scenery]:
		half.reparent(graphics_row)
		half.add_theme_font_size_override("font_size", 20)
		half.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		half.custom_minimum_size = Vector2((620.0 - ROW_GAP) * 0.5, 56.0)
	_back(_page_options)


func _page_sound() -> void:
	_clear(Loc.t("Sonido y voz"))
	# Micro de órdenes siempre abierto, como en el menú de pausa de la partida (sin
	# reconocimiento de voz en el teléfono, sale apagado y sin uso).
	if _voice == null:
		_voice = VoiceOrders.new()
		add_child(_voice)
		_voice.state_changed.connect(func() -> void:
			if is_instance_valid(_voice_toggle):
				_voice_toggle.set_pressed_no_signal(_voice.always_open))
	_voice_toggle = UiKit.feature(UiKit.toggle(Loc.t("Micro siempre abierto"), _voice.always_open, func(on: bool) -> void:
		_voice.set_always_open(on), 26))
	_voice_toggle.disabled = not _voice.available()
	UiKit.add_note(_voice_toggle, Loc.t("mejor con auriculares"), true, 620.0)
	_content.add_child(_voice_toggle)
	_content.add_child(VolumeSliders.create(2, 24, Vector2(180.0, 46.0)))
	_back(_page_options)


## Fichas históricas de todos los vehículos del juego.
func _page_vehicles() -> void:
	_clear(Loc.t("SALA DE OFICIALES"))
	menu_scroll.hide()
	_vehicle_gallery = VehicleGallery.new()
	add_child(_vehicle_gallery)
	move_child(_vehicle_gallery, menu_scroll.get_index() + 1)
	_vehicle_gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vehicle_gallery.closed.connect(_page_mode)
	_vehicle_gallery.show_index(0)


func _choose_mode(mode: int) -> void:
	GameSession.mode = mode
	_page_faction()


func _page_faction() -> void:
	_clear(Loc.t("%s — ELIGE BANDO") % Loc.t(GameSession.MODE_NAMES[GameSession.mode]))
	_use_menu_sheet()
	_button(Loc.t("ALIADOS — Estados Unidos, Reino Unido y Unión Soviética"), func() -> void: _choose_faction(Fronts.Faction.ALLIES))
	_button(Loc.t("ALEMANIA — Wehrmacht"), func() -> void: _choose_faction(Fronts.Faction.AXIS))
	_back(_page_play)


func _choose_faction(faction: int) -> void:
	GameSession.faction = faction
	_page_front()


func _page_front() -> void:
	_clear(Loc.t("%s — %s — ELIGE FRENTE") % [Loc.t(GameSession.MODE_NAMES[GameSession.mode]), Loc.t(Fronts.FACTION_NAMES[GameSession.faction])])
	var pages := _open_atlas()
	pages.selected.connect(_choose_front)
	pages.back.connect(_page_faction)
	if GameSession.test_missions_only():
		var extras := HBoxContainer.new()
		pages.add_child(extras)
		extras.position = Vector2(1010,532)
		for item in [[Loc.t("CONDECORACIÓN"), RankPanel.preview_medal.bind(self)], [Loc.t("COMPETICIÓN MUNDIAL"), _open_competition]]:
			var button := Button.new()
			button.text = item[0]
			button.pressed.connect(item[1])
			extras.add_child(button)



func _open_atlas(missions: Array[int] = []) -> Control:
	_use_menu_sheet()
	menu_scroll.hide()
	_cover_active(false)
	desk_art.texture = preload("res://assets/campaign_art/atlas_desk.webp")
	var pages := preload("res://ui/front_atlas.gd").new()
	atlas = pages
	pages.missions = missions
	pages.index = GameSession.front_choice if missions.is_empty() else maxi(0,missions.find(GameSession.mission_index))
	sheet_surface.add_child(pages)
	pages.position = Vector2(90,125)
	desk_screen.texture = pages.relief.get_texture()
	return pages

func _choose_front(front: int) -> void:
	GameSession.front_choice = front
	if GameSession.mode == GameSession.Mode.STORY:
		_page_missions()
	else:
		_page_start()


## Supervivencia y captura la bandera: última pantalla antes del combate, con el clima.
func _page_start() -> void:
	var front: int = GameSession.front_choice
	_clear("%s — %s" % [Loc.t(GameSession.MODE_NAMES[GameSession.mode]), Loc.t(Fronts.NAMES[front])])
	var tank_name: String = Fronts.tank(Fronts.PLAYER_TANK[front][GameSession.faction]).display_name
	_content.add_child(_label(Loc.t("%s  ·  tu tanque: %s") % [Loc.t(Fronts.FACTION_NAMES[GameSession.faction]), tank_name], 24, Color(0.85, 0.9, 0.85)))
	var picker: OptionButton = _weather_picker(front)
	picker.custom_minimum_size.x = 620.0
	_content.add_child(picker)
	_footer(_page_front, Loc.t("▶ COMENZAR"), _play)


func _page_missions() -> void:
	_clear(Loc.t("CAMPAÑA — %s — %s") % [Loc.t(Fronts.FACTION_NAMES[GameSession.faction]), Loc.t(Fronts.NAMES[GameSession.front_choice])])
	var pages := _open_atlas(GameSession.story_order())
	pages.back.connect(_page_front)
	pages.selected.connect(func(i: int):
		if GameSession.mission_locked(i):
			_page_premium(i)
		elif GameSession.test_missions_only() or GameSession.mission_available(i):
			_page_briefing(i))
	if GameSession.test_missions_only():
		var vehicles := Button.new()
		vehicles.text = Loc.t("VEHÍCULOS")
		vehicles.position = Vector2(1220,531)
		vehicles.pressed.connect(_page_vehicles)
		pages.add_child(vehicles)


## Pantalla del nivel premium (se llega al tocar una misión de pago o al acabar la anterior).
func _page_premium(index: int = -1) -> void:
	if index >= 0:
		GameSession.mission_index = index
	# Un retorno antiguo al menú podía traer la página Premium de Fuga ya preparada.
	# Solo se redirige esa misión; el flujo de «otro tanque» se conserva.
	if GameSession.is_fuga(GameSession.mission_index) and Premium.mission_is_free(GameSession.mission_index):
		if GameSession.test_missions_only() or GameSession.mission_available(GameSession.mission_index):
			_page_briefing(GameSession.mission_index)
		else:
			_page_missions()
		return
	if Premium.is_premium():
		# Ya es premium (compra confirmada o botón de pruebas): vuelve a la campaña.
		_page_missions()
		return
	_clear(Loc.t("NIVEL PREMIUM"))
	_showing_premium = true
	var text := _label(Loc.t("Las tres primeras misiones de cada frente son gratuitas. Hazte Premium para jugar el resto de la campaña, repetir las misiones superadas con cualquier otro tanque, seguir en el campo de batalla tras la victoria y quitar los anuncios."), 26, Color(0.85, 0.9, 0.85))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(760.0, 0.0)
	_content.add_child(text)
	var buy_text: String = Loc.t("HAZTE PREMIUM")
	if PremiumStore.price != "":
		buy_text += "  ·  " + PremiumStore.price
	var idle: bool = PremiumStore.state == PremiumStore.State.READY
	_button(buy_text, PremiumStore.buy, idle and PremiumStore.can_buy(), TINT_PLAY)
	_button(Loc.t("RESTAURAR COMPRA"), PremiumStore.restore, idle)
	# Anuncio recompensado: abre esta misión una vez (solo la siguiente por jugar, no saltándose ninguna).
	var reward_note: String = ""
	# No se ofrece si se ha llegado aquí desde una misión gratuita (para cambiar de tanque).
	if GameSession.mission_index >= 0 and GameSession.mission_available(GameSession.mission_index) and Premium.mission_locked(GameSession.mission_index) and Ads.rewarded_offered():
		var ready_ad: bool = Ads.rewarded_ready() and not _reward_busy
		_button(Loc.t("VER UN ANUNCIO Y JUGAR ESTA MISIÓN"), _watch_ad, ready_ad)
		_note_offer("premium_mission")
		if _reward_busy:
			reward_note = Loc.t("Abriendo el anuncio…")
		elif not ready_ad:
			reward_note = Loc.t("Cargando el anuncio…")
	if _reward_failed:
		reward_note = Loc.t("No se ha completado el anuncio.")
	var note_text: String = reward_note
	if note_text == "":
		if not Premium.billing_available():
			note_text = Loc.t("Las compras no están disponibles en este dispositivo.")
		elif PremiumStore.message != "":
			note_text = Loc.t(PremiumStore.message)
		elif PremiumStore.state == PremiumStore.State.CONNECTING:
			note_text = Loc.t("Conectando con Google Play…")
	if note_text != "":
		var note := _label(note_text, 20, AMBER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(760.0, 0.0)
		_content.add_child(note)
	if Premium.debug_toggle_available():
		_button(Loc.t("[PRUEBAS] Activar premium"), func() -> void:
			Premium.set_premium(true)
			_page_missions())
	_back(_page_missions)


func _on_title_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var now: int = Time.get_ticks_msec()
	if now - _title_tap_ms > TITLE_TAP_GAP_MS:
		_title_taps = 0
	_title_tap_ms = now
	_title_taps += 1
	if _title_taps >= TITLE_TAPS:
		_title_taps = 0
		_toggle_ads_overlay()


## Lo que enseña el diagnóstico oculto: el estado de los anuncios y cómo fue la última pantalla
## de carga (cuadros pintados y los que tardaron de más), que en un móvil no se puede medir de
## otro modo.
func _diagnostics() -> String:
	var text: String = Ads.debug_status()
	if Loading.last_report != "":
		text += "\nÚltima carga: " + Loading.last_report
	var heard: PackedStringArray = VoiceOrders.recent()
	if not heard.is_empty():
		text += "\nÓrdenes por voz, lo último que oyó el micrófono:\n  " + "\n  ".join(heard)
	return text


## Estado de los anuncios en una esquina del menú. Siempre a la vista en las compilaciones de
## depuración en Android; en las demás, con cinco toques seguidos en el título.
func _toggle_ads_overlay() -> void:
	if _ads_overlay != null:
		_ads_overlay.queue_free()
		_ads_overlay = null
		return
	var diag := Label.new()
	diag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	diag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	diag.offset_left = 6.0
	diag.offset_bottom = -4.0
	diag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diag.add_theme_font_size_override("font_size", 13)
	diag.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	diag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	diag.add_theme_constant_override("outline_size", 5)
	diag.text = _diagnostics()
	# Por encima de la película antigua del menú, para que se lea limpio.
	if _diag_layer == null:
		_diag_layer = CanvasLayer.new()
		_diag_layer.layer = 41
		add_child(_diag_layer)
	_diag_layer.add_child(diag)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(func() -> void: diag.text = _diagnostics())
	diag.add_child(timer)
	_ads_overlay = diag


func _watch_ad() -> void:
	if _reward_busy or not Ads.rewarded_ready():
		return
	_reward_busy = true
	_reward_failed = false
	_page_premium()
	for child in _content.get_children():
		if child is BaseButton:
			(child as BaseButton).disabled = true
	Ads.show_rewarded()


func _on_rewarded_result(granted: bool) -> void:
	if not _reward_busy or not _showing_premium:
		return
	_reward_busy = false
	if granted:
		_reward_failed = false
		GameSession.grant_reward_unlock(GameSession.mission_index)
		_page_briefing(GameSession.mission_index)
	else:
		_reward_failed = true
		if _showing_premium:
			_page_premium()


## Cambió algo en la compra (precio, aviso, estado o Premium): redibuja la pantalla si está abierta.
func _on_store_changed() -> void:
	if _showing_premium and not _reward_busy:
		_page_premium()
	elif _showing_support and not _reward_busy:
		_page_reward_support()


func _page_briefing(index: int) -> void:
	if GameSession.mission_locked(index):
		_page_premium(index)
		return
	GameSession.mission_index = index
	var mission: Dictionary = GameSession.current_mission()
	_clear(Loc.t("MISIÓN %d — %s") % [GameSession.story_order().find(index) + 1, Loc.t(mission["title"])])
	_title.hide()
	_era.hide()
	_subtitle.hide()
	_version.hide()
	var report := preload("res://ui/mission_folder.gd").new()
	var desk := preload("res://ui/desk_monitor.gd").new()
	_mission_desk = desk
	var backing := ColorRect.new()
	backing.color = Color("251a12")
	desk.add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(desk)
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desk.setup(true)
	_center.get_parent().hide()
	desk.surface.add_child(report)
	report.position = Vector2(320,218)
	report.size = Vector2(414,435)
	report.populate(mission,true)
	var choices := VBoxContainer.new()
	report.footer.add_child(choices)
	if mission["type"] == "night_route":
		var night_note := _label(Loc.t("NOCHE CON NIEBLA"),20,report.Dossier.FADED)
		night_note.add_theme_font_override("font",report.Dossier.font(report.Dossier.TYPE))
		night_note.add_theme_constant_override("outline_size",0)
		choices.add_child(night_note)
	else:
		choices.add_child(report.ink(_weather_picker(mission.front)))
	var tank_note := _label("",19,report.Dossier.INK)
	tank_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tank_note.add_theme_constant_override("outline_size",0)
	var tank_picker := _tank_picker(index,tank_note)
	if tank_picker:
		choices.add_child(report.ink(tank_picker))
	if tank_note.text != "":
		report.body.add_child(tank_note)
	else:
		tank_note.free()
	if mission.get("type") == "front_boss":
		var reward := _label(Loc.t("RECOMPENSA: CONDECORACIÓN ESPECIAL · 300 MÉRITOS · %s DESBLOQUEADO") % Fronts.tank(str(mission.get("reward_tank", ""))).display_name, 19, report.Dossier.INK)
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reward.add_theme_constant_override("outline_size", 0)
		choices.add_child(reward)
	if Ads.rewarded_offered():
		report.action(Loc.t("APOYO OPCIONAL"),_open_reward_support,report.footer)
	var actions := HBoxContainer.new()
	report.footer.add_child(actions)
	report.action(Loc.t("◀ VOLVER").trim_prefix("◀ "),_page_missions,actions)
	var start_text := Loc.t("ABRIR MAPA") if _requires_mission_plan(mission) else Loc.t("▶ COMENZAR").trim_prefix("▶ ")
	report.action(start_text,_play_mission,actions)

	_mission_viewer = desk.viewer
	_mission_viewer.name = "MissionTankPreview"
	_refresh_mission_vehicle()


func _refresh_mission_vehicle() -> void:
	if _mission_viewer == null:
		return
	var front: int = GameSession.current_mission()["front"]
	var faction: int = GameSession.current_mission().get("vehicle_faction", GameSession.faction)
	var stats := Fronts.player_stats(front, faction, GameSession.player_tank_id(front) if faction == GameSession.faction else "")
	_mission_viewer.show_tank(stats, Fronts.paint(front, faction, stats.nation), true)


func _note_offer(placement: String) -> void:
	var key: String = "%d/%d/%d/%s" % [GameSession.faction, GameSession.front_choice, GameSession.mission_index, placement]
	if not _recorded_offers.has(key):
		_recorded_offers[key] = true
		Ads.reward_offer(placement)


func _open_reward_support() -> void:
	_support_notice = ""
	_page_reward_support()


## Apoyo voluntario, separado del parte para mantener las pantallas compactas.
func _page_reward_support() -> void:
	_clear(Loc.t("APOYO OPCIONAL"))
	_showing_support = true
	var index: int = GameSession.mission_index
	var ready: bool = Ads.rewarded_ready() and not _reward_busy
	var repair_ready: bool = GameSession.has_repair(index)
	if not repair_ready:
		_note_offer("repair")
	_button(Loc.t("KIT PREPARADO") if repair_ready else Loc.t("VER ANUNCIO: KIT +25% BLINDAJE"),
		func() -> void:
			_watch_support("repair", func() -> void: GameSession.grant_repair(index)), ready and not repair_ready)
	var description := _label(Loc.t("Se usa una vez al quedar con la mitad de blindaje o menos."), 20, AMBER)
	_content.add_child(description)
	var front: int = GameSession.front_choice
	var faction: int = GameSession.faction
	var ids: Array = Fronts.ROSTERS[front][faction].duplicate()
	ids.erase(Fronts.PLAYER_TANK[front][faction])
	if not GameSession.current_mission().has("vehicle_faction") and not ids.is_empty():
		if not (_support_tank in ids):
			_support_tank = str(ids[0])
		var names: Array = []
		for id: String in ids:
			names.append(Fronts.tank(id).display_name)
		var granted: String = GameSession.trial_tank(index)
		if granted.is_empty():
			_note_offer("tank_trial")
		var picker: OptionButton = UiKit.dropdown(names, ids.find(granted if granted in ids else _support_tank),
			func(choice: int) -> void: _support_tank = str(ids[choice]), 24, Loc.t("TANQUE: %s"))
		picker.disabled = not granted.is_empty() or _reward_busy
		picker.custom_minimum_size = Vector2(620.0, ROW_HEIGHT)
		_content.add_child(picker)
		_button(Loc.t("PRUEBA PREPARADA") if not granted.is_empty() else Loc.t("VER ANUNCIO: PROBAR ESTE TANQUE"),
			func() -> void:
				var chosen: String = _support_tank
				_watch_support("tank_trial", func() -> void: GameSession.grant_tank_trial(index, chosen)),
			ready and granted.is_empty())
	var note: String = Loc.t("Solo para esta partida; no desbloquea el tanque.")
	if not _support_notice.is_empty():
		note = _support_notice
	elif not ready and not _reward_busy:
		note = Loc.t("Cargando el anuncio…")
	_content.add_child(_label(note, 20, AMBER))
	_back(_page_briefing.bind(index))


func _watch_support(placement: String, grant: Callable) -> void:
	if _reward_busy or not Ads.rewarded_ready():
		return
	_reward_busy = true
	_support_notice = ""
	for child in _content.get_children():
		if child is BaseButton:
			(child as BaseButton).disabled = true
	Ads.show_rewarded(placement, func(ok: bool) -> void:
		if not is_inside_tree():
			return
		_reward_busy = false
		if ok:
			grant.call()
		else:
			_support_notice = Loc.t("No se ha completado el anuncio.")
		_page_reward_support())


## COMENZAR de una misión de la historia: sin interrupciones publicitarias.
func _requires_mission_plan(mission: Dictionary) -> bool:
	# Niebla conserva el mapa en Orden de misión, sin exigir marcar los carteles antes de jugar.
	return mission.has("plan_map") and mission.get("plan_map") != "signs"


func _play_mission() -> void:
	if _start_ad_busy or has_node("MissionPlanningMap"):
		return
	if _requires_mission_plan(GameSession.current_mission()):
		var planning := preload("res://ui/kursk_planning_map.gd").new()
		planning.name = "MissionPlanningMap"
		planning.configure(GameSession.current_mission(), StoryMode.next_recon_sign, -1 if randf() < .5 else 1)
		planning.confirmed.connect(_confirm_mission_plan)
		add_child(planning)
		return
	GameSession.set_mission_plan({})
	_launch_story_mission()


func _confirm_mission_plan(plan: Dictionary) -> void:
	GameSession.set_mission_plan(plan)
	_launch_story_mission()


func _launch_story_mission() -> void:
	if _start_ad_busy:
		return
	_start_ad_busy = true
	Ads.interstitial_before_mission(func() -> void:
		_start_ad_busy = false
		_play())


func _play() -> void:
	var heading: String = Loc.t(GameSession.current_mission()["title"]) if GameSession.mode == GameSession.Mode.STORY else ""
	Loading.open(get_tree(), "res://levels/arena.tscn", heading)
