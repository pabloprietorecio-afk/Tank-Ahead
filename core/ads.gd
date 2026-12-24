extends Node
## Anuncios (Google AdMob), autoload «Ads».
##
## Intersticiales: solo al salir de resultados elegibles; 10 minutos de juego iniciales,
## tres partidas y cinco minutos entre anuncios. Recompensados: opt-in, una recompensa por oferta.
## Los jugadores Premium y quienes no pueden solicitar anuncios no reciben publicidad.

## Resultado de un anuncio recompensado sin callback (desbloqueo de misión legado).
signal rewarded_result(granted: bool)
## Cambió algo que la interfaz puede mostrar (estado de consentimiento, anuncio listo...).
signal changed

enum State { OFF, CONSENT, STARTING, READY }

## Política de frecuencia (también se aplica en los APK de prueba).
const GRACE_ENDS: int = 0
const ENDS_PER_AD: int = 3
const MIN_INTERVAL_MS: int = 300000
const FIRST_PLAY_MS: int = 600000
## Antelación con la que se carga el intersticial: solo cuando el próximo final de partida ya
## puede mostrarlo (un final menos del cap, y los tiempos de juego/intervalo a punto de cumplirse).
## Cargar al arrancar y reintentar sin fin inflaba las solicitudes de AdMob (2,92 % de anuncios
## mostrados el 30/11-14/12/2026): casi todo lo cargado caducaba sin llegar a pantalla.
const LOAD_LEAD_MS: int = 120000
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
var _consent_form_deferred: bool = false
var _loaded_consent_form_deferred: bool = false
var _retry_consent_deferred: bool = false

var _admob: Admob
var _ends: int = 0
var _since_ad: int = 0
var _play_ms: float = 0.0
var _foreground: bool = true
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
## Solo se carga (y se reintenta) el formato que de verdad se va a poder mostrar: el
## intersticial cuando el cap está a punto de permitirlo y el recompensado cuando hay una
## oferta en pantalla. Fuera de eso, ni una solicitud.
var _wanted_i: bool = false
var _wanted_r: bool = false
var _reward_callback: Callable = Callable()
var _reward_placement: String = ""
var _reward_closed: bool = false
var _loaded_i_id: String = ""
var _loaded_r_id: String = ""
var _show_i_id: String = ""
var _show_r_id: String = ""
var _show_generation: int = 0
var _unity_status: String = "sin inicializar"
var _last_network_i: String = ""
var _last_network_r: String = ""
var _unity_last_i: String = "sin intento registrado"
var _unity_last_r: String = "sin intento registrado"
const METRICS_PATH: String = "user://ads_metrics.cfg"
## Último error de anuncios (para el diagnóstico de las compilaciones de depuración).
var _last_error: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_ad_ms = Time.get_ticks_msec()
	if not AdsConfig.usable() or OS.get_name() != "Android" or not Engine.has_singleton("AdmobPlugin"):
		return
	PremiumStore.changed.connect(_on_premium_changed)
	get_tree().create_timer(START_DELAY_S).timeout.connect(func() -> void:
		_delay_done = true
		_try_start())

	
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_foreground = false
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_foreground = true


func _process(delta: float) -> void:
	if not _foreground or get_tree().paused or _ad_open or GameSession.mode == GameSession.Mode.TUTORIAL:
		return
	if Loading.current != null:
		return
	_maybe_load_interstitial()
	var scene: Node = get_tree().current_scene
	if scene != null and scene.scene_file_path == "res://levels/arena.tscn":
		var mode := scene.get_node_or_null("GameMode") as GameMode
		if mode != null and not mode.is_over:
			_play_ms += delta * 1000.0


## Contadores locales sin identificadores. Las impresiones/ingresos agregados se consultan en AdMob.
func event(name: String) -> void:
	if not active():
		return
	var cfg := ConfigFile.new()
	cfg.load(METRICS_PATH)
	cfg.set_value("events", name, int(cfg.get_value("events", name, 0)) + 1)
	cfg.save(METRICS_PATH)
	print("ADS_EVENT ", name)


## Una oferta recompensada está en pantalla: es el momento de cargar (antes no, para no pedir
## anuncios que nadie va a ver). La interfaz ya muestra «Cargando el anuncio…» y se actualiza
## con la señal `changed` cuando el anuncio está listo.
func reward_offer(placement: String) -> void:
	event("rewarded_offer_shown_" + placement)
	prepare_rewarded()


func prepare_rewarded() -> void:
	_wanted_r = true
	_load_rewarded()


## El menú principal ya está en pantalla (después de la entrada y del idioma): ya se pueden
## pedir el consentimiento y los anuncios.
func menu_reached() -> void:
	_menu_ok = true
	get_tree().create_timer(MENU_DELAY_S).timeout.connect(_try_start)


func _try_start() -> void:
	if not (_delay_done and _menu_ok):
		return
	if Loading.current != null:
		get_tree().create_timer(MENU_DELAY_S).timeout.connect(_try_start)
		return
	# Si en ese momento ya se ha salido del menú (a una partida o al tutorial), se espera a la
	# próxima vez que se vuelva: la ventana nunca sale en mitad del juego.
	var scene: Node = get_tree().current_scene
	if scene == null or scene.scene_file_path != MENU_SCENE:
		_menu_ok = false
		return
	if Premium.is_premium():
		return
	if _admob != null:
		if _loaded_consent_form_deferred:
			_loaded_consent_form_deferred = false
			_admob.show_consent_form()
		elif _consent_form_deferred:
			_consent_form_deferred = false
			_admob.load_consent_form()
		elif _retry_consent_deferred:
			_retry_consent_deferred = false
			_set_state(State.CONSENT)
			_admob.update_consent_info()
		return
	_start()


func _in_menu() -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and scene.scene_file_path == MENU_SCENE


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
	var wait_ends: int = maxi(ENDS_PER_AD - _since_ad, 0)
	var wait_s: int = maxi(MIN_INTERVAL_MS - (Time.get_ticks_msec() - _last_ad_ms), 0) / 1000
	lines.append("finales de partida: %d · próximo intersticial: tras %d más y no antes de %d s" % [_ends, wait_ends, wait_s])
	lines.append("juego inicial: %d/%d s · Unity Ads: %s" % [int(_play_ms / 1000.0), FIRST_PLAY_MS / 1000, _unity_status])
	lines.append("última red: I=%s · R=%s" % [_last_network_i, _last_network_r])
	lines.append("Unity I: %s · R: %s" % [_unity_last_i, _unity_last_r])
	if _last_error != "":
		lines.append("último error: " + _last_error)
	return "\n".join(lines)


## ¿Los anuncios están en marcha en este dispositivo? (No es lo mismo que haya uno cargado.)
func active() -> bool:
	return _admob != null and state == State.READY and not Premium.is_premium() and _can_request_ads()


func rewarded_ready() -> bool:
	return active() and not _rewarded_open and not _after.is_valid() and not _ad_open and _admob.is_rewarded_ad_loaded()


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


## Fin de una partida elegible. El contador solo se reinicia al mostrarse un intersticial.
func interstitial_then(done: Callable) -> void:
	if GameSession.mode == GameSession.Mode.TUTORIAL:
		done.call()
		return
	_ends += 1
	_since_ad += 1
	_maybe_load_interstitial()
	if not interstitial_due(_since_ad, int(_play_ms), Time.get_ticks_msec() - _last_ad_ms):
		done.call()
		return
	if not _interstitial_ok():
		# Tocaba, pero no hay anuncio listo (sin relleno o carga tardía): se pide ahora para el
		# próximo final en vez de precargarlo desde el arranque.
		_wanted_i = true
		_load_interstitial()
		done.call()
		return
	_show_interstitial(done)


## Regla pura, compartida con la verificación automatizada.
func interstitial_due(ends: int, played_ms: int, elapsed_ms: int) -> bool:
	return ends >= ENDS_PER_AD and played_ms >= FIRST_PLAY_MS and elapsed_ms >= MIN_INTERVAL_MS


## ¿Merece ya la pena cargar el intersticial? Solo si el próximo final de partida puede
## mostrarlo: un final menos del cap y los dos tiempos dentro de la antelación de carga.
func interstitial_load_due(ends: int, played_ms: int, elapsed_ms: int) -> bool:
	return ends >= ENDS_PER_AD - 1 and played_ms >= FIRST_PLAY_MS - LOAD_LEAD_MS and elapsed_ms >= MIN_INTERVAL_MS - LOAD_LEAD_MS


func _maybe_load_interstitial() -> void:
	if _wanted_i or not active() or _loading_i or _admob.is_interstitial_ad_loaded():
		return
	if interstitial_load_due(_since_ad, int(_play_ms), Time.get_ticks_msec() - _last_ad_ms):
		_wanted_i = true
		_load_interstitial()


## Nunca se muestra publicidad obligatoria al empezar una misión.
func interstitial_before_mission(done: Callable) -> void:
	done.call()


func _show_interstitial(done: Callable) -> void:
	_after = done
	_ad_open = false
	_show_i_id = _loaded_i_id
	_show_generation += 1
	var generation: int = _show_generation
	_admob.show_interstitial_ad(_show_i_id)
	get_tree().create_timer(SHOW_TIMEOUT_S, true, false, true).timeout.connect(func() -> void:
		if generation == _show_generation and _after.is_valid() and not _ad_open:
			_last_error = "intersticial: timeout al mostrar"
			_admob.remove_interstitial_ad(_show_i_id)
			_wanted_i = false
			_finish())


## El callback de cada oferta queda ligado a esa solicitud, no a otra pantalla.
## Sin callback se conserva el signal que usa el desbloqueo Premium original.
func show_rewarded(placement: String = "premium_mission", done: Callable = Callable()) -> void:
	event("rewarded_offer_accepted_" + placement)
	if not rewarded_ready():
		event("rewarded_failed_" + placement)
		if done.is_valid():
			done.call(false)
		else:
			rewarded_result.emit(false)
		return
	_rewarded_open = true
	_reward_callback = done
	_reward_placement = placement
	_reward_closed = false
	_earned = false
	_ad_open = false
	_show_r_id = _loaded_r_id
	_show_generation += 1
	var generation: int = _show_generation
	_admob.show_rewarded_ad(_show_r_id)
	get_tree().create_timer(SHOW_TIMEOUT_S, true, false, true).timeout.connect(func() -> void:
		if generation == _show_generation and _rewarded_open and not _ad_open and not _reward_closed:
			_last_error = "recompensado: timeout al mostrar"
			_admob.remove_rewarded_ad(_show_r_id)
			_end_rewarded(false))


func _interstitial_ok() -> bool:
	return active() and not _ad_open and not _rewarded_open and not _after.is_valid() and _admob.is_interstitial_ad_loaded()


# ---------------------------------------------------------------- arranque y consentimiento

func _start() -> void:
	if _admob != null or Premium.is_premium():
		return
	_admob = Admob.new()
	# Anuncios reales solo en compilaciones de publicación; en depuración, los de prueba de Google.
	_admob.is_real = AdsConfig.IS_REAL and not OS.is_debug_build()
	_admob.android_real_interstitial_id = AdsConfig.INTERSTITIAL_ID
	_admob.android_real_rewarded_id = AdsConfig.REWARDED_ID
	# Unity y Meta: Meta figuraba en la mediación de AdMob pero su adaptador no iba en la app
	# (0,98 % de respuesta y 0 impresiones el 30/11-14/12/2026). También va en
	# addons/AdmobPlugin/android_export.cfg para que la dependencia entre en la exportación.
	_admob.enabled_networks = MediationNetwork.Flag.UNITY | MediationNetwork.Flag.META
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
	_admob.interstitial_ad_showed_full_screen_content.connect(_on_interstitial_shown)
	_admob.interstitial_ad_impression.connect(func(_info: AdInfo) -> void: event("interstitial_impression"))
	_admob.interstitial_ad_clicked.connect(func(_info: AdInfo) -> void: event("interstitial_clicked"))
	_admob.interstitial_ad_dismissed_full_screen_content.connect(_on_interstitial_closed)
	_admob.interstitial_ad_failed_to_show_full_screen_content.connect(_on_interstitial_show_failed)
	_admob.rewarded_ad_loaded.connect(_on_rewarded_loaded)
	_admob.rewarded_ad_failed_to_load.connect(_on_rewarded_load_failed)
	_admob.rewarded_ad_showed_full_screen_content.connect(_on_rewarded_shown)
	_admob.rewarded_ad_impression.connect(func(_info: AdInfo) -> void: event("rewarded_impression_" + _reward_placement))
	_admob.rewarded_ad_user_earned_reward.connect(_on_reward_earned)
	_admob.rewarded_ad_dismissed_full_screen_content.connect(_on_rewarded_closed)
	_admob.rewarded_ad_failed_to_show_full_screen_content.connect(_on_rewarded_show_failed)
	_set_state(State.CONSENT)
	_admob.update_consent_info()


func _on_consent_info_updated() -> void:
	var consent: UserConsent = _admob.get_consent_status()
	if Premium.is_premium():
		_set_state(State.OFF)
		return
	if consent != null and consent.status == UserConsent.Status.REQUIRED and _admob.is_consent_form_available():
		if _in_menu():
			_admob.load_consent_form()
		else:
			_consent_form_deferred = true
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
			if _admob != null and state == State.CONSENT and not Premium.is_premium():
				if _in_menu():
					_admob.update_consent_info()
				else:
					_retry_consent_deferred = true)


func _on_form_loaded() -> void:
	if Premium.is_premium():
		return
	if _in_menu():
		_admob.show_consent_form()
	else:
		_loaded_consent_form_deferred = true


func _on_form_failed(_error: FormError) -> void:
	_after_consent()


func _on_form_dismissed(_error: FormError) -> void:
	_after_consent()


func _can_request_ads() -> bool:
	if _admob == null:
		return false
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
	get_tree().create_timer(35.0, true, false, true).timeout.connect(func() -> void:
		if state == State.STARTING and _admob != null:
			if _admob.is_initialization_completed:
				_on_initialized(_admob.get_initialization_status())
			else:
				_last_error = "SDK: sin callback de inicialización después de 35 s"
				_capture_initialization(_admob.get_initialization_status())
				changed.emit())


func _on_initialized(status: InitializationStatus) -> void:
	_capture_initialization(status)
	if Premium.is_premium() or not _can_request_ads():
		_set_state(State.OFF)
		return
	_set_state(State.READY)
	# Nada de precargar al arrancar: cada formato se pide cuando puede mostrarse.
	_maybe_load_interstitial()
	if _wanted_r:
		_load_rewarded()
	# Algunos adaptadores siguen inicializándose después del callback de Google.
	get_tree().create_timer(15.0, true, false, true).timeout.connect(func() -> void:
		if _admob != null and state == State.READY:
			_capture_initialization(_admob.get_initialization_status()))


func _capture_initialization(status: InitializationStatus) -> void:
	_unity_status = "no figura en el estado del SDK"
	if status == null:
		return
	for tag in status.get_network_tags():
		var adapter: AdapterStatus = status.get_adapter_status(str(tag))
		if adapter == null:
			continue
		var adapter_class: String = adapter.get_adapter_class()
		var line: String = "%s %s (%d ms)" % [str(tag), adapter.get_initialization_state(), adapter.get_latency()]
		print("ADS_INIT ", adapter_class, " ", line, " ", adapter.get_description())
		if ("unity" in str(tag).to_lower()) or ("unity" in adapter_class.to_lower()):
			_unity_status = "%s (%d ms)" % [adapter.get_initialization_state(), adapter.get_latency()]
	print("ADS_INIT Unity Ads: ", _unity_status)


func _capture_response(format: String, response: ResponseInfo) -> void:
	if response == null:
		return
	var network: String = response.get_network_tag()
	if network.is_empty():
		network = response.get_adapter_class_name()
	if format == "I":
		_last_network_i = network
	else:
		_last_network_r = network
	for attempt: AdapterResponseInfo in response.get_adapter_responses():
		var name: String = attempt.get_adapter_class_name()
		var error: AdError = attempt.get_ad_error()
		var result: String = "OK" if error == null else "%s/%d %s" % [error.get_domain(), error.get_code(), error.get_message()]
		print("ADS_MEDIATION ", format, " ", name, " ", attempt.get_latency(), " ms ", result)
		if "unity" in name.to_lower() or "unity" in attempt.get_network_tag().to_lower():
			var summary: String = "%s (%d ms)" % [str(error.get_code()) if error != null else "OK", attempt.get_latency()]
			if format == "I":
				_unity_last_i = summary
			else:
				_unity_last_r = summary


func _on_premium_changed() -> void:
	if Premium.is_premium() and state != State.OFF:
		_set_state(State.OFF)
	elif not Premium.is_premium() and state == State.OFF:
		if _admob != null:
			if _can_request_ads() and _admob.is_initialization_completed:
				_on_initialized(_admob.get_initialization_status())
			else:
				_retry_consent_deferred = true
				_try_start()
		else:
			_try_start()


func _set_state(value: int) -> void:
	if state == value:
		return
	state = value
	changed.emit()


# ---------------------------------------------------------------- carga de anuncios

func _load_interstitial() -> void:
	if not _wanted_i or not active() or _loading_i or _admob.is_interstitial_ad_loaded():
		return
	_loading_i = true
	event("interstitial_load_requested")
	_admob.load_interstitial_ad()


func _load_rewarded() -> void:
	if not _wanted_r or not active() or _loading_r or _admob.is_rewarded_ad_loaded():
		return
	_loading_r = true
	event("rewarded_load_requested")
	_admob.load_rewarded_ad()


func _on_interstitial_loaded(info: AdInfo, response: ResponseInfo) -> void:
	_loading_i = false
	_load_retries_i = 0
	_loaded_i_id = info.get_ad_id()
	_capture_response("I", response)
	event("interstitial_loaded")


func _on_interstitial_load_failed(_info: AdInfo, error: LoadAdError) -> void:
	_last_error = "intersticial: %d %s" % [error.get_code(), error.get_message()]
	_capture_response("I", error.get_response_info())
	event("interstitial_load_failed")
	_loading_i = false
	_load_retries_i += 1
	# Reintento solo si el anuncio sigue haciendo falta; si el cap se ha alejado, se para.
	get_tree().create_timer(_retry_delay(_load_retries_i)).timeout.connect(_load_interstitial)


## Espera antes del reintento número `attempt`: 1, 2, 3... minutos, hasta RETRY_MAX_S.
func _retry_delay(attempt: int) -> float:
	return minf(RETRY_S * attempt, RETRY_MAX_S)


func _on_rewarded_loaded(info: AdInfo, response: ResponseInfo) -> void:
	_loading_r = false
	_load_retries_r = 0
	_loaded_r_id = info.get_ad_id()
	_capture_response("R", response)
	event("rewarded_loaded")
	changed.emit()


func _on_rewarded_load_failed(_info: AdInfo, error: LoadAdError) -> void:
	_last_error = "recompensado: %d %s" % [error.get_code(), error.get_message()]
	_capture_response("R", error.get_response_info())
	event("rewarded_load_failed")
	_loading_r = false
	_load_retries_r += 1
	get_tree().create_timer(_retry_delay(_load_retries_r)).timeout.connect(_load_rewarded)
	changed.emit()


# ---------------------------------------------------------------- mostrar y cerrar

func _on_interstitial_shown(info: AdInfo) -> void:
	if not _after.is_valid() or info.get_ad_id() != _show_i_id:
		return
	_ad_open = true
	_since_ad = 0
	_last_ad_ms = Time.get_ticks_msec()
	event("interstitial_shown")


func _on_rewarded_shown(info: AdInfo) -> void:
	if not _rewarded_open or info.get_ad_id() != _show_r_id:
		return
	_ad_open = true
	event("rewarded_shown_" + _reward_placement)


func _on_interstitial_closed(info: AdInfo) -> void:
	if not _after.is_valid() or info.get_ad_id() != _show_i_id:
		return
	_last_ad_ms = Time.get_ticks_msec()
	event("interstitial_closed")
	# El siguiente intersticial está a 3 finales y 5 minutos: no se precarga otro ahora.
	_wanted_i = false
	_finish()


func _on_interstitial_show_failed(info: AdInfo, error: AdError) -> void:
	if not _after.is_valid() or info.get_ad_id() != _show_i_id:
		return
	_last_error = "mostrar intersticial: %d %s" % [error.get_code(), error.get_message()]
	event("interstitial_show_failed")
	_admob.remove_interstitial_ad(_show_i_id)
	_wanted_i = false
	_finish()


## Cierra la pausa publicitaria y deja continuar a quien la pidió (una sola vez).
func _finish() -> void:
	_ad_open = false
	_show_i_id = ""
	_show_generation += 1
	var done: Callable = _after
	_after = Callable()
	if done.is_valid():
		done.call()


func _on_reward_earned(info: AdInfo, _reward: RewardItem) -> void:
	if not _rewarded_open or info.get_ad_id() != _show_r_id:
		return
	_earned = true
	if _reward_closed:
		_end_rewarded(true)


func _on_rewarded_closed(info: AdInfo) -> void:
	if not _rewarded_open or info.get_ad_id() != _show_r_id:
		return
	_last_ad_ms = Time.get_ticks_msec()
	_reward_closed = true
	if _earned:
		_end_rewarded(true)
	else:
		# La mediación puede entregar el premio después del cierre. Espera breve y acotada.
		var generation: int = _show_generation
		get_tree().create_timer(1.5, true, false, true).timeout.connect(func() -> void:
			if generation == _show_generation and _rewarded_open:
				_end_rewarded(_earned))


func _on_rewarded_show_failed(info: AdInfo, error: AdError) -> void:
	if not _rewarded_open or info.get_ad_id() != _show_r_id:
		return
	_last_error = "mostrar recompensado: %d %s" % [error.get_code(), error.get_message()]
	_admob.remove_rewarded_ad(_show_r_id)
	_end_rewarded(false)


func _end_rewarded(granted: bool) -> void:
	if not _rewarded_open:
		return
	_rewarded_open = false
	_ad_open = false
	_reward_closed = false
	_earned = false
	_show_generation += 1
	_show_r_id = ""
	var done: Callable = _reward_callback
	var placement: String = _reward_placement
	_reward_callback = Callable()
	_reward_placement = ""
	event(("rewarded_completed_" if granted else "rewarded_failed_") + placement)
	# Sin recarga inmediata: el próximo recompensado se pide cuando haya otra oferta en pantalla.
	_wanted_r = false
	if done.is_valid():
		done.call(granted)
	elif placement == "premium_mission":
		rewarded_result.emit(granted)
	changed.emit()
