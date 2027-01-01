class_name Hud
extends Control
## HUD: estado del modo, avisos, retícula, recarga, blindaje, ficha del objetivo (distancia,
## blindaje e historia), icono del tanque, pausa, ajustes y pantalla final.

@export var tank: Tank
@export var director: GameMode
## Retícula del cañón: rojo vivo con borde oscuro, brazos de 8 a 22 px y 4 px de grosor.
const RETICLE_COLOR := Color(1.0, 0.1, 0.08)
const RETICLE_EDGE := Color(0.0, 0.0, 0.0, 0.85)
const RETICLE_WIDTH: float = 4.0
const RETICLE_EDGE_EXTRA: float = 3.0
const RETICLE_INNER: float = 8.0
const RETICLE_OUTER: float = 22.0
const RETICLE_FRAME: float = 23.0

## Opacidad de los botones de prismáticos y cámara.
const ICON_ALPHA: float = 0.72
# Banda propia entre las lentes y el radar (que empieza a 206 px del borde).
const ZOOM_RIGHT_MARGIN := 220.0
const ZOOM_CONTROL_WIDTH := 86.0
const ZOOM_CONTROL_TOP := 184.0
const ZOOM_CONTROL_HEIGHT := 288.0
const ZOOM_LENS_GAP := 12.0

var touch: TouchControls
var input_source: PlayerInputSource
var weather: Weather

var _info: Label
## Falso para no pintar la lista de objetivos (capturas de la ficha de la tienda).
var show_objectives: bool = true
var _message: Label
var _end_panel: PanelContainer
const CONTINUE_SECONDS := 15.0
const CONTINUE_LOAD_WAIT := 20.0
var _continue_overlay: ColorRect
var _continue_timer: Timer
const ArcadeCounter := preload("res://ui/hud/arcade_counter.gd")
var _continue_clock: ArcadeCounter
var _continue_yes: Button
var _continue_no: Button
## Hay una pausa publicitaria en curso (evita pulsar dos veces).
var _ad_busy: bool = false
var _reward_busy: bool = false
var _failure_reward_claimed: bool = false
var _reward_buttons: Array[Button] = []
var _view_button: HudIcon
## La flecha con la que se inclina la cámara exterior.
var tilt_slider: TiltSlider
## El juego está en pausa solo porque se tiene agarrada la flecha del picado.
var _tilt_paused: bool = false
## Dónde se pinta la mira del cañón. Con un objetivo fijado sigue a su punto con un pelo de
## amortiguación, para que no tiemble con cada corrección de la torreta.
var _reticle_at: Vector2
## Donde se pinta la mira: por encima del resto de la interfaz.
var _sight: Control
var _reticle_set: bool = false
## Tras ganar, el jugador ha elegido seguir en el campo: el menú de fin de misión está cerrado y
## vuelve con el botón de pausa (o solo, si le destruyen el tanque).
var _roaming: bool = false
var _pause_categories: VBoxContainer
var _pause_sections: Array[VBoxContainer] = []
var _pause_panel: PanelContainer
var _history_panel: PanelContainer
var _history_button: HudIcon
var _version: String = ""
var _message_time: float = 0.0
var _flash: float = 0.0
## Velo de pantalla: esquinas oscurecidas y bordes rojos al recibir un impacto.
var _overlay: ColorRect
const ReconBoard := preload("res://ui/hud/recon_board.gd")
var _orders_root: Control
var _orders_was_paused := false
var _objective_banner: Label
var _next_goal := -1
var _checked_goals := -1
var _goal_check := 0.0
var _banner_left := 0.0
var _orders_button: Button
var _orders_overlay: ColorRect
const MissionGuidance := preload("res://ui/hud/mission_guidance.gd")
const DefeatNote := preload("res://ui/hud/defeat_note.gd")
var _mission_guidance: MissionGuidance
var _guidance_sample := 0.0
var _confirmed_rows: Dictionary = {}
const Goals := preload("res://levels/modes/mission_objectives.gd")
var _suspicion_label: Label
var _tank_zoom: VSlider
var _tank_power: Label
var _scope_zoom: VSlider
var _scope_power: Label
var _headlight_button: HudIcon
var _recon_clock: ReconBoard
var _mark_button: Button
var _release: HudIcon
## Botones del HUD por nombre: gear, cam, zoom, missile, strike, release.
var controls: Dictionary = {}
## Con el foco activo (tutorial) solo responden los botones de `focus` y ⚙; el resto se atenúa.
var focus_active: bool = false
var focus: Array[String] = []
## Interruptores del menú de opciones por nombre: easy_drive, aim_assist.
var toggles: Dictionary = {}



func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sight = Control.new()
	_sight.name = "Mira"
	_sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sight.z_index = 20
	_sight.draw.connect(_draw_sight)
	add_child(_sight)
	_version = str(ProjectSettings.get_setting("application/config/version", "dev"))
	_info = _make_label(22, Vector2(24.0, 16.0))
	_message = _make_label(26, Vector2.ZERO)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.position.y = 110.0
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = ColorRect.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.show_behind_parent = true
	var overlay_material := ShaderMaterial.new()
	overlay_material.shader = load("res://shaders/screen_overlay.gdshader")
	_overlay.material = overlay_material
	add_child(_overlay)
	tank.damaged.connect(func(amount: float, _s: Node) -> void: _flash = minf(_flash + amount / 40.0, 0.6))
	director.message.connect(_show_message)
	director.ended.connect(_on_ended)
	if director is StoryMode and director.kind == "rail_escort":
		director.gun_post_offered.connect(_offer_train_gun)
	GameSettings.ensure_loaded()
	_build_settings()
	_build_pause_and_history()
	resized.connect(_layout_zoom_controls)
	_layout_zoom_controls()

	if GameSession.mode == GameSession.Mode.STORY:
		_build_orders_button()
		if director is StoryMode:
			_mission_guidance = MissionGuidance.new()
			_mission_guidance.name = "MissionGuidance"
			# On-foot Fuga hides the vehicle HUD, but still needs objective confirmation.
			add_child(_mission_guidance)
			if director.kind == "base_alert":
				_mission_guidance.reparent.call_deferred(get_parent(),false)
			_mission_guidance.set_anchors_preset(Control.PRESET_CENTER_TOP)
			_mission_guidance.offset_left = -MissionGuidance.PLATE_SIZE.x * .5
			_mission_guidance.offset_right = MissionGuidance.PLATE_SIZE.x * .5
			_mission_guidance.offset_top = 108
			_mission_guidance.offset_bottom = 108 + MissionGuidance.PLATE_SIZE.y
			_mission_guidance.hide()
			(director as StoryMode).objective_completed.connect(_mission_guidance.complete_objective)
			_message.offset_top = 180
		if director is StoryMode and director.kind == "infiltration":
			_suspicion_label = _make_label(34,Vector2.ZERO)
			_suspicion_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_suspicion_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			_suspicion_label.offset_left = 22
			_suspicion_label.offset_top = -66


func _build_orders_button() -> void:
	_orders_root = Control.new()
	get_parent().add_child(_orders_root)
	_orders_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_orders_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orders_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_objective_banner = Label.new()
	_orders_root.add_child(_objective_banner)
	_objective_banner.anchor_left = .19
	_objective_banner.anchor_right = .81
	_objective_banner.anchor_top = .22
	_objective_banner.anchor_bottom = .22
	_objective_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_objective_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_banner.add_theme_font_override("font",preload("res://ui/dossier.gd").font(preload("res://ui/dossier.gd").BOLD))
	_objective_banner.add_theme_font_size_override("font_size",40)
	_objective_banner.add_theme_color_override("font_color",Color("fff0ca"))
	_objective_banner.add_theme_color_override("font_outline_color",Color("171b15"))
	_objective_banner.add_theme_constant_override("outline_size",8)
	_objective_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_banner.hide()
	_orders_button = Button.new()
	_orders_button.text = Loc.t("ORDEN DE MISIÓN")
	_orders_button.add_theme_font_size_override("font_size", 21)
	var dossier := preload("res://ui/dossier.gd")
	_orders_button.icon = preload("res://ui/hud/orders.svg")
	_orders_button.add_theme_font_override("font", dossier.font(dossier.TYPE))
	for state in ["normal","hover","pressed","hover_pressed"]:
		_orders_button.add_theme_stylebox_override(state,dossier.box(Color("333526ed") if state == "normal" else Color("514d38"),9))
	_orders_button.position = Vector2(20,155)
	_orders_button.custom_minimum_size = Vector2(155,58)
	_orders_root.add_child(_orders_button)
	_orders_button.pressed.connect(_open_orders)
	if touch != null:
		touch.exclusions.append(_orders_button)


func _open_orders() -> void:
	if is_instance_valid(_orders_overlay) or (_ad_busy or _reward_busy) or (get_tree().paused and not _end_panel.visible):
		return
	if touch != null:
		touch.reset_contacts()
	_orders_button.hide()
	_orders_was_paused = get_tree().paused
	get_tree().paused = true
	_objective_banner.hide()
	_orders_overlay = ColorRect.new()
	_orders_overlay.color = Color("19170f80")
	_orders_overlay.z_index = 32
	_orders_root.add_child(_orders_overlay)
	_orders_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if touch != null:
		touch.exclusions.append(_orders_overlay)
	var layout := VBoxContainer.new()
	_orders_overlay.add_child(layout)
	layout.anchor_left = 0.10
	layout.anchor_right = 0.90
	layout.anchor_top = 0.015
	layout.anchor_bottom = 0.985
	var folder := preload("res://ui/mission_folder.gd").new()
	folder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(folder)
	folder.populate(GameSession.current_mission(),false,(director as StoryMode).recon_sign,director as StoryMode)
	var story := director as StoryMode
	if story.mission.get("plan_map") == "signs" and is_instance_valid(story.night):
		folder.action(Loc.t("ABRIR MAPA"), _open_night_map.bind(story), folder.footer)
	var resume := folder.action(Loc.t("CONTINUAR"),_close_orders,folder.footer)
	resume.grab_focus()


func _open_night_map(story: StoryMode) -> void:
	if _orders_overlay.has_node("MissionPlanningMap") or not is_instance_valid(story.night):
		return
	var map_view := preload("res://ui/kursk_planning_map.gd").new()
	map_view.name = "MissionPlanningMap"
	map_view.configure(story.mission, 0, 1, story.night.signs_read)
	_orders_overlay.add_child(map_view)


func _close_orders() -> void:
	if touch != null:
		touch.exclusions.erase(_orders_overlay)
		touch.reset_contacts()
	_orders_overlay.hide()
	_orders_overlay.queue_free()
	_orders_overlay = null
	get_tree().paused = _orders_was_paused


func _tick_goal_banner(delta: float) -> void:
	var story := director as StoryMode
	if story == null or is_instance_valid(_mission_guidance) or not story.goals_ready or get_tree().paused or story.is_over or Loading.current != null:
		_objective_banner.hide()
		return
	_goal_check -= delta
	if _goal_check <= 0.0:
		_goal_check = .2
		var rows := preload("res://levels/modes/mission_objectives.gd").rows(story.mission,story.recon_sign,story)
		var next := -1
		var checked := 0
		for i in rows.size():
			if rows[i].done:
				checked += 1
			elif next == -1:
				next = i
		if next >= 0 and (next != _next_goal or checked != _checked_goals):
			_objective_banner.text = rows[next].title
			_banner_left = 3.0
		_next_goal = next
		_checked_goals = checked
	_banner_left = maxf(0,_banner_left-delta)
	_objective_banner.visible = _banner_left > 0 and _next_goal >= 0
	_objective_banner.modulate.a = minf(1.0,_banner_left/.25)


func _build_settings() -> void:
	# ⚙ abre el menú de opciones, que pone el juego en pausa.
	var gear := HudIcon.create(HudIcon.Kind.GEAR)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear.position = Vector2(-90.0, 14.0)
	gear.size = Vector2(76.0, 76.0)
	gear.pressed.connect(func() -> void: _set_paused(not get_tree().paused))
	add_child(gear)

	var view_button := HudIcon.create(HudIcon.Kind.CAMERA)
	_view_button = view_button
	view_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# Prismáticos y cámara, bien anchos (se pulsan mucho en plena partida; no más altos, porque
	# debajo está el radar) y un poco transparentes para no tapar el paisaje.
	view_button.offset_left = -252.0
	view_button.offset_right = -98.0
	view_button.offset_top = 12.0
	view_button.offset_bottom = 104.0
	view_button.modulate = Color(1.0, 1.0, 1.0, ICON_ALPHA)
	view_button.pressed.connect(func() -> void:
		GameSettings.camera_view = (GameSettings.camera_view + 1) % 2
		GameSettings.save()
		tank.set_view(GameSettings.camera_view)
		_show_message([Loc.t("VISTA CABINA"), Loc.t("VISTA TRASERA")][GameSettings.camera_view], false))
	add_child(view_button)
	GameSettings.camera_view = mini(GameSettings.camera_view, 1)
	tank.camera_tilt = GameSettings.camera_tilt
	tank.set_view.call_deferred(GameSettings.camera_view)
	# La flecha del picado de la cámara exterior: encima de FIRE, pegada al borde derecho.
	tilt_slider = TiltSlider.new()
	tilt_slider.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tilt_slider.offset_left = -20.0 - TiltSlider.WIDTH
	tilt_slider.offset_right = -20.0
	tilt_slider.offset_top = -276.0 - TiltSlider.HEIGHT
	tilt_slider.offset_bottom = -276.0
	tilt_slider.value = GameSettings.camera_tilt
	tilt_slider.changed.connect(func(value: float) -> void:
		GameSettings.camera_tilt = value
		tank.camera_tilt = value)
	tilt_slider.released.connect(GameSettings.save)
	# Agarrada la flecha se agranda y el juego se pausa, para regular la cámara con precisión.
	tilt_slider.grabbed.connect(func() -> void:
		if not get_tree().paused:
			get_tree().paused = true
			_tilt_paused = true)
	tilt_slider.released.connect(func() -> void:
		if _tilt_paused:
			_tilt_paused = false
			get_tree().paused = false)
	add_child(tilt_slider)

	_release = HudIcon.create(HudIcon.Kind.RELEASE)
	_release.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_release.offset_left = -385.0
	_release.offset_top = -211.0
	_release.offset_right = -263.0
	_release.offset_bottom = -89.0
	_release.flat = true
	_release.accessibility_name = Loc.t("SOLTAR OBJETIVO")
	_release.visible = false
	_release.pressed.connect(func() -> void:
		if input_source != null:
			input_source.release_lock())
	add_child(_release)
	controls["gear"] = gear
	controls["cam"] = view_button
	if director is StoryMode and director.kind == "night_route":
		_headlight_button = HudIcon.create(HudIcon.Kind.HEADLIGHT)
		_headlight_button.tooltip_text = Loc.t("FAROS")
		_headlight_button.accessibility_name = Loc.t("FAROS")
		_headlight_button.active = false
		add_child(_headlight_button)
		_headlight_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_headlight_button.offset_left = -204
		_headlight_button.offset_right = -96
		_headlight_button.offset_top = -204
		_headlight_button.offset_bottom = -96
		_headlight_button.pressed.connect(func() -> void:
			if is_instance_valid(director.night):
				director.night.toggle()
				_headlight_button.active = director.night.headlights)
		if touch != null:
			touch.show_fire_control = false
			touch.exclusions.append(_headlight_button)
	_tank_zoom = _zoom_slider()
	_tank_power = _power_label(_tank_zoom)
	_tank_zoom.min_value = 1
	_tank_zoom.max_value = 10
	_tank_zoom.step = 0.1
	_tank_zoom.value_changed.connect(func(power: float) -> void:
		tank.binocular_fov = rad_to_deg(2 * atan(tan(deg_to_rad(Tank.NORMAL_FOV/2)) / power))
		if tank.binoculars:
			tank.camera.fov = tank.binocular_fov)
	_tank_zoom.value = clampf(tan(deg_to_rad(Tank.NORMAL_FOV/2)) / tan(deg_to_rad(tank.binocular_fov/2)),1,10)
	if director is StoryMode and (director.kind == "recon" or director.mission.get("observation_post",false)):
		_scope_zoom = _zoom_slider()
		_scope_power = _power_label(_scope_zoom)
		_scope_zoom.min_value = 2
		_scope_zoom.max_value = 24
		_scope_zoom.step = 0.1
		_scope_zoom.value = 2
		_scope_zoom.value_changed.connect(func(power: float) -> void:
			if director.recon_tower != null:
				director.recon_tower.set_zoom(power))
		if director.kind == "recon":
			_recon_clock = ReconBoard.new()
			add_child(_recon_clock)
			_recon_clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
			_recon_clock.offset_left = -140
			_recon_clock.offset_right = 140
			_recon_clock.offset_top = 8
			_recon_clock.offset_bottom = 96
		_mark_button = Button.new()
		_mark_button.text = Loc.t("MARCAR" if director.kind == "recon" else "◀ VOLVER")
		_mark_button.add_theme_font_size_override("font_size", 28)
		add_child(_mark_button)
		_mark_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_mark_button.offset_left = -84
		_mark_button.offset_right = 84
		_mark_button.offset_top = 65
		_mark_button.offset_bottom = 120
		_mark_button.hide()
		_mark_button.pressed.connect(director.mark_recon if director.kind == "recon" else director.leave_observation)
		if touch != null:
			touch.exclusions.append(_mark_button)
	controls["release"] = _release
	if touch != null:
		touch.exclusions.append_array([gear, view_button, _release, tilt_slider])


func _button(text: String, font_size: int = 26) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", font_size)
	button.custom_minimum_size = Vector2(260.0, 70.0)
	return button


## `alpha` es la opacidad del fondo (el panel de fin de partida es semitransparente).
func _centered_panel(alpha: float = 0.97) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.07, alpha)
	style.border_color = Color(0.6, 0.5, 0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	return panel


## Tamaños de referencia del menú de opciones (a escala 1): ancho de la columna de acciones, alto
## de sus botones y alto de las filas de la derecha.
const MENU_ACTION_WIDTH: float = 400.0
const MENU_ACTION_HEIGHT: float = 76.0
const MENU_ROW_HEIGHT: float = 60.0
## Escalas que se prueban, de la más grande a la más pequeña (la última es la letra de antes).
const MENU_SCALES: Array[float] = [1.25, 1.18, 1.12, 1.06, 1.0, 0.94, 0.88, 0.82, 0.78]
## Margen que debe quedar entre el menú y los bordes de la pantalla.
const MENU_MARGIN := Vector2(20.0, 12.0)

## Piezas del menú de opciones que cambian con la escala: [control, tamaño de letra a escala 1],
## [control, tamaño mínimo a escala 1] e interruptores [botón, tamaño de letra a escala 1].
var _menu_fonts: Array = []
var _menu_sizes: Array = []
var _menu_toggles: Array = []
var _menu_sliders: VolumeSliders
var _menu_hint: Label
## Escala con la que se ha montado el menú (para pruebas y capturas).
var menu_scale: float = 1.0


func _menu_font(control: Control, font_size: int) -> void:
	_menu_fonts.append([control, font_size])
	control.add_theme_font_size_override("font_size", font_size)


func _menu_size(control: Control, minimum: Vector2) -> void:
	_menu_sizes.append([control, minimum])
	control.custom_minimum_size = minimum


func _menu_button(text: String, font_size: int, minimum: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	_menu_font(button, font_size)
	_menu_size(button, minimum)
	return button


## Menú de opciones (pausa): a la izquierda las acciones, a la derecha sonido, ayudas y gráficos.
## La letra y los interruptores van al mayor tamaño que quepa en la pantalla (_fit_pause_menu).
func _zoom_slider() -> VSlider:
	var slider := VSlider.new()
	add_child(slider)
	slider.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("272b23")
	track.set_corner_radius_all(10)
	track.set_border_width_all(2)
	track.border_color = Color("a99d79")
	track.content_margin_left = 12
	track.content_margin_right = 12
	slider.add_theme_stylebox_override("slider",track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("819363")
	for state in ["grabber_area","grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state,fill)
	if touch != null:
		touch.exclusions.append(slider)
	slider.hide()
	return slider

func _power_label(_slider: VSlider) -> Label:
	var label := _make_label(26,Vector2.ZERO)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.hide()
	return label

## El rectángulo de contacto queda entre el borde de la óptica y la columna del radar,
## por encima incluso de la zona táctil ampliada del botón de disparo.
static func zoom_control_rect(screen: Vector2) -> Rect2:
	var bottom := minf(ZOOM_CONTROL_TOP + ZOOM_CONTROL_HEIGHT, screen.y - TouchControls.FIRE_MARGIN - TouchControls.FIRE_RADIUS * 1.25 - 10.0)
	return Rect2(screen.x - ZOOM_RIGHT_MARGIN - ZOOM_CONTROL_WIDTH, ZOOM_CONTROL_TOP, ZOOM_CONTROL_WIDTH, maxf(0.0, bottom - ZOOM_CONTROL_TOP))


## Coincide con los dos círculos de la máscara: distancia al extremo exterior = 1.55*r.
## En formatos estrechos comprimimos solo la anchura, manteniendo altura y centro óptico.
static func zoom_lens_radius_x(screen: Vector2) -> float:
	var limit := zoom_control_rect(screen).position.x - ZOOM_LENS_GAP - screen.x * 0.5
	return minf(screen.y * 0.46, maxf(1.0, limit / 1.55))


func _layout_zoom_controls() -> void:
	var rect := zoom_control_rect(size)
	for pair in [[_tank_zoom, _tank_power], [_scope_zoom, _scope_power]]:
		var slider := pair[0] as VSlider
		var label := pair[1] as Label
		if not is_instance_valid(slider) or not is_instance_valid(label):
			continue
		slider.position = rect.position
		slider.size = rect.size
		label.position = rect.position - Vector2(0, 38)
		label.size = Vector2(rect.size.x, 38)
	if is_instance_valid(_binocular_mask):
		var mask_material := _binocular_mask.material as ShaderMaterial
		mask_material.set_shader_parameter("screen_size", size)
		mask_material.set_shader_parameter("radius_x", zoom_lens_radius_x(size))


func _build_pause_and_history() -> void:
	# Las órdenes por voz se crean ya: el menú de opciones lleva su interruptor.
	voice_orders = VoiceOrders.new()
	add_child(voice_orders)
	_pause_panel = _centered_panel()
	_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_pause_panel.resized.connect(_center_pause_panel)
	resized.connect(_queue_pause_fit)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(box)
	var title := Label.new()
	title.text = Loc.t("OPCIONES — JUEGO EN PAUSA")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_font(title, 34)
	box.add_child(title)
	preload("res://ui/dossier.gd").style_heading(title, title.get_theme_font_size("font_size"))
	box.add_child(preload("res://ui/dossier.gd").heading_rule())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	box.add_child(columns)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	columns.add_child(actions)
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 4)
	columns.add_child(options)

	_pause_categories = VBoxContainer.new()
	_pause_categories.add_theme_constant_override("separation", 10)
	options.add_child(_pause_categories)
	for caption: String in ["Dificultad y ayudas", "Sonido y voz", "Gráficos"]:
		var button := _menu_button(Loc.t(caption), 28, Vector2(MENU_ACTION_WIDTH, MENU_ACTION_HEIGHT))
		button.pressed.connect(_show_pause_section.bind(_pause_sections.size()))
		_pause_categories.add_child(button)
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation", 6)
		section.hide()
		options.add_child(section)
		_pause_sections.append(section)
	var assists := _pause_sections[0]
	var sound := _pause_sections[1]
	var graphics := _pause_sections[2]
	var action_size := Vector2(MENU_ACTION_WIDTH, MENU_ACTION_HEIGHT)
	var resume := _menu_button(Loc.t("CONTINUAR"), 30, action_size)
	resume.pressed.connect(func() -> void: _set_paused(false))
	actions.add_child(resume)
	# Dificultad: el botón la cambia y debajo va su explicación (en dos líneas como mucho).
	var difficulty := _menu_button("", 28, action_size)
	_menu_hint = Label.new()
	_menu_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_menu_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_hint.add_theme_color_override("font_color", Color(0.82, 0.84, 0.78))
	_menu_font(_menu_hint, 20)
	var refresh: Callable = func() -> void:
		var level := GameSettings.effective_difficulty()
		var parts: PackedStringArray = (Loc.t("DIFICULTAD: %s\n%s") % [Loc.t(GameSettings.DIFFICULTY_NAMES[level]), Loc.t(GameSettings.DIFFICULTY_HINTS[level])]).split("\n", true, 1)
		difficulty.text = parts[0]
		_menu_hint.text = parts[1] if parts.size() > 1 else ""
	difficulty.disabled = ServiceRecord.challenge > 0
	difficulty.pressed.connect(func() -> void:
		GameSettings.difficulty = (GameSettings.difficulty + 1) % 4
		GameSettings.save()
		refresh.call())
	refresh.call()
	assists.add_child(difficulty)
	assists.add_child(_menu_hint)
	var vehicles := _menu_button(Loc.t("HISTORIA: VEHÍCULOS DEL JUEGO"), 24, action_size)
	vehicles.pressed.connect(func() -> void:
		_history_from_menu = true
		_pause_panel.hide()
		_history_gallery.show_index(0)
		move_child(_history_panel, -1)
		_history_panel.show())
	actions.add_child(vehicles)
	var restart := _menu_button(Loc.t("REINICIAR"), 30, action_size)
	restart.pressed.connect(_restart)
	actions.add_child(restart)
	var menu := _menu_button(Loc.t("ABANDONAR"), 30, action_size)
	menu.add_theme_color_override("font_color", VectorMaterials.ORANGE)
	menu.pressed.connect(_to_menu)
	actions.add_child(menu)

	_menu_sliders = VolumeSliders.create(2, 26, Vector2(220.0, 50.0))
	sound.add_child(_menu_sliders)
	# Prueba: explosiones grabadas de verdad o las de siempre. Al cambiarlo suena una, para
	# compararlas sin salir del menú.
	sound.add_child(_make_toggle(Loc.t("Explosiones reales (prueba)"), GameSettings.real_explosions, func(on: bool) -> void:
		GameSettings.real_explosions = on
		GameSettings.save()
		Sfx.preview_explosion(self)))
	assists.add_child(_make_toggle(Loc.t("Destacar enemigos (borde amarillo)"), GameSettings.highlight_enemies, func(on: bool) -> void:
		GameSettings.highlight_enemies = on
		GameSettings.save()
		for node in get_tree().get_nodes_in_group(&"tanks"):
			(node as Tank).refresh_highlight()))
	assists.add_child(_make_toggle(Loc.t("Destacar objetivos (borde azul)"), GameSettings.highlight_objectives, func(on: bool) -> void:
		GameSettings.highlight_objectives = on
		GameSettings.save()
		get_tree().call_group(&"objectives", &"refresh_highlight")
		for node in get_tree().get_nodes_in_group(&"tanks"):
			(node as Tank).refresh_highlight()))
	toggles["easy_drive"] = UiKit.feature(_make_toggle(Loc.t("Movimiento fácil (el tanque se alinea con el cañón)"), GameSettings.easy_drive, func(on: bool) -> void:
		GameSettings.easy_drive = on
		GameSettings.save()))
	assists.add_child(toggles["easy_drive"])
	assists.add_child(_make_toggle(Loc.t("Recentrar el cañón al frente (sin movimiento fácil)"), GameSettings.auto_recenter, func(on: bool) -> void:
		GameSettings.auto_recenter = on
		GameSettings.save()))
	toggles["aim_assist"] = UiKit.feature(_make_toggle(Loc.t("Apuntado automático (cerca del enemigo)"), GameSettings.aim_assist, func(on: bool) -> void:
		GameSettings.aim_assist = on
		GameSettings.save()))
	assists.add_child(toggles["aim_assist"])
	# Micrófono de órdenes siempre abierto (apagado, se pulsa antes de cada orden). En un móvil
	# sin reconocimiento de voz no hay micrófono y el interruptor sale apagado y sin uso.
	toggles["voice_open"] = UiKit.feature(_make_toggle(Loc.t("Micro siempre abierto"), voice_orders.always_open, func(on: bool) -> void:
		voice_orders.set_always_open(on)))
	(toggles["voice_open"] as CheckButton).disabled = not voice_orders.available()
	UiKit.add_note(toggles["voice_open"], Loc.t("mejor con auriculares"), true)
	sound.add_child(toggles["voice_open"])
	# Si Android niega el permiso de micrófono, el interruptor vuelve a como está el ajuste.
	voice_orders.state_changed.connect(func() -> void:
		(toggles["voice_open"] as CheckButton).set_pressed_no_signal(voice_orders.always_open))
	graphics.add_child(_make_toggle(Loc.t("Sombras (desactivar si va lento)"), GameSettings.shadows, func(on: bool) -> void:
		GameSettings.shadows = on
		GameSettings.save()
		var sun := get_tree().current_scene.get_node_or_null("Sun") as DirectionalLight3D
		if sun != null:
			sun.shadow_enabled = on))
	var effects := _menu_button("", 18, Vector2(0.0, MENU_ROW_HEIGHT))
	_refresh_effects = func() -> void:
		var text: String = Loc.t("EFECTOS GRÁFICOS: %s") % Loc.t(GameSettings.EFFECTS_NAMES[GameSettings.effects])
		var in_use: int = Fx.on(self).level()
		if in_use < GameSettings.effects:
			# El juego los ha bajado solo porque el teléfono no llegaba.
			text += Loc.t(" (ahora en %s: iba lento)") % Loc.t(GameSettings.EFFECTS_NAMES[in_use])
		effects.text = text
	effects.pressed.connect(func() -> void:
		# ALTOS → MEDIOS → BAJOS → ALTOS.
		GameSettings.effects = (GameSettings.effects + 2) % 3
		GameSettings.save()
		Fx.quality = GameSettings.effects
		Fx.on(self).set_level(GameSettings.effects)
		_refresh_effects.call())
	_refresh_effects.call()
	# Detalle del paisaje: cambia árboles, suelo y agua, así que vale desde la próxima batalla.
	# Va al lado de los efectos, en la misma fila, para que el menú siga cabiendo.
	var scenery := _menu_button("", 18, Vector2(0.0, MENU_ROW_HEIGHT))
	var refresh_scenery: Callable = func() -> void:
		scenery.text = Loc.t("PAISAJE: %s") % Loc.t(Scenery.NAMES[GameSettings.scenery]) + "\n" + Loc.t("se aplica en la próxima batalla")
	scenery.pressed.connect(func() -> void:
		GameSettings.scenery = (GameSettings.scenery + 2) % 3
		GameSettings.save()
		refresh_scenery.call())
	refresh_scenery.call()
	var graphics_row := HBoxContainer.new()
	graphics_row.add_theme_constant_override("separation", 8)
	graphics.add_child(graphics_row)
	for half: Button in [effects, scenery]:
		half.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		half.custom_minimum_size.x = 0.0
		graphics_row.add_child(half)

	for section in _pause_sections:
		var back := _menu_button(Loc.t("◀ VOLVER"), 24, Vector2(MENU_ACTION_WIDTH, MENU_ROW_HEIGHT))
		back.pressed.connect(_show_pause_section.bind(-1))
		section.add_child(back)

	# Botón HISTORIA (libro) con un objetivo fijado: en la columna de la izquierda, debajo del
	# micrófono (o del último botón de esa columna que se vea; ver _place_history).
	_history_button = HudIcon.create(HudIcon.Kind.HISTORY)
	_history_button.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_history_button.offset_left = 26.0
	_history_button.offset_right = 106.0
	_history_button.visible = false
	_history_button.pressed.connect(_show_history)
	add_child(_history_button)

	_history_panel = PanelContainer.new()
	_history_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_history_panel)
	_history_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_history_panel.hide()
	_history_gallery = VehicleGallery.new()
	_history_panel.add_child(_history_gallery)
	_history_gallery.closed.connect(_close_history)

	_end_panel = _centered_panel(0.55)
	if touch != null:
		touch.exclusions.append_array([_pause_panel, _history_button, _history_panel, _end_panel])
	_build_arsenal()


var _zoom_button: HudIcon
## Pone al día el texto del botón EFECTOS (el nivel puede haber bajado solo durante la partida).
var _refresh_effects: Callable
var _missile_button: HudIcon
var _strike_button: HudIcon
var _follow_button: CommandButton
var _focus_button: CommandButton
var _mic_button: CommandButton
## Órdenes por voz (micrófono); el tutorial lo consulta.
var voice_orders: VoiceOrders
var _binocular_mask: ColorRect
var _history_gallery: VehicleGallery
## La ficha se abrió desde el menú de opciones: al cerrarla se vuelve a él.
var _history_from_menu: bool = false


## Prismáticos (arriba, lejos de la zona donde se arrastra para mover la torreta) y, solo con
## ellos puestos, misil guiado y bombardeo aliado (al borde derecho, sobre FIRE).
func _build_arsenal() -> void:
	_binocular_mask = ColorRect.new()
	_binocular_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_binocular_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/binoculars.gdshader")
	_binocular_mask.material = mat
	_binocular_mask.visible = false
	# La máscara va por debajo de los controles táctiles y del resto de la interfaz, para que
	# el botón FIRE y los demás se sigan viendo con los prismáticos puestos.
	_place_mask.call_deferred()
	_zoom_button = HudIcon.create(HudIcon.Kind.BINOCULARS)
	_zoom_button.custom_minimum_size = Vector2.ZERO
	_zoom_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_zoom_button.offset_left = -414.0
	_zoom_button.offset_right = -260.0
	_zoom_button.offset_top = 12.0
	_zoom_button.offset_bottom = 104.0
	_zoom_button.modulate = Color(1.0, 1.0, 1.0, ICON_ALPHA)
	add_child(_zoom_button)
	var specs: Array = [[HudIcon.Kind.MISSILE, -430.0], [HudIcon.Kind.PLANE, -345.0]]
	var buttons: Array[Button] = [_zoom_button]
	for spec in specs:
		var button := HudIcon.create(spec[0])
		button.custom_minimum_size = Vector2.ZERO
		button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		button.offset_left = -110.0
		button.offset_right = -30.0
		button.offset_top = spec[1]
		button.offset_bottom = spec[1] + 75.0
		button.visible = false
		add_child(button)
		buttons.append(button)
	_missile_button = buttons[1] as HudIcon
	_strike_button = buttons[2] as HudIcon
	controls["zoom"] = _zoom_button
	controls["missile"] = _missile_button
	controls["strike"] = _strike_button
	_zoom_button.pressed.connect(func() -> void: tank.set_binoculars(not tank.binoculars))
	_missile_button.pressed.connect(func() -> void: director.fire_missile())
	_strike_button.pressed.connect(func() -> void: director.call_air_strike())
	# Órdenes a los aliados: iconos a la izquierda, a media altura (sin texto).
	_follow_button = CommandButton.create(CommandButton.Kind.FOLLOW)
	_focus_button = CommandButton.create(CommandButton.Kind.FOCUS)
	var offsets: Array = [-104.0, 16.0]
	for pair in [[_follow_button, offsets[0]], [_focus_button, offsets[1]]]:
		var icon: CommandButton = pair[0]
		icon.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		icon.offset_left = 22.0
		icon.offset_right = 110.0
		icon.offset_top = pair[1]
		icon.offset_bottom = pair[1] + 88.0
		icon.visible = false
		add_child(icon)
		buttons.append(icon)
	controls["follow"] = _follow_button
	controls["focus"] = _focus_button
	_follow_button.pressed.connect(func() -> void: director.toggle_follow())
	_focus_button.pressed.connect(func() -> void: director.focus_fire())
	# Debajo, el micrófono: órdenes dichas en voz alta (solo si el móvil tiene reconocimiento de
	# voz). Se pulsa y se da la orden; en el menú de opciones se puede dejar siempre abierto.
	_mic_button = CommandButton.create(CommandButton.Kind.MIC)
	_mic_button.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_mic_button.offset_left = 22.0
	_mic_button.offset_right = 110.0
	_mic_button.offset_top = 136.0
	_mic_button.offset_bottom = 224.0
	_mic_button.visible = false
	add_child(_mic_button)
	buttons.append(_mic_button)
	controls["mic"] = _mic_button
	_mic_button.pressed.connect(voice_orders.toggle)
	voice_orders.order_heard.connect(_on_voice_order)
	voice_orders.notice.connect(_show_message)
	if touch != null:
		touch.exclusions.append_array(buttons)


## Órdenes de voz: las dos de los iconos, más «localizar objetivo», «lanzar misil» y
## «solicito bombardeo» (misil y bombardeo, sin necesidad de prismáticos).
func _on_voice_order(order: String) -> void:
	match order:
		"follow":
			director.follow_on()
		"attack":
			director.focus_fire()
		"locate":
			var target: Tank = input_source.lock_nearest() if input_source != null else null
			if target == null:
				_show_message(Loc.t("NINGÚN ENEMIGO A LA VISTA"), true)
			else:
				get_tree().call_group(&"voice", &"say", "locked", VoiceManager.Priority.HIGH)
				_show_message(Loc.t("OBJETIVO LOCALIZADO: %s") % target.stats.display_name, false)
		"missile":
			if director.missiles <= 0:
				_show_message(Loc.t("SIN MISILES"), true)
			else:
				director.fire_missile()
		"strike":
			if director.strikes <= 0:
				_show_message(Loc.t("SIN BOMBARDEOS DISPONIBLES"), true)
			else:
				director.call_air_strike()


func _place_mask() -> void:
	var layer: Node = get_parent()
	layer.add_child(_binocular_mask)
	layer.move_child(_binocular_mask, 0)


## Abrir el menú de opciones pone el juego en pausa; cerrarlo lo reanuda.
func _show_pause_section(index: int) -> void:
	_pause_categories.visible = index < 0
	for i in _pause_sections.size():
		_pause_sections[i].visible = i == index
	_queue_pause_fit()


func show_assist_settings() -> void:
	_show_pause_section(0)


func _set_paused(paused: bool) -> void:
	if Loading.current != null:
		return
	if director.is_over:
		if _roaming:
			_show_end_panel()
		return
	get_tree().paused = paused
	if paused and _refresh_effects.is_valid():
		_refresh_effects.call()
	move_child(_pause_panel, -1)
	_pause_panel.visible = paused
	if paused:
		_queue_pause_fit()
	else:
		_show_pause_section(-1)
	_history_panel.visible = false


func _show_history() -> void:
	var target: Tank = tank.aim_lock
	if target == null or not is_instance_valid(target):
		return
	_history_from_menu = false
	_history_gallery.show_stats(target.stats, target.paint)
	move_child(_history_panel, -1)
	_history_panel.visible = true
	get_tree().paused = true


func _close_history() -> void:
	_history_panel.visible = false
	if _history_from_menu:
		_history_from_menu = false
		move_child(_pause_panel, -1)
		_pause_panel.visible = true
		_queue_pause_fit()
	else:
		get_tree().paused = false


## Ejecuta `action` tras la pausa publicitaria (si toca; ver Ads.interstitial_then). Un solo toque.
func _with_ad(action: Callable, with_ad: bool) -> void:
	if _reward_busy or _ad_busy:
		return
	_ad_busy = true
	for box in _end_panel.get_children():
		for child in box.get_children():
			if child is Button:
				(child as Button).disabled = true
	if with_ad:
		Ads.interstitial_then(action)
	else:
		action.call()


func _restart() -> void:
	if ServiceRecord.challenge > 0:
		ServiceRecord.begin_challenge()
	Engine.time_scale = 1.0
	var heading: String = Loc.t(GameSession.current_mission()["title"]) if GameSession.mode == GameSession.Mode.STORY else ""
	var arena := get_tree().current_scene
	var restart := Callable()
	if director is StoryMode and arena.has_method("can_retry_in_place") and arena.can_retry_in_place():
		restart = arena.restart_in_place
	Loading.open(get_tree(), arena.scene_file_path, heading, restart)


func _to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Loading.open(get_tree(), Loading.MENU, "A TANK STORY")


func _offer_train_gun() -> void:
	var modal := ColorRect.new()
	modal.name = "TrainGunOffer"
	modal.color = Color(0.02,0.03,0.02,0.76)
	modal.process_mode = Node.PROCESS_MODE_ALWAYS
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var panel := _centered_panel()
	panel.reparent(modal, false)
	panel.show()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",18)
	panel.add_child(box)
	box.add_child(RankPanel._label(Loc.t("AÚN PUEDES CUMPLIR LA MISIÓN"),36,RankPanel.GOLD,true))
	box.add_child(RankPanel._label(Loc.t("Defiende el tren hasta la estación."),24,Color.WHITE,true))
	var button := _button(Loc.t("OCUPAR EL CAÑÓN"))
	box.add_child(button)
	button.pressed.connect(func() -> void:
		button.disabled = true
		modal.queue_free()
		touch.reset_contacts()
		director.occupy_train_gun())


func _on_ended(victory: bool, title_text: String, detail: String) -> void:
	if is_instance_valid(_mission_guidance):
		if victory:
			var story := director as StoryMode
			if story.kind != "night_route":
				_sample_campaign_goals(story)
			if _mission_guidance.confirming():
				await _mission_guidance.confirmations_finished
		elif not victory:
			_mission_guidance.clear_confirmations()
	if AaBattery.active != null and AaBattery.active.on_train:
		AaBattery.active.trigger = false
		AaBattery.active._stop_fire()
		touch.fire_enabled = false
	# En una derrota bonificable, congela el estado del combate para poder recuperarlo.
	if not victory and director is StoryMode:
		get_tree().paused = true
	_reward_buttons.clear()
	_failure_reward_claimed = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_end_panel.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", VectorMaterials.GREEN if victory else VectorMaterials.ORANGE)
	box.add_child(title)
	preload("res://ui/dossier.gd").style_heading(title, title.get_theme_font_size("font_size"))
	box.add_child(preload("res://ui/dossier.gd").heading_rule())
	if victory and director is StoryMode and director.kind == "recon" and director.recon_marked:
		_recon_clock.confirmed = true
		_recon_clock.queue_redraw()
		var tally := ReconBoard.new()
		tally.confirmed = true
		tally.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(tally)
	if not victory and director is StoryMode and not detail.is_empty():
		var lamp_reason: bool = director.kind == "night_route" and detail in [
			Loc.t("TUS FAROS TE HAN DELATADO"), Loc.t("EL FARO ENEMIGO TE HA DESCUBIERTO")]
		var wording := Loc.t("Tus faros te han delatado") if detail == Loc.t("TUS FAROS TE HAN DELATADO") else detail
		var note := DefeatNote.new(wording,lamp_reason)
		note.name = "DefeatNote"
		box.add_child(note)
	else:
		var info := Label.new()
		info.text = detail
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 24)
		box.add_child(info)
	if ServiceRecord.challenge > 0 and director is SurvivalMode:
		var weekly := RankPanel._label(Loc.t("Práctica local"), 21, RankPanel.GOLD, true)
		box.add_child(weekly)
		if ServiceRecord.challenge != ServiceRecord.week():
			weekly.text = Loc.t("El reto semanal ha terminado")
		elif PlayLink.competing and PlayLink.available():
			weekly.text = PlayLink.rank_text("")
			if director.score > 0:
				weekly.text = Loc.t("Consultando posición…")
				var games := Engine.get_singleton("TankGames")
				games.connect("games_result", _weekly_result.bind(weekly))
				get_tree().create_timer(15.0).timeout.connect(func():
					if is_instance_valid(weekly) and weekly.text.ends_with("…"):
						_weekly_result("finish_rank_error","",weekly))
	# Intersticial solo al salir de resultados elegibles; nunca durante el combate ni al perder historia.
	var story_win: bool = victory and director is StoryMode
	var ad_after: bool = director is StoryMode or director is SurvivalMode or director is CtfMode
	Ads.event("tutorial_end" if director is TutorialMode else ("mission_victory" if victory else "mission_defeat"))
	if story_win:
		# El desbloqueo por anuncio recompensado vale hasta superar la misión.
		GameSession.clear_reward_unlock()
	if director is StoryMode and (not victory or Ads.rewarded_offered()):
		_add_story_rewards(box, victory)
	if story_win and (director as StoryMode).has_next_mission():
		var next_locked: bool = GameSession.mission_locked(GameSession.next_story_index())
		var next := _button(Loc.t("SIGUIENTE MISIÓN (PREMIUM)") if next_locked else Loc.t("SIGUIENTE MISIÓN"))
		next.pressed.connect(func() -> void:
			if _ad_busy or _reward_busy:
				return
			GameSession.mission_index = GameSession.next_story_index()
			if next_locked:
				GameSession.menu_page = "premium"
				_with_ad(_to_menu, ad_after)
			else:
				# Pasa por el parte de la misión (clima, tanque, COMENZAR), no directo a jugar.
				GameSession.menu_page = "briefing"
				_with_ad(_to_menu, ad_after))
		box.add_child(next)
	var replay_locked: bool = story_win and GameSession.mission_locked(GameSession.mission_index)
	var retry_text: String = Loc.t("REINICIAR MISIÓN") if director is StoryMode else Loc.t("REINTENTAR")
	if victory:
		retry_text = Loc.t("JUGAR OTRA VEZ (PREMIUM)") if replay_locked else Loc.t("JUGAR OTRA VEZ")
	var retry := _button(retry_text)
	retry.pressed.connect(func() -> void:
		if _ad_busy or _reward_busy:
			return
		if replay_locked:
			GameSession.menu_page = "premium"
			_with_ad(_to_menu, ad_after)
		else:
			_with_ad(_restart, ad_after))
	box.add_child(retry)
	if story_win and not GameSession.current_mission().has("vehicle_faction"):
		# Repetir la misión recién superada con otro tanque del bando (premium): se elige en el
		# parte de la misión. Sin premium lleva a la pantalla que lo explica.
		var premium: bool = Premium.is_premium()
		var other := _button(Loc.t("REPETIR CON OTRO TANQUE") if premium else Loc.t("REPETIR CON OTRO TANQUE (PREMIUM)"))
		other.pressed.connect(func() -> void:
			if _ad_busy or _reward_busy:
				return
			GameSession.menu_page = "briefing" if premium else "premium"
			_with_ad(_to_menu, ad_after))
		box.add_child(other)
	if victory:
		# Quedarse en el campo ya ganado (premium): el menú se cierra y la partida sigue donde
		# estaba. Sin premium lleva a la pantalla que lo explica.
		var may_stay: bool = Premium.is_premium()
		var stay := _button(Loc.t("SEGUIR EN EL CAMPO") if may_stay else Loc.t("SEGUIR EN EL CAMPO (PREMIUM)"))
		stay.pressed.connect(func() -> void:
			if _ad_busy or _reward_busy:
				return
			if may_stay:
				_keep_playing()
			else:
				GameSession.menu_page = "premium"
				_with_ad(_to_menu, ad_after))
		box.add_child(stay)
	var menu := _button(Loc.t("MENÚ PRINCIPAL"))
	# El anuncio sale también al volver al menú (tras ganar en la historia o al acabar una de
	# supervivencia): si no, saliendo al menú y eligiendo allí la misión siguiente no habría nunca.
	menu.pressed.connect(func() -> void:
		_with_ad(_to_menu, ad_after))
	box.add_child(menu)
	# Deja ver la escena unos instantes antes de mostrar el panel.
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if not is_instance_valid(box) or box.get_parent() != _end_panel:
			return
		if not victory and director is StoryMode and (director as StoryMode).can_continue() and (Premium.is_premium() or Ads.rewarded_offered()):
			_show_continue_offer(director as StoryMode)
		else:
			_show_end_panel())


## Ofertas de la campaña. Se desbloquean solo tras el callback de premio real del SDK.
func _add_story_rewards(box: VBoxContainer, victory: bool) -> void:
	var story := director as StoryMode
	if victory and story.earned_merits > 0 and not story.rewarded_double_used:
		_add_reward_button(box, Loc.t("VER ANUNCIO: DUPLICAR MÉRITOS (+%d)") % story.earned_merits, "double_reward",
			func() -> void:
				if story.rewarded_double_used:
					return
				story.rewarded_double_used = true
				Ranks.add(story.earned_merits)
				CloudSave.queue_save()
				RankPanel.show_pending_promotion(self))
	elif not victory:
		var partial: int = GameSession.failure_reward(GameSession.mission_index, director.score)
		if partial > 0 and Ads.rewarded_offered():
			_add_reward_button(box, Loc.t("VER ANUNCIO: CONSERVAR %d MÉRITOS") % partial, "keep_partial",
				func() -> void:
					var amount: int = GameSession.claim_failure_reward(GameSession.mission_index, director.score)
					_failure_reward_claimed = amount > 0
					if _failure_reward_claimed:
						for button in _reward_buttons:
							if is_instance_valid(button):
								button.disabled = true
						RankPanel.show_pending_promotion(self))


func _show_continue_offer(story: StoryMode) -> void:
	var premium := Premium.is_premium()
	_continue_overlay = ColorRect.new()
	_continue_overlay.name = "ArcadeContinue"
	_continue_overlay.color = Color("#070906c4")
	_continue_overlay.z_index = 24
	add_child(_continue_overlay)
	_continue_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if touch != null:
		touch.exclusions.append(_continue_overlay)
	var panel := _centered_panel()
	panel.reparent(_continue_overlay, false)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 13)
	panel.add_child(box)
	var title := RankPanel._label(Loc.t("¿CONTINUAR?"), 52, Color("#f0e2b9"), true)
	box.add_child(title)
	preload("res://ui/dossier.gd").style_heading(title, 52)
	_continue_clock = ArcadeCounter.new()
	box.add_child(_continue_clock)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	box.add_child(actions)
	_continue_yes = _arcade_action(Loc.t("SÍ"), true)
	_continue_no = _arcade_action(Loc.t("NO"), false)
	actions.add_child(_continue_yes)
	actions.add_child(_continue_no)
	if not premium:
		box.add_child(RankPanel._label(Loc.t("VER ANUNCIO PARA CONTINUAR"), 20, Color("#e1cfa0"), true))
		Ads.reward_offer("revive")
		Ads.prepare_rewarded()
	_continue_timer = Timer.new()
	_continue_timer.ignore_time_scale = true
	_continue_timer.one_shot = true
	_continue_overlay.add_child(_continue_timer)
	_continue_timer.timeout.connect(_close_continue_offer.bind(true))
	_continue_yes.pressed.connect(_accept_continue_offer.bind(story))
	_continue_no.pressed.connect(_close_continue_offer.bind(true))
	if not premium:
		var yes := _continue_yes
		var timer := _continue_timer
		var refresh := func() -> void:
			if is_instance_valid(yes) and is_instance_valid(timer) and not timer.is_stopped() and not _reward_busy:
				if yes.disabled and Ads.rewarded_ready():
					timer.start(CONTINUE_SECONDS)
				yes.disabled = not Ads.rewarded_ready()
		Ads.changed.connect(refresh)
		yes.tree_exiting.connect(func() -> void: Ads.changed.disconnect(refresh), CONNECT_ONE_SHOT)
		_continue_yes.disabled = not Ads.rewarded_ready()
	panel.show()
	_continue_timer.start(CONTINUE_SECONDS if premium or Ads.rewarded_ready() else CONTINUE_LOAD_WAIT)


## Insignias de campaña y dos siluetas distintas: galones de avance y placa de alto.
func _arcade_action(label: String, advance: bool) -> Button:
	var button := _button(label, 36)
	button.custom_minimum_size = Vector2(236, 94)
	button.icon = preload("res://assets/icon/continue_advance.svg") if advance else preload("res://assets/icon/continue_abort.svg")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("h_separation", 13)
	var edge := Color("#b3a072") if advance else Color("#bc9478")
	var base := Color("#394531") if advance else Color("#4b3029")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var plate := StyleBoxFlat.new()
		plate.bg_color = base
		plate.border_color = edge
		plate.set_border_width_all(2)
		plate.border_width_bottom = 5
		plate.set_corner_radius_all(4)
		plate.set_content_margin_all(12)
		plate.content_margin_left = 42
		plate.content_margin_right = 20
		if state == "hover":
			plate.bg_color = base.lightened(.13)
		elif state == "pressed":
			plate.bg_color = base.darkened(.24)
		elif state == "disabled":
			plate.bg_color = base.darkened(.44)
			plate.border_color = edge.darkened(.46)
		button.add_theme_stylebox_override(state, plate)
	button.add_theme_color_override("font_color", Color("#f9e8bf"))
	button.add_theme_color_override("font_hover_color", Color("#fff1cc"))
	button.add_theme_color_override("font_pressed_color", Color("#f9e8bf"))
	button.add_theme_color_override("font_disabled_color", Color("#a49b85"))
	button.add_theme_color_override("icon_disabled_color", Color("#aaa397"))
	return button


func _close_continue_offer(show_results: bool) -> void:
	if not is_instance_valid(_continue_overlay):
		return
	_continue_timer.stop()
	_continue_overlay.hide()
	if touch != null:
		touch.exclusions.erase(_continue_overlay)
	_continue_overlay.queue_free()
	_continue_overlay = null
	if show_results:
		_show_end_panel()


func _accept_continue_offer(story: StoryMode) -> void:
	if not is_instance_valid(_continue_overlay) or _continue_timer.is_stopped() or _reward_busy or not story.can_continue():
		return
	if Premium.is_premium():
		_close_continue_offer(false)
		_continue_story(story)
		return
	if not Ads.rewarded_ready():
		return
	_continue_timer.stop()
	_continue_yes.disabled = true
	_continue_no.disabled = true
	_reward_busy = true
	Ads.show_rewarded("revive", func(granted: bool) -> void:
		if not is_inside_tree() or not is_instance_valid(_continue_overlay):
			return
		_reward_busy = false
		var resumed := granted and story.can_continue()
		_close_continue_offer(not resumed)
		if resumed:
			_continue_story(story)
		else:
			Ads.prepare_rewarded()
			_show_message(Loc.t("No se ha completado el anuncio."), false))


func _continue_story(story: StoryMode) -> void:
	if _failure_reward_claimed or not story.revive_after_reward():
		return
	_end_panel.hide()
	for child in _end_panel.get_children():
		_end_panel.remove_child(child)
		child.queue_free()
	_reward_buttons.clear()
	_ad_busy = false
	Engine.time_scale = 1.0
	touch.reset_contacts()
	touch.fire_enabled = true
	get_tree().paused = false
	_show_message(Loc.t("¡DE VUELTA AL COMBATE!"),false)
	if not Premium.is_premium():
		Ads.event("rewarded_revive_applied")


func _add_reward_button(box: VBoxContainer, label: String, placement: String, grant: Callable) -> void:
	var button: Button = _button(label, 22)
	button.custom_minimum_size.y = 56.0
	button.disabled = not Ads.rewarded_ready()
	_reward_buttons.append(button)
	box.add_child(button)
	Ads.reward_offer(placement)
	button.pressed.connect(func() -> void:
		if _reward_busy or _ad_busy or _failure_reward_claimed or button.disabled or not Ads.rewarded_ready():
			return
		_reward_busy = true
		var disabled_before: Dictionary = {}
		for child in box.get_children():
			if child is Button:
				disabled_before[child] = (child as Button).disabled
				(child as Button).disabled = true
		Ads.show_rewarded(placement, func(granted: bool) -> void:
			if not is_inside_tree() or not is_instance_valid(box):
				return
			_reward_busy = false
			for child in disabled_before:
				if is_instance_valid(child):
					(child as Button).disabled = bool(disabled_before[child])
			if granted:
				button.disabled = true
				grant.call()
			else:
				Ads.prepare_rewarded()
				for offer in _reward_buttons:
					if is_instance_valid(offer):
						offer.disabled = not Ads.rewarded_ready()
				_show_message(Loc.t("No se ha completado el anuncio."), false)))
	# El anuncio puede terminar de cargarse mientras el jugador lee los resultados.
	var refresh := func() -> void:
		if is_instance_valid(button) and not button.is_queued_for_deletion() and not _ad_busy and not _reward_busy and not _failure_reward_claimed:
			if placement == "double_reward" and (director as StoryMode).rewarded_double_used:
				return
			button.disabled = not Ads.rewarded_ready()
	Ads.changed.connect(refresh)
	button.tree_exiting.connect(func() -> void: Ads.changed.disconnect(refresh), CONNECT_ONE_SHOT)


func _show_end_panel() -> void:
	_roaming = false
	move_child(_end_panel, -1)
	_end_panel.visible = true
	# Si con esta partida se ha ascendido, se anuncia encima del panel.
	RankPanel.show_pending_promotion(self)


## Cierra el menú de misión cumplida y deja al jugador en el campo. Vuelve con el botón de pausa.
func _keep_playing() -> void:
	_end_panel.visible = false
	_roaming = true
	_show_message(Loc.t("SIGUES EN EL CAMPO. EL BOTÓN DE PAUSA VUELVE AL MENÚ DE LA MISIÓN"), false)
	_message_time = 6.0


## Interruptor del menú de opciones (su tamaño lo pone _apply_menu_scale).
func _make_toggle(text: String, value: bool, on_change: Callable) -> CheckButton:
	var toggle: CheckButton = UiKit.toggle(text, value, on_change, 30)
	_menu_toggles.append([toggle, 30])
	return toggle


func _queue_pause_fit() -> void:
	if _pause_panel.visible:
		_fit_pause_menu.call_deferred()


func _center_pause_panel() -> void:
	_pause_panel.position = ((size - _pause_panel.size) * 0.5).floor()


## Ajusta la sección visible después de que sus contenedores actualicen los tamaños mínimos.
## Prueba las escalas de mayor a menor, con los volúmenes en una fila o en dos.
func _fit_pause_menu() -> void:
	if not _pause_panel.visible:
		return
	var room: Vector2 = size - MENU_MARGIN * 2.0
	for scale: float in MENU_SCALES:
		for per_row: int in [4, 2]:
			_apply_menu_scale(scale, per_row)
			var needed: Vector2 = _pause_panel.get_combined_minimum_size()
			if needed.x <= room.x and needed.y <= room.y:
				_pause_panel.size = needed
				_center_pause_panel()
				return
	_pause_panel.reset_size()
	_center_pause_panel()


func _apply_menu_scale(scale: float, sliders_per_row: int) -> void:
	menu_scale = scale
	for entry: Array in _menu_fonts:
		(entry[0] as Control).add_theme_font_size_override("font_size", roundi(entry[1] * scale))
	for entry: Array in _menu_sizes:
		(entry[0] as Control).custom_minimum_size = (entry[1] as Vector2) * scale
	for entry: Array in _menu_toggles:
		UiKit.style_toggle(entry[0], roundi(entry[1] * scale))
		(entry[0] as Control).custom_minimum_size.y = maxf((entry[0] as Control).custom_minimum_size.y, MENU_ROW_HEIGHT * scale)
	_menu_sliders.layout(sliders_per_row, roundi(26.0 * scale), Vector2((200.0 if sliders_per_row == 4 else 240.0) * scale, 50.0 * scale))
	# La explicación de la dificultad reserva sitio para la más larga de las cuatro, para que el
	# menú no cambie de tamaño al cambiar de dificultad.
	var font: Font = _menu_hint.get_theme_font("font")
	var font_size: int = roundi(20.0 * scale)
	var width: float = MENU_ACTION_WIDTH * scale
	var height: float = 0.0
	for hint: String in GameSettings.DIFFICULTY_HINTS:
		height = maxf(height, font.get_multiline_string_size(Loc.t(hint), HORIZONTAL_ALIGNMENT_CENTER, width, font_size).y)
	_menu_hint.custom_minimum_size = Vector2(width, height)


func _make_label(font_size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_color_override("font_color", VectorMaterials.GREEN)
	label.add_theme_font_size_override("font_size", font_size)
	# Con borde oscuro: el verde se pierde sobre un cielo claro o un suelo soleado.
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	return label


func _show_message(text: String, urgent: bool) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", VectorMaterials.ORANGE if urgent else VectorMaterials.GREEN)
	_message_time = 3.5


## Donde el campo no tiene valla (el desierto), avisa al llegar al límite: allí hay una barrera
## que no se ve.
const BORDER_NOTICE_AT: float = Backdrop.FIELD - 9.0
var _border_notice: float = 0.0


func _warn_border(delta: float) -> void:
	_border_notice = maxf(_border_notice - delta, 0.0)
	if _border_notice > 0.0 or not Backdrop.open_border(GameSession.front) or AaBattery.active != null:
		return
	if not is_instance_valid(tank) or tank.is_destroyed or director.is_over:
		return
	var at: Vector3 = tank.global_position
	if maxf(absf(at.x), absf(at.z)) >= BORDER_NOTICE_AT:
		_show_message(Loc.t("LÍMITE DEL CAMPO DE BATALLA: DA LA VUELTA"), false)
		_border_notice = 6.0


## The guide reads the same verified milestones as Orden de misión.
func _sample_campaign_goals(story: StoryMode) -> void:
	var rows := Goals.rows(story.mission,story.recon_sign,story)
	var next := -1
	var completed := ""
	for i in rows.size():
		if rows[i].done:
			if not _confirmed_rows.has(i):
				_confirmed_rows[i] = true
				# Simultaneous hits produce one chime; all stay checked in Orders.
				if completed.is_empty():
					completed = rows[i].title
		elif next < 0:
			next = i
	if not completed.is_empty():
		_mission_guidance.complete_objective(completed)
	_mission_guidance.update_guidance(rows[next].title if next >= 0 else "",story.goal_bearing(next))


func _tick_campaign_guidance(story: StoryMode, delta: float, status: String) -> String:
	var night := story.night
	var foot := is_instance_valid(story.base_alert) and story.base_alert.on_foot
	var revealing := (is_instance_valid(night) and night.caught) or (foot and story.base_alert.reveal.detector != null)
	var can_show := story.goals_ready and not tank.is_destroyed and not revealing and not get_tree().paused and not _pause_panel.visible and Loading.current == null
	if story.kind == "base_alert":
		var y := 52.0 if foot else 108.0
		_mission_guidance.offset_top = y
		_mission_guidance.offset_bottom = y + MissionGuidance.PLATE_SIZE.y
	_guidance_sample -= delta
	if can_show and not story.is_over and (_guidance_sample <= 0.0 or not _mission_guidance.visible):
		_guidance_sample = 0.10
		if is_instance_valid(night):
			_mission_guidance.update_guidance(night.objective(),night.bearing())
		else:
			_sample_campaign_goals(story)
	if _mission_guidance.confirming() and (can_show or story.is_over):
		_mission_guidance.advance_confirmation(delta)
	_mission_guidance.visible = can_show and (_mission_guidance.confirming() or (not story.is_over and not _mission_guidance._active_goal.is_empty()))
	if is_instance_valid(night):
		return night.progress_text()
	if story.kind in ["base_alert","recon","infiltration","breakthrough"]:
		return ""
	return status



func _process(delta: float) -> void:
	if is_instance_valid(_continue_overlay) and not _continue_timer.is_stopped():
		_continue_clock.show_seconds(ceili(_continue_timer.time_left))
	if _headlight_button != null:
		if touch != null and is_instance_valid(tank) and touch.fire_enabled != tank.weapon.authorized:
			touch.fire_enabled = tank.weapon.authorized
		if touch != null and is_instance_valid(tank):
			touch.show_fire_control = tank.weapon.authorized
		_headlight_button.visible = not director.is_over and not get_tree().paused
	var observing: bool = _scope_zoom != null and director.observing()
	if _scope_zoom != null:
		_scope_zoom.visible = observing and not get_tree().paused
		_scope_power.visible = _scope_zoom.visible
		_scope_power.text = "%.1f×" % _scope_zoom.value
		if touch != null:
			touch.show_fire_control = not observing
		if _recon_clock == null:
			_mark_button.visible = _scope_zoom.visible
	if _recon_clock != null:
		var recon := director as StoryMode
		_recon_clock.visible = not get_tree().paused and ((not recon.recon_marked and not recon.is_over) or (_recon_clock.confirmed and not _end_panel.visible and not _roaming))
		var seconds := ceili(recon.recon_seconds)
		if seconds != _recon_clock.seconds:
			_recon_clock.seconds = seconds
			_recon_clock.queue_redraw()
		_mark_button.visible = not get_tree().paused and recon.can_mark_recon()
	_message_time = maxf(_message_time - delta, 0.0)
	# La mira va por encima de todo, así que se quita cuando hay un menú delante.
	if _suspicion_label != null:
		var infiltration := director as StoryMode
		_suspicion_label.visible = infiltration._phase == StoryMode.InfiltrationPhase.COLUMN and not director.is_over and not get_tree().paused
		_suspicion_label.text = Loc.t("SOSPECHA %d%%") % ceili(infiltration._suspicion)
		_suspicion_label.add_theme_color_override("font_color", Color("f1d596").lerp(Color("ff6846"),infiltration._suspicion / 100.0))
	if _orders_button != null:
		_orders_button.visible = not is_instance_valid(_orders_overlay) and (_end_panel.visible or (not director.is_over and not get_tree().paused))
		_tick_goal_banner(delta)
	_sight.visible = (not get_tree().paused or _tilt_paused) and not _end_panel.visible and not _pause_panel.visible
	if _tilt_paused and is_instance_valid(tank) and tank.camera != null and GameSettings.camera_view == 1:
		# Con el juego en pausa el tanque no se procesa: la cámara sigue al ajuste desde aquí.
		var chase: Transform3D = tank._chase_transform()
		var follow: float = 1.0 - exp(-8.0 * delta)
		tank.camera.global_transform = Transform3D(tank.camera.global_basis.slerp(chase.basis, follow).orthonormalized(), tank.camera.global_position.lerp(chase.origin, follow))
	_sight.queue_redraw()
	_warn_border(delta)
	if _roaming and (not is_instance_valid(tank) or tank.is_destroyed):
		# Le han destruido el tanque paseando por el campo ya ganado: vuelve el menú.
		_roaming = false
		get_tree().create_timer(1.5).timeout.connect(_show_end_panel)
	_message.modulate.a = clampf(_message_time, 0.0, 1.0)
	_flash = maxf(_flash - delta * 1.5, 0.0)
	# Las esquinas oscurecidas solo se pintan con los efectos altos; el rojo del impacto, siempre.
	var vignette: bool = Fx.on(self).level() >= 2
	_overlay.visible = vignette or _flash > 0.0
	if _overlay.visible:
		(_overlay.material as ShaderMaterial).set_shader_parameter("hurt", _flash)
		(_overlay.material as ShaderMaterial).set_shader_parameter("vignette", 0.3 if vignette else 0.0)
	if is_instance_valid(tank) and GameSettings.camera_view != 0 and AaBattery.active == null and tank.camera != null:
		var raw_range: float = _aim_distance()
		# ¿Lo que se apunta cambia de forma continua (el cañón sube o baja y el disparo recorre
		# el suelo) o da un salto (el borde de un edificio)? Solo se sigue deprisa lo primero.
		var sliding: bool = Hud.is_sliding(_aim_raw, raw_range)
		_aim_raw = raw_range
		var followed: Vector2 = follow_range(_aim_range, _aim_hold, raw_range, delta, sliding)
		_aim_range = followed.x
		_aim_hold = followed.y
	else:
		_aim_range = -1.0
		_aim_raw = -1.0
	var reticle_goal: Vector2 = _aim_screen_point(size * 0.5)
	if _reticle_set and tank.aim_lock != null and _reticle_at.distance_to(reticle_goal) < 220.0:
		_reticle_at = _reticle_at.lerp(reticle_goal, 1.0 - exp(-delta * 14.0))
	else:
		_reticle_at = reticle_goal
	_reticle_set = true
	_release.visible = tank.aim_lock != null and not director.is_over and AaBattery.active == null
	_zoom_button.visible = not observing and AaBattery.active == null
	_view_button.visible = not observing and AaBattery.active == null
	# La flecha del picado solo tiene sentido en la vista exterior.
	tilt_slider.visible = not observing and GameSettings.camera_view == 1 and AaBattery.active == null and not tank.binoculars and not tank.air_mode and (not director.is_over or _roaming)
	tilt_slider.locked = focus_active and not focus.has("cam")
	_history_button.visible = _release.visible and not get_tree().paused
	_missile_button.count = director.missiles
	_missile_button.disabled = director.missiles <= 0
	_strike_button.count = director.strikes
	_strike_button.disabled = director.strikes <= 0
	_tank_zoom.visible = tank.binoculars and not observing and not get_tree().paused and not director.is_over and AaBattery.active == null
	_tank_power.visible = _tank_zoom.visible
	_tank_power.text = "%.1f×" % _tank_zoom.value
	_zoom_button.active = tank.binoculars
	_view_button.active = GameSettings.camera_view == 0
	# Misil y aviación solo se ofrecen con los prismáticos puestos.
	_missile_button.visible = tank.binoculars and not director.is_over
	_strike_button.visible = tank.binoculars and not director.is_over
	# Órdenes a los aliados: solo si los hay (y no en el tutorial).
	var commands: bool = director.wants_commands() and director.allies_alive > 0 and not director.is_over
	_follow_button.visible = commands
	_focus_button.visible = commands
	_follow_button.active = director.follow_me
	_mic_button.visible = commands and voice_orders.available() and not get_tree().paused
	_place_history()
	# Rojo y latiendo mientras espera una orden; en verde si está siempre abierto.
	# Rojo solo cuando el reconocedor ya oye; mientras se prepara, ámbar (hablar antes de tiempo
	# era la causa de que se perdiera el principio de la orden).
	_mic_button.active = voice_orders.talking() and voice_orders.hearing
	_mic_button.waiting = voice_orders.talking() and not voice_orders.hearing
	_mic_button.standby = voice_orders.always_open
	_focus_button.active = director.focus_target != null
	if focus_active:
		_apply_focus()
	voice_orders.allowed = _mic_button.visible and not _mic_button.disabled
	_binocular_mask.visible = observing or tank.binoculars
	if _binocular_mask.visible:
		(_binocular_mask.material as ShaderMaterial).set_shader_parameter("screen_size", size)
	var sky: String = weather.display_name() if weather != null else ""
	var story := director as StoryMode
	var status := director.status_text()
	if is_instance_valid(_mission_guidance):
		status = _tick_campaign_guidance(story,delta,status)
	_info.text = "v%s  %d FPS   %s   %s\n%s" % [_version, Engine.get_frames_per_second(), Loc.t(Fronts.NAMES[director.front]), sky, status]
	queue_redraw()


## Tutorial: atenúa y bloquea los botones que aún no se han enseñado.
func _apply_focus() -> void:
	for key in controls:
		var button: Button = controls[key]
		var on: bool = key == "gear" or focus.has(key)
		button.modulate.a = 1.0 if on else 0.25
		if not on:
			button.disabled = true
		elif key != "missile" and key != "strike":
			button.disabled = false


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var green: Color = VectorMaterials.GREEN
	if AaBattery.active != null:
		# En la batería antiaérea: su mira de anillos; nada del tanque.
		if AaBattery.active.ready():
			_draw_aa_sight(_aim_screen_point(center))
			# En el tope del arco de giro se pinta una barra en ese borde de la pantalla.
			var stop: int = AaBattery.active.at_limit()
			if stop != 0:
				var edge: float = 0.0 if stop < 0 else size.x - 8.0
				draw_rect(Rect2(edge, 0.0, 8.0, size.y), Color(1.0, 0.45, 0.1, 0.55))
		return
	if tank == null or (_scope_zoom != null and director.observing()):
		return
	_draw_armor(center)
	_draw_objectives()
	_draw_flag_board()
	_draw_raid_warning(center)
	var icon_center := Vector2(center.x, 74.0)
	_draw_tank_icon(icon_center, green)
	if is_instance_valid(tank.aim_lock):
		_draw_locked_target(tank.aim_lock, icon_center + Vector2(44.0, -24.0))


func _draw_locked_target(target: Tank, origin: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var distance := roundi(tank.global_position.distance_to(target.global_position))
	var title := "%s  ·  %d m" % [target.stats.display_name, distance]
	var armor := "%s  %d%%" % [Loc.t("BLINDAJE"), roundi(target.health.fraction() * 100.0)]
	var width := maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x,
			font.get_string_size(armor, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 20.0
	# Deja espacio a los prismáticos en las pantallas de menor anchura.
	var available := _zoom_button.position.x - 8.0 - origin.x
	var fit := minf(1.0, maxf(0.0, available) / width)
	if fit <= 0.0:
		return
	draw_set_transform(origin + Vector2(0, 24.0 * (1.0 - fit)), 0.0, Vector2.ONE * fit)
	draw_rect(Rect2(Vector2.ZERO, Vector2(width, 48.0)), Color(0.04, 0.05, 0.04, 0.72))
	draw_string(font, Vector2(10, 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, VectorMaterials.ORANGE)
	draw_string(font, Vector2(10, 39), armor, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Mira de la batería antiaérea: punto central y dos anillos para calcular el adelanto (al
## avión se le apunta por delante, tanto más cuanto más rápido cruza), con el nombre del cañón.
func _draw_aa_sight(aim: Vector2) -> void:
	for dark: bool in [true, false]:
		var color: Color = RETICLE_EDGE if dark else RETICLE_COLOR
		var width: float = 3.0 + (RETICLE_EDGE_EXTRA if dark else 0.0)
		draw_circle(aim, 4.0 + (1.5 if dark else 0.0), color)
		for radius: float in [44.0, 96.0]:
			draw_arc(aim, radius, 0.0, TAU, 48, color, width, true)
		for arm: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(aim + arm * 96.0, aim + arm * 118.0, color, width, true)
	var font: Font = ThemeDB.fallback_font
	draw_string_outline(font, aim + Vector2(-160.0, 150.0), AaBattery.active.gun_name, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 18, 5, Color(0.0, 0.0, 0.0, 0.75))
	draw_string(font, aim + Vector2(-160.0, 150.0), AaBattery.active.gun_name, HORIZONTAL_ALIGNMENT_CENTER, 320.0, 18, Color(0.95, 0.92, 0.82))


## Retícula del cañón: roja y gruesa, con un borde oscuro para que se vea igual sobre el cielo
## claro, el atardecer o el campo. Al fijar un objetivo se dibujan cuatro esquinas finas
## y un punto naranja para dejar a la vista su silueta. Si apunta fuera de la
## pantalla (cañón muy alzado en una vista exterior) se queda en el borde con una flecha.
## La mira se pinta en `_sight`, un control aparte que va por encima de los mensajes y del panel
## del tutorial: con la cámara alta lo que se apunta cae en la parte de arriba de la pantalla,
## donde están esos textos, y la mira quedaba debajo de ellos.
func _draw_sight() -> void:
	if AaBattery.active != null:
		return
	if _scope_zoom != null and director.observing():
		for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_sight.draw_line(size * 0.5 + direction * 24, size * 0.5 + direction * 47, Color("3b362c"), 2, true)
		return
	_draw_reticle(_reticle_at if _reticle_set else _aim_screen_point(size * 0.5), tank != null and tank.aim_lock != null)


func _draw_reticle(aim: Vector2, locked: bool) -> void:
	var color: Color = VectorMaterials.ORANGE if locked else RETICLE_COLOR
	# Arriba deja libre el icono del tanque (y su N), que ocupa hasta unos 100 px (y la flecha sale por encima de la mira).
	# Y, mientras hay un mensaje en pantalla (va en esa franja), también su renglón.
	var margin: float = 46.0
	var top: float = 192.0 if _message_time > 0.0 and _message.text != "" else 150.0
	if is_instance_valid(_mission_guidance) and _mission_guidance.visible:
		var bounds := _mission_guidance.get_global_rect()
		if aim.x >= bounds.position.x - 26.0 and aim.x <= bounds.end.x + 26.0:
			top = maxf(top,bounds.end.y + 26.0)
	var inside := Rect2(Vector2(margin, top), Vector2(size.x - margin * 2.0, size.y - top - margin))
	var pointer := Vector2.ZERO
	if not inside.has_point(aim):
		var edge := Vector2(clampf(aim.x, inside.position.x, inside.end.x), clampf(aim.y, inside.position.y, inside.end.y))
		pointer = (aim - edge).normalized()
		aim = edge
	var arms: Array = [
		[Vector2(-RETICLE_OUTER, 0.0), Vector2(-RETICLE_INNER, 0.0)],
		[Vector2(RETICLE_INNER, 0.0), Vector2(RETICLE_OUTER, 0.0)],
		[Vector2(0.0, -RETICLE_OUTER), Vector2(0.0, -RETICLE_INNER)],
		[Vector2(0.0, RETICLE_INNER), Vector2(0.0, RETICLE_OUTER)],
	]
	# Primero el borde oscuro (algo más ancho y largo) y encima el color.
	# Con el objetivo fijado no lleva borde oscuro: se ve menos y no tapa al enemigo.
	for pass_index in 2:
		var dark: bool = pass_index == 0
		if dark and locked:
			continue
		var line_color: Color = RETICLE_EDGE if dark else color
		var width: float = RETICLE_WIDTH + (RETICLE_EDGE_EXTRA if dark else 0.0)
		var grow: float = RETICLE_EDGE_EXTRA * 0.5 if dark else 0.0
		if locked:
			var corner := 6.0
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					var c := aim + Vector2(sx, sy) * RETICLE_FRAME
					_sight.draw_polyline(PackedVector2Array([c - Vector2(sx * corner, 0), c, c - Vector2(0, sy * corner)]), line_color, 1.5, true)
			_sight.draw_circle(aim, 1.5, line_color, true, -1, true)
		else:
			for arm: Array in arms:
				var from: Vector2 = arm[0]
				var to: Vector2 = arm[1]
				var along: Vector2 = (to - from).normalized()
				_sight.draw_line(aim + from - along * grow, aim + to + along * grow, line_color, width, true)
		if pointer != Vector2.ZERO:
			var tip: Vector2 = aim + pointer * (RETICLE_OUTER + 14.0 + grow)
			var side := Vector2(-pointer.y, pointer.x)
			var base: Vector2 = tip - pointer * (18.0 + grow)
			_sight.draw_colored_polygon(PackedVector2Array([tip, base + side * (11.0 + grow), base - side * (11.0 + grow)]), line_color)


func _draw_tank_icon(origin: Vector2, green: Color) -> void:
	draw_string(ThemeDB.fallback_font, origin + Vector2(-6.0, -46.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(green, 0.6))
	draw_line(origin + Vector2(0.0, -40.0), origin + Vector2(0.0, -34.0), Color(green, 0.6), 2.0)
	# Casco: rumbo del tanque (yaw 0 = mira al norte, hacia -Z).
	var hull_yaw: float = -tank.global_rotation.y
	draw_set_transform(origin, hull_yaw, Vector2.ONE)
	draw_rect(Rect2(-14.0, -20.0, 28.0, 40.0), Color(green, 0.15), true)
	draw_rect(Rect2(-14.0, -20.0, 28.0, 40.0), green, false, 2.0)
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(side * 17.0 - 3.0, -22.0, 6.0, 44.0), Color(green, 0.7), false, 1.5)
	draw_line(Vector2(-6.0, -20.0), Vector2(0.0, -26.0), green, 2.0)
	draw_line(Vector2(6.0, -20.0), Vector2(0.0, -26.0), green, 2.0)
	# Torreta y cañón: rumbo real de la torreta en el mundo.
	var turret_yaw: float = -tank.turret_controller.world_yaw
	draw_set_transform(origin, turret_yaw, Vector2.ONE)
	draw_circle(Vector2.ZERO, 9.0, Color(0.0, 0.0, 0.0, 0.8))
	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, VectorMaterials.ORANGE, 2.0)
	draw_line(Vector2.ZERO, Vector2(0.0, -34.0), VectorMaterials.ORANGE, 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## En las vistas exteriores la retícula marca dónde caerá el disparo (proyectado en pantalla).
func _aim_screen_point(center: Vector2) -> Vector2:
	if _scope_zoom != null and director.observing():
		return center
	if AaBattery.active != null:
		# En la batería antiaérea la mira va con su cañón.
		var battery: AaBattery = AaBattery.active
		var mark: Vector3 = battery.aim_point()
		return center if battery.camera.is_position_behind(mark) else battery.camera.unproject_position(mark)
	if tank == null or GameSettings.camera_view == 0 or tank.camera == null:
		return center
	var from: Vector3 = tank.muzzle.global_position
	var aim: Vector3 = -tank.muzzle.global_transform.basis.z
	# A la distancia ya suavizada (`_aim_range`): ver `_follow_aim_range`.
	var point: Vector3 = from + aim * (_aim_range if _aim_range > 0.0 else _aim_distance())
	if tank.camera.is_position_behind(point):
		return center
	return tank.camera.unproject_position(point)


## Distancia (m), sobre la línea del cañón, a la que está lo que se apunta ahora mismo.
func _aim_distance() -> float:
	var from: Vector3 = tank.muzzle.global_position
	if tank.aim_lock != null and is_instance_valid(tank.aim_lock):
		# Con un objetivo fijado la mira se pinta donde la línea del cañón pasa a la distancia
		# de ese objetivo: sobre él cuando el cañón ya lo tiene, y sin saltar a lo que haya
		# detrás (el suelo lejano, un seto, el cielo).
		return clampf(from.distance_to(tank.aim_lock.global_position), 6.0, 400.0)
	var to: Vector3 = from - tank.muzzle.global_transform.basis.z * AIM_FAR
	# Lo primero que encuentra el disparo: el terreno, un obstáculo u otro tanque.
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | Tank.LAYER_TANK | Terrain.LAYER)
	query.exclude = [tank.get_rid()]
	var hit: Dictionary = tank.get_world_3d().direct_space_state.intersect_ray(query)
	return from.distance_to(hit["position"]) if not hit.is_empty() else AIM_FAR


## Lo más lejos que se pinta la mira cuando el disparo no encuentra nada (m).
const AIM_FAR: float = 250.0
## La distancia de la mira no sigue al instante a lo que encuentra el disparo, porque esa
## distancia da saltos (el borde de un edificio: ahora la pared a 60 m, ahora el campo de detrás
## a 250; o el suelo, con el cañón casi a ras, según cabecea el tanque). Visto desde detrás del
## cañón apenas se nota, pero con la cámara alta cada salto mueve la mira media pantalla. Así que:
## a algo más cercano se va deprisa, y a algo más lejano solo cuando lleva un momento siéndolo
## (AIM_HOLD) y despacio.
const AIM_NEAR_RATE: float = 14.0
const AIM_FAR_RATE: float = 4.0
const AIM_HOLD: float = 0.3
## Cuánto puede cambiar la distancia de un cuadro al siguiente (x1,5) para contar como continua.
const AIM_JUMP: float = 1.5
var _aim_range: float = -1.0
var _aim_hold: float = 0.0
var _aim_raw: float = -1.0


## ¿La distancia pasó de `before` a `now` recorriendo el suelo (cambia, pero sin saltar)? Un
## borde de edificio da un salto, y después se queda quieta: ninguna de las dos cosas cuenta.
static func is_sliding(before: float, now: float) -> bool:
	if before <= 0.0 or now <= 0.0:
		return false
	var ratio: float = now / before
	return absf(ratio - 1.0) > 0.001 and ratio < AIM_JUMP and ratio > 1.0 / AIM_JUMP


## Un paso del suavizado: de la distancia `current` (con `hold` s de espera pendientes) hacia la
## que se mide ahora, `raw`. Devuelve (distancia, espera). Se interpola en 1/distancia, que es
## como se mueve en la pantalla. Con `steady` (la distancia lleva un rato cambiando sin saltos,
## porque el jugador sube o baja el cañón; ver `is_sliding`) también se sigue deprisa lo que se aleja: si no, la
## mira seguiría subiendo sola un buen rato después de dejar de mover el cañón.
static func follow_range(current: float, hold: float, raw: float, delta: float, steady: bool = false) -> Vector2:
	if current <= 0.0:
		return Vector2(raw, 0.0)
	if raw <= current or steady:
		return Vector2(1.0 / lerpf(1.0 / current, 1.0 / raw, 1.0 - exp(-delta * AIM_NEAR_RATE)), AIM_HOLD)
	hold -= delta
	if hold > 0.0:
		return Vector2(current, hold)
	return Vector2(1.0 / lerpf(1.0 / current, 1.0 / raw, 1.0 - exp(-delta * AIM_FAR_RATE)), 0.0)


## Barra de vida grande, con número y aviso cuando queda poco.
func _draw_armor(center: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font
	var armor: float = tank.health.fraction()
	var color: Color = Color(0.25, 0.95, 0.35)
	if armor < 0.6:
		color = Color(1.0, 0.8, 0.2)
	if armor < 0.3:
		color = Color(1.0, 0.2, 0.15)
		if fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.3:
			color = color.lightened(0.4)
	var bar := Rect2(Vector2(center.x - 230.0, size.y - 64.0), Vector2(460.0, 26.0))
	draw_rect(Rect2(bar.position - Vector2(4.0, 4.0), bar.size + Vector2(8.0, 8.0)), Color(0.0, 0.0, 0.0, 0.55), true)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * armor, bar.size.y)), color, true)
	draw_rect(bar, Color.WHITE, false, 2.0)
	for i in range(1, 10):
		var x: float = bar.position.x + bar.size.x * i / 10.0
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.position.y + 6.0), Color(1.0, 1.0, 1.0, 0.4), 1.0)
	var text: String = Loc.t("BLINDAJE %d / %d") % [roundi(tank.health.current), roundi(tank.health.max_health)]
	draw_string(font, Vector2(bar.position.x, bar.position.y + 20.0), text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 20, Color.BLACK)
	# Mejoras activas encima de la barra.
	var buff_names: Dictionary = {"reload": Loc.t("RECARGA RÁPIDA"), "damage": Loc.t("CAÑÓN PESADO"), "shield": Loc.t("BLINDAJE EXTRA")}
	var x0: float = bar.position.x
	for kind in tank.buffs:
		var label: String = "%s %d s" % [buff_names.get(kind, kind), ceili(tank.buffs[kind])]
		draw_string(font, Vector2(x0, bar.position.y - 12.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(0.5, 0.9, 1.0))
		x0 += font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x + 24.0


## Captura la bandera: capturas de cada bando y quién tiene cada bandera, bajo el texto de estado.
func _draw_flag_board() -> void:
	var board: Dictionary = director.flag_board()
	if board.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var origin := Vector2(18.0, 82.0)
	var rows: Array = board["flags"]
	draw_rect(Rect2(origin, Vector2(430.0, 34.0 + rows.size() * 34.0)), Color(0.0, 0.0, 0.0, 0.5), true)
	draw_string(font, origin + Vector2(10.0, 24.0), Loc.t("CAPTURAS"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color(1.0, 0.85, 0.1))
	draw_string(font, origin + Vector2(110.0, 26.0), board["score"], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, Color.WHITE)
	var blink: bool = fmod(Time.get_ticks_msec() / 1000.0, 0.7) < 0.45
	for i in rows.size():
		var row: Dictionary = rows[i]
		var at: Vector2 = origin + Vector2(12.0, 40.0 + i * 34.0)
		var color: Color = row["color"]
		# Iconito de bandera: mástil y paño del color del bando; parpadea si no está en su base.
		if not row["alert"] or blink:
			draw_line(at, at + Vector2(0.0, 26.0), Color(0.85, 0.85, 0.85), 2.0)
			draw_colored_polygon(PackedVector2Array([at + Vector2(1.0, 1.0), at + Vector2(22.0, 7.0), at + Vector2(1.0, 14.0)]), color)
		draw_string(font, at + Vector2(32.0, 13.0), row["title"], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, color.lightened(0.3))
		draw_string(font, at + Vector2(32.0, 29.0), row["state"], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(1.0, 0.9, 0.5) if row["alert"] else Color(0.9, 0.92, 0.9))


## Lista de objetivos de la misión, bajo el texto de estado.
func _draw_objectives() -> void:
	if not show_objectives:
		return
	var lines: Array[String] = director.objective_lines()
	if lines.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var y: float = 100.0
	draw_rect(Rect2(Vector2(18.0, y - 22.0), Vector2(330.0, 26.0 + lines.size() * 24.0)), Color(0.0, 0.0, 0.0, 0.45), true)
	draw_string(font, Vector2(26.0, y), Loc.t("OBJETIVOS"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.85, 0.1))
	for line in lines:
		y += 24.0
		var done: bool = line.begins_with("✔")
		draw_string(font, Vector2(26.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color(0.5, 0.9, 0.5) if done else Color(1.0, 1.0, 1.0))


## Aviso grande si el jugador está dentro de una zona de bombardeo enemigo o del pasillo de un
## caza que viene a ametrallar.
func _draw_raid_warning(center: Vector2) -> void:
	for node in get_tree().get_nodes_in_group(&"strafes"):
		var strafe := node as Strafe
		if strafe == null or not strafe.hostile_to_player or not strafe.is_live() or not strafe.contains(tank.global_position):
			continue
		# La cuenta es hasta que las balas llegan a la altura del tanque, no al principio del pasillo.
		var due: float = strafe.time_to(tank.global_position)
		if due <= 0.0:
			continue
		var lane_text: String = Loc.t("¡CAZA! SAL DEL PASILLO  %d") % ceili(due)
		var beat: float = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 80.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.0, 0.0, 0.12 * beat), true)
		draw_string(ThemeDB.fallback_font, Vector2(0.0, center.y - 120.0), lane_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Color(1.0, 0.25, 0.2, beat))
		return
	for node in get_tree().get_nodes_in_group(&"air_strikes"):
		var strike := node as AirStrike
		if strike == null or not strike.hostile_to_player or strike.time_left() <= 0.0:
			continue
		if not strike.contains(tank.global_position):
			continue
		var font: Font = ThemeDB.fallback_font
		var text: String = Loc.t("¡BOMBARDEO! SAL DE LA ZONA  %d") % ceili(strike.time_left())
		var pulse: float = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 80.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.0, 0.0, 0.12 * pulse), true)
		draw_string(font, Vector2(0.0, center.y - 120.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Color(1.0, 0.25, 0.2, pulse))
		return


## El libro de la historia va bajo el último botón visible de la columna izquierda (órdenes a los
## aliados y micrófono), y arriba del todo si no se ve ninguno: sin huecos entre botones.
func _place_history() -> void:
	var top: float = -104.0
	for button: Control in [_follow_button, _focus_button, _mic_button]:
		if button.visible:
			top = button.offset_bottom + 32.0
	_history_button.offset_top = top + 4.0
	_history_button.offset_bottom = top + 84.0

func _weekly_result(event: String, value: String, label: Label) -> void:
	if not is_instance_valid(label):
		return
	if event == "finish_rank":
		label.text = PlayLink.rank_text(value)
	elif event == "finish_rank_error":
		label.text = Loc.t("Posición no disponible · Resultado local guardado")
