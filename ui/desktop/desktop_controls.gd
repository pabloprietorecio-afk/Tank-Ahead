class_name DesktopControls
extends Node
## Versión de PC: teclado, ratón y mando en la batalla.
##
## No sustituye a los controles táctiles: escribe en los mismos campos de TouchControls
## (`move_vector`, `fire_held` y el arrastre de la torreta), así que el apuntado, el movimiento
## fácil, la ayuda de apuntado y la batería antiaérea funcionan igual que en el móvil.
##
## Teclado y ratón: las teclas se cambian en CONTROLES (PcControls; de entrada flechas para mover,
## W A S Z para la torreta y espacio para disparar). El ratón también mueve la torreta, clic
## izquierdo dispara, clic derecho prismáticos y la rueda el picado. Esc pausa, F11 pantalla completa.
## Mando: palanca izquierda mover, derecha torreta, gatillo derecho disparar, izquierdo
## prismáticos, Y cámara, X localizar, B liberar, LB y RB órdenes, cruceta arriba misil, abajo
## bombardeo e izquierda/derecha picado, Select radar, Start pausa.

## Giro de la torreta con la palanca derecha a fondo, en «píxeles de arrastre» por segundo
## (con la sensibilidad del dedo, unos 2,4 rad/s).
const STICK_LOOK_SPEED: float = 600.0
const STICK_DEADZONE: float = 0.18
## Giro de la torreta con las teclas, en «píxeles de arrastre» por segundo (unos 1,8 rad/s).
const KEY_LOOK_SPEED: float = 450.0
## Inclinación del radar en grande por segundo con las teclas de picado.
const SCOPE_TILT_SPEED: float = 1.2
## Picado de la cámara exterior por paso de la rueda y por segundo con la cruceta.
const WHEEL_TILT_STEP: float = 0.06
const PAD_TILT_SPEED: float = 0.6

var touch: TouchControls
var hud: Hud
var radar: Radar
var input_source: PlayerInputSource
var director: GameMode
var tank: Tank

var _mouse_fire: bool = false
var _hint_shown: bool = false
## El ratón se acaba de devolver al centro de la ventana: el movimiento que coincida con ese
## salto (en píxeles de pantalla) se descarta. Caduca a los pocos cuadros.
var _warp_pending: bool = false
var _warp_jump: Vector2 = Vector2.ZERO
var _warp_frames: int = 0


func _ready() -> void:
	# Se procesa antes que PlayerInputSource (que lee lo que deja aquí) y también en pausa (Esc).
	process_priority = -10
	process_mode = Node.PROCESS_MODE_ALWAYS
	register_actions()
	touch.desktop = true
	# Cada movimiento del ratón por separado, para poder descartar el salto al recentrarlo.
	Input.use_accumulated_input = false


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.use_accumulated_input = true


func _notification(what: int) -> void:
	# Al cambiar de ventana (Alt+Tab) el juego se pausa y suelta el ratón.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _playing():
		hud.toggle_pause()


## Acciones del teclado y del mando (se añaden una vez; el ratón se lee aparte).
static func register_actions() -> void:
	if InputMap.has_action(&"pc_pause"):
		PcControls.apply()
		return
	# Teclado: las teclas cambiables (PcControls) y las fijas (Esc pausa, F11 pantalla completa).
	PcControls.apply()
	var keys: Dictionary = {&"pc_pause": [KEY_ESCAPE], &"pc_fullscreen": [KEY_F11]}
	var buttons: Dictionary = {
		&"pc_camera": [JOY_BUTTON_Y], &"pc_locate": [JOY_BUTTON_X], &"pc_release": [JOY_BUTTON_B],
		&"pc_follow": [JOY_BUTTON_LEFT_SHOULDER], &"pc_attack": [JOY_BUTTON_RIGHT_SHOULDER],
		&"pc_missile": [JOY_BUTTON_DPAD_UP], &"pc_strike": [JOY_BUTTON_DPAD_DOWN],
		&"pc_radar": [JOY_BUTTON_BACK], &"pc_pause": [JOY_BUTTON_START], &"pc_zoom_pad": [],
	}
	var axes: Dictionary = {
		&"pc_left": [JOY_AXIS_LEFT_X, -1.0], &"pc_right": [JOY_AXIS_LEFT_X, 1.0],
		&"pc_forward": [JOY_AXIS_LEFT_Y, -1.0], &"pc_back": [JOY_AXIS_LEFT_Y, 1.0],
		&"pc_look_left": [JOY_AXIS_RIGHT_X, -1.0], &"pc_look_right": [JOY_AXIS_RIGHT_X, 1.0],
		&"pc_look_up": [JOY_AXIS_RIGHT_Y, -1.0], &"pc_look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		&"pc_fire_pad": [JOY_AXIS_TRIGGER_RIGHT, 1.0], &"pc_zoom_pad": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	for action: StringName in keys:
		_ensure(action)
		for code: int in keys[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
	for action: StringName in buttons:
		_ensure(action)
		for code: int in buttons[action]:
			var button := InputEventJoypadButton.new()
			button.button_index = code
			InputMap.action_add_event(action, button)
	for action: StringName in axes:
		_ensure(action)
		var motion := InputEventJoypadMotion.new()
		motion.axis = axes[action][0]
		motion.axis_value = axes[action][1]
		InputMap.action_add_event(action, motion)


static func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, STICK_DEADZONE)


func _playing() -> bool:
	return is_instance_valid(hud) and not hud.menu_open() and Loading.current == null


var _web_locked: bool = false


func _process(delta: float) -> void:
	if touch == null or hud == null:
		return
	var playing: bool = _playing()
	# Mientras se juega el ratón se oculta y no sale de la ventana; con los menús se suelta.
	# No se usa el modo «capturado» de Godot: en Windows, al soltarlo, la ventana no vuelve a
	# saber que el ratón está encima y los botones de los menús no responden a los clics
	# (pasaba en la pausa). Con «confinado y oculto» se devuelve el ratón al centro a mano.
	if PcBuild.web():
		_web_mouse(playing)
	else:
		_desktop_mouse(playing)
	if not playing:
		touch.move_vector = Vector2.ZERO
		touch.fire_held = false
		return
	_play_frame(delta)


func _desktop_mouse(playing: bool) -> void:
	var wanted: int = Input.MOUSE_MODE_CONFINED_HIDDEN if playing else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted
		if not playing:
			_mouse_fire = false
	if playing:
		_recenter_mouse()


## En el navegador el ratón se bloquea con el «pointer lock» (modo capturado de Godot), que el
## navegador solo concede tras un clic y suelta él mismo con Esc: si se pierde jugando, pausa.
func _web_mouse(playing: bool) -> void:
	if not playing:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_web_locked = false
		_mouse_fire = false
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_web_locked = true
	elif _web_locked:
		_web_locked = false
		_mouse_fire = false
		hud.toggle_pause()


func _play_frame(delta: float) -> void:
	if not _hint_shown:
		_hint_shown = true
		hud.show_note(PcControls.hint())
	touch.move_vector = Input.get_vector(&"pc_left", &"pc_right", &"pc_back", &"pc_forward")
	touch.fire_held = touch.fire_enabled and (_mouse_fire or Input.is_action_pressed(&"pc_fire") or Input.get_action_strength(&"pc_fire_pad") > 0.5)
	# Torreta con las teclas (de entrada W A S Z).
	var turret_keys: Vector2 = Input.get_vector(&"pc_turret_left", &"pc_turret_right", &"pc_turret_up", &"pc_turret_down")
	if turret_keys != Vector2.ZERO:
		if GameSettings.invert_y:
			turret_keys.y = -turret_keys.y
		touch.add_look(turret_keys * KEY_LOOK_SPEED * GameSettings.mouse_sensitivity * delta)
	var stick: Vector2 = Input.get_vector(&"pc_look_left", &"pc_look_right", &"pc_look_up", &"pc_look_down")
	if stick != Vector2.ZERO:
		# Curva: un toque suave apunta fino; a fondo, gira deprisa.
		stick *= stick.length()
		if GameSettings.invert_y:
			stick.y = -stick.y
		touch.add_look(stick * STICK_LOOK_SPEED * GameSettings.mouse_sensitivity * delta)
	# Con el radar en grande abierto, las teclas de picado inclinan el mapa (mantenidas).
	var scope: RadarScope = radar.scope() if radar != null else null
	if scope != null:
		var lean: float = Input.get_action_strength(&"pc_tilt_up") - Input.get_action_strength(&"pc_tilt_down")
		if lean != 0.0:
			scope.tilt = clampf(scope.tilt + lean * SCOPE_TILT_SPEED * delta, 0.0, RadarScope.MAX_TILT)
		# Picado con la cruceta: se mantiene pulsada (derecha, más picado; izquierda, más rasante).
	var pad_tilt: float = float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT))
	if pad_tilt != 0.0:
		_tilt(pad_tilt * PAD_TILT_SPEED * delta, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pc_fullscreen"):
		PcBuild.toggle_fullscreen()
		return
	if event.is_action_pressed(&"pc_pause"):
		hud.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if not _playing():
		return
	if PcBuild.web() and event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _warp_pending and mm.screen_relative.distance_to(_warp_jump) < _warp_jump.length() * 0.3 + 4.0:
			# El salto de devolver el ratón al centro, no un giro del jugador.
			_warp_pending = false
			return
		var motion: Vector2 = mm.relative
		if GameSettings.invert_y:
			motion.y = -motion.y
		touch.add_look(motion * GameSettings.mouse_sensitivity)
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				_mouse_fire = button.pressed
			MOUSE_BUTTON_RIGHT:
				if button.pressed:
					hud.press_control("zoom")
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					if not _zoom_scope(0.9):
						_tilt(WHEEL_TILT_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					if not _zoom_scope(1.0 / 0.9):
						_tilt(-WHEEL_TILT_STEP)
		return
	if event.is_action_pressed(&"pc_zoom") or event.is_action_pressed(&"pc_zoom_pad"):
		hud.press_control("zoom")
	elif event.is_action_pressed(&"pc_camera"):
		hud.press_control("cam")
	elif event.is_action_pressed(&"pc_release"):
		hud.press_control("release")
	elif event.is_action_pressed(&"pc_follow"):
		hud.press_control("follow")
	elif event.is_action_pressed(&"pc_attack"):
		hud.press_control("focus")
	elif event.is_action_pressed(&"pc_locate"):
		_locate()
	elif event.is_action_pressed(&"pc_missile"):
		if not hud.press_control("missile") and director.missiles > 0 and not hud.focus_active:
			director.fire_missile()
	elif event.is_action_pressed(&"pc_strike"):
		if not hud.press_control("strike") and director.strikes > 0 and not hud.focus_active:
			director.call_air_strike()
	elif event.is_action_pressed(&"pc_radar") and radar != null:
		radar.toggle_scope()
	elif event.is_action_pressed(&"pc_tilt_up") and _scope() == null:
		_tilt(WHEEL_TILT_STEP)
	elif event.is_action_pressed(&"pc_tilt_down") and _scope() == null:
		_tilt(-WHEEL_TILT_STEP)


## Con el ratón oculto y confinado, si se aleja del centro de la ventana se devuelve allí, para
## que nunca llegue al borde (donde dejaría de moverse y la torreta de girar).
func _recenter_mouse() -> void:
	if _warp_pending:
		_warp_frames += 1
		if _warp_frames > 4:
			_warp_pending = false
		return
	if DisplayServer.get_name() == "headless" or not get_window().has_focus():
		return
	var window_size := Vector2(DisplayServer.window_get_size())
	var center: Vector2 = window_size * 0.5
	var at := Vector2(DisplayServer.mouse_get_position() - DisplayServer.window_get_position())
	if at.distance_to(center) > minf(window_size.x, window_size.y) * 0.25:
		Input.warp_mouse(center)
		_warp_jump = center - at
		_warp_frames = 0
		_warp_pending = true


func _scope() -> RadarScope:
	return radar.scope() if radar != null else null


## Con el radar en grande abierto, la rueda acerca o aleja el mapa (aunque el ratón, oculto, no
## esté encima). Devuelve false si no está abierto.
func _zoom_scope(factor: float) -> bool:
	var scope: RadarScope = _scope()
	if scope == null:
		return false
	scope.view_range = clampf(scope.view_range * factor, RadarScope.MIN_VIEW, Radar.RANGE)
	return true


## «Localizar objetivo», como la orden de voz: fija el enemigo a la vista más cercano.
func _locate() -> void:
	if input_source == null or hud.focus_active:
		return
	var target: Tank = input_source.lock_nearest()
	if target == null:
		hud.show_note(Loc.t("NINGÚN ENEMIGO A LA VISTA"))
	else:
		get_tree().call_group(&"voice", &"say", "locked", VoiceManager.Priority.HIGH)
		hud.show_note(Loc.t("OBJETIVO LOCALIZADO: %s") % target.stats.display_name)


## Picado de la cámara exterior (lo mismo que la flecha de encima de FIRE en el móvil).
func _tilt(amount: float, save: bool = true) -> void:
	var slider: TiltSlider = hud.tilt_slider
	if slider == null or not slider.visible or slider.locked:
		return
	slider.value = clampf(slider.value + amount, 0.0, 1.0)
	GameSettings.camera_tilt = slider.value
	tank.camera_tilt = slider.value
	slider.queue_redraw()
	if save:
		GameSettings.save()
