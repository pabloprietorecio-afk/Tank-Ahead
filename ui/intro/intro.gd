class_name Intro
extends Control
## Arranque del juego. Pone el vídeo de introducción (la pantalla de carga que se vuelve un carro
## de verdad, dispara y deja el título «A TANK STORY» a cañonazos) y, al acabar:
## - la primera vez, se queda en esa misma imagen del título y ofrece las banderas para elegir
##   idioma; el título se viste con la bandera elegida y «EMPEZAR LA BATALLA» lleva al menú;
## - las demás veces, pasa al menú.
## El vídeo se salta tocando la pantalla.
## Desde el menú, la bandera de idioma trae aquí con `pick_only`: sin vídeo, directamente a la
## pantalla del título con las banderas, y de vuelta al menú.

const VIDEO: String = "res://assets/video/intro.ogv"
const VIDEO_SIZE: Vector2 = Vector2(1280.0, 720.0)
## Dónde queda el título al dejar sitio a las banderas (fracción del ancho) y cuánto se encoge.
const TITLE_AT: float = 0.24
const TITLE_SHRINK: float = 0.7
const PANEL_FROM: float = 0.455

enum Stage { VIDEO, LANGUAGE, LEAVING }

## Lo pone el menú antes de venir: solo a elegir idioma, sin vídeo. Se gasta al entrar.
static var pick_only: bool = false

## Volumen del cañonazo que suena al tocar una bandera (dB).
const SHOT_DB: float = -3.0
## Cañonazos disparados al elegir idioma (lo miran las pruebas).
var shots: int = 0

var stage: Stage = Stage.VIDEO
var title: TitleCard
var start_button: Button
var flags: Dictionary = {}

var _video: VideoStreamPlayer
var _returning_to_menu := false
var _language_heading: Label
var _hint: Label
var _panel: VBoxContainer
var _names: Dictionary = {}
var _clock: float = 0.0
## Hasta cuándo (ms) se descartan los toques tras saltar el vídeo.
var _swallow_until: int = 0
const SWALLOW_MS: int = 350


func _ready() -> void:
	_prepare_menu_after_frame.call_deferred()
	GameSettings.ensure_loaded()
	GameSettings.apply_frame_budget(get_viewport(), true)
	AudioSetup.ensure()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/intro_backdrop.gdshader")
	backdrop.material = look
	add_child(backdrop)
	title = TitleCard.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title)
	resized.connect(_layout)
	if pick_only:
		pick_only = false
		_from_menu()
		return
	if ResourceLoader.exists(VIDEO):
		_video = VideoStreamPlayer.new()
		_video.stream = load(VIDEO)
		_video.expand = true
		_video.bus = AudioSetup.SFX
		_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_video.finished.connect(_after_video)
		add_child(_video)
		_hint = Label.new()
		_hint.text = Loc.t("TOCA PARA SALTAR")
		_hint.add_theme_font_size_override("font_size", 18)
		_hint.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.55))
		_hint.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.7))
		_hint.add_theme_constant_override("outline_size", 4)
		_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_hint.offset_left = -330.0
		_hint.offset_top = -44.0
		_hint.offset_right = -22.0
		_hint.offset_bottom = -14.0
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_hint.modulate.a = 0.0
		add_child(_hint)
		_layout()
		_video.play()
	else:
		_layout()
		_after_video.call_deferred()


func _prepare_menu_after_frame() -> void:
	await get_tree().process_frame
	if is_inside_tree() and Loading.current == null:
		Loading.prepare_menu()


## Desde el menú: la pantalla del título con las banderas, ya colocada, saliendo del negro.
func _from_menu() -> void:
	_returning_to_menu = true
	stage = Stage.LANGUAGE
	_build_language_screen()
	_layout()
	title.wear(GameSettings.language, 0.01)
	var veil := ColorRect.new()
	veil.color = Color.BLACK
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var fade: Tween = create_tween()
	fade.tween_property(veil, "color:a", 0.0, 0.35)
	fade.tween_callback(veil.queue_free)


## El vídeo cubre la pantalla entera (se recorta lo que sobre) y el título se pone donde lo deja.
func _layout() -> void:
	var fit: float = maxf(size.x / VIDEO_SIZE.x, size.y / VIDEO_SIZE.y)
	if _video != null and is_instance_valid(_video):
		_video.size = VIDEO_SIZE * fit
		_video.position = (size - _video.size) * 0.5
	if stage == Stage.VIDEO:
		title.center = size * 0.5
		title.zoom = fit
	else:
		title.center = Vector2(size.x * TITLE_AT, size.y * 0.5)
		title.zoom = fit * TITLE_SHRINK
		_place_panel()


func _process(delta: float) -> void:
	_clock += delta
	if stage == Stage.VIDEO and _hint != null and _clock > 1.2:
		_hint.modulate.a = move_toward(_hint.modulate.a, 1.0, delta * 2.0)


## El toque que salta el vídeo se atiende aquí, en `_input`, antes de que lo vea la interfaz: esta
## pantalla es un control que ocupa todo y, por serlo, se queda los toques, así que a
## `_unhandled_input` no llegaba ninguno (el «toca para saltar» no hacía nada).
func _input(event: InputEvent) -> void:
	var pointer: bool = event is InputEventScreenTouch or event is InputEventMouseButton
	if stage != Stage.VIDEO:
		# El mismo toque que ha saltado el vídeo (y su clic de ratón emulado) no debe pulsar la
		# bandera o el botón que acaban de aparecer debajo del dedo.
		if pointer and Time.get_ticks_msec() < _swallow_until:
			get_viewport().set_input_as_handled()
		return
	var tap: bool = (pointer and event.pressed) or event.is_action_pressed(&"ui_accept")
	if tap and _clock > 0.4:
		get_viewport().set_input_as_handled()
		_swallow_until = Time.get_ticks_msec() + SWALLOW_MS
		skip()


## Corta el vídeo y sigue como si hubiera acabado.
func skip() -> void:
	if stage == Stage.VIDEO:
		_after_video()


func _after_video() -> void:
	if stage != Stage.VIDEO:
		return
	if _hint != null:
		_hint.queue_free()
		_hint = null
	if _video != null:
		# El vídeo se funde sobre el título, que ya está debajo en el mismo sitio.
		var gone: VideoStreamPlayer = _video
		_video = null
		var fade: Tween = create_tween()
		fade.tween_property(gone, "modulate:a", 0.0, 0.3)
		fade.parallel().tween_property(gone, "volume_db", -40.0, 0.3)
		fade.tween_callback(gone.queue_free)
	if GameSession.language_chosen():
		_leave()
	else:
		_show_languages()


## Primera vez: el título se aparta a la izquierda y salen las banderas.
func _show_languages() -> void:
	stage = Stage.LANGUAGE
	# De entrada, el idioma del móvil si el juego lo habla.
	var device: String = OS.get_locale_language()
	if not FileAccess.file_exists(GameSettings.PATH) and device in Loc.LANGUAGES:
		GameSettings.set_language(device)
	var fit: float = maxf(size.x / VIDEO_SIZE.x, size.y / VIDEO_SIZE.y)
	var move: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	move.tween_property(title, "center", Vector2(size.x * TITLE_AT, size.y * 0.5), 0.6)
	move.tween_property(title, "zoom", fit * TITLE_SHRINK, 0.6)
	_build_language_screen()
	_panel.modulate.a = 0.0
	move.tween_property(_panel, "modulate:a", 1.0, 0.5).set_delay(0.35)
	title.wear(GameSettings.language, 0.9)


## Las banderas con el botón y, por encima de todo, las rayas, las motas y el parpadeo de la
## película, como en el vídeo.
func _build_language_screen() -> void:
	_build_panel()
	var film := ColorRect.new()
	film.name = "Pelicula"
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var damage := ShaderMaterial.new()
	damage.shader = load("res://shaders/old_film.gdshader")
	film.material = damage
	add_child(film)


func _build_panel() -> void:
	_panel = VBoxContainer.new()
	_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_theme_constant_override("separation", 26)
	add_child(_panel)
	var heading := VBoxContainer.new()
	_panel.add_child(heading)
	_language_heading = Label.new()
	_language_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_language_heading.add_theme_color_override("font_color", UiKit.FEATURED)
	preload("res://ui/dossier.gd").style_heading(_language_heading)
	heading.add_child(_language_heading)
	heading.add_child(preload("res://ui/dossier.gd").heading_rule())
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.add_child(grid)
	for code: String in Loc.LANGUAGES:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		var icon := FlagButton.create(code, false)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.pressed.connect(pick.bind(code))
		cell.add_child(icon)
		var caption := Button.new()
		caption.flat = true
		caption.focus_mode = Control.FOCUS_NONE
		caption.text = Loc.LANGUAGE_NAMES[code]
		caption.add_theme_font_size_override("font_size", 17)
		caption.custom_minimum_size = Vector2(118.0, 30.0)
		caption.pressed.connect(pick.bind(code))
		cell.add_child(caption)
		grid.add_child(cell)
		flags[code] = icon
		_names[code] = caption
	start_button = Button.new()
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.custom_minimum_size = Vector2(470.0, 76.0)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.add_theme_font_size_override("font_size", 30)
	start_button.add_theme_color_override("font_color", UiKit.FEATURED)
	start_button.add_theme_color_override("font_hover_color", UiKit.FEATURED)
	start_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state: String in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.2, 0.16, 0.05, 0.92) if state != "pressed" else Color(0.42, 0.33, 0.1, 0.95)
		box.border_color = UiKit.FEATURED
		box.set_border_width_all(2)
		box.set_corner_radius_all(6)
		box.set_content_margin_all(12.0)
		start_button.add_theme_stylebox_override(state, box)
	start_button.pressed.connect(begin)
	_panel.add_child(start_button)
	_refresh_language()
	_place_panel()


func _place_panel() -> void:
	if _panel == null:
		return
	_panel.position = Vector2(size.x * PANEL_FROM, 0.0)
	_panel.size = Vector2(size.x * (1.0 - PANEL_FROM) - 18.0, size.y)


func _refresh_language() -> void:
	_language_heading.text = Loc.t("IDIOMA")
	for code: String in flags:
		var current: bool = code == GameSettings.language
		(flags[code] as FlagButton).current = current
		(_names[code] as Button).add_theme_color_override("font_color", UiKit.FEATURED if current else Color(0.8, 0.8, 0.74))
	start_button.text = Loc.t("◀ VOLVER") if _returning_to_menu else Loc.t("CONTINUAR")


## Elige idioma: cambia los textos y viste el título con su bandera.
func pick(code: String) -> void:
	if stage != Stage.LANGUAGE:
		return
	GameSettings.set_language(code)
	_refresh_language()
	title.wear(code)
	_fire()


## El cañonazo de cada bandera que se toca, como los del título en el vídeo. Suena desde la raíz
## del árbol para que no se corte si enseguida se pasa al menú.
func _fire() -> void:
	AudioSetup.ensure()
	var shot := AudioStreamPlayer.new()
	shot.stream = Sfx.CANNON
	shot.bus = AudioSetup.SFX
	shot.volume_db = SHOT_DB
	shot.pitch_scale = randf_range(0.95, 1.05)
	shot.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(shot)
	shot.finished.connect(shot.queue_free)
	shot.play()
	shots += 1


## «EMPEZAR LA BATALLA»: queda elegido el idioma y se pasa al menú.
func begin() -> void:
	if stage != Stage.LANGUAGE:
		return
	GameSession.mark_language_chosen()
	GameSettings.save()
	_leave()


func _leave() -> void:
	stage = Stage.LEAVING
	var veil := ColorRect.new()
	veil.color = Color(0.0, 0.0, 0.0, 0.0)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var fade: Tween = create_tween()
	fade.tween_property(veil, "color:a", 1.0, 0.4)
	# La pantalla de carga vive en la raíz y sobrevive al cambio de escena. Así nunca se
	# enseña el fotograma vacío mientras Godot carga y prepara la portada del menú.
	fade.tween_callback(func() -> void: Loading.open(get_tree(), Loading.MENU, "A TANK STORY"))
