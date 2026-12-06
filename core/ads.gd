extends Node
## Anuncios (Google AdMob), autoload «Ads».
##
## - Intersticial: antes de empezar una misión de la historia («COMENZAR»), al terminar una misión de la
##   historia (en «Siguiente misión», «Jugar otra vez» y «Menú principal») y al acabar una partida de
##   supervivencia. Nunca durante el combate, ni tras perder en la historia, ni al reintentar.
## - Recompensado: en la pantalla premium, para jugar una misión de pago una vez.
## - Nada de esto se muestra si el jugador es Premium o si no hay consentimiento (UMP).
##
## Solo funciona en Android con el plugin AdMob; en el ordenador y en los vídeos de comprobación
## no hace nada y las llamadas devuelven enseguida (ver interstitial_then).

## Resultado de un anuncio recompensado: true si el jugador lo vio entero.
signal rewarded_result(granted: bool)
## Cambió algo que la interfaz puede mostrar (estado de consentimiento, anuncio listo...).
signal changed

enum State { OFF, CONSENT, STARTING, READY }

## Política de frecuencia del intersticial.
## Pasos de partida (finales) sin anuncio al empezar la sesión.
const GRACE_ENDS: int = 2
## Como mucho un anuncio cada tantos finales.
const ENDS_PER_AD: int = 2
## Y nunca antes de que pasen tantos milisegundos desde el último (o desde abrir el juego).
const MIN_INTERVAL_MS: int = 180000
## Antes de una misión de la historia (botón «COMENZAR»): ninguno en las primeras de la sesión (para no
## recibir con un anuncio al jugador nuevo) y después uno por misión, siempre que hayan pasado tantos
## milisegundos desde el último anuncio de cualquier tipo (así no salen dos seguidos al pasar de una
## misión a la siguiente).
const GRACE_STARTS: int = 2
const MIN_INTERVAL_START_MS: int = 90000
## Si un anuncio no llega a abrirse en este tiempo, se sigue sin él.
const SHOW_TIMEOUT_S: float = 4.0
## Reintentos de carga y de consentimiento: cada vez más espaciados, hasta RETRY_MAX_S, pero sin
## dejar de intentarlo nunca. Una app nueva pasa ratos largos sin anuncios que servir («sin
## relleno») y un jugador puede abrir el juego sin cobertura: en cuanto haya anuncio, se carga.
const RETRY_S: float = 60.0
const RETRY_MAX_S: float = 300.0
const STATE_NAMES: Array[String] = ["APAGADOS", "PIDIENDO CONSENTIMIENTO", "ARRANCANDO", "EN MARCHA"]
## Espera inicial para no pedir consentimiento a quien ya es Premium (la compra se consulta al abrir).
const START_DELAY_S: float = 5.0
## Y además, nada hasta llegar al menú principal (`menu_reached`): la primera vez, la ventana de
## consentimiento de Google tapaba el vídeo de entrada y la elección de idioma. Ya en el menú se
## espera un momento para que se vea el menú antes de que salga.
const MENU_DELAY_S: float = 1.5
const MENU_SCENE: String = "res://levels/main_menu.tscn"

var state: int = State.OFF

var _delay_done: bool = false
var _menu_ok: bool = false

var _admob: Admob
var _ends: int = 0
var _starts: int = 0
var _since_ad: int = ENDS_PER_AD - 1
var _last_ad_ms: int = 0
var _after: Callable = Callable()
var _ad_open: bool = false
var _rewarded_open: bool = false
var _earned: bool = false
var _retries: int = 0
var _load_retries_i: int = 0
var _load_retries_r: int = 0
var _loading_i: bool = false
var _loading_r: bool = false
# Política efectiva (en depuración se relaja para poder probar los anuncios enseguida).
var _grace: int = GRACE_ENDS
var _per_ad: int = ENDS_PER_AD
var _min_ms: int = MIN_INTERVAL_MS
var _grace_starts: int = GRACE_STARTS
var _min_start_ms: int = MIN_INTERVAL_START_MS
## Último error de anuncios (para el diagnóstico de las compilaciones de depuración).
var _last_error: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_ad_ms = Time.get_ticks_msec()
	if OS.is_debug_build():
		_grace = 0
		_per_ad = 1
		_min_ms = 20000
		_grace_starts = 0
		_min_start_ms = 20000
		_since_ad = _per_ad - 1
	if not AdsConfig.usable() or OS.get_name() != "Android" or not Engine.has_singleton("AdmobPlugin"):
		return
	PremiumStore.changed.connect(_on_premium_changed)
	get_tree().create_timer(START_DELAY_S).timeout.connect(func() -> void:
		_delay_done = true
		_try_start())


## El menú principal ya está en pantalla (después de la entrada y del idioma): ya se pueden
## pedir el consentimiento y los anuncios.
func menu_reached() -> void:
	if _menu_ok:
		return
	_menu_ok = true
	get_tree().create_timer(MENU_DELAY_S).timeout.connect(_try_start)


func _try_start() -> void:
	if not (_delay_done and _menu_ok):
		return
	# Si en ese momento ya se ha salido del menú (a una partida o al tutorial), se espera a la
	# próxima vez que se vuelva: la ventana nunca sale en mitad del juego.
	var scene: Node = get_tree().current_scene
	if scene == null or scene.scene_file_path != MENU_SCENE:
		_menu_ok = false
		return
	_start()


## Texto de diagnóstico de los anuncios. Se ve siempre en las compilaciones de depuración y, en
## la versión de Google Play, al tocar cinco veces seguidas el título del menú principal: dice
## si los anuncios están en marcha, si hay alguno cargado, cuándo toca el próximo y el último
## error que ha devuelto Google (por ejemplo «3 No fill»: no había anuncio que servir).
func debug_status() -> String:
	if not AdsConfig.usable():
		return "Anuncios: desactivados en esta versión"
	if OS.get_name() != "Android":
		return "Anuncios: solo funcionan en Android"
	if not Engine.has_singleton("AdmobPlugin"):
		return "Anuncios: falta el complemento de AdMob en esta compilación"
	return _status_text()


func _status_text() -> String:
	var real: bool = AdsConfig.IS_REAL and not OS.is_debug_build()
	var lines: Array[String] = ["Anuncios %s · %s · premium: %s" % [STATE_NAMES[state], "REALES" if real else "de PRUEBA de Google", "SÍ" if Premium.is_premium() else "no"]]
	if _admob == null:
		lines.append("aún no han arrancado (esperan unos segundos al abrir y a llegar al menú; con premium no arrancan)")
	else:
		var consent: UserConsent = _admob.get_consent_status()
		lines.append("consentimiento: %s · cargados: intersticial %s, recompensado %s" % [consent.to_status_string() if consent != null else "?", "SÍ" if _admob.is_interstitial_ad_loaded() else "no", "SÍ" if _admob.is_rewarded_ad_loaded() else "no"])
	var wait_ends: int = maxi(_grace + 1 - _ends, _per_ad - _since_ad) if _ends >= _grace else _grace + 1 - _ends
	var wait_s: int = maxi(_min_ms - (Time.get_ticks_msec() - _last_ad_ms), 0) / 1000
	lines.append("finales de partida: %d · próximo intersticial: tras %d más y no antes de %d s" % [_ends, maxi(wait_ends, 1), wait_s])
	if _last_error != "":
		lines.append("último error: " + _last_error)
	return "\n".join(lines)


## ¿Los anuncios están en marcha en este dispositivo? (No es lo mismo que haya uno cargado.)
func active() -> bool:
	return _admob != null and state == State.READY and not Premium.is_premium()


func rewarded_ready() -> bool:
	return active() and not _rewarded_open and _admob.is_rewarded_ad_loaded()


## ¿Se debe ofrecer el botón del anuncio recompensado? (Hay anuncios en este dispositivo.)
func rewarded_offered() -> bool:
	return active()


## ¿Hay un formulario de consentimiento que el jugador pueda reabrir? (Solo en regiones que lo exigen.)
func privacy_options_available() -> bool:
	if _admob == null or Premium.is_premium():
		return false
	var consent: UserConsent = _admob.get_consent_status()
	if consent == null or consent.status == UserConsent.Status.NOT_REQUIRED:
		return false
	return _admob.is_consent_form_available()


func show_privacy_options() -> void:
	if privacy_options_available():
		_admob.load_consent_form()


## Fin de una partida que admite intersticial. Llama a `done` cuando acabe la pausa publicitaria,
## haya salido un anuncio o no (siempre una sola vez). Si no toca anuncio, `done` se llama ya.
func interstitial_then(done: Callable) -> void:
	_ends += 1
	var due: bool = false
	if _ends > _grace:
		_since_ad += 1
		due = _since_ad >= _per_ad and _interstitial_ok(_min_ms)
	if not due:
		done.call()
		return
	_since_ad = 0
	_show_interstitial(done)


## Antes de empezar una misión de la historia («COMENZAR»). Igual que `interstitial_then`: llama a
## `done` una sola vez cuando acabe la pausa publicitaria, y ya si no toca anuncio. Los dos
## primeros inicios de la sesión no llevan anuncio y, después, sale uno por misión si han pasado
## MIN_INTERVAL_START_MS desde el último (el de «Siguiente misión» cuenta).
func interstitial_before_mission(done: Callable) -> void:
	_starts += 1
	if _starts <= _grace_starts or not _interstitial_ok(_min_start_ms):
		done.call()
		return
	# El anuncio de antes de la misión cuenta también para el ritmo de los de después.
	_since_ad = 0
	_show_interstitial(done)


func _show_interstitial(done: Callable) -> void:
	_after = done
	_ad_open = false
	_admob.show_interstitial_ad()
	# Red de seguridad: si el anuncio no llega a abrirse, la partida sigue.
	get_tree().create_timer(SHOW_TIMEOUT_S).timeout.connect(func() -> void:
		if not _ad_open:
			_finish())


## Muestra el anuncio recompensado; el resultado llega por rewarded_result.
func show_rewarded() -> void:
	if not rewarded_ready():
		rewarded_result.emit(false)
		return
	_rewarded_open = true
	_earned = false
	_ad_open = false
	_admob.show_rewarded_ad()
	get_tree().create_timer(SHOW_TIMEOUT_S).timeout.connect(func() -> void:
		if _rewarded_open and not _ad_open:
			_end_rewarded(false))


func _interstitial_ok(min_ms: int) -> bool:
	if not active() or _ad_open or _after.is_valid():
		return false
	if Time.get_ticks_msec() - _last_ad_ms < min_ms:
		return false
	return _admob.is_interstitial_ad_loaded()


# ---------------------------------------------------------------- arranque y consentimiento

func _start() -> void:
	if _admob != null or Premium.is_premium():
		return
	_admob = Admob.new()
	# Anuncios reales solo en compilaciones de publicación; en depuración, los de prueba de Google.
	_admob.is_real = AdsConfig.IS_REAL and not OS.is_debug_build()
	_admob.android_real_interstitial_id = AdsConfig.INTERSTITIAL_ID
	_admob.android_real_rewarded_id = AdsConfig.REWARDED_ID
	# Anuncios de hasta «Teen» (el juego es de guerra).
	_admob.max_ad_content_rating = AdmobConfig.ContentRating.T
	# Los anuncios de un solo uso se descartan al cerrarse; se carga otro después.
	_admob.remove_interstitial_ads_after_displayed = true
	add_child(_admob)
	_admob.consent_info_updated.connect(_on_consent_info_updated)
	_admob.consent_info_update_failed.connect(_on_consent_failed)
	_admob.consent_form_loaded.connect(_on_form_loaded)
	_admob.consent_form_failed_to_load.connect(_on_form_failed)
	_admob.consent_form_dismissed.connect(_on_form_dismissed)
	_admob.initialization_completed.connect(_on_initialized)
	_admob.interstitial_ad_loaded.connect(_on_interstitial_loaded)
	_admob.interstitial_ad_failed_to_load.connect(_on_interstitial_load_failed)
	_admob.interstitial_ad_showed_full_screen_content.connect(_on_ad_shown)
	_admob.interstitial_ad_dismissed_full_screen_content.connect(_on_interstitial_closed)
	_admob.interstitial_ad_failed_to_show_full_screen_content.connect(_on_interstitial_show_failed)
	_admob.rewarded_ad_loaded.connect(_on_rewarded_loaded)
	_admob.rewarded_ad_failed_to_load.connect(_on_rewarded_load_failed)
	_admob.rewarded_ad_showed_full_screen_content.connect(_on_ad_shown)
	_admob.rewarded_ad_user_earned_reward.connect(_on_reward_earned)
	_admob.rewarded_ad_dismissed_full_screen_content.connect(_on_rewarded_closed)
	_admob.rewarded_ad_failed_to_show_full_screen_content.connect(_on_rewarded_show_failed)
	_set_state(State.CONSENT)
	_admob.update_consent_info()


func _on_consent_info_updated() -> void:
	var consent: UserConsent = _admob.get_consent_status()
	if consent != null and consent.status == UserConsent.Status.REQUIRED and _admob.is_consent_form_available():
		_admob.load_consent_form()
	else:
		_after_consent()


func _on_consent_failed(error: FormError) -> void:
	_last_error = "consentimiento: " + str(error.get_message())
	# Sin conexión o error del servicio: si ya hay un consentimiento guardado se sigue; si no, se reintenta.
	if _can_request_ads():
		_after_consent()
	else:
		_retries += 1
		get_tree().create_timer(_retry_delay(_retries)).timeout.connect(func() -> void:
			if _admob != null and state == State.CONSENT:
				_admob.update_consent_info())


func _on_form_loaded() -> void:
	_admob.show_consent_form()


func _on_form_failed(_error: FormError) -> void:
	_after_consent()


func _on_form_dismissed(_error: FormError) -> void:
	_after_consent()


func _can_request_ads() -> bool:
	var consent: UserConsent = _admob.get_consent_status()
	if consent == null:
		return false
	return consent.status == UserConsent.Status.NOT_REQUIRED or consent.status == UserConsent.Status.OBTAINED


func _after_consent() -> void:
	if Premium.is_premium():
		_set_state(State.OFF)
		return
	if not _can_request_ads():
		# Consentimiento pendiente o denegado: sin anuncios (el jugador puede reabrirlo en Opciones).
		_set_state(State.OFF)
		return
	if state == State.READY or state == State.STARTING:
		return
	_set_state(State.STARTING)
	_admob.initialize()


func _on_initialized(_status: InitializationStatus) -> void:
	_set_state(State.READY)
	_load_interstitial()
	_load_rewarded()


func _on_premium_changed() -> void:
	if Premium.is_premium() and state != State.OFF:
		_set_state(State.OFF)


func _set_state(value: int) -> void:
	if state == value:
		return
	state = value
	changed.emit()


# ---------------------------------------------------------------- carga de anuncios

func _load_interstitial() -> void:
	if _admob == null or _loading_i or Premium.is_premium() or _admob.is_interstitial_ad_loaded():
		return
	_loading_i = true
	_admob.load_interstitial_ad()


func _load_rewarded() -> void:
	if _admob == null or _loading_r or Premium.is_premium() or _admob.is_rewarded_ad_loaded():
		return
	_loading_r = true
	_admob.load_rewarded_ad()


func _on_interstitial_loaded(_info: AdInfo, _response: ResponseInfo) -> void:
	_loading_i = false
	_load_retries_i = 0


func _on_interstitial_load_failed(_info: AdInfo, error: LoadAdError) -> void:
	_last_error = "intersticial: %d %s" % [error.get_code(), error.get_message()]
	_loading_i = false
	_load_retries_i += 1
	get_tree().create_timer(_retry_delay(_load_retries_i)).timeout.connect(_load_interstitial)


## Espera antes del reintento número `attempt`: 1, 2, 3... minutos, hasta RETRY_MAX_S.
func _retry_delay(attempt: int) -> float:
	return minf(RETRY_S * attempt, RETRY_MAX_S)


func _on_rewarded_loaded(_info: AdInfo, _response: ResponseInfo) -> void:
	_loading_r = false
	_load_retries_r = 0
	changed.emit()


func _on_rewarded_load_failed(_info: AdInfo, error: LoadAdError) -> void:
	_last_error = "recompensado: %d %s" % [error.get_code(), error.get_message()]
	_loading_r = false
	_load_retries_r += 1
	get_tree().create_timer(_retry_delay(_load_retries_r)).timeout.connect(_load_rewarded)


# ---------------------------------------------------------------- mostrar y cerrar

func _on_ad_shown(_info: AdInfo) -> void:
	_ad_open = true


func _on_interstitial_closed(_info: AdInfo) -> void:
	_last_ad_ms = Time.get_ticks_msec()
	_finish()
	_load_interstitial()


func _on_interstitial_show_failed(_info: AdInfo, error: AdError) -> void:
	_last_error = "mostrar intersticial: %d %s" % [error.get_code(), error.get_message()]
	_finish()
	_load_interstitial()


## Cierra la pausa publicitaria y deja continuar a quien la pidió (una sola vez).
func _finish() -> void:
	_ad_open = false
	var done: Callable = _after
	_after = Callable()
	if done.is_valid():
		done.call()


func _on_reward_earned(_info: AdInfo, _reward: RewardItem) -> void:
	_earned = true


func _on_rewarded_closed(_info: AdInfo) -> void:
	# Tras un recompensado no sale un intersticial enseguida (p. ej. al pulsar COMENZAR).
	_last_ad_ms = Time.get_ticks_msec()
	_end_rewarded(_earned)


func _on_rewarded_show_failed(_info: AdInfo, error: AdError) -> void:
	_last_error = "mostrar recompensado: %d %s" % [error.get_code(), error.get_message()]
	_end_rewarded(false)


func _end_rewarded(granted: bool) -> void:
	if not _rewarded_open:
		return
	_rewarded_open = false
	_ad_open = false
	_earned = false
	rewarded_result.emit(granted)
	_load_rewarded()
	changed.emit()
