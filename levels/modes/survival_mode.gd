class_name SurvivalMode
extends GameMode
## Supervivencia: oleadas sin fin que crecen poco a poco. Termina cuando destruyen al jugador.

const MAX_ALIVE_LIMIT: int = 7
const WAVE_PAUSE: float = 4.0
const SPAWN_MIN: float = 80.0
const SPAWN_MAX: float = 150.0
## El blindaje solo se repara tras cada tercera oleada (la de la fase de la batería): entre
## medias hay que aguantar con lo que quede.
const REPAIR_EVERY: int = 3
const REPAIR_AMOUNT: float = 70.0
## Desde esta oleada la amenaza crece más deprisa (un punto por oleada en vez de medio) y los
## tanques pesados salen en grupo.
const HARD_FROM_WAVE: int = 9
## Cada WEATHER_EVERY oleadas cambia el tiempo.
const WEATHER_EVERY: int = 3
## Cada tantas oleadas las tripulaciones enemigas apuntan mejor y recargan antes.
const SKILL_EVERY: int = 5
const SKILL_AIM: float = 0.92
const SKILL_RELOAD: float = 0.93
const SKILL_AIM_FLOOR: float = 0.55
const SKILL_RELOAD_FLOOR: float = 0.7
const WAVE_BONUS: int = 250

var wave: int = 0
var alive: int = 0

var _pending: Array[TankStats] = []
var _pause: float = 2.0
var _wave_active: bool = false
var _seen_types: Dictionary = {}
var _intro_queue: Array[TankStats] = []
var _intro_timer: float = 0.0

## Fase aérea: cada AIR_EVERY oleadas (tras la 3, la 6, la 9…) el jugador pasa a una batería
## antiaérea de su bando y tiene AIR_PHASE_TIME segundos para derribar aviones. No entra de
## golpe: tras el «oleada superada» hay AIR_WARNING segundos de respiro. Con AIR_GOAL derribos
## se repone el bombardeo; si no pasa ni un avión, además un misil.
const AIR_PHASE_TIME: float = 28.0
const AIR_EVERY: int = 3
const AIR_WARNING: float = 3.5
const AIR_GOAL: int = 3
## Los aviones de esta fase van más deprisa que los de paso (no hay cámara lenta).
const AIR_PACE: float = 1.6
const AIR_SPAWN_GAP: float = 2.6
## El cañón gira 90º a cada lado del centro del arco, y los aviones entran dentro de ±65º.
const AIR_ARC_HALF: float = PI * 0.5
const AIR_ENTRY_SPREAD: float = deg_to_rad(65.0)
var _air_warning: float = -1.0
var _battery: AaBattery
var _air_kills: int = 0
var _air_total: int = 0
var air_phase: bool = false
var _air_left: float = 0.0
var _air_spawn_timer: float = 0.0
var _air_spawned: int = 0

## --- Supervivencia Puerto (prototipo, rama feature/supervivencia-puerto) ---
## Ciudad/puerto con estación, buque de guerra en la rada que bombardea desde la oleada
## NAVAL_FROM_WAVE, averías por módulos con salida a pie a por la pieza, jefe cada
## BOSS_EVERY oleadas y cines cortos al aparecer cada amenaza nueva.
const NAVAL_FROM_WAVE: int = 2
const BOSS_EVERY: int = 5
const BREAKDOWN_FROM_WAVE: int = 3
const BREAKDOWN_MIN_HIT: float = 10.0
const MODULES: Array[String] = ["oruga", "torreta", "motor"]
const MODULE_WARN: Dictionary = {
	"oruga": "¡ORUGA DAÑADA! OTRO IMPACTO Y TE QUEDAS SIN MOVERTE",
	"torreta": "¡TORRETA DAÑADA! OTRO IMPACTO Y GIRARÁ MUY LENTA",
	"motor": "¡MOTOR TOCADO! OTRO IMPACTO Y PERDERÁS VELOCIDAD",
}
const MODULE_BROKEN: Dictionary = {
	"oruga": "ORUGA DESTRUIDA — BAJA A POR UNA PIEZA",
	"torreta": "TORRETA AVERIADA — BAJA A POR UNA PIEZA",
	"motor": "MOTOR AVERIADO — BAJA A POR UNA PIEZA",
}
const BOSS_NAMES: Array[String] = ["EL MARTILLO", "LA BESTIA", "EL COLOSO", "EL VERDUGO"]

var _ship: Ship
var _ship_silenced_until: float = 0.0
var _ship_health_mark: float = 1.0
var _naval_timer: float = 6.0
var _naval_seen: bool = false
var _boss: Tank
var _boss_wave: int = 0
var _module_warned: String = ""
var _module_warned_at: float = -100.0
var _module_broken: String = ""
var _breakdown_wave: int = -1
var _clock: float = 0.0
var _parts: Node3D
var _on_foot: bool = false
var _carrying: bool = false
var _runner: CharacterBody3D
var _runner_cam: Camera3D
var _runner_yaw: float = 0.0
var _foot_left: float = 0.0
var _foot_retry: bool = false
var _breath: AudioStreamPlayer
var _stride: float = 0.0
var _exertion: float = 0.0
const FOOT_PHASE_TIME: float = 90.0
## Fase del convoy: cada 4 oleadas el tren de suministros cruza el puerto y el jugador
## dispara la ametralladora/antiaérea de un vagón a los aviones que lo atacan.
const CONVOY_EVERY: int = 4
const CONVOY_TIME: float = 30.0
var convoy_phase: bool = false
## Cita del convoy (Pablo): se anuncia, el jugador conduce con su tanque al
## punto marcado en el radar y al llegar empieza la ametralladora. Durante el
## desplazamiento hay alto el fuego (enemigos congelados, sin salvas ni
## aviación, tanque invulnerable y desarmado): que no le maten yendo.
var _convoy_rendezvous: bool = false
var _convoy_mark: Node3D
var _convoy_remind: float = 0.0
const CONVOY_MEET_Z: float = 82.0
const CONVOY_MEET_RADIUS: float = 17.0
var _convoy: RailConvoy
var _convoy_left: float = 0.0
var _convoy_kills: int = 0
var _convoy_spawn_timer: float = 0.0
var _convoy_spawned: int = 0
var _ship_respawn_at: float = -1.0
var _ship_count: int = 0
var _convoy_tanks: Array[Tank] = []
var _convoy_tank_total: int = 0
var _convoy_tanks_spawned: int = 0
var _foot_runs: int = 0
var _foot_variant: String = "reloj"
var _hangar: Node3D
var _hangar_lights: Array[SpotLight3D] = []
var _detection: float = 0.0
var _detection_grace: float = 0.0
var _foot_warned_10: bool = false
var _foot_warned_5: bool = false
var _night: bool = false
var _day_sky: Dictionary = {}
var _night_left: float = -1.0
var _dawn_phase: float = -1.0
const NIGHT_TIME: float = 120.0
const DAWN_TIME: float = 180.0
## Secuencia del hangar (Pablo): atardece al bajar, anochece al coger la pieza,
## escape sigiloso de la zona esquivando los focos y vuelta al tanque.
var _dusk: bool = false
var _escaping: bool = false
var _escaped: bool = false
var _escape_mark: Node3D
var _headlights: bool = false
var _continue_used: bool = false
var _revive_grace: float = 0.0
var _defeat_pose := Transform3D.IDENTITY
var _sky_from: Dictionary = {}
var _sky_to: Dictionary = {}
var _sky_t: float = 1.0
var _sky_dur: float = 1.0
var _decor: Node3D
var _tower_lights: Array[Node3D] = []
var _night_glows: Array[Node3D] = []
var _hud: Hud
var _touch: TouchControls
var _input: PlayerInputSource
var _radar: Radar
var _parts_button: HudIcon
var _repair_bar: ProgressBar
var _repair_label: Label
var _entry_cine_done: bool = false
## Alto el fuego desde que aparece el botón de bajar (feedback de Pablo): los
## ataques cesan en cuanto se ofrece bajar a por la pieza, no solo al bajar.
var _ceasefire: bool = false
var _repairing: bool = false
var _repair_progress: float = 0.0
const REPAIR_TIME: float = 3.0
## Objetivos secundarios repartidos por el mapa (feedback de Pablo): dos activos
## a la vez en puntos alejados, con recompensa, para recorrer todo el campo.
var _side_objectives: Array[Destructible] = []
var _side_spawn_at: float = 0.0
var _side_count: int = 0
const SIDE_MAX: int = 2
const SIDE_KINDS: Array[String] = ["combustible", "bateria", "camiones", "torre", "posicion"]
const SIDE_NAMES: Dictionary = {
	"combustible": "DEPÓSITO DE COMBUSTIBLE",
	"bateria": "BATERÍA COSTERA",
	"camiones": "CAMIONES DE SUMINISTRO",
	"torre": "TORRE DE VIGILANCIA ENEMIGA",
	"posicion": "POSICIÓN ATRINCHERADA",
}


func bind_ui(hud: Hud, touch: TouchControls, radar: Radar, input: PlayerInputSource) -> void:
	_hud = hud
	_touch = touch
	_radar = radar
	_input = input
	_parts_button = HudIcon.create(HudIcon.Kind.WRENCH)
	_parts_button.text = "    " + Loc.t("BAJAR A POR LA PIEZA")
	_parts_button.add_theme_font_size_override("font_size", 24)
	_parts_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_parts_button.offset_left = -190.0
	_parts_button.offset_right = 190.0
	_parts_button.offset_top = -150.0
	_parts_button.offset_bottom = -82.0
	_parts_button.hide()
	hud.get_parent().add_child(_parts_button)
	touch.exclusions.append(_parts_button)
	_parts_button.pressed.connect(_go_on_foot)
	# Barra verde de reparación al volver con la pieza junto al tanque.
	_repair_label = Label.new()
	_repair_label.text = Loc.t("REPARANDO…")
	_repair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_repair_label.add_theme_font_size_override("font_size", 26)
	_repair_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6))
	_repair_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_repair_label.add_theme_constant_override("outline_size", 8)
	_repair_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_repair_label.offset_left = -220.0
	_repair_label.offset_right = 220.0
	_repair_label.offset_top = -205.0
	_repair_label.offset_bottom = -168.0
	_repair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_repair_label.hide()
	hud.get_parent().add_child(_repair_label)
	_repair_bar = ProgressBar.new()
	_repair_bar.min_value = 0.0
	_repair_bar.max_value = 1.0
	_repair_bar.value = 0.0
	_repair_bar.show_percentage = false
	_repair_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_repair_bar.offset_left = -220.0
	_repair_bar.offset_right = 220.0
	_repair_bar.offset_top = -162.0
	_repair_bar.offset_bottom = -132.0
	_repair_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.08, 0.05, 0.85)
	bar_bg.set_corner_radius_all(8)
	bar_bg.set_border_width_all(2)
	bar_bg.border_color = Color(0.55, 1.0, 0.6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.25, 0.95, 0.35)
	bar_fill.set_corner_radius_all(8)
	_repair_bar.add_theme_stylebox_override("background", bar_bg)
	_repair_bar.add_theme_stylebox_override("fill", bar_fill)
	_repair_bar.hide()
	hud.get_parent().add_child(_repair_bar)


func map_layout() -> String:
	# Prototipo Puerto: siempre ciudad/puerto con estación, en los tres frentes.
	return "puerto"


func start(player_tank: Tank, world_root: Node3D) -> void:
	await super.start(player_tank, world_root)
	player.damaged.connect(_on_player_damaged)
	_place_warship()
	_build_port_decor()
	message.emit(Loc.t("SUPERVIVENCIA PUERTO — AGUANTA LAS OLEADAS"), false)


func backdrop() -> Dictionary:
	# El mar siempre al norte: ahí fondea el buque de guerra.
	return {"backdrop": {"sea": "n", "sea_extras": [], "smoke": 2, "quay": true}}


func raids_active() -> bool:
	# Sin bombardeos aéreos durante las fases separadas: a pie, antiaérea y convoy.
	# (GameMode._physics_process los lanzaba aunque la oleada estuviera en pausa.)
	return wave >= 2 and not air_phase and not _on_foot and not convoy_phase and not _convoy_rendezvous and not _ceasefire


func strafes_active() -> bool:
	return wave >= 3 and not air_phase and not _on_foot and not convoy_phase and not _convoy_rendezvous and not _ceasefire


func _status_normal() -> String:
	return Loc.t("PUNTOS %d   OLEADA %d   ENEMIGOS %d") % [score, wave, alive]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _on_foot and not is_over:
		_update_on_foot(delta)


func _process(delta: float) -> void:
	_clock += delta
	_update_port_crane()
	_update_sky(delta)
	_update_dawn(delta)
	if _revive_grace > 0.0:
		_revive_grace = maxf(_revive_grace - delta, 0.0)
		if _revive_grace == 0.0 and not _ceasefire and not _on_foot:
			player.health.invulnerable = false
	if _night:
		_update_tower_lights()
	if _on_foot and not is_over:
		# Fase a pie separada (como la antiaérea): oleada y buque en pausa, sin fuego al tanque.
		# Alto el fuego reimpuesto cada fotograma: ningún enemigo que aparezca o se
		# reactive por otro sistema puede disparar al tanque vacío.
		_freeze_enemies(true)
		_foot_left -= delta
		if _foot_left <= 10.0 and not _foot_warned_10:
			_foot_warned_10 = true
			message.emit(Loc.t("¡QUEDAN 10 SEGUNDOS A PIE!"), true)
		if _foot_left <= 5.0 and not _foot_warned_5:
			_foot_warned_5 = true
			message.emit(Loc.t("¡QUEDAN 5 SEGUNDOS A PIE!"), true)
		if _foot_left <= 0.0:
			_foot_timeout()
		return
	_update_naval(delta)
	_update_side_objectives()
	if _parts_button != null:
		_parts_button.visible = _module_broken != "" and not _on_foot and not air_phase and not convoy_phase and not _convoy_rendezvous and not is_over
	if _ceasefire and not _on_foot and not is_over:
		# Botón de bajar en pantalla: alto el fuego reimpuesto cada fotograma y
		# oleada en pausa hasta que repare (o vuelva sin reparar y lo intente otra vez).
		_freeze_enemies(true)
		return
	if is_over:
		if air_phase:
			_end_air_phase()
		return
	if convoy_phase:
		_update_convoy_phase(delta)
		return
	if _convoy_rendezvous:
		_update_convoy_rendezvous(delta)
		return
	if air_phase:
		_update_air_phase(delta)
		return
	if _air_warning >= 0.0:
		_air_warning -= delta
		if _air_warning < 0.0:
			_air_warning = -1.0
			_start_air_phase()
		return
	if not _wave_active:
		_pause -= delta
		if _pause <= 0.0:
			_begin_wave()
		return
	_intro_timer -= delta
	if _intro_timer <= 0.0 and not _intro_queue.is_empty():
		var stats: TankStats = _intro_queue.pop_front()
		message.emit(Loc.t("NUEVO ENEMIGO: %s — %s") % [stats.display_name, Loc.t(stats.description)], true)
		_intro_timer = 4.0
	while alive < max_alive() and not _pending.is_empty():
		_spawn(_pending.pop_back())
	if alive == 0 and _pending.is_empty():
		_end_wave()


## Enemigos simultáneos: 2 al principio, sube de uno en uno cada 3 oleadas (7 desde la 16).
func max_alive() -> int:
	return mini(2 + (wave - 1) / 3, MAX_ALIVE_LIMIT)


## Presupuesto de amenaza que crece despacio al principio (2, 3, 3, 4, 4, 5...) y más deprisa
## desde la oleada HARD_FROM_WAVE.
func wave_budget(n: int) -> int:
	var budget: int = 2 + n / 2
	if n > HARD_FROM_WAVE:
		budget += (n - HARD_FROM_WAVE + 1) / 2
	return budget


## Factor de pericia de las tripulaciones enemigas en la oleada `n` (1 = las de siempre).
static func skill_tier(n: int) -> int:
	return n / SKILL_EVERY


func wave_composition(n: int) -> Array[TankStats]:
	var list: Array[TankStats] = []
	# El mismo sorteo por oleada, independiente del tiempo de juego y los efectos gráficos.
	var rng: RandomNumberGenerator = null
	if ServiceRecord.challenge > 0:
		rng = RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(ServiceRecord.challenge, n))
	var budget: int = wave_budget(n)
	var pool: Array[TankStats] = roster(ENEMY_TEAM)
	# El tipo recién desbloqueado aparece siempre en su primera oleada.
	for stats in pool:
		if stats.unlock_wave == n and stats.cost <= budget:
			list.append(stats)
			budget -= stats.cost
	while budget > 0:
		var options: Array[TankStats] = []
		var weights: Array[float] = []
		for stats in pool:
			if stats.unlock_wave <= n and stats.cost <= budget:
				options.append(stats)
				weights.append(1.0 + float(stats.unlock_wave) / 4.0)
		if options.is_empty():
			break
		var pick: TankStats = options[_weighted_index(weights, rng)]
		list.append(pick)
		budget -= pick.cost
	# Dificultad: en fácil sale uno menos; en difícil e inferno, uno o dos más por oleada.
	var extra: int = GameSettings.batch_extra()
	if extra < 0 and list.size() > 1:
		list.pop_back()
	for i in maxi(extra, 0):
		var unlocked: Array[TankStats] = pool.filter(func(s: TankStats) -> bool: return s.unlock_wave <= n)
		if not unlocked.is_empty():
			list.append(unlocked.pick_random() if rng == null else unlocked[rng.randi_range(0, unlocked.size() - 1)])
	if rng == null:
		list.shuffle()
	else:
		for i in range(list.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := list[i]
			list[i] = list[j]
			list[j] = tmp
	return list


func _weighted_index(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var total: float = 0.0
	for w in weights:
		total += w
	var roll: float = (randf() if rng == null else rng.randf()) * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return weights.size() - 1


func _begin_wave() -> void:
	wave += 1
	_pending = wave_composition(wave)
	for stats in _pending:
		if not _seen_types.has(stats.id):
			_seen_types[stats.id] = true
			_intro_queue.append(stats)
	_intro_timer = 3.0
	_wave_active = true
	_change_weather()
	message.emit(Loc.t("OLEADA %d — %d ENEMIGOS") % [wave, _pending.size()], true)
	get_tree().call_group(&"voice", &"say", "wave_start", VoiceManager.Priority.HIGH)
	if wave == NAVAL_FROM_WAVE:
		_naval_timer = 6.0
		message.emit(Loc.t("EL BUQUE DE LA RADA EMPIEZA A BOMBARDEAR: ATENTO A LAS ZONAS ROJAS"), true)
	if wave == 1 and not _entry_cine_done and _ship != null:
		_entry_cine_done = true
		_play_cine( _ship, Loc.t("SUPERVIVENCIA PUERTO"),
			Loc.t("Ciudad, estación y un buque enemigo en la rada"), 3.6)
	if wave % BOSS_EVERY == 0:
		_spawn_boss()


## Cada WEATHER_EVERY oleadas (la 4, la 7, la 10…) cambia el tiempo, a otro de los del frente.
## Si el jugador eligió un clima concreto en el menú, se respeta.
func _change_weather() -> void:
	if _night or _dusk:
		return
	if ServiceRecord.challenge > 0 or wave < 2 or (wave - 1) % WEATHER_EVERY != 0 or GameSession.chosen_weather(GameSession.front) >= 0:
		return
	var weather: Weather = get_tree().get_first_node_in_group(&"weather") as Weather
	if weather == null:
		return
	var options: Array[int] = []
	for kind in Fronts.weathers(GameSession.front):
		if kind != weather.kind and kind not in options:
			options.append(kind)
	if options.is_empty():
		return
	var next: int = options[randi() % options.size()]
	weather.transition_to(next)
	# El aviso sale cuando ya ha pasado el aviso de la oleada.
	get_tree().create_timer(3.2).timeout.connect(func() -> void:
		if not is_over and not air_phase:
			message.emit(Loc.t("CAMBIA EL TIEMPO: %s") % Weather.name_of(next, GameSession.front), false))


func _end_wave() -> void:
	_wave_active = false
	_pause = WAVE_PAUSE
	score += WAVE_BONUS
	GameSession.record_wave(wave)
	if wave % REPAIR_EVERY == 0:
		player.health.heal(REPAIR_AMOUNT)
		message.emit(Loc.t("OLEADA %d SUPERADA  +%d  BLINDAJE REPARADO") % [wave, WAVE_BONUS], false)
	else:
		message.emit(Loc.t("OLEADA %d SUPERADA  +%d") % [wave, WAVE_BONUS], false)
	get_tree().call_group(&"voice", &"say", "wave_clear", VoiceManager.Priority.HIGH)
	if wave % CONVOY_EVERY == 0 and not _on_foot:
		_begin_convoy_rendezvous()
	elif wave % AIR_EVERY == 0 and not _on_foot:
		_air_warning = AIR_WARNING
	# Cada 4 oleadas se repone el arsenal especial.
	if wave % 4 == 0:
		missiles = 2
		strikes = 1
		message.emit(Loc.t("ARSENAL REPUESTO: 2 MISILES Y 1 BOMBARDEO"), false)


func _start_air_phase() -> void:
	# Alto el fuego al cambiar de fase: una salva en curso que coincida con el fin
	# de la oleada no debe caer sobre el tanque vacío ya en la batería (avería +
	# cine robaban la cámara y la pantalla se quedaba en la vista del tanque).
	_cancel_incoming_fire()
	_naval_timer = maxf(_naval_timer, 6.0)
	air_phase = true
	_air_left = AIR_PHASE_TIME
	# Los primeros aviones llegan cuando la vista ya está en la batería.
	_air_spawn_timer = AaBattery.MOVE_IN + 0.6
	_air_spawned = 0
	_air_kills = 0
	_air_total = mini(5 + wave / 3, 9)
	if _battery == null or not is_instance_valid(_battery):
		_battery = _emplace_battery()
	player.aim_lock = null
	player.set_binoculars(false)
	# Un semicírculo mirando al centro del mapa; los aviones entran por ahí.
	_battery.arc_half = AIR_ARC_HALF
	_battery.man(player, player.camera, Vector3.ZERO)
	message.emit(Loc.t("¡ATAQUE AÉREO! A LA BATERÍA: DERRIBA %d AVIONES Y REPÓN EL BOMBARDEO") % AIR_GOAL, true)
	get_tree().call_group(&"voice", &"say", "air_phase", VoiceManager.Priority.CRITICAL)


## Monta la batería antiaérea del bando del jugador en un sitio despejado cerca de su tanque:
## llano, fuera del agua y sin nada encima. Se queda ahí el resto de la partida.
func _emplace_battery() -> AaBattery:
	var battery := AaBattery.make(player.stats.nation)
	battery.name = "AaBattery"
	var here := Vector2(player.global_position.x, player.global_position.z)
	var spot: Vector2 = here + Vector2(0.0, 16.0)
	var found: bool = false
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var probe := CylinderShape3D.new()
	probe.radius = AaBattery.RADIUS + 2.0
	probe.height = 2.4
	for ring: float in [28.0, 38.0, 50.0, 64.0, 80.0, 100.0]:
		for step in 12:
			var angle: float = TAU * step / 12.0 + ring
			var at: Vector2 = here + Vector2(cos(angle), sin(angle)) * ring
			if absf(at.x) > 176.0 or absf(at.y) > 176.0 or not is_free_point.call(at):
				continue
			if Water.deep_at(at.x, at.y, 8.0) or Water.drag_at(at.x, at.y) < 1.0 or Backdrop.in_sea(at.x, at.y):
				continue
			var bumpy: bool = false
			for corner: Vector2 in [Vector2.ZERO, Vector2(5.0, 0.0), Vector2(-5.0, 0.0), Vector2(0.0, 5.0), Vector2(0.0, -5.0)]:
				if absf(Terrain.height(at.x + corner.x, at.y + corner.y)) > 0.25:
					bumpy = true
			if bumpy:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = probe
			query.transform = Transform3D(Basis(), Vector3(at.x, 1.9, at.y))
			query.collision_mask = 1 | 2
			if not space.intersect_shape(query, 1).is_empty():
				continue
			spot = at
			found = true
			break
		if found:
			break
	battery.position = Vector3(spot.x, 0.0, spot.y)
	battery.rotation.y = randf() * TAU
	world.add_child(battery)
	return battery


func _update_air_phase(delta: float) -> void:
	_air_left -= delta
	if _air_left <= 0.0:
		_end_air_phase()
		return
	_air_spawn_timer -= delta
	if _air_spawn_timer <= 0.0 and _air_spawned < _air_total:
		_air_spawn_timer = AIR_SPAWN_GAP
		_air_spawned += 1
		var kind: int = AirTarget.Kind.FIGHTER
		if _air_spawned % 3 == 0:
			kind = AirTarget.Kind.ATTACK
		elif _air_spawned == 2:
			kind = AirTarget.Kind.BOMBER
		AirTarget.spawn(world, kind, _battery.global_position, AIR_PACE, _battery.arc_center, AIR_ENTRY_SPREAD)
	elif _air_spawned >= _air_total and _air_spawn_timer < -1.5 and get_tree().get_nodes_in_group(&"air_targets").is_empty():
		# Ya han pasado (o caído) todos: no hace falta esperar al reloj.
		_end_air_phase()


## Un avión derribado. En la batería cuenta para el objetivo de la fase; fuera de ella (los
## ataques aéreos sueltos) da el premio de siempre.
func air_reward(where: Vector3) -> void:
	if convoy_phase:
		score += 200
		_convoy_kills += 1
		message.emit(Loc.t("AVIÓN DERRIBADO DESDE EL CONVOY  %d") % _convoy_kills, false)
		return
	if not air_phase:
		super.air_reward(where)
		return
	score += 200
	_air_kills += 1
	get_tree().call_group(&"voice", &"say", "shot_down", VoiceManager.Priority.HIGH)
	if _air_kills == AIR_GOAL:
		strikes = maxi(strikes, 1)
		message.emit(Loc.t("¡%d AVIONES DERRIBADOS! BOMBARDEO REPUESTO") % _air_kills, true)
	elif _air_kills == _air_total:
		missiles += 1
		message.emit(Loc.t("¡NO HA PASADO NI UNO! +1 MISIL"), true)
	else:
		message.emit(Loc.t("AVIÓN DERRIBADO  %d / %d") % [_air_kills, AIR_GOAL if _air_kills < AIR_GOAL else _air_total], false)


func air_seconds_left() -> float:
	return maxf(_air_left, 0.0)


func _end_air_phase() -> void:
	air_phase = false
	if _battery != null and is_instance_valid(_battery):
		_battery.leave()
	for node in get_tree().get_nodes_in_group(&"air_targets"):
		(node as AirTarget).leave()
	if not is_over:
		if _air_kills >= AIR_GOAL:
			message.emit(Loc.t("CIELO DESPEJADO — VUELVES AL TANQUE CON EL BOMBARDEO REPUESTO"), false)
		else:
			message.emit(Loc.t("CIELO DESPEJADO — VUELVES AL TANQUE"), false)
		get_tree().call_group(&"voice", &"say", "air_clear", VoiceManager.Priority.NORMAL)


# ---------------------------------------------------------------- fase del convoy

## Tanques ligeros extra que atacan el convoy, al margen de los de la oleada
## (feedback de Pablo: más todavía, para que sea divertido): 10 la primera vez
## y cuatro más cada convoy (oleadas 4, 8, 12…: 10, 14, 18, 22, 26 con tope).
func convoy_tank_total() -> int:
	return mini(10 + 4 * maxi(wave / CONVOY_EVERY - 1, 0), 26)


## X de la vía norte-sur montada por el trazado puerto: el convoy corre sobre
## ella, no atravesando edificios (feedback de Pablo).
func _rail_x() -> float:
	if world != null:
		var line: float = float(world.get("rail_line"))
		if line != INF and not bool(world.get("rail_ew")):
			return line
	return RailConvoy.RAIL_X


const CONVOY_DEST_Z: float = -125.0


## Anuncia la misión del convoy y marca el punto de encuentro junto a la vía:
## el jugador va con su tanque hasta allí (radar + flechita) y al llegar
## empieza automáticamente la parte de la ametralladora.
func _begin_convoy_rendezvous() -> void:
	if _convoy_rendezvous or convoy_phase or is_over:
		return
	_convoy_rendezvous = true
	_convoy_remind = 22.0
	_cancel_incoming_fire()
	_naval_timer = maxf(_naval_timer, 6.0)
	_freeze_enemies(true)
	player.health.invulnerable = true
	player.trigger_held = false
	player.weapon.authorized = false
	_convoy_mark = Node3D.new()
	_convoy_mark.name = "CitaConvoy"
	# Punto junto a la vía, a la altura del jugador si puede ser: conducir
	# hasta la cita no debe ser cruzar el mapa entero.
	var meet := Vector3(_rail_x() + 13.0, 0.0,
		clampf(player.global_position.z, -20.0, CONVOY_MEET_Z))
	meet.y = Terrain.height(meet.x, meet.z)
	_convoy_mark.position = meet
	_convoy_mark.add_to_group(&"radar_marks")
	_convoy_mark.set_meta("radar_color", Color(0.35, 1.0, 0.45))
	_convoy_mark.set_meta("radar_shape", "diamond")
	_convoy_mark.set_meta("radar_blink", true)
	world.add_child(_convoy_mark)
	# Anillo verde en el suelo y columna discreta: se ve dónde hay que llegar.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = CONVOY_MEET_RADIUS - 0.7
	torus.outer_radius = CONVOY_MEET_RADIUS
	torus.rings = 40
	torus.ring_segments = 6
	ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.35, 1.0, 0.45, 0.75)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.25
	_convoy_mark.add_child(ring)
	var beacon := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 0.8
	column.bottom_radius = 1.6
	column.height = 30.0
	column.radial_segments = 10
	beacon.mesh = column
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.35, 1.0, 0.45, 0.22)
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.no_depth_test = true
	beacon.material_override = beacon_mat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.position.y = 15.0
	_convoy_mark.add_child(beacon)
	message_timed.emit(Loc.t("MISIÓN: VE CON EL TANQUE HASTA EL CONVOY Y USA SU AMETRALLADORA"), true, 7.0)


func _update_convoy_rendezvous(delta: float) -> void:
	# Alto el fuego reimpuesto cada fotograma mientras conduce a la cita.
	_freeze_enemies(true)
	if _convoy_mark == null or not is_instance_valid(_convoy_mark):
		_convoy_rendezvous = false
		return
	_convoy_remind -= delta
	if _convoy_remind <= 0.0:
		_convoy_remind = 22.0
		message_timed.emit(Loc.t("VE CON EL TANQUE HASTA EL CONVOY Y USA SU AMETRALLADORA"), true, 6.0)
	var flat := Vector2(player.global_position.x - _convoy_mark.global_position.x,
		player.global_position.z - _convoy_mark.global_position.z)
	if flat.length() <= CONVOY_MEET_RADIUS:
		_convoy_rendezvous = false
		_convoy_mark.queue_free()
		_convoy_mark = null
		_start_convoy_phase()


func _start_convoy_phase() -> void:
	# Como en la antiaérea: nada de salvas cayendo sobre el tanque vacío ni cines
	# robando la cámara de la ametralladora del vagón.
	_cancel_incoming_fire()
	_naval_timer = maxf(_naval_timer, 6.0)
	convoy_phase = true
	_convoy_left = 75.0
	_convoy_kills = 0
	_convoy_spawned = 0
	_convoy_tanks_spawned = 0
	_convoy_tank_total = convoy_tank_total()
	_convoy_tanks.clear()
	_convoy_spawn_timer = 1.5
	player.aim_lock = null
	player.set_binoculars(false)
	player.health.invulnerable = true
	_freeze_enemies(true)
	_convoy = RailConvoy.new()
	_convoy.name = "ConvoyPuerto"
	_convoy.position = Vector3(_rail_x(), 0.0, 105.0)
	_convoy.speed_scale = 1.7
	world.add_child(_convoy)
	_convoy.moving = true
	if _convoy.battery != null:
		_convoy.battery.arc_half = PI
		_convoy.battery.man(player, player.camera, Vector3(_rail_x(), 0.0, -120.0))
	message.emit(Loc.t("¡EL CONVOY CRUZA EL PUERTO! A LA AMETRALLADORA: %d TANQUES LO ATACAN") % _convoy_tank_total, true)


func _update_convoy_phase(delta: float) -> void:
	_convoy_left -= delta
	if _convoy == null or not is_instance_valid(_convoy):
		_end_convoy_phase()
		return
	# El convoy puede ser destruido (feedback de Pablo) y la fase termina al
	# llegar a destino: en ambos casos los enemigos extra desaparecen.
	if _convoy.integrity <= 0.0:
		_end_convoy_phase("destruido")
		return
	if _convoy.position.z <= CONVOY_DEST_Z:
		_end_convoy_phase("destino")
		return
	if _convoy_left <= 0.0:
		_end_convoy_phase("destino")
		return
	_convoy_spawn_timer -= delta
	if _convoy_spawn_timer <= 0.0 and _convoy_tanks_spawned < _convoy_tank_total:
		_convoy_spawn_timer = 1.8
		_spawn_convoy_tank()
	# Algún avión de vez en cuando, pero el foco son los tanques.
	if _convoy_spawned < 3 and _convoy_left < CONVOY_TIME - 6.0 * float(_convoy_spawned + 1):
		_convoy_spawned += 1
		AirTarget.spawn(world, AirTarget.Kind.ATTACK, _convoy.global_position + Vector3(0.0, 0.0, 20.0), 1.35, 0.0, deg_to_rad(80.0))


## Tanque emboscado junto a la vía que ataca el convoy (brain.train_target, como la
## escolta de campaña). Blindaje reducido: la ametralladora del vagón lo funde en
## unos segundos de fuego concentrado y se nota cada impacto.
func _spawn_convoy_tank() -> void:
	_convoy_tanks_spawned += 1
	var pool: Array[TankStats] = roster(ENEMY_TEAM)
	if pool.is_empty():
		return
	var light: Array[TankStats] = pool.filter(func(s: TankStats) -> bool: return s.cost <= 2)
	if light.is_empty():
		light = pool.filter(func(s: TankStats) -> bool: return s.unlock_wave <= maxi(wave, 4))
	var stats: TankStats = (light if not light.is_empty() else pool).pick_random().duplicate()
	stats.max_armor *= 0.45
	stats.damage *= 0.7
	stats.max_speed = maxf(stats.max_speed, 13.0)
	var side: float = 1.0 if _convoy_tanks_spawned % 2 == 0 else -1.0
	var at := Vector2(_rail_x() + side * randf_range(30.0, 48.0),
		clampf(_convoy.global_position.z - randf_range(45.0, 90.0), -175.0, 175.0))
	for attempt in 12:
		if fits(at, 4.5) and absf(at.x - _rail_x()) > 12.0:
			break
		at = Vector2(_rail_x() + side * randf_range(28.0, 55.0),
			clampf(_convoy.global_position.z - randf_range(35.0, 100.0), -175.0, 175.0))
	var tank := spawn_tank(stats, ENEMY_TEAM, at, yaw_towards(at, Vector2(_rail_x(), _convoy.global_position.z)))
	tank.weapon.authorized = true
	var brain: Node = tank.get_node_or_null("AIBrain")
	if brain != null:
		brain.set("train_target", _convoy)
		brain.set("objective", _convoy.global_position + Vector3(side * 24.0, 0.0, 6.0))
	tank.add_to_group(&"radar_marks")
	tank.set_meta("radar_color", Color(1.0, 0.45, 0.15))
	tank.set_meta("radar_shape", "diamond")
	_convoy_tanks.append(tank)


func _end_convoy_phase(reason: String = "destino") -> void:
	if not convoy_phase and _convoy == null:
		return
	convoy_phase = false
	# Los enemigos extra de la fase desaparecen al terminar (feedback de Pablo):
	# no quedan sueltos para la oleada siguiente.
	for tank in _convoy_tanks:
		if is_instance_valid(tank) and not tank.is_destroyed:
			Explosion.spawn(world, tank.global_position + Vector3.UP, 0.9)
			tank.queue_free()
	_convoy_tanks.clear()
	if _convoy != null and is_instance_valid(_convoy):
		if reason == "destruido":
			Explosion.spawn(world, _convoy.global_position + Vector3(0.0, 2.0, 0.0), 3.2)
			Explosion.spawn(world, _convoy.global_position + Vector3(0.0, 2.0, 22.0), 2.4)
		if _convoy.battery != null:
			_convoy.battery.leave()
		_convoy.queue_free()
	_convoy = null
	for node in get_tree().get_nodes_in_group(&"air_targets"):
		(node as AirTarget).leave()
	if not _on_foot and not _ceasefire and not _convoy_rendezvous:
		player.health.invulnerable = false
		player.weapon.authorized = true
		_freeze_enemies(false)
	if not is_over:
		if reason == "destruido":
			message_timed.emit(Loc.t("¡CONVOY DESTRUIDO! SIN RECOMPENSA — VUELVES AL TANQUE"), true, 7.5)
		else:
			var heal: float = 25.0 + 15.0 * float(_convoy_kills)
			player.health.heal(heal)
			if _convoy_kills >= 3:
				strikes = maxi(strikes, 1)
			message_timed.emit(Loc.t("CONVOY A DESTINO: %d DESTRUIDOS, BLINDAJE +%d — VUELVES AL TANQUE") % [_convoy_kills, int(heal)], true, 7.5)


func objective_lines() -> Array[String]:
	var lines: Array[String] = []
	if _boss != null and is_instance_valid(_boss) and not _boss.is_destroyed:
		var frac: float = _boss.health.fraction()
		var blocks: String = ""
		for i in 12:
			blocks += "█" if float(i) / 12.0 < frac else "░"
		lines.append(Loc.t("JEFE %s  %s") % [_boss.stats.display_name, blocks])
	if _module_broken != "":
		lines.append(Loc.t(MODULE_BROKEN[_module_broken]) if not _on_foot else
			(Loc.t("VUELVE AL TANQUE CON LA PIEZA") if _carrying else Loc.t("COGE LA PIEZA MARCADA")))
	elif _module_warned != "":
		lines.append(Loc.t(MODULE_WARN[_module_warned]))
	if _ship != null and is_instance_valid(_ship) and not _ship.is_destroyed and wave >= NAVAL_FROM_WAVE:
		lines.append(Loc.t("BUQUE — TORRETAS %d/4 · PARTES %d/12")
			% [_ship.turrets_alive(), _ship.parts_alive()])
	if _convoy_rendezvous:
		lines.append(Loc.t("VE CON EL TANQUE HASTA EL CONVOY Y USA SU AMETRALLADORA"))
	for objective in _side_objectives:
		if is_instance_valid(objective) and not objective.is_destroyed:
			lines.append(Loc.t("OBJETIVO: %s — RECOMPENSA AL DESTRUIRLO") % Loc.t(objective.objective_name))
	return lines


func status_text() -> String:
	if _convoy_rendezvous and _convoy_mark != null and is_instance_valid(_convoy_mark):
		var dist: int = roundi(Vector2(player.global_position.x - _convoy_mark.global_position.x,
			player.global_position.z - _convoy_mark.global_position.z).length())
		return Loc.t("VE HASTA EL CONVOY   %d m") % dist
	if convoy_phase:
		return Loc.t("CONVOY %d%%   TANQUES %d / %d") % [ceili(_convoy.integrity) if _convoy != null and is_instance_valid(_convoy) else 0, _convoy_kills, _convoy_tank_total]
	if _on_foot:
		if _foot_variant == "hangar":
			var stage: String = Loc.t("ESCAPA DE LA ZONA DEL HANGAR") if _escaping and not _escaped else (Loc.t("VUELVE AL TANQUE") if _carrying else Loc.t("ATARDECE — INFÍLTRATE EN EL HANGAR"))
			return "%s   %s %d%%   %d s" % [stage, Loc.t("DETECCIÓN"), int(_detection * 100.0), ceili(maxf(_foot_left, 0.0))]
		if _repairing:
			return Loc.t("REPARANDO   %d%%   %d s") % [int(_repair_progress * 100.0), ceili(maxf(_foot_left, 0.0))]
		return Loc.t("TIENES %d s: %s") % [ceili(maxf(_foot_left, 0.0)), Loc.t("VUELVE AL TANQUE CON LA PIEZA") if _carrying else Loc.t("ENCUENTRA LAS PIEZAS")]
	if air_phase:
		return Loc.t("PUNTOS %d   OLEADA %d   AVIONES %d / %d   %d s") % [score, wave, _air_kills, AIR_GOAL, ceili(air_seconds_left())]
	return _status_normal()


func _spawn(stats: TankStats) -> void:
	# Entran por los límites del mapa, de cara al jugador.
	var origin := Vector2(player.global_position.x, player.global_position.z)
	var point: Vector2 = edge_point()
	var tier: int = skill_tier(wave)
	if tier > 0:
		# Con las oleadas las tripulaciones se curten: apuntan mejor y recargan antes.
		stats = stats.duplicate()
		stats.aim_error_deg *= maxf(pow(SKILL_AIM, tier), SKILL_AIM_FLOOR)
		stats.reload_time *= maxf(pow(SKILL_RELOAD, tier), SKILL_RELOAD_FLOOR)
	spawn_tank(stats, ENEMY_TEAM, point, yaw_towards(point, origin))
	alive += 1


func _on_tank_destroyed(tank: Tank, killer: Node) -> void:
	super._on_tank_destroyed(tank, killer)
	if tank in _convoy_tanks:
		if convoy_phase:
			_convoy_kills += 1
			score += 250
			message.emit(Loc.t("TANQUE DEL CONVOY DESTRUIDO  %d / %d") % [_convoy_kills, _convoy_tank_total], false)
	elif tank.team == ENEMY_TEAM:
		alive -= 1
	if tank == _boss:
		score += 1000
		player.health.heal(60.0)
		missiles += 1
		message.emit(Loc.t("¡JEFE DESTRUIDO! +1000, BLINDAJE Y MISIL REPUESTOS"), true)
		_boss = null


func _on_player_destroyed(_tank: Tank, _killer: Node) -> void:
	_defeat_pose = player.global_transform
	GameSession.record_wave(wave)
	finish(false, Loc.t("TANQUE DESTRUIDO"), Loc.t("PUNTOS %d   OLEADA %d   (RÉCORD %d)") % [score, wave, GameSession.best_wave()])


## Continuar viendo un anuncio, como en main: una vez por partida, misma
## oleada y puntos, tanque revivido donde cayó con el 50 % de blindaje y
## unos segundos de gracia. Solo tras el premio real del anuncio (o Premium).
func can_continue() -> bool:
	return is_over and _pending_loss and not _continue_used and is_instance_valid(player)


func revive_after_reward() -> bool:
	if not can_continue():
		return false
	_continue_used = true
	_pending_loss = false
	is_over = false
	_module_broken = ""
	_module_warned = ""
	_ceasefire = false
	_cancel_incoming_fire()
	player.revive(_defeat_pose)
	player.health.current = player.health.max_health * 0.5
	player.health.invulnerable = true
	_revive_grace = 4.0
	player.speed_factor = 1.0
	player.turret_controller.speed_factor = 1.0
	player.drive_input = Vector2.ZERO
	player.trigger_held = false
	player.weapon.authorized = true
	player.weapon.reset_reload()
	_freeze_enemies(false)
	message.emit(Loc.t("¡DE VUELTA AL COMBATE! OLEADA %d") % wave, true)
	return true


# ---------------------------------------------------------------- buque de guerra

## Buque fondeado en la rada del norte. No usa su cañón automático (target nulo):
## su amenaza es la salva naval sobre zonas marcadas. Se le puede disparar: cada cuarto
## de vida que pierde se silencia un rato, y al hundirlo hay recompensa grande.
func _place_warship() -> void:
	_ship = Ship.make(Ship.Kind.WARSHIP)
	_ship.name = "BuqueDeGuerra"
	# Presencia constante (feedback de Pablo): aguanta muchas oleadas; si lo hunden,
	# otro buque ocupa su sitio en la rada al cabo de un rato.
	# Siempre la misma resistencia (feedback de Pablo): también el de repuesto.
	_ship.max_health = 2400.0
	_ship.health = _ship.max_health
	_ship_health_mark = 1.0
	_ship_count += 1
	_ship.prize_points = 0
	var berth: Vector2 = Backdrop.sea_point(20.0, -30.0)
	_ship.position = Vector3(berth.x, 0.4, berth.y)
	_ship.face(Vector2.RIGHT)
	_ship.objective_name = Loc.t("BUQUE DE GUERRA")
	_ship.add_to_group(&"objectives")
	_ship.add_to_group(&"radar_marks")
	_ship.set_meta("radar_color", Color(1.0, 0.35, 0.2))
	_ship.set_meta("radar_shape", "diamond")
	_ship.destroyed.connect(_on_ship_destroyed)
	_ship.part_destroyed.connect(_on_ship_part_destroyed)
	world.add_child(_ship)
	if _night:
		_ship.set_night(true)


## Parte del buque destruida: se anuncia y premia ir desarmándolo por partes.
func _on_ship_part_destroyed(part_name: String) -> void:
	score += 150
	if part_name.begins_with("TORRETA") and _ship != null and is_instance_valid(_ship) \
			and not _ship.can_salvo():
		message_timed.emit(Loc.t("¡%s DESTRUIDA! +150 — EL BUQUE YA NO PUEDE BOMBARDEAR") % Loc.t(part_name), true, 7.0)
	else:
		message_timed.emit(Loc.t("¡%s DEL BUQUE DESTRUIDA! +150") % Loc.t(part_name), true, 6.0)


func _on_ship_destroyed(_ship_node: Destructible) -> void:
	score += 1500
	player.health.heal(80.0)
	strikes += 1
	_ship_respawn_at = _clock + 600.0
	message_timed.emit(Loc.t("¡BUQUE HUNDIDO! +1500 — NO HABRÁ OTRO HASTA DENTRO DE 10 MINUTOS"), true, 7.0)


func _update_naval(delta: float) -> void:
	if _ship == null or not is_instance_valid(_ship) or _ship.is_destroyed:
		if _ship_respawn_at > 0.0 and _clock >= _ship_respawn_at and not is_over:
			_ship_respawn_at = -1.0
			_place_warship()
			_naval_timer = 8.0
			message.emit(Loc.t("¡SE AVISTA OTRO BUQUE! FONDEA EN LA RADA"), true)
		return
	# Silencio por daños: cada 15 % de vida perdido, 12 s sin disparar. Con 2400 de
	# vida el buque está presente casi toda la partida.
	var frac: float = _ship.health / _ship.max_health
	if frac < _ship_health_mark - 0.15:
		_ship_health_mark = frac
		_ship_silenced_until = _clock + 12.0
		message.emit(Loc.t("¡BUQUE TOCADO! SU ARTILLERÍA CALLA UN RATO"), true)
	# Sin salvas nuevas durante las fases separadas ni en sus avisos: el jugador
	# no está en su tanque para salir del rectángulo rojo.
	if is_over or air_phase or convoy_phase or _convoy_rendezvous or _on_foot or _ceasefire \
			or _air_warning >= 0.0 or wave < NAVAL_FROM_WAVE or _clock < _ship_silenced_until:
		return
	if not _ship.can_salvo():
		return  # torretas destruidas: el buque ya no puede bombardear
	_naval_timer -= delta
	if _naval_timer > 0.0:
		return
	# Un poco más espaciadas (feedback de Pablo): de ~15 s en la oleada 2 a 9 s.
	_naval_timer = clampf(16.5 - float(wave) * 0.85, 9.0, 15.0) * randf_range(0.85, 1.15)
	var center: Vector3 = player.global_position + player.velocity * 1.2 \
		+ Vector3(randf_range(-9.0, 9.0), 0.0, randf_range(-9.0, 9.0))
	center.x = clampf(center.x, -185.0, 185.0)
	center.z = clampf(center.z, -185.0, 185.0)
	NavalStrike.launch(world, center, _ship.global_position + Vector3(15.0, 5.2, 1.5), _ship)
	AirRaidSiren.sound(world, true)
	if not _naval_seen:
		_naval_seen = true
		message.emit(Loc.t("¡EL BUQUE BOMBARDEA! SAL DEL RECTÁNGULO ROJO"), true)
	else:
		message.emit(Loc.t("¡SALVA NAVAL! SAL DEL RECTÁNGULO ROJO"), true)


# ---------------------------------------------------------------- jefe de oleada

## Jefe cada BOSS_EVERY oleadas: el tanque más pesado del roster enemigo, más grande
## y sin retirada, con la potencia escalada por nivel (ver _boss_stats).
## Presentación con cine y nombre.
## Ficha del jefe según su nivel (1 = oleada 5). El primer jefe es asequible
## (Pablo, 21/12: «demasiado potente»): con el casco más pesado de base
## (420 de blindaje, 24 de daño, recarga 2,8 s) queda en ~400 de blindaje
## (16 impactos del jugador), 18 de daño y recarga de 2,9 s, frente a los
## 1344 / 27,6 / 2,2 s de antes. Cada jefe siguiente escala desde ahí y el
## cuarto ya supera la potencia antigua.
func _boss_stats(base: TankStats, tier: int) -> TankStats:
	var stats: TankStats = base.duplicate()
	var t: float = float(maxi(tier, 1) - 1)
	stats.max_armor = base.max_armor * (0.95 + 0.55 * t)
	stats.body_scale = base.body_scale * (1.12 + 0.03 * t)
	stats.score_value = 1500
	stats.retreat_fraction = 0.0
	stats.reload_time = base.reload_time * maxf(1.05 - 0.09 * t, 0.70)
	stats.damage = base.damage * (0.75 + 0.15 * t)
	stats.aim_error_deg = base.aim_error_deg * maxf(1.15 - 0.15 * t, 0.70)
	# Jefe rápido: velocidad de tanque medio aunque el casco sea pesado (feedback de Pablo).
	stats.max_speed = minf(maxf(base.max_speed * 1.6, 12.0 + 0.5 * t), 13.5)
	stats.hull_turn_speed = base.hull_turn_speed * (1.20 + 0.05 * t)
	return stats

func _spawn_boss() -> void:
	var pool: Array[TankStats] = roster(ENEMY_TEAM)
	if pool.is_empty():
		return
	var base: TankStats = pool[0]
	for stats in pool:
		if stats.cost > base.cost or (stats.cost == base.cost and stats.max_armor > base.max_armor):
			base = stats
	var tier: int = wave / BOSS_EVERY
	var stats: TankStats = _boss_stats(base, tier)
	stats.display_name = Loc.t(BOSS_NAMES[(tier - 1) % BOSS_NAMES.size()])
	var origin := Vector2(player.global_position.x, player.global_position.z)
	_boss = spawn_tank(stats, ENEMY_TEAM, edge_point(80.0), 0.0)
	_boss.rotation.y = yaw_towards(Vector2(_boss.global_position.x, _boss.global_position.z), origin)
	_boss.is_objective = true
	_boss.refresh_highlight()
	_boss.add_to_group(&"radar_marks")
	_boss.set_meta("radar_color", Color(1.0, 0.2, 0.1))
	_boss.set_meta("radar_shape", "diamond")
	alive += 1
	_boss_wave = wave
	message.emit(Loc.t("¡JEFE! %s SE ACERCA") % stats.display_name, true)
	get_tree().call_group(&"voice", &"say", "wave_start", VoiceManager.Priority.CRITICAL)
	_play_cine( _boss, stats.display_name,
		Loc.t("Jefe de la oleada %d — no se retira") % wave, 6.4, 0.55)


# ---------------------------------------------------------------- averías y pieza

## Daño al jugador: primer impacto serio avisa (amarillo), el siguiente sobre el mismo
## módulo lo rompe (rojo). Máximo una avería grave por oleada y ninguna antes de la 3.
func _on_player_damaged(amount: float, _source: Node) -> void:
	# En las fases separadas el tanque está vacío: ningún impacto residual debe
	# averiar un módulo ni lanzar el cine de avería sobre la batería/convoy.
	if is_over or _on_foot or air_phase or convoy_phase or amount < BREAKDOWN_MIN_HIT \
			or wave < BREAKDOWN_FROM_WAVE:
		return
	if _module_broken != "" or _breakdown_wave == wave:
		return
	if _module_warned == "":
		_module_warned = MODULES[randi() % MODULES.size()]
		_module_warned_at = _clock
		message.emit(Loc.t(MODULE_WARN[_module_warned]), true)
	elif _clock - _module_warned_at > 6.0:
		_break_module(_module_warned)
		_module_warned = ""


func _break_module(module: String) -> void:
	_module_broken = module
	_breakdown_wave = wave
	_begin_ceasefire()
	match module:
		"oruga":
			player.speed_factor = 0.0
		"torreta":
			player.turret_controller.speed_factor = 0.16
		"motor":
			player.speed_factor = 0.5
	message.emit(Loc.t(MODULE_BROKEN[module]), true)
	_play_cine( player, Loc.t(MODULE_BROKEN[module]),
		Loc.t("La pieza está marcada: baja a por ella"), 2.6)


## Alto el fuego desde que aparece el botón de bajar: enemigos congelados, sin
## fuego en camino (incluidos proyectiles ya disparados) y tanque invulnerable.
## También desarma al jugador: no vale disparar a enemigos congelados.
func _begin_ceasefire() -> void:
	if _ceasefire:
		return
	_ceasefire = true
	_freeze_enemies(true)
	_cancel_incoming_fire()
	player.health.invulnerable = true
	player.trigger_held = false
	player.weapon.authorized = false
	message.emit(Loc.t("ALTO EL FUEGO — BAJA A POR LA PIEZA CUANDO QUIERAS"), true)


func _end_ceasefire() -> void:
	_ceasefire = false
	if not _on_foot and not air_phase and not convoy_phase and not _convoy_rendezvous:
		player.health.invulnerable = false
		player.weapon.authorized = true
		_freeze_enemies(false)


func _repair_module() -> void:
	_foot_retry = false
	player.speed_factor = 1.0
	player.turret_controller.speed_factor = 1.0
	_module_broken = ""
	_module_warned = ""
	_end_ceasefire()
	if _parts != null and is_instance_valid(_parts):
		_parts.queue_free()
	_parts = null
	score += 300
	message.emit(Loc.t("REPARADO +300 — DE VUELTA AL COMBATE"), true)


## Flechita de objetivo como en main (MissionGuidance: flecha ámbar + metros):
## a pie señala las herramientas y, al cogerlas, el tanque al que volver.
func guidance_info() -> Dictionary:
	if is_over:
		return {}
	var observer: Node3D = null
	var destination := Vector3.INF
	var goal := ""
	if _on_foot and _runner != null and is_instance_valid(_runner):
		observer = _runner
		if _escaping and not _escaped and _escape_mark != null and is_instance_valid(_escape_mark):
			destination = _escape_mark.global_position
			goal = Loc.t("ESCAPA DE LA ZONA DEL HANGAR")
		elif _carrying:
			destination = player.global_position
			goal = Loc.t("VUELVE AL TANQUE CON LA PIEZA")
		elif _parts != null and is_instance_valid(_parts):
			destination = _parts.global_position
			goal = Loc.t("COGE LAS HERRAMIENTAS")
	elif _convoy_rendezvous and _convoy_mark != null and is_instance_valid(_convoy_mark):
		observer = player
		destination = _convoy_mark.global_position
		goal = Loc.t("VE CON EL TANQUE HASTA EL CONVOY")
	elif _ceasefire and _module_broken != "" and _parts != null and is_instance_valid(_parts):
		observer = player
		destination = _parts.global_position
		goal = Loc.t("BAJA A POR LAS HERRAMIENTAS")
	if observer == null or destination == Vector3.INF:
		return {}
	var offset: Vector3 = destination - observer.global_position
	var local: Vector3 = observer.global_basis.inverse() * offset
	var sector: int = posmod(roundi(atan2(local.x, -local.z) / (PI / 4.0)), 8)
	return {"goal": goal, "bearing": Vector2i(sector, roundi(Vector2(offset.x, offset.z).length()))}

## Punto de piezas a 35-55 m del tanque, en sitio libre y con cobertura alrededor:
## caja con baliza luminosa y marca en el radar.
func _place_parts(min_dist: float = 35.0, max_dist: float = 55.0, clearance: float = 4.5) -> float:
	if _parts != null and is_instance_valid(_parts):
		_parts.queue_free()
	var here := Vector2(player.global_position.x, player.global_position.z)
	var spot: Vector2 = free_point_near(here, min_dist, max_dist)
	if clearance > 5.0:
		# El hangar es una nave de 22x24: busca un claro donde no se solape con
		# los edificios de la ciudad (si no hay, se queda el mejor intento).
		var best: Vector2 = spot
		for attempt in 160:
			var cand: Vector2 = (here + Vector2.from_angle(randf() * TAU)
				* randf_range(min_dist, max_dist + float(attempt) * 0.35)).clampf(-168.0, 168.0)
			if fits(cand, clearance) and is_free_point.call(cand):
				best = cand
				break
		spot = best
	_parts = Node3D.new()
	_parts.name = "PuntoDePiezas"
	_parts.position = Vector3(spot.x, Terrain.height(spot.x, spot.y), spot.y)
	_parts.add_to_group(&"radar_marks")
	_parts.set_meta("radar_color", Color(0.35, 1.0, 0.45))
	_parts.set_meta("radar_shape", "diamond")
	_parts.set_meta("radar_blink", true)
	world.add_child(_parts)
	var crate := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.7, 1.1, 1.2)
	crate.mesh = box
	crate.material_override = VectorMaterials.paint(Color(0.32, 0.42, 0.24))
	crate.position.y = 0.55
	_parts.add_child(crate)
	var lid := MeshInstance3D.new()
	var lid_box := BoxMesh.new()
	lid_box.size = Vector3(1.85, 0.18, 1.35)
	lid.mesh = lid_box
	lid.material_override = VectorMaterials.paint(Color(0.75, 0.62, 0.25))
	lid.position.y = 1.18
	_parts.add_child(lid)
	var beacon := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 0.35
	column.bottom_radius = 0.35
	column.height = 26.0
	column.radial_segments = 10
	beacon.mesh = column
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.35, 1.0, 0.45, 0.28)
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.material_override = beacon_mat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.position.y = 13.0
	_parts.add_child(beacon)
	# Sin rótulo flotante «PIEZAS» (Pablo): flechita, distancia, radar y columna.
	return here.distance_to(spot)


# ---------------------------------------------------------------- salida a pie

## Bajar del tanque en PRIMERA PERSONA, como la misión de robar los planos
## (base_alert.gd): sin muñeco, ojos a 1,64 m, balanceo al correr y respiración.
## Es una fase separada, como la antiaérea: la oleada se pausa, los enemigos dejan
## de disparar y el tanque vacío es invulnerable hasta que vuelvas.
func _go_on_foot() -> void:
	if _on_foot or _module_broken == "" or is_over or air_phase or convoy_phase or _convoy_rendezvous or _air_warning >= 0.0:
		return
	_on_foot = true
	_carrying = false
	_repairing = false
	_repair_progress = 0.0
	_detection_grace = 0.0
	_foot_warned_10 = false
	_foot_warned_5 = false
	if _parts_button != null:
		_parts_button.hide()
	# Dos retos alternos (feedback de Pablo): contrarreloj e infiltración en hangar.
	# Si el tiempo expiró sin reparar, el reintento repite el mismo reto.
	if not _foot_retry:
		_foot_runs += 1
		_foot_variant = "reloj" if _foot_runs % 2 == 1 else "hangar"
	_foot_retry = false
	_begin_ceasefire()
	_detection = 0.0
	if _foot_variant == "reloj":
		var dist: float = _place_parts(48.0, 62.0)
		# Ida y vuelta a la carrera (6,8 m/s, 5,2 cargando) con un margen corto:
		# aprieta de verdad pero se puede.
		_foot_left = clampf(dist / 6.8 + dist / 5.2 + 9.0, 26.0, 34.0)
	else:
		_place_parts(58.0, 78.0, 15.0)
		_build_hangar()
		_foot_left = FOOT_PHASE_TIME
		_escaping = false
		_escaped = false
		_make_dusk()
	_stride = 0.0
	_exertion = 0.0
	player.drive_input = Vector2.ZERO
	player.trigger_held = false
	player.weapon.authorized = false
	player.health.invulnerable = true
	_freeze_enemies(true)
	_cancel_incoming_fire()
	if _input != null:
		_input.set_process(false)
	if _touch != null:
		_touch.show_fire_control = false
		_touch.reset_contacts()
	_runner = CharacterBody3D.new()
	_runner.name = "Soldado"
	_runner.collision_layer = 0
	_runner.collision_mask = Tank.LAYER_WORLD | Tank.LAYER_TANK | Tank.LAYER_BOUNDARY
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.7
	capsule.radius = 0.36
	var shape := CollisionShape3D.new()
	shape.position.y = 0.85
	shape.shape = capsule
	_runner.add_child(shape)
	_runner.floor_snap_length = 0.30
	var side: Vector3 = player.global_transform.basis.x * 3.2
	_runner.position = player.global_position + side + Vector3.UP * 0.2
	world.add_child(_runner)
	_runner_yaw = player.global_rotation.y
	_runner.rotation.y = _runner_yaw
	_runner_cam = Camera3D.new()
	_runner_cam.position.y = 1.64
	_runner_cam.fov = 77.0
	_runner_cam.far = 1200.0
	_runner.add_child(_runner_cam)
	_runner_cam.current = true
	if _radar != null:
		_radar.observer = _runner
	player.add_to_group(&"radar_marks")
	player.set_meta("radar_color", Color(0.35, 1.0, 0.45))
	player.set_meta("radar_shape", "diamond")
	player.set_meta("radar_blink", true)
	_breath = AudioStreamPlayer.new()
	_breath.stream = preload("res://assets/audio/running_breath.ogg")
	_breath.bus = AudioSetup.SFX
	_breath.volume_db = -52.0
	add_child(_breath)
	if _foot_variant == "reloj":
		message.emit(Loc.t("TIENES %d SEGUNDOS PARA ENCONTRAR LAS PIEZAS Y VOLVER AL TANQUE") % ceili(_foot_left), true)
	else:
		message.emit(Loc.t("TIENES %d SEGUNDOS: COGE LAS HERRAMIENTAS DEL HANGAR,\nESCAPA SIN QUE TE VEAN Y VUELVE AL TANQUE") % ceili(_foot_left), true)


## Cancela el fuego ya en camino al bajar a pie: salvas navales, bombardeos y
## ametrallamientos en curso no deben caer sobre el tanque vacío.
func _cancel_incoming_fire() -> void:
	for group: StringName in [&"naval_strikes", &"air_strikes", &"strafes"]:
		for node in get_tree().get_nodes_in_group(group):
			(node as Node).queue_free()
	# Proyectiles enemigos ya en vuelo: que ninguno caiga sobre el tanque vacío.
	for node in get_tree().get_nodes_in_group(&"projectiles"):
		var shell := node as Projectile
		if shell != null and shell.team == ENEMY_TEAM:
			shell.queue_free()


## Congela o despierta a los enemigos durante la fase a pie: sin IA, sin fuego, sin avance.
func _freeze_enemies(frozen: bool) -> void:
	if not frozen and (_ceasefire or _on_foot):
		frozen = true
	for node in get_tree().get_nodes_in_group(&"tanks"):
		var tank := node as Tank
		if tank == null or tank == player or tank.is_destroyed:
			continue
		tank.drive_input = Vector2.ZERO
		tank.trigger_held = false
		tank.weapon.authorized = not frozen
		var brain: Node = tank.get_node_or_null("AIBrain")
		if brain != null:
			brain.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
		var movement: Node = tank.get_node_or_null("TankMovement")
		if movement != null:
			movement.set_physics_process(not frozen)
		if tank.turret_controller != null:
			tank.turret_controller.set_process(not frozen)


## Expira el tiempo sin reparar (Pablo): aviso claro, vuelves al tanque con
## la avería tal como estaba, sin castigo extra, alto el fuego levantado y la
## partida continúa. El botón de bajar queda para reintentarlo cuando quieras.
func _foot_timeout() -> void:
	if not _on_foot:
		return
	_foot_retry = true
	message.emit(Loc.t("SE ACABÓ EL TIEMPO. VUELVES AL TANQUE SIN REPARAR"), true)
	_back_in_tank()
	_end_ceasefire()


func _update_on_foot(delta: float) -> void:
	if _runner == null or not is_instance_valid(_runner):
		return
	var pan: Vector2 = _touch.consume_look_delta() if _touch != null else Vector2.ZERO
	var sensitivity: float = _input.look_sensitivity if _input != null else 0.004
	_runner.rotate_y(-pan.x * sensitivity)
	_runner_yaw = _runner.rotation.y
	if _runner_cam != null:
		_runner_cam.rotation.x = clampf(_runner_cam.rotation.x - pan.y * sensitivity, -0.9, 0.9)
	var stick: Vector2 = _touch.move_vector if _touch != null else Vector2.ZERO
	stick += Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up")
	var move: Vector3 = _runner.basis * Vector3(stick.x, 0.0, -stick.y).limit_length(1.0)
	var speed: float = 5.2 if _carrying else 6.8
	var before: Vector3 = _runner.position
	_runner.velocity.x = move.x * speed
	_runner.velocity.z = move.z * speed
	_runner.velocity.y = minf(_runner.velocity.y, 0.0) - 24.0 * delta
	_runner.move_and_slide()
	_runner.position.x = clampf(_runner.position.x, -192.0, 192.0)
	_runner.position.z = clampf(_runner.position.z, -192.0, 192.0)
	var distance: float = Vector2(_runner.position.x - before.x, _runner.position.z - before.z).length()
	_stride += distance * 2.65
	var effort: float = clampf(distance / maxf(0.001, delta * 6.8), 0.0, 1.0)
	_exertion = move_toward(_exertion, effort, delta * (0.70 if effort > _exertion else 0.24))
	if _breath != null:
		_breath.volume_db = linear_to_db(maxf(0.001, _exertion * 0.9))
		if _exertion >= 0.07 and not _breath.playing:
			_breath.play()
		elif _exertion <= 0.012 and _breath.playing:
			_breath.stop()
	if _runner_cam != null:
		_runner_cam.position.y = 1.64 + sin(_stride) * 0.042 * effort
	if _foot_variant == "hangar":
		_update_hangar_watch(delta)
		if _detection >= 1.0:
			if _escaping:
				# Consecuencia suave en el escape: alarma y menos tiempo, pero
				# conservas la pieza y puedes seguir huyendo a cubierto.
				_detection = 0.5
				_foot_left = maxf(_foot_left - 12.0, 5.0)
				message.emit(Loc.t("¡ALARMA! TE HAN VISTO — PIERDES 12 s, ESCAPA A CUBIERTO"), true)
			else:
				# Sin teletransporte sorpresa (Pablo): alarma, pierdes tiempo y
				# sigues a pie; a cubierto baja la detección.
				_detection = 0.45
				_detection_grace = 2.5
				_foot_left = maxf(_foot_left - 8.0, 10.0)
				message.emit(Loc.t("¡TE HAN VISTO! ALARMA — PIERDES 8 s, ESCAPA A CUBIERTO"), true)
	if not _carrying and _parts != null and is_instance_valid(_parts) \
			and _runner.global_position.distance_to(_parts.global_position) < 3.0:
		_carrying = true
		_parts.hide()
		_parts.remove_from_group(&"radar_marks")
		Sfx.play_2d(self, Sfx.PICKUP, -9.0)
		if _foot_variant == "hangar":
			_escaping = true
			_make_night()
			message.emit(Loc.t("HA ANOCHECIDO. ESCAPA CON SIGILO"), true)
		else:
			message.emit(Loc.t("PIEZA COGIDA — VUELVE AL TANQUE"), true)
	elif _carrying:
		if _escaping and not _escaped and _hangar != null and is_instance_valid(_hangar) \
				and _runner.global_position.distance_to(_hangar.global_position) > 62.0:
			_escaped = true
			_detection = 0.0
			if _escape_mark != null and is_instance_valid(_escape_mark):
				_escape_mark.remove_from_group(&"radar_marks")
				_escape_mark.hide()
			message.emit(Loc.t("FUERA DE LA ZONA DEL HANGAR — VUELVE AL TANQUE"), true)
		# Vuelta andando al tanque (radar + flechita): al CHOCAR con él empieza
		# la reparación con su barra verde; hay que quedarse en contacto hasta
		# llenarla y entonces te subes automáticamente, sin botón (Pablo).
		# Antes de llenarla no te subes; si te alejas, la barra baja.
		var near_tank: bool = _runner.global_position.distance_to(player.global_position) < 4.4
		if near_tank:
			if not _repairing:
				_repairing = true
				message.emit(Loc.t("REPARANDO AL CONTACTO CON EL TANQUE — NO TE ALEJES"), true)
			_repair_progress = minf(_repair_progress + delta / REPAIR_TIME, 1.0)
		else:
			_repairing = false
			_repair_progress = maxf(_repair_progress - delta / REPAIR_TIME, 0.0)
		if _repair_bar != null:
			_repair_bar.visible = _repair_progress > 0.0
			_repair_label.visible = _repair_bar.visible
			_repair_bar.value = _repair_progress
		if _repair_progress >= 1.0 and near_tank:
			_back_in_tank()
			_repair_module()


func _back_in_tank() -> void:
	var was_hangar: bool = _foot_variant == "hangar"
	_on_foot = false
	_carrying = false
	if _breath != null and is_instance_valid(_breath):
		_breath.stop()
		_breath.queue_free()
	_breath = null
	if _runner != null and is_instance_valid(_runner):
		_runner.queue_free()
	_runner = null
	_runner_cam = null
	if _radar != null:
		_radar.observer = null
	player.remove_from_group(&"radar_marks")
	player.set_meta("radar_blink", false)
	_repairing = false
	_repair_progress = 0.0
	if _repair_bar != null:
		_repair_bar.hide()
		_repair_label.hide()
	player.camera.current = true
	if _ceasefire:
		player.weapon.authorized = false
		player.health.invulnerable = true
		_freeze_enemies(true)
	else:
		player.weapon.authorized = true
		player.health.invulnerable = false
		_freeze_enemies(false)
	if _input != null:
		_input.set_process(true)
	if _touch != null:
		_touch.show_fire_control = true
		_touch.reset_contacts()
	if was_hangar and not _night:
		# Solo si la fase acabó antes de coger la pieza: la noche cae igual y
		# la batalla continúa a oscuras, como pidió Pablo.
		_make_night()


## Cine corto con la interfaz escondida; al acabar (o saltarlo) vuelve todo.
## Nunca durante una fase separada: pausaría la partida y al terminar devolvería
## la cámara del tanque en vez de la de la batería/convoy/a pie.
func _play_cine(look_at: Node3D, head: String, sub: String, seconds: float, close: float = 1.0) -> void:
	if air_phase or convoy_phase or _on_foot:
		return
	var layer: CanvasLayer = _hud.get_parent() as CanvasLayer if _hud != null else null
	if layer != null:
		layer.visible = false
	var cine := PuertoCine.play(world, player, look_at, head, sub, seconds, close)
	cine.finished.connect(func() -> void:
		if layer != null and is_instance_valid(layer):
			layer.visible = true)


# ---------------------------------------------------------------- objetivos secundarios

## Dos objetivos destruibles activos en puntos alejados del mapa, rotando al
## destruirse: obligan a recorrer todo el campo (feedback de Pablo). No disparan
## (no rompen el alto el fuego de las fases separadas); recompensa al destruirlos.
func _update_side_objectives() -> void:
	if is_over or wave < 2:
		return
	_side_objectives = _side_objectives.filter(
		func(o: Destructible) -> bool: return is_instance_valid(o) and not o.is_destroyed)
	if _side_objectives.size() < SIDE_MAX and _clock >= _side_spawn_at:
		_spawn_side_objective()


func _spawn_side_objective() -> void:
	var kind: String = SIDE_KINDS[_side_count % SIDE_KINDS.size()]
	_side_count += 1
	_side_spawn_at = _clock + 25.0
	# Puntos alejados del jugador y de la vía del convoy, repartidos por el mapa.
	var candidates: Array[Vector2] = [
		Vector2(-150.0, -120.0), Vector2(150.0, -110.0), Vector2(-150.0, 120.0),
		Vector2(150.0, 130.0), Vector2(-155.0, 0.0), Vector2(155.0, 20.0),
		Vector2(-90.0, 155.0), Vector2(90.0, 155.0), Vector2(0.0, 160.0),
		Vector2(-120.0, -150.0), Vector2(120.0, -150.0)]
	candidates.shuffle()
	var here := Vector2(player.global_position.x, player.global_position.z)
	var spot := Vector2.INF
	for candidate in candidates:
		if candidate.distance_to(here) < 95.0 or absf(candidate.x - _rail_x()) < 22.0:
			continue
		var near: Vector2 = free_point_near(candidate, 0.0, 14.0)
		if absf(near.x - _rail_x()) > 18.0 and fits(near, 7.0):
			spot = near
			break
	if spot == Vector2.INF:
		return
	var objective := Destructible.new()
	objective.name = "ObjetivoSecundario"
	objective.max_health = 260.0
	objective.size_hint = 2.2
	objective.debris_color = Color(0.45, 0.38, 0.3)
	objective.objective_name = SIDE_NAMES[kind]
	objective.prize_points = 0
	if kind == "combustible":
		objective.blast_radius = 16.0
		objective.blast_damage = 55.0
	objective.position = Vector3(spot.x, Terrain.height(spot.x, spot.y), spot.y)
	objective.rotation.y = randf() * TAU
	world.add_child(objective)
	_build_side_objective(objective, kind)
	objective.add_to_group(&"radar_marks")
	objective.set_meta("radar_color", Color(1.0, 0.85, 0.25))
	objective.set_meta("radar_shape", "diamond")
	objective.set_meta("radar_blink", true)
	objective.destroyed.connect(_on_side_objective_destroyed)
	_side_objectives.append(objective)
	message.emit(Loc.t("NUEVO OBJETIVO: %s — MARCADO EN EL RADAR") % Loc.t(SIDE_NAMES[kind]), true)


func _on_side_objective_destroyed(objective: Destructible) -> void:
	_side_objectives.erase(objective)
	_side_spawn_at = _clock + 20.0
	score += 400
	player.health.heal(40.0)
	strikes = maxi(strikes, 1)
	message.emit(Loc.t("¡OBJETIVO DESTRUIDO! +400, BLINDAJE +40 Y BOMBARDEO REPUESTO"), true)


## Silueta reconocible por tipo, con colisión, en pocas piezas.
func _build_side_objective(objective: Destructible, kind: String) -> void:
	var kit := MeshKit.new()
	var grey := Color(0.42, 0.45, 0.42)
	var dark := Color(0.28, 0.30, 0.28)
	match kind:
		"combustible":
			for dx in [-4.2, 0.0, 4.2]:
				kit.paint(Color(0.55, 0.50, 0.42), MeshKit.STEEL).at(Vector3(dx, 2.6, 0.0))
				kit.tube(2.0, 2.0, 5.2, 14)
				kit.paint(Color(0.62, 0.30, 0.16), MeshKit.STEEL).at(Vector3(dx, 5.45, 0.0))
				kit.tube(2.05, 1.2, 0.7, 14)
			kit.paint(dark, MeshKit.STEEL).at(Vector3.ZERO)
			kit.box(Vector3(13.5, 0.5, 5.6), Vector3(0.0, 0.25, 0.0))
		"bateria":
			kit.paint(Color(0.48, 0.44, 0.38), MeshKit.MATTE).at(Vector3.ZERO)
			kit.box(Vector3(9.0, 2.2, 7.0), Vector3(0.0, 1.1, 0.0))
			kit.paint(grey, MeshKit.STEEL)
			kit.box(Vector3(4.6, 1.6, 4.2), Vector3(0.0, 3.0, 0.0))
			for dx in [-1.1, 1.1]:
				kit.at(Vector3(dx, 3.35, 2.0), Vector3(PI * 0.5 - 0.28, 0.0, 0.0))
				kit.paint(dark, MeshKit.STEEL).tube(0.20, 0.14, 7.5, 10)
			kit.at(Vector3.ZERO).paint(Color(0.40, 0.36, 0.28), MeshKit.WOOD)
			for dx in [-5.5, 5.5]:
				kit.box(Vector3(2.2, 1.6, 2.2), Vector3(dx, 0.8, 2.5))
		"camiones":
			for i in 3:
				var at := Vector3(-6.0 + float(i) * 6.0, 0.0, float(i % 2) * 3.5 - 1.5)
				kit.paint(Color(0.32, 0.38, 0.30), MeshKit.STEEL).at(at)
				kit.box(Vector3(5.6, 1.0, 2.4), Vector3(0.0, 1.05, 0.0))
				kit.box(Vector3(3.4, 1.9, 2.3), Vector3(-0.8, 2.4, 0.0))
				kit.paint(Color(0.55, 0.50, 0.40), MeshKit.CANVAS)
				kit.box(Vector3(3.5, 0.35, 2.4), Vector3(-0.8, 3.5, 0.0))
				kit.paint(dark, MeshKit.STEEL).box(Vector3(1.5, 1.5, 2.3), Vector3(2.2, 1.9, 0.0))
				for wheel in [Vector2(-1.9, -1.2), Vector2(-1.9, 1.2), Vector2(1.9, -1.2), Vector2(1.9, 1.2)]:
					kit.at(at + Vector3(wheel.x, 0.62, wheel.y), Vector3(PI * 0.5, 0.0, 0.0))
					kit.paint(Color(0.10, 0.10, 0.10), MeshKit.RUBBER).tube(0.62, 0.62, 0.4, 12)
		"torre":
			var wood := Color(0.36, 0.28, 0.19)
			for leg in [Vector2(-2.2, -2.2), Vector2(2.2, -2.2), Vector2(-2.2, 2.2), Vector2(2.2, 2.2)]:
				kit.paint(wood, MeshKit.WOOD).at(Vector3(leg.x, 5.5, leg.y))
				kit.box(Vector3(0.42, 11.0, 0.42), Vector3.ZERO)
			kit.at(Vector3.ZERO).paint(wood, MeshKit.WOOD)
			kit.box(Vector3(6.2, 0.45, 6.2), Vector3(0.0, 11.2, 0.0))
			kit.paint(grey, MeshKit.STEEL).box(Vector3(4.8, 1.5, 4.8), Vector3(0.0, 12.15, 0.0))
			kit.paint(Color(0.30, 0.24, 0.18), MeshKit.WOOD)
			kit.box(Vector3(6.6, 0.35, 6.6), Vector3(0.0, 14.4, 0.0))
			kit.paint(Color(1.0, 0.9, 0.66), MeshKit.LIGHT)
			kit.box(Vector3(0.8, 0.8, 0.4), Vector3(0.0, 12.3, 2.6))
		_:
			# Posición atrincherada: sacos, casamata y cajas de munición.
			kit.paint(Color(0.52, 0.46, 0.34), MeshKit.CANVAS).at(Vector3.ZERO)
			for i in 8:
				kit.box(Vector3(2.4, 1.1, 1.2), Vector3(-8.4 + float(i) * 2.4, 0.55, 3.2))
				kit.box(Vector3(2.4, 1.1, 1.2), Vector3(-8.4 + float(i) * 2.4, 1.55, 3.2))
			kit.paint(Color(0.46, 0.43, 0.38), MeshKit.MATTE)
			kit.box(Vector3(6.5, 2.6, 5.0), Vector3(0.0, 1.3, -1.5))
			kit.paint(dark, MeshKit.STEEL).box(Vector3(2.6, 0.7, 0.3), Vector3(0.0, 1.9, 1.05))
			kit.at(Vector3(0.0, 1.9, 1.2), Vector3(PI * 0.5, 0.0, 0.0))
			kit.tube(0.11, 0.08, 4.2, 8)
			kit.at(Vector3.ZERO).paint(Color(0.42, 0.36, 0.24), MeshKit.WOOD)
			for dx in [-5.0, 5.0]:
				kit.box(Vector3(2.0, 1.4, 2.0), Vector3(dx, 0.7, -3.5))
	_side_objective_detail(kit, kind)
	var mesh := MeshInstance3D.new()
	mesh.mesh = kit.commit()
	mesh.material_override = VectorMaterials.armor(
		TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
	objective.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(13.0, 7.0, 9.0) if kind != "torre" else Vector3(7.0, 15.0, 7.0)
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	objective.add_child(shape)
	# Sin rótulo amarillo en pantalla (Pablo): radar, flechita y lista de objetivos.



## Detalle elaborado de los objetivos secundarios (Pablo: nada de bloques cuadrados).
## Todo en la misma malla fusionada del objetivo: sin llamadas de dibujo extra.
func _side_objective_detail(kit: MeshKit, kind: String) -> void:
	var steel := Color(0.30, 0.32, 0.31)
	var dark := Color(0.18, 0.19, 0.18)
	var olive := Color(0.34, 0.40, 0.27)
	var rust := Color(0.52, 0.32, 0.20)
	var wood := Color(0.48, 0.38, 0.24)
	var sand := Color(0.58, 0.52, 0.38)
	match kind:
		"combustible":
			# Tanques con aros, escalera, pasarela, tuberías con válvulas y valla.
			for dx in [-4.2, 0.0, 4.2]:
				for y in [1.1, 2.6, 4.1]:
					kit.paint(rust, MeshKit.STEEL).at(Vector3(dx, y, 0.0))
					kit.tube(2.06, 2.06, 0.16, 18)
				kit.paint(steel, MeshKit.STEEL).at(Vector3(dx, 5.95, 0.0))
				kit.tube(0.34, 0.34, 0.5, 10)
				kit.paint(Color(0.72, 0.66, 0.52), MeshKit.MATTE).at(Vector3(dx, 3.2, 2.02))
				kit.box(Vector3(1.3, 0.9, 0.06), Vector3.ZERO)
				kit.paint(Color(0.62, 0.22, 0.14), MeshKit.MATTE).at(Vector3(dx, 3.2, 2.06))
				kit.box(Vector3(1.3, 0.24, 0.04), Vector3.ZERO)
			kit.paint(steel, MeshKit.STEEL)
			kit.box(Vector3(11.5, 0.14, 1.1), Vector3(0.0, 5.62, 0.0))
			for i in 13:
				kit.box(Vector3(0.08, 0.85, 0.08), Vector3(-5.4 + float(i) * 0.9, 6.1, 0.52))
				kit.box(Vector3(0.08, 0.85, 0.08), Vector3(-5.4 + float(i) * 0.9, 6.1, -0.52))
			kit.box(Vector3(11.5, 0.08, 0.08), Vector3(0.0, 6.52, 0.52))
			kit.box(Vector3(11.5, 0.08, 0.08), Vector3(0.0, 6.52, -0.52))
			for i in 9:
				kit.box(Vector3(0.7, 0.09, 0.09), Vector3(6.55, 0.5 + float(i) * 0.62, 0.0))
			kit.box(Vector3(0.09, 5.6, 0.09), Vector3(6.25, 2.9, 0.0))
			kit.box(Vector3(0.09, 5.6, 0.09), Vector3(6.85, 2.9, 0.0))
			kit.at(Vector3(0.0, 0.85, 3.1), Vector3(0.0, 0.0, PI * 0.5))
			kit.paint(rust, MeshKit.STEEL).tube(0.24, 0.24, 12.5, 12)
			for dx in [-4.2, 0.0, 4.2]:
				kit.at(Vector3(dx, 0.85, 1.55), Vector3(PI * 0.5, 0.0, 0.0))
				kit.tube(0.17, 0.17, 3.1, 10)
				kit.at(Vector3(dx, 1.55, 3.1))
				kit.tube(0.3, 0.3, 0.22, 12)
				kit.paint(Color(0.62, 0.22, 0.14), MeshKit.STEEL).at(Vector3(dx, 1.82, 3.1), Vector3(PI * 0.5, 0.0, 0.0))
				kit.tube(0.34, 0.34, 0.08, 12)
				kit.paint(rust, MeshKit.STEEL)
			kit.at(Vector3.ZERO)
			for i in 15:
				kit.paint(steel, MeshKit.STEEL)
				kit.box(Vector3(0.1, 1.7, 0.1), Vector3(-7.0 + float(i), 0.85, 4.6))
				kit.box(Vector3(0.1, 1.7, 0.1), Vector3(-7.0 + float(i), 0.85, -4.6))
			kit.box(Vector3(14.2, 0.08, 0.08), Vector3(0.0, 1.62, 4.6))
			kit.box(Vector3(14.2, 0.08, 0.08), Vector3(0.0, 1.62, -4.6))
			kit.box(Vector3(14.2, 0.06, 0.06), Vector3(0.0, 0.9, 4.6))
			kit.box(Vector3(14.2, 0.06, 0.06), Vector3(0.0, 0.9, -4.6))
			for at in [Vector3(-6.2, 0.0, 3.6), Vector3(6.4, 0.0, 3.4), Vector3(5.8, 0.0, -3.6)]:
				kit.paint(olive, MeshKit.STEEL).at(at + Vector3(0.0, 0.55, 0.0))
				kit.tube(0.38, 0.38, 1.1, 14)
				kit.paint(rust, MeshKit.STEEL).at(at + Vector3(0.0, 0.9, 0.0))
				kit.tube(0.41, 0.41, 0.1, 14)
			kit.at(Vector3.ZERO)
		"bateria":
			# Plataforma circular, cañones con mantelete y freno de boca, sacos,
			# cajas de munición, telémetro y red de camuflaje sobre postes.
			kit.paint(Color(0.44, 0.42, 0.38), MeshKit.MATTE).at(Vector3(0.0, 0.18, 0.0))
			kit.tube(6.4, 6.4, 0.36, 24)
			kit.paint(steel, MeshKit.STEEL).at(Vector3(0.0, 2.35, 0.0))
			kit.tube(2.5, 2.5, 0.35, 20)
			for dx in [-1.1, 1.1]:
				kit.paint(olive, MeshKit.ARMOR).at(Vector3(dx, 3.35, 1.15), Vector3(-0.28, 0.0, 0.0))
				kit.box(Vector3(1.15, 1.25, 0.5), Vector3.ZERO)
				kit.paint(dark, MeshKit.STEEL).at(Vector3(dx, 3.55, 2.15), Vector3(PI * 0.5 - 0.28, 0.0, 0.0))
				kit.tube(0.30, 0.24, 1.6, 12)
				kit.at(Vector3(dx, 4.35, 5.15), Vector3(PI * 0.5 - 0.28, 0.0, 0.0))
				kit.tube(0.27, 0.27, 0.85, 12)
				kit.at(Vector3(dx, 4.62, 6.05), Vector3(PI * 0.5 - 0.28, 0.0, 0.0))
				kit.tube(0.13, 0.13, 0.3, 10)
			kit.at(Vector3.ZERO).paint(olive, MeshKit.ARMOR)
			kit.box(Vector3(3.6, 0.9, 2.6), Vector3(0.0, 2.75, -0.6))
			kit.paint(steel, MeshKit.STEEL)
			for dx in [-1.7, 1.7]:
				kit.box(Vector3(0.22, 1.7, 0.22), Vector3(dx, 3.6, -2.2))
			kit.box(Vector3(3.7, 0.24, 0.3), Vector3(0.0, 4.5, -2.2))
			for dx in [-1.85, 1.85]:
				kit.at(Vector3(dx, 4.5, -2.2), Vector3(0.0, 0.0, PI * 0.5))
				kit.tube(0.24, 0.24, 0.55, 12)
			kit.at(Vector3.ZERO).paint(sand, MeshKit.CANVAS)
			for row in 3:
				for i in 11:
					var a: float = -1.05 + float(i) * 0.21
					kit.at(Vector3(sin(a) * 5.9, 0.45 + float(row) * 0.44, cos(a) * 5.9),
						Vector3(0.0, a, 0.0))
					kit.blob(Vector3(0.68, 0.26, 0.42), 9, 5)
			kit.at(Vector3.ZERO).paint(wood, MeshKit.WOOD)
			for at in [Vector3(-4.6, 0.0, -3.4), Vector3(-3.4, 0.0, -3.8), Vector3(4.4, 0.0, -3.2),
					Vector3(3.2, 0.0, -3.9), Vector3(-4.0, 0.85, -3.6)]:
				kit.box(Vector3(1.5, 0.8, 0.85), at + Vector3(0.0, 0.45, 0.0))
				kit.paint(Color(0.36, 0.28, 0.18), MeshKit.WOOD)
				kit.box(Vector3(1.56, 0.14, 0.9), at + Vector3(0.0, 0.88, 0.0))
				kit.paint(wood, MeshKit.WOOD)
			kit.paint(dark, MeshKit.STEEL)
			for at in [Vector3(-5.8, 0.0, 4.8), Vector3(5.8, 0.0, 4.8), Vector3(-5.8, 0.0, -4.8), Vector3(5.8, 0.0, -4.8)]:
				kit.at(at + Vector3(0.0, 2.6, 0.0), Vector3(0.06, 0.0, 0.05))
				kit.tube(0.07, 0.07, 5.2, 8)
			kit.paint(Color(0.30, 0.36, 0.24), MeshKit.CANVAS)
			for i in 9:
				kit.box(Vector3(11.8, 0.05, 0.55), Vector3(0.0, 5.22, -4.4 + float(i) * 1.1))
			for i in 11:
				kit.box(Vector3(0.55, 0.05, 9.8), Vector3(-5.5 + float(i) * 1.1, 5.3, 0.0))
			kit.at(Vector3.ZERO)
		"camiones":
			# Cabina con parabrisas y faros, lona con arcos, ruedas con buje,
			# guardabarros, bidones y cajas de carga.
			for i in 3:
				var at := Vector3(-6.0 + float(i) * 6.0, 0.0, float(i % 2) * 3.5 - 1.5)
				kit.paint(Color(0.16, 0.22, 0.26), MeshKit.GLASS).at(at)
				kit.box(Vector3(0.12, 0.72, 1.9), Vector3(2.98, 2.25, 0.0))
				kit.box(Vector3(1.1, 0.62, 0.1), Vector3(2.45, 2.28, 1.16))
				kit.box(Vector3(1.1, 0.62, 0.1), Vector3(2.45, 2.28, -1.16))
				kit.paint(Color(1.0, 0.9, 0.62), MeshKit.LIGHT)
				for dz in [-0.82, 0.82]:
					kit.at(at + Vector3(3.02, 1.45, dz), Vector3(0.0, 0.0, PI * 0.5))
					kit.tube(0.21, 0.21, 0.14, 12)
				kit.paint(steel, MeshKit.STEEL).at(at)
				kit.box(Vector3(0.35, 0.5, 2.35), Vector3(3.0, 0.95, 0.0))
				kit.box(Vector3(1.7, 0.14, 0.5), Vector3(1.9, 1.78, 1.28))
				kit.box(Vector3(1.7, 0.14, 0.5), Vector3(1.9, 1.78, -1.28))
				kit.box(Vector3(1.7, 0.14, 0.5), Vector3(-1.9, 1.78, 1.28))
				kit.box(Vector3(1.7, 0.14, 0.5), Vector3(-1.9, 1.78, -1.28))
				kit.paint(Color(0.46, 0.44, 0.34), MeshKit.CANVAS)
				for j in 4:
					kit.at(at + Vector3(-2.25 + float(j) * 1.0, 3.42, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
					kit.tube(1.22, 1.22, 0.1, 14)
				kit.at(at).paint(wood, MeshKit.WOOD)
				for j in 3:
					kit.box(Vector3(0.9, 0.75, 1.0), Vector3(-2.1 + float(j) * 1.05, 1.95, -0.55))
					kit.box(Vector3(0.9, 0.65, 0.9), Vector3(-2.0 + float(j) * 1.05, 1.9, 0.6))
				for wheel in [Vector2(-1.9, -1.28), Vector2(-1.9, 1.28), Vector2(1.9, -1.28), Vector2(1.9, 1.28)]:
					kit.paint(olive, MeshKit.STEEL).at(at + Vector3(wheel.x, 0.62, wheel.y), Vector3(PI * 0.5, 0.0, 0.0))
					kit.tube(0.34, 0.34, 0.46, 14)
					kit.paint(dark, MeshKit.STEEL).at(at + Vector3(wheel.x, 0.62, wheel.y * 1.04), Vector3(PI * 0.5, 0.0, 0.0))
					kit.tube(0.16, 0.16, 0.5, 10)
					for lug in 6:
						var la: float = TAU * float(lug) / 6.0
						kit.paint(steel, MeshKit.STEEL).at(at + Vector3(wheel.x + cos(la) * 0.24,
							0.62 + sin(la) * 0.24, wheel.y * 1.06), Vector3(PI * 0.5, 0.0, 0.0))
						kit.tube(0.05, 0.05, 0.52, 6)
				kit.paint(rust, MeshKit.STEEL).at(at + Vector3(-3.05, 0.85, 0.75))
				kit.tube(0.34, 0.34, 1.05, 12)
			kit.at(Vector3.ZERO)
		"torre":
			# Patas inclinadas con riostras en cruz, escalera, cabina con ventanas,
			# tejado a cuatro aguas, foco y antena.
			var wood2 := Color(0.38, 0.30, 0.20)
			for leg in [Vector2(-2.2, -2.2), Vector2(2.2, -2.2), Vector2(-2.2, 2.2), Vector2(2.2, 2.2)]:
				kit.paint(wood2, MeshKit.WOOD).at(Vector3(leg.x * 0.82, 5.5, leg.y * 0.82),
					Vector3(leg.y * 0.035, 0.0, -leg.x * 0.035))
				kit.box(Vector3(0.5, 11.2, 0.5), Vector3.ZERO)
			kit.at(Vector3.ZERO).paint(wood2, MeshKit.WOOD)
			for lvl in [2.2, 5.2, 8.2]:
				var half: float = 2.2 - lvl * 0.036
				kit.box(Vector3(half * 2.0, 0.24, 0.24), Vector3(0.0, lvl, half))
				kit.box(Vector3(half * 2.0, 0.24, 0.24), Vector3(0.0, lvl, -half))
				kit.box(Vector3(0.24, 0.24, half * 2.0), Vector3(half, lvl, 0.0))
				kit.box(Vector3(0.24, 0.24, half * 2.0), Vector3(-half, lvl, 0.0))
				for side in [-1.0, 1.0]:
					kit.at(Vector3(0.0, lvl + 1.5, side * half), Vector3(0.0, 0.0, 0.72))
					kit.box(Vector3(0.18, 4.6, 0.18), Vector3.ZERO)
					kit.at(Vector3(0.0, lvl + 1.5, side * half), Vector3(0.0, 0.0, -0.72))
					kit.box(Vector3(0.18, 4.6, 0.18), Vector3.ZERO)
					kit.at(Vector3(side * half, lvl + 1.5, 0.0), Vector3(0.72, 0.0, 0.0))
					kit.box(Vector3(0.18, 4.6, 0.18), Vector3.ZERO)
					kit.at(Vector3.ZERO)
			for i in 16:
				kit.box(Vector3(0.85, 0.09, 0.09), Vector3(0.0, 0.7 + float(i) * 0.66, 2.45 - float(i) * 0.035))
			kit.box(Vector3(0.1, 10.8, 0.1), Vector3(-0.48, 5.6, 2.2))
			kit.box(Vector3(0.1, 10.8, 0.1), Vector3(0.48, 5.6, 2.2))
			kit.paint(olive, MeshKit.WOOD)
			for i in 7:
				kit.box(Vector3(4.9, 0.22, 0.62), Vector3(0.0, 11.55 + float(i) * 0.0, -2.1 + float(i) * 0.7))
			kit.paint(Color(0.16, 0.22, 0.26), MeshKit.GLASS)
			kit.box(Vector3(3.9, 0.85, 0.1), Vector3(0.0, 12.45, 2.46))
			kit.box(Vector3(3.9, 0.85, 0.1), Vector3(0.0, 12.45, -2.46))
			kit.box(Vector3(0.1, 0.85, 3.9), Vector3(2.46, 12.45, 0.0))
			kit.box(Vector3(0.1, 0.85, 3.9), Vector3(-2.46, 12.45, 0.0))
			kit.paint(wood2, MeshKit.WOOD)
			for dx in [-1.3, 0.0, 1.3]:
				kit.box(Vector3(0.14, 0.95, 0.14), Vector3(dx, 12.45, 2.48))
				kit.box(Vector3(0.14, 0.95, 0.14), Vector3(dx, 12.45, -2.48))
			kit.paint(Color(0.34, 0.30, 0.24), MeshKit.WOOD).at(Vector3(0.0, 13.35, 0.0))
			kit.taper(Vector2(6.8, 6.8), Vector2(0.7, 0.7), 1.9, Vector3(0.0, -0.45, 0.0))
			kit.paint(dark, MeshKit.STEEL).at(Vector3(0.0, 15.6, 0.0))
			kit.tube(0.05, 0.03, 2.6, 8)
			kit.paint(Color(1.0, 0.9, 0.62), MeshKit.LIGHT).at(Vector3(1.8, 11.0, 2.9), Vector3(PI * 0.5, 0.0, 0.0))
			kit.tube(0.42, 0.34, 0.55, 14)
			kit.paint(sand, MeshKit.CANVAS).at(Vector3.ZERO)
			for row in 2:
				for i in 7:
					kit.at(Vector3(-3.0 + float(i), 0.3 + float(row) * 0.45, 3.6), Vector3(0.0, 0.1 * float(i % 3 - 1), 0.0))
					kit.blob(Vector3(0.58, 0.27, 0.4), 9, 5)
			kit.at(Vector3.ZERO)
		_:
			# Posición: trinchera con tablones, sacos en hilera doble, casamata con
			# tronera, ametralladora con trípode y cinta, cajas y bidones.
			kit.paint(Color(0.36, 0.29, 0.20), MeshKit.MATTE).at(Vector3.ZERO)
			kit.box(Vector3(19.0, 0.35, 3.4), Vector3(0.0, 0.08, 4.6))
			kit.paint(wood, MeshKit.WOOD)
			for i in 16:
				kit.box(Vector3(1.05, 0.1, 2.9), Vector3(-8.6 + float(i) * 1.15, 0.3, 4.6))
			kit.paint(sand, MeshKit.CANVAS)
			for row in 3:
				for i in 15:
					kit.at(Vector3(-8.4 + float(i) * 1.2 + float(row % 2) * 0.55,
						0.42 + float(row) * 0.46, 3.05 - float(row) * 0.18),
						Vector3(0.0, 0.14 * float((i + row) % 3 - 1), 0.0))
					kit.blob(Vector3(0.66, 0.28, 0.44), 9, 5)
				for i in 5:
					kit.at(Vector3(-7.6, 0.42 + float(row) * 0.46, 2.2 - float(i) * 1.15), Vector3(0.0, PI * 0.5, 0.0))
					kit.blob(Vector3(0.66, 0.28, 0.44), 9, 5)
					kit.at(Vector3(7.6, 0.42 + float(row) * 0.46, 2.2 - float(i) * 1.15), Vector3(0.0, PI * 0.5, 0.0))
					kit.blob(Vector3(0.66, 0.28, 0.44), 9, 5)
			kit.at(Vector3.ZERO).paint(Color(0.46, 0.44, 0.40), MeshKit.MATTE)
			kit.taper(Vector2(7.2, 5.6), Vector2(6.2, 4.6), 2.7, Vector3(0.0, 0.0, -1.6))
			kit.paint(Color(0.38, 0.37, 0.34), MeshKit.MATTE)
			kit.box(Vector3(6.6, 0.4, 5.0), Vector3(0.0, 2.9, -1.6))
			kit.paint(dark, MeshKit.MATTE)
			kit.box(Vector3(2.9, 0.62, 0.25), Vector3(0.0, 1.95, 1.02))
			kit.paint(steel, MeshKit.STEEL)
			for dx in [-1.55, 1.55]:
				kit.box(Vector3(0.28, 1.5, 0.3), Vector3(dx, 1.55, 1.0))
			kit.box(Vector3(3.4, 0.3, 0.3), Vector3(0.0, 2.42, 1.0))
			# Ametralladora sobre trípode junto a la casamata, con caja de cinta.
			kit.paint(dark, MeshKit.STEEL).at(Vector3(4.9, 1.28, 2.2), Vector3(PI * 0.5 - 0.05, 0.0, 0.0))
			kit.tube(0.09, 0.07, 1.9, 10)
			kit.paint(olive, MeshKit.STEEL).at(Vector3(4.9, 1.22, 1.15))
			kit.box(Vector3(0.34, 0.42, 1.15), Vector3.ZERO)
			kit.paint(wood, MeshKit.WOOD).at(Vector3(4.9, 1.18, 0.35))
			kit.box(Vector3(0.24, 0.3, 0.55), Vector3.ZERO)
			kit.paint(dark, MeshKit.STEEL)
			for leg in [Vector3(4.45, 0.0, 2.0), Vector3(5.35, 0.0, 2.0), Vector3(4.9, 0.0, 0.75)]:
				kit.at((leg + Vector3(4.9, 1.15, 1.45)) * 0.5, Vector3(0.5, 0.0, signf(leg.x - 4.9) * 0.42))
				kit.box(Vector3(0.09, 1.45, 0.09), Vector3.ZERO)
			kit.paint(olive, MeshKit.STEEL).at(Vector3(5.65, 0.42, 1.35))
			kit.box(Vector3(0.85, 0.55, 0.6), Vector3.ZERO)
			kit.paint(Color(0.72, 0.60, 0.30), MeshKit.STEEL).at(Vector3(5.3, 0.95, 1.4), Vector3(0.0, 0.0, 0.5))
			kit.box(Vector3(0.5, 0.1, 0.16), Vector3.ZERO)
			kit.at(Vector3.ZERO).paint(wood, MeshKit.WOOD)
			for at in [Vector3(-5.2, 0.0, -3.6), Vector3(-3.8, 0.0, -3.9), Vector3(5.0, 0.0, -3.7),
					Vector3(-4.5, 0.8, -3.75), Vector3(6.3, 0.0, -2.6)]:
				kit.box(Vector3(1.35, 0.75, 0.95), at + Vector3(0.0, 0.42, 0.0))
				kit.paint(Color(0.36, 0.28, 0.18), MeshKit.WOOD)
				kit.box(Vector3(1.42, 0.13, 1.02), at + Vector3(0.0, 0.85, 0.0))
				kit.paint(wood, MeshKit.WOOD)
			for at in [Vector3(-6.6, 0.0, -2.2), Vector3(6.8, 0.0, -4.2)]:
				kit.paint(rust, MeshKit.STEEL).at(at + Vector3(0.0, 0.55, 0.0))
				kit.tube(0.38, 0.38, 1.1, 14)
				kit.paint(steel, MeshKit.STEEL).at(at + Vector3(0.0, 0.88, 0.0))
				kit.tube(0.41, 0.41, 0.1, 14)
			kit.at(Vector3.ZERO)
	kit.at(Vector3.ZERO)


## Detalle extra del interior del hangar y del tanque en reparación (Pablo: lugar
## cerrado, se puede gastar geometría). Misma malla fusionada, sin luces nuevas.
func _hangar_extra_detail(kit: MeshKit, tx: float, tz: float) -> void:
	var steel := Color(0.30, 0.33, 0.34)
	var dark := Color(0.17, 0.18, 0.17)
	var olive := Color(0.34, 0.40, 0.27)
	var olive2 := Color(0.28, 0.34, 0.22)
	var rust := Color(0.52, 0.32, 0.20)
	var wood := Color(0.48, 0.38, 0.24)
	# --- Tanque en reparación: casco inclinado, faldones, torreta con mantelete,
	# cañón con freno de boca, ruedas con bujes y tornillos, oruga con eslabones.
	kit.paint(olive, MeshKit.ARMOR).at(Vector3(tx, 1.72, tz + 3.15), Vector3(0.72, 0.0, 0.0))
	kit.box(Vector3(3.05, 0.24, 1.9), Vector3.ZERO)
	kit.at(Vector3.ZERO).paint(olive2, MeshKit.ARMOR)
	kit.box(Vector3(0.16, 0.85, 6.9), Vector3(tx - 2.02, 1.32, tz))
	kit.box(Vector3(0.16, 0.85, 6.9), Vector3(tx + 2.02, 1.32, tz))
	for side in [-1.0, 1.0]:
		for i in 7:
			kit.paint(rust, MeshKit.STEEL)
			kit.box(Vector3(0.2, 0.34, 0.5), Vector3(tx + side * 2.03, 1.05, tz - 3.0 + float(i)))
	kit.paint(olive, MeshKit.CAST).at(Vector3(tx, 2.62, tz - 0.4))
	kit.taper(Vector2(2.35, 3.1), Vector2(1.85, 2.45), 0.95, Vector3(0.0, -0.42, 0.0), Vector2(0.0, -0.25))
	kit.paint(olive2, MeshKit.CAST).at(Vector3(tx - 0.55, 3.18, tz - 0.85))
	kit.tube(0.42, 0.42, 0.24, 16)
	kit.paint(dark, MeshKit.STEEL).at(Vector3(tx - 0.55, 3.34, tz - 0.85))
	kit.tube(0.34, 0.34, 0.1, 16)
	kit.paint(olive, MeshKit.CAST).at(Vector3(tx + 0.62, 3.14, tz - 0.55))
	kit.tube(0.3, 0.3, 0.2, 14)
	kit.paint(dark, MeshKit.STEEL).at(Vector3(tx, 2.78, tz + 1.18), Vector3(PI * 0.5, 0.0, 0.0))
	kit.tube(0.34, 0.30, 0.55, 14)
	kit.paint(olive2, MeshKit.ARMOR).at(Vector3(tx, 2.78, tz + 1.02))
	kit.box(Vector3(1.15, 0.85, 0.34), Vector3.ZERO)
	kit.paint(dark, MeshKit.STEEL).at(Vector3(tx, 2.86, tz + 4.15), Vector3(PI * 0.5 - 0.06, 0.0, 0.0))
	kit.tube(0.17, 0.17, 0.8, 12)
	kit.at(Vector3(tx, 2.90, tz + 4.62), Vector3(PI * 0.5 - 0.06, 0.0, 0.0))
	kit.tube(0.10, 0.10, 0.22, 10)
	for side in [-1.0, 1.0]:
		for i in 6:
			var wz: float = tz - 2.6 + float(i) * 1.05
			kit.paint(dark, MeshKit.RUBBER).at(Vector3(tx + side * 1.86, 0.55, wz), Vector3(0.0, 0.0, PI * 0.5))
			kit.tube(0.46, 0.46, 0.2, 18)
			kit.paint(olive, MeshKit.STEEL).at(Vector3(tx + side * 1.98, 0.55, wz), Vector3(0.0, 0.0, PI * 0.5))
			kit.tube(0.34, 0.34, 0.14, 18)
			kit.paint(steel, MeshKit.STEEL).at(Vector3(tx + side * 2.06, 0.55, wz), Vector3(0.0, 0.0, PI * 0.5))
			kit.tube(0.15, 0.15, 0.16, 12)
			for lug in 6:
				var la: float = TAU * float(lug) / 6.0
				kit.paint(dark, MeshKit.STEEL).at(Vector3(tx + side * 2.07,
					0.55 + sin(la) * 0.24, wz + cos(la) * 0.24), Vector3(0.0, 0.0, PI * 0.5))
				kit.tube(0.045, 0.045, 0.18, 6)
		# Oruga con eslabones visibles en el lateral que mira al jugador.
		kit.paint(dark, MeshKit.TRACK)
		for i in 22:
			kit.box(Vector3(0.14, 0.3, 0.26), Vector3(tx + side * 2.16, 0.16, tz - 3.15 + float(i) * 0.3))
			kit.box(Vector3(0.14, 0.3, 0.26), Vector3(tx + side * 2.16, 1.02, tz - 3.15 + float(i) * 0.3))
		for i in 4:
			kit.box(Vector3(0.14, 0.28, 0.3), Vector3(tx + side * 2.16, 0.32 + float(i) * 0.2, tz + 3.42 - float(i) * 0.1))
			kit.box(Vector3(0.14, 0.28, 0.3), Vector3(tx + side * 2.16, 0.32 + float(i) * 0.2, tz - 3.42 + float(i) * 0.1))
	kit.at(Vector3.ZERO).paint(rust, MeshKit.STEEL)
	for at in [Vector3(tx - 1.2, 2.16, tz + 1.6), Vector3(tx + 1.1, 2.16, tz - 1.9),
			Vector3(tx - 1.55, 1.5, tz - 0.5), Vector3(tx + 1.56, 1.35, tz + 2.2)]:
		kit.box(Vector3(0.7, 0.05, 0.9), at)
	kit.paint(steel, MeshKit.STEEL)
	for dx in [-1.3, 1.3]:
		for dz in [-2.4, 2.4]:
			kit.box(Vector3(0.72, 0.14, 0.72), Vector3(tx + dx, 0.78, tz + dz))
			kit.box(Vector3(0.6, 0.14, 0.6), Vector3(tx + dx, 0.42, tz + dz))
	# Oruga desmontada en el suelo, enroscada junto al tanque, con eslabones.
	kit.paint(dark, MeshKit.TRACK)
	for i in 26:
		var a: float = TAU * float(i) / 26.0
		kit.at(Vector3(tx + 3.4 + cos(a) * 1.05, 0.22, tz + 3.6 + sin(a) * 1.05), Vector3(0.0, -a, 0.0))
		kit.box(Vector3(0.62, 0.34, 0.3), Vector3.ZERO)
	kit.at(Vector3.ZERO)
	# Herramientas y cables sobre el casco y el suelo.
	kit.paint(Color(0.72, 0.70, 0.64), MeshKit.STEEL)
	for i in 6:
		kit.at(Vector3(tx - 0.9 + float(i) * 0.36, 2.18, tz + 0.9), Vector3(0.0, 0.4 * float(i), 0.0))
		kit.box(Vector3(0.08, 0.05, 0.55), Vector3.ZERO)
	kit.paint(dark, MeshKit.RUBBER)
	for i in 14:
		var t: float = float(i) / 13.0
		kit.at(Vector3(tx + 1.6 + t * 2.6, 0.1 + sin(t * PI) * 0.25, tz - 4.6 + sin(t * 5.0) * 0.5))
		kit.blob(Vector3(0.16, 0.09, 0.16), 8, 4)
	kit.at(Vector3.ZERO)
	# --- Interior: chapa ondulada con remaches, vigas, estanterías con piezas,
	# bidones con etiqueta, cajas con listones, suelo marcado.
	kit.paint(Color(0.38, 0.41, 0.37), MeshKit.STEEL)
	for i in 26:
		kit.box(Vector3(0.14, 6.6, 0.1), Vector3(-10.68, 3.4, -11.4 + float(i) * 0.92))
		kit.box(Vector3(0.14, 6.6, 0.1), Vector3(10.68, 3.4, -11.4 + float(i) * 0.92))
	for i in 24:
		kit.box(Vector3(0.1, 6.6, 0.14), Vector3(-10.4 + float(i) * 0.92, 3.4, -11.68))
	kit.paint(steel, MeshKit.STEEL)
	for z in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		for x in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			kit.at(Vector3(x, 6.78, z), Vector3(PI * 0.5, 0.0, 0.0))
			kit.tube(0.07, 0.07, 0.36, 8)
	kit.at(Vector3.ZERO).paint(rust, MeshKit.STEEL)
	for at in [Vector3(-10.5, 2.2, -6.0), Vector3(10.5, 3.1, 2.0), Vector3(-6.0, 1.4, -11.55),
			Vector3(8.0, 2.6, -11.55), Vector3(-10.5, 4.4, 6.0)]:
		kit.box(Vector3(0.08, 1.6, 0.9) if absf(at.x) > 10.0 else Vector3(0.9, 1.6, 0.08), at)
	kit.paint(wood, MeshKit.WOOD)
	for cz in [-7.0, -1.0, 5.0]:
		for lvl in 4:
			for i in 4:
				var bx: float = 9.65
				var by: float = 0.72 + float(lvl) * 0.95
				var bz: float = cz - 1.85 + float(i) * 1.22
				kit.paint(Color(0.36, 0.28, 0.18), MeshKit.WOOD)
				kit.box(Vector3(0.9, 0.1, 1.0), Vector3(bx, by + 0.34, bz))
				kit.box(Vector3(0.9, 0.1, 1.0), Vector3(bx, by - 0.34, bz))
				kit.box(Vector3(0.08, 0.62, 1.0), Vector3(bx - 0.44, by, bz))
				kit.paint(wood, MeshKit.WOOD)
	for at in [Vector3(8.6, 0.0, 9.6), Vector3(7.7, 0.0, 10.3), Vector3(-9.4, 0.0, -9.8),
			Vector3(-8.5, 0.0, -10.4), Vector3(8.8, 0.0, -9.9), Vector3(-9.6, 0.0, 10.2)]:
		kit.paint(Color(0.76, 0.72, 0.60), MeshKit.MATTE)
		kit.box(Vector3(0.62, 0.5, 0.05), at + Vector3(0.0, 0.58, 0.37))
		kit.paint(Color(0.62, 0.22, 0.14), MeshKit.MATTE)
		kit.box(Vector3(0.62, 0.16, 0.05), at + Vector3(0.0, 0.72, 0.38))
	kit.paint(Color(0.72, 0.60, 0.22), MeshKit.MATTE)
	for i in 9:
		kit.box(Vector3(0.9, 0.03, 0.28), Vector3(-4.0 + float(i) * 1.0, 0.13, 11.2), )
	kit.paint(Color(0.14, 0.14, 0.13), MeshKit.MATTE)
	for i in 5:
		kit.at(Vector3(-3.2 + float(i) * 1.7, 0.13, -5.5 + float(i % 2) * 2.2), Vector3(-PI * 0.5, 0.0, 0.0))
		kit.disc(0.85, 14)
	kit.at(Vector3.ZERO)
	# Banco: torno con mordazas, lámpara de brazo, piezas y trapos.
	kit.paint(steel, MeshKit.STEEL)
	kit.box(Vector3(0.7, 0.28, 0.5), Vector3(2.7, 1.62, -10.9))
	kit.box(Vector3(0.18, 0.5, 0.5), Vector3(2.42, 1.85, -10.9))
	kit.box(Vector3(0.18, 0.5, 0.5), Vector3(2.98, 1.85, -10.9))
	kit.at(Vector3(2.7, 1.72, -10.55), Vector3(PI * 0.5, 0.0, 0.0))
	kit.tube(0.05, 0.05, 0.7, 8)
	kit.paint(dark, MeshKit.STEEL).at(Vector3(6.1, 1.75, -11.15), Vector3(0.0, 0.0, 0.7))
	kit.box(Vector3(0.09, 1.3, 0.09), Vector3.ZERO)
	kit.paint(Color(0.24, 0.34, 0.28), MeshKit.STEEL).at(Vector3(5.72, 2.42, -11.1), Vector3(0.5, 0.0, 0.0))
	kit.tube(0.12, 0.34, 0.42, 14)
	kit.paint(Color(1.0, 0.88, 0.60), MeshKit.LIGHT).at(Vector3(5.72, 2.28, -11.0))
	kit.blob(Vector3(0.13, 0.1, 0.13), 10, 5)
	kit.at(Vector3.ZERO).paint(Color(0.55, 0.52, 0.44), MeshKit.CANVAS)
	kit.blob(Vector3(0.42, 0.12, 0.3), 9, 5)
	kit.at(Vector3(4.9, 1.16, -10.7))
	kit.blob(Vector3(0.42, 0.12, 0.3), 9, 5)
	kit.at(Vector3.ZERO)

# ---------------------------------------------------------------- hangar y noche

## Hangar enemigo detallado alrededor del punto de piezas (feedback de Pablo):
## nave de chapa ondulada con puerta corredera abierta, cerchas, lucernarios,
## lámparas colgantes, tanque en reparación con grúa puente, estanterías,
## banco de trabajo, cajas/barriles de cobertura y dos focos con cono visible
## que barren el patio. Geometría fusionada en una malla (MeshKit); solo dos
## luces reales dentro más los dos focos. La pieza está al fondo, junto al banco.
func _build_hangar() -> void:
	if _hangar != null and is_instance_valid(_hangar):
		_hangar.queue_free()
	_hangar_lights.clear()
	_hangar = Node3D.new()
	_hangar.name = "HangarEnemigo"
	var center: Vector3 = _parts.global_position
	_hangar.position = Vector3(center.x, Terrain.height(center.x, center.z), center.z)
	# La puerta mira hacia el tanque del jugador (+Z local tras el giro).
	var to_player: Vector2 = Vector2(player.global_position.x - center.x,
		player.global_position.z - center.z)
	_hangar.rotation.y = atan2(to_player.x, to_player.y)
	world.add_child(_hangar)
	var kit := MeshKit.new()
	var wall := Color(0.42, 0.45, 0.40)
	var wall_in := Color(0.50, 0.51, 0.45)
	var steel := Color(0.30, 0.33, 0.34)
	var dark := Color(0.20, 0.21, 0.20)
	var wood := Color(0.48, 0.38, 0.24)
	var olive := Color(0.32, 0.38, 0.24)
	var rust := Color(0.48, 0.30, 0.20)
	# Suelo de hormigón con juntas, franja de paso y manchas de aceite.
	kit.paint(Color(0.46, 0.46, 0.44), MeshKit.MATTE).at(Vector3.ZERO)
	kit.box(Vector3(23.0, 0.16, 25.0), Vector3(0.0, 0.02, 0.0))
	kit.paint(Color(0.36, 0.36, 0.34), MeshKit.MATTE)
	for i in range(-2, 3):
		kit.box(Vector3(22.6, 0.03, 0.09), Vector3(0.0, 0.11, float(i) * 4.8))
		kit.box(Vector3(0.09, 0.03, 24.6), Vector3(float(i) * 4.4, 0.11, 0.0))
	kit.paint(Color(0.72, 0.60, 0.22), MeshKit.MATTE)
	for side in [-1.0, 1.0]:
		kit.box(Vector3(0.16, 0.03, 21.0), Vector3(side * 3.4, 0.12, 0.0))
	kit.paint(Color(0.16, 0.16, 0.15), MeshKit.MATTE)
	for at in [Vector3(-5.4, 0.12, -2.0), Vector3(4.6, 0.12, -7.4), Vector3(-2.0, 0.12, 6.0)]:
		kit.at(at, Vector3(-PI * 0.5, 0.0, 0.0))
		kit.disc(1.5, 14)
	kit.at(Vector3.ZERO)
	# Paredes: fondo, laterales y frontal con puerta de 7 m; zócalo y cornisa.
	kit.paint(wall, MeshKit.STEEL)
	kit.box(Vector3(22.0, 7.0, 0.5), Vector3(0.0, 3.5, -12.0))
	kit.box(Vector3(0.5, 7.0, 24.0), Vector3(-11.0, 3.5, 0.0))
	kit.box(Vector3(0.5, 7.0, 24.0), Vector3(11.0, 3.5, 0.0))
	kit.box(Vector3(7.5, 7.0, 0.5), Vector3(-7.25, 3.5, 12.0))
	kit.box(Vector3(7.5, 7.0, 0.5), Vector3(7.25, 3.5, 12.0))
	kit.box(Vector3(7.0, 1.8, 0.5), Vector3(0.0, 6.1, 12.0))
	kit.paint(Color(0.34, 0.35, 0.31), MeshKit.MATTE)
	kit.box(Vector3(22.3, 0.9, 0.7), Vector3(0.0, 0.45, -12.0))
	kit.box(Vector3(0.7, 0.9, 24.3), Vector3(-11.0, 0.45, 0.0))
	kit.box(Vector3(0.7, 0.9, 24.3), Vector3(11.0, 0.45, 0.0))
	kit.paint(steel, MeshKit.STEEL)
	kit.box(Vector3(22.6, 0.35, 0.8), Vector3(0.0, 7.05, -12.0))
	kit.box(Vector3(22.6, 0.35, 0.8), Vector3(0.0, 7.05, 12.0))
	# Chapa ondulada: nervios verticales por dentro y por fuera.
	kit.paint(wall_in, MeshKit.STEEL)
	for i in 19:
		var x: float = -9.9 + float(i) * 1.1
		kit.box(Vector3(0.14, 6.9, 0.1), Vector3(x, 3.45, -11.7))
		kit.box(Vector3(0.14, 6.9, 0.1), Vector3(x, 3.45, -12.3))
	for i in 21:
		var z: float = -11.0 + float(i) * 1.1
		for side in [-1.0, 1.0]:
			kit.box(Vector3(0.1, 6.9, 0.14), Vector3(side * 10.7, 3.45, z))
			kit.box(Vector3(0.1, 6.9, 0.14), Vector3(side * 11.3, 3.45, z))
	# Pilares interiores con cartelas y contrafuertes exteriores.
	kit.paint(steel, MeshKit.STEEL)
	for z in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		for side in [-1.0, 1.0]:
			kit.box(Vector3(0.42, 7.0, 0.42), Vector3(side * 10.55, 3.5, z))
			kit.box(Vector3(0.8, 0.25, 0.8), Vector3(side * 10.55, 0.14, z))
			kit.at(Vector3(side * 11.55, 1.7, z), Vector3(0.0, 0.0, side * 0.62))
			kit.box(Vector3(0.4, 4.4, 0.4), Vector3.ZERO)
			kit.at(Vector3.ZERO)
	# Ventanas altas laterales y del fondo, con marco y travesaños.
	for z in [-7.5, -2.5, 2.5, 7.5]:
		for side in [-1.0, 1.0]:
			kit.paint(Color(0.62, 0.72, 0.76), MeshKit.GLASS)
			kit.box(Vector3(0.12, 1.5, 3.2), Vector3(side * 10.78, 5.5, z))
			kit.paint(steel, MeshKit.STEEL)
			kit.box(Vector3(0.16, 0.14, 3.4), Vector3(side * 10.74, 6.3, z))
			kit.box(Vector3(0.16, 0.14, 3.4), Vector3(side * 10.74, 4.7, z))
			kit.box(Vector3(0.16, 1.6, 0.12), Vector3(side * 10.74, 5.5, z))
	for x in [-6.0, 0.0, 6.0]:
		kit.paint(Color(0.62, 0.72, 0.76), MeshKit.GLASS)
		kit.box(Vector3(3.2, 1.5, 0.12), Vector3(x, 5.5, -11.72))
		kit.paint(steel, MeshKit.STEEL)
		kit.box(Vector3(3.4, 0.14, 0.16), Vector3(x, 6.3, -11.7))
		kit.box(Vector3(0.12, 1.6, 0.16), Vector3(x, 5.5, -11.7))
	# Tejado a dos aguas con cumbrera, canalones, lucernarios y respiraderos.
	for side in [-1.0, 1.0]:
		kit.paint(Color(0.30, 0.32, 0.30), MeshKit.STEEL)
		kit.at(Vector3(side * 5.6, 8.35, 0.0), Vector3(0.0, 0.0, -side * 0.245))
		kit.box(Vector3(12.4, 0.22, 25.6), Vector3.ZERO)
		kit.paint(Color(0.55, 0.66, 0.70), MeshKit.GLASS)
		for z in [-7.0, 0.0, 7.0]:
			kit.box(Vector3(3.4, 0.1, 4.6), Vector3(side * 0.8, 0.16, z))
		kit.at(Vector3.ZERO)
		kit.paint(steel, MeshKit.STEEL)
		kit.at(Vector3(side * 11.45, 6.95, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
		kit.tube(0.18, 0.18, 25.2, 8)
		kit.at(Vector3.ZERO)
	kit.paint(steel, MeshKit.STEEL)
	kit.box(Vector3(0.7, 0.4, 25.6), Vector3(0.0, 9.85, 0.0))
	for z in [-8.0, 8.0]:
		kit.at(Vector3(0.0, 10.35, z))
		kit.tube(0.42, 0.42, 0.9, 10)
		kit.at(Vector3(0.0, 10.95, z))
		kit.tube(0.75, 0.25, 0.45, 10)
	kit.at(Vector3.ZERO)
	# Cerchas: tirantes, pares inclinados y correas longitudinales.
	kit.paint(Color(0.26, 0.28, 0.27), MeshKit.STEEL)
	for z in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		kit.box(Vector3(21.4, 0.32, 0.3), Vector3(0.0, 7.0, z))
		for side in [-1.0, 1.0]:
			kit.at(Vector3(side * 5.35, 8.25, z), Vector3(0.0, 0.0, -side * 0.245))
			kit.box(Vector3(11.6, 0.3, 0.28), Vector3.ZERO)
			kit.at(Vector3.ZERO)
			kit.box(Vector3(0.18, 1.5, 0.18), Vector3(side * 5.35, 7.75, z))
		kit.box(Vector3(0.2, 2.6, 0.2), Vector3(0.0, 8.3, z))
	for x in [-7.5, -3.8, 3.8, 7.5]:
		kit.box(Vector3(0.18, 0.18, 24.0), Vector3(x, 8.15 - absf(x) * 0.245, 0.0))
	# Puerta corredera abierta: carriles, hojas con marco y diagonales.
	kit.paint(steel, MeshKit.STEEL)
	kit.box(Vector3(16.0, 0.22, 0.22), Vector3(0.0, 5.45, 12.45))
	kit.box(Vector3(16.0, 0.16, 0.3), Vector3(0.0, 0.1, 12.4))
	for side in [-1.0, 1.0]:
		var cx: float = side * 5.6
		kit.paint(Color(0.38, 0.42, 0.36), MeshKit.STEEL)
		kit.box(Vector3(3.9, 5.1, 0.16), Vector3(cx, 2.65, 12.42))
		kit.paint(steel, MeshKit.STEEL)
		kit.box(Vector3(4.0, 0.24, 0.24), Vector3(cx, 5.25, 12.42))
		kit.box(Vector3(4.0, 0.24, 0.24), Vector3(cx, 0.25, 12.42))
		kit.box(Vector3(0.24, 5.1, 0.24), Vector3(cx - 1.9, 2.65, 12.42))
		kit.box(Vector3(0.24, 5.1, 0.24), Vector3(cx + 1.9, 2.65, 12.42))
		kit.at(Vector3(cx, 2.65, 12.42), Vector3(0.0, 0.0, side * 0.92))
		kit.box(Vector3(0.2, 6.2, 0.2), Vector3.ZERO)
		kit.at(Vector3.ZERO)
		for dx in [-1.4, 1.4]:
			kit.at(Vector3(cx + dx, 5.55, 12.45), Vector3(0.0, 0.0, PI * 0.5))
			kit.tube(0.17, 0.17, 0.12, 10)
			kit.at(Vector3.ZERO)
	# Tanque enemigo en reparación, a la izquierda: sobre caballetes, una oruga
	# fuera apoyada en la pared, tapa del motor abierta y ruedas a la vista.
	var tx := -5.6
	var tz := -2.5
	kit.paint(olive, MeshKit.ARMOR)
	kit.box(Vector3(3.1, 1.05, 6.4), Vector3(tx, 1.25, tz))
	kit.at(Vector3(tx, 1.15, tz + 3.55), Vector3(0.62, 0.0, 0.0))
	kit.box(Vector3(3.0, 0.28, 1.5), Vector3.ZERO)
	kit.at(Vector3.ZERO)
	kit.box(Vector3(2.9, 0.35, 5.6), Vector3(tx, 1.95, tz - 0.2))
	kit.at(Vector3(tx, 2.55, tz - 0.4))
	kit.tube(1.25, 1.05, 0.85, 12)
	kit.at(Vector3(tx, 2.62, tz + 1.9), Vector3(PI * 0.5 - 0.06, 0.0, 0.0))
	kit.tube(0.13, 0.10, 3.6, 10)
	kit.at(Vector3.ZERO)
	kit.paint(dark, MeshKit.TRACK)
	kit.box(Vector3(0.62, 0.95, 6.7), Vector3(tx + 1.85, 0.62, tz))
	kit.paint(Color(0.24, 0.27, 0.20), MeshKit.ARMOR)
	for i in 6:
		kit.at(Vector3(tx - 1.78, 0.55, tz - 2.6 + float(i) * 1.05), Vector3(0.0, 0.0, PI * 0.5))
		kit.tube(0.42, 0.42, 0.22, 12)
		kit.at(Vector3(tx + 2.2, 0.55, tz - 2.6 + float(i) * 1.05), Vector3(0.0, 0.0, PI * 0.5))
		kit.tube(0.42, 0.42, 0.16, 12)
	kit.at(Vector3.ZERO)
	kit.paint(dark, MeshKit.TRACK)
	kit.at(Vector3(-10.15, 1.5, 3.4), Vector3(0.0, 0.25, 0.32))
	kit.box(Vector3(0.5, 3.1, 1.1), Vector3.ZERO)
	kit.at(Vector3.ZERO)
	kit.paint(steel, MeshKit.STEEL)
	for dx in [-1.3, 1.3]:
		for dz in [-2.4, 2.4]:
			kit.box(Vector3(0.5, 0.75, 0.5), Vector3(tx + dx, 0.38, tz + dz))
	kit.paint(olive, MeshKit.ARMOR)
	kit.at(Vector3(tx - 0.8, 2.45, tz - 2.9), Vector3(-0.85, 0.0, 0.0))
	kit.box(Vector3(1.5, 0.12, 1.6), Vector3.ZERO)
	kit.at(Vector3.ZERO)
	kit.paint(Color(0.28, 0.28, 0.27), MeshKit.STEEL)
	kit.box(Vector3(1.7, 0.55, 1.4), Vector3(tx + 0.5, 2.2, tz - 2.7))
	# Grúa puente sobre el tanque con motor colgando de la cadena.
	kit.paint(Color(0.62, 0.50, 0.20), MeshKit.STEEL)
	kit.box(Vector3(20.6, 0.42, 0.5), Vector3(0.0, 6.55, tz - 2.7))
	kit.box(Vector3(0.9, 0.7, 0.9), Vector3(tx + 0.5, 6.15, tz - 2.7))
	kit.paint(dark, MeshKit.STEEL)
	kit.box(Vector3(0.07, 2.6, 0.07), Vector3(tx + 0.5, 4.6, tz - 2.7))
	kit.paint(Color(0.34, 0.35, 0.33), MeshKit.STEEL)
	kit.box(Vector3(1.25, 0.8, 1.0), Vector3(tx + 0.5, 3.15, tz - 2.7))
	kit.at(Vector3(tx + 0.5, 3.72, tz - 2.7), Vector3(0.0, 0.0, PI * 0.5))
	kit.tube(0.3, 0.3, 0.9, 10)
	kit.at(Vector3.ZERO)
	# Estanterías de la pared derecha con cajas, bidones y repuestos.
	for cz in [-7.0, -1.0, 5.0]:
		kit.paint(steel, MeshKit.STEEL)
		for dx in [0.0, 1.5]:
			for dz in [-2.4, 2.4]:
				kit.box(Vector3(0.16, 3.4, 0.16), Vector3(8.9 + dx, 1.7, cz + dz))
		for lvl in 4:
			kit.paint(wood, MeshKit.WOOD)
			kit.box(Vector3(1.7, 0.1, 5.2), Vector3(9.65, 0.35 + float(lvl) * 0.95, cz))
			for i in 4:
				var tone: Color = [wood, olive, rust, Color(0.55, 0.50, 0.38)][(i + lvl) % 4]
				kit.paint(tone, MeshKit.WOOD)
				kit.box(Vector3(0.85, 0.62, 0.95),
					Vector3(9.65, 0.72 + float(lvl) * 0.95, cz - 1.85 + float(i) * 1.22))
	# Banco de trabajo al fondo con torno, herramientas y caja de herramientas.
	kit.paint(wood, MeshKit.WOOD)
	kit.box(Vector3(4.6, 0.18, 1.25), Vector3(4.4, 1.02, -10.9))
	kit.paint(steel, MeshKit.STEEL)
	for dx in [-2.05, 2.05]:
		for dz in [-0.45, 0.45]:
			kit.box(Vector3(0.16, 0.95, 0.16), Vector3(4.4 + dx, 0.48, -10.9 + dz))
	kit.box(Vector3(4.3, 0.1, 1.0), Vector3(4.4, 0.28, -10.9))
	kit.paint(Color(0.25, 0.32, 0.38), MeshKit.STEEL)
	kit.box(Vector3(0.55, 0.4, 0.45), Vector3(2.7, 1.32, -10.9))
	kit.paint(Color(0.62, 0.24, 0.18), MeshKit.STEEL)
	kit.box(Vector3(0.95, 0.42, 0.45), Vector3(5.6, 1.32, -11.0))
	kit.box(Vector3(0.6, 0.09, 0.12), Vector3(5.6, 1.6, -11.0))
	kit.paint(Color(0.75, 0.72, 0.66), MeshKit.STEEL)
	for i in 5:
		kit.at(Vector3(3.5 + float(i) * 0.34, 1.16, -10.55), Vector3(0.0, 0.3 * float(i), 0.0))
		kit.box(Vector3(0.07, 0.05, 0.5), Vector3.ZERO)
		kit.at(Vector3.ZERO)
	# Panel de herramientas en la pared del fondo.
	kit.paint(Color(0.40, 0.34, 0.24), MeshKit.WOOD)
	kit.box(Vector3(3.6, 1.7, 0.1), Vector3(-3.4, 2.5, -11.68))
	kit.paint(Color(0.72, 0.70, 0.64), MeshKit.STEEL)
	for i in 6:
		kit.box(Vector3(0.09, 0.75, 0.08), Vector3(-4.9 + float(i) * 0.6, 2.55, -11.58))
		kit.box(Vector3(0.3, 0.12, 0.08), Vector3(-4.9 + float(i) * 0.6, 2.95, -11.58))
	# Cajas y bidones de cobertura (zonas de sombra) repartidos sin tapar el paso.
	var crate_spots := [Vector3(6.4, 0.0, 4.6), Vector3(-7.6, 0.0, 7.4),
		Vector3(7.2, 0.0, -4.4), Vector3(-1.8, 0.0, -8.6), Vector3(1.6, 0.0, 8.2)]
	for at in crate_spots:
		kit.paint(wood, MeshKit.WOOD)
		kit.box(Vector3(2.3, 1.5, 2.3), at + Vector3(0.0, 0.85, 0.0))
		kit.paint(Color(0.40, 0.31, 0.19), MeshKit.WOOD)
		kit.box(Vector3(1.6, 1.1, 1.6), at + Vector3(0.25, 2.15, -0.2))
		kit.paint(steel, MeshKit.STEEL)
		kit.box(Vector3(2.36, 0.14, 2.36), at + Vector3(0.0, 1.62, 0.0))
	for at in [Vector3(8.6, 0.0, 9.6), Vector3(7.7, 0.0, 10.3), Vector3(-9.4, 0.0, -9.8),
			Vector3(-8.5, 0.0, -10.4), Vector3(8.8, 0.0, -9.9), Vector3(-9.6, 0.0, 10.2)]:
		kit.paint([olive, rust, Color(0.30, 0.36, 0.40)][int(absf(at.x + at.z)) % 3], MeshKit.STEEL)
		kit.at(at + Vector3(0.0, 0.55, 0.0))
		kit.tube(0.36, 0.36, 1.1, 12)
		kit.at(at + Vector3(0.0, 0.85, 0.0))
		kit.tube(0.39, 0.39, 0.09, 12)
	kit.at(Vector3.ZERO)
	# Neumáticos y ruedas de repuesto junto a la puerta; sacos terreros fuera.
	kit.paint(dark, MeshKit.RUBBER)
	for i in 3:
		kit.at(Vector3(-9.7, 0.32 + float(i) * 0.55, 8.6), Vector3(0.0, 0.0, 0.0))
		kit.tube(0.62, 0.62, 0.5, 14)
	kit.at(Vector3.ZERO)
	kit.paint(Color(0.52, 0.46, 0.33), MeshKit.CANVAS)
	for row in 3:
		for i in 6:
			kit.at(Vector3(-7.6 + float(i) * 0.95 + float(row % 2) * 0.4,
				0.28 + float(row) * 0.42, 13.6), Vector3(0.0, 0.12 * float(i % 3 - 1), 0.0))
			kit.blob(Vector3(0.52, 0.26, 0.34), 8, 4)
	kit.at(Vector3.ZERO)
	_hangar_extra_detail(kit, tx, tz)
	var mesh := MeshInstance3D.new()
	mesh.name = "HangarDetalle"
	mesh.mesh = kit.commit()
	mesh.material_override = VectorMaterials.armor(
		TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
	_hangar.add_child(mesh)
	# Colisiones: paredes, tanque en reparación, estanterías, banco y cajas.
	_hangar_solid(Vector3(22.0, 7.0, 0.6), Vector3(0.0, 3.5, -12.0))
	_hangar_solid(Vector3(0.6, 7.0, 24.0), Vector3(-11.0, 3.5, 0.0))
	_hangar_solid(Vector3(0.6, 7.0, 24.0), Vector3(11.0, 3.5, 0.0))
	_hangar_solid(Vector3(7.5, 7.0, 0.6), Vector3(-7.25, 3.5, 12.0))
	_hangar_solid(Vector3(7.5, 7.0, 0.6), Vector3(7.25, 3.5, 12.0))
	_hangar_solid(Vector3(4.6, 2.6, 7.2), Vector3(tx, 1.3, tz))
	for cz in [-7.0, -1.0, 5.0]:
		_hangar_solid(Vector3(1.9, 3.4, 5.4), Vector3(9.65, 1.7, cz))
	_hangar_solid(Vector3(4.6, 1.2, 1.4), Vector3(4.4, 0.6, -10.9))
	for at in crate_spots:
		_hangar_solid(Vector3(2.3, 2.7, 2.3), at + Vector3(0.0, 1.35, 0.0))
	# Lámparas colgantes APAGADAS (Pablo): dentro del hangar no puede haber
	# luces, porque te verían siempre; la vigilancia es fuera. Solo el
	# atrezo: cable, pantalla y bombilla fría, sin luz real ni emisiva.
	for i in 3:
		var z: float = -7.5 + float(i) * 7.5
		_hangar_glow_box(Vector3(0.05, 1.3, 0.05), Vector3(0.0, 6.9, z), dark, 0.0)
		var shade := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.16
		cone.bottom_radius = 0.62
		cone.height = 0.5
		cone.radial_segments = 14
		shade.mesh = cone
		shade.material_override = VectorMaterials.paint(Color(0.24, 0.34, 0.28))
		shade.position = Vector3(0.0, 6.05, z)
		_hangar.add_child(shade)
		_hangar_glow_box(Vector3(0.34, 0.22, 0.34), Vector3(0.0, 5.82, z),
			Color(0.16, 0.16, 0.15), 0.0)
	# Haz de luz que entra por la puerta y por los lucernarios (falso, sin luz real).
	# Carteles y rótulo.
	# Dos focos en postes a los lados de la puerta, con cono visible, barriendo.
	for side in [-1.0, 1.0]:
		var pole := MeshInstance3D.new()
		var post := CylinderMesh.new()
		post.top_radius = 0.09
		post.bottom_radius = 0.12
		post.height = 6.4
		pole.mesh = post
		pole.material_override = VectorMaterials.paint(dark)
		pole.position = Vector3(side * 8.6, 3.2, 15.5)
		_hangar.add_child(pole)
		_hangar_glow_box(Vector3(0.55, 0.42, 0.4), Vector3(side * 8.6, 6.5, 15.5),
			Color(1.0, 0.92, 0.72), 2.6)
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.92, 0.72)
		spot.light_energy = 9.0
		spot.spot_range = 46.0
		spot.spot_angle = 23.0
		spot.spot_attenuation = 0.6
		spot.position = Vector3(side * 8.6, 6.5, 15.5)
		spot.set_meta("phase", side * 1.7)
		# Hacia fuera, barriendo la salida: dentro del hangar no hay luces.
		spot.set_meta("base_yaw", PI)
		_hangar.add_child(spot)
		_hangar_lights.append(spot)
		_light_beam(spot, 19.0, 7.6, 0.20)
	# La pieza, al fondo junto al banco de trabajo.
	_parts.position = _hangar.global_transform * Vector3(4.4, 0.1, -8.6)
	# Salida de la zona del hangar (escape nocturno): marca en el radar fuera
	# del patio de los focos, en la dirección de la puerta.
	_escape_mark = Node3D.new()
	_escape_mark.name = "SalidaHangar"
	_escape_mark.position = _hangar.global_transform * Vector3(0.0, 0.0, 66.0)
	_escape_mark.add_to_group(&"radar_marks")
	_escape_mark.set_meta("radar_color", Color(1.0, 0.72, 0.25))
	_escape_mark.set_meta("radar_shape", "diamond")
	_escape_mark.set_meta("radar_blink", true)
	world.add_child(_escape_mark)
	_build_escape_guards()


func _hangar_solid(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.collision_mask = 0
	body.position = at
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	body.add_child(shape)
	_hangar.add_child(body)


func _hangar_glow_box(size: Vector3, at: Vector3, color: Color, energy: float) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	if energy > 0.0:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = energy
		mesh.material_override = mat
	else:
		mesh.material_override = VectorMaterials.paint(color)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	_hangar.add_child(mesh)





## Haz de luz creíble (Pablo: nada de bloques amarillos semitransparentes):
## dos conos anidados con el shader de caída suave (borde difuminado por
## fresnel y desvanecido con la distancia), lente brillante en el origen y
## el SpotLight3D poniendo la mancha con degradado en el suelo.
func _light_beam(parent: Node3D, length: float, radius: float, strength: float) -> void:
	for layer in [[1.0, strength], [0.55, strength * 1.7]]:
		var cone := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.22
		shape.bottom_radius = radius * float(layer[0])
		shape.height = length
		shape.radial_segments = 24
		shape.rings = 4
		shape.cap_top = false
		shape.cap_bottom = false
		cone.mesh = shape
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/searchlight_cone.gdshader")
		mat.set_shader_parameter("strength", float(layer[1]))
		cone.material_override = mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.rotation.x = PI * 0.5
		cone.position.z = -length * 0.5
		parent.add_child(cone)
	var lens := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.34
	ball.height = 0.68
	ball.radial_segments = 14
	ball.rings = 7
	lens.mesh = ball
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(1.0, 0.95, 0.82)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.92, 0.72)
	lens_mat.emission_energy_multiplier = 4.0
	lens.material_override = lens_mat
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lens)


## Salida del hangar con sigilo de verdad (Pablo): dentro no hay luces ni
## detección; fuera, mucha vigilancia — cuatro torres y cuatro tanques
## apostados barriendo la salida y el camino de vuelta con patrones
## desfasados que dejan huecos para esquivarlos. No disparan (modelos
## estáticos) y su luz entra en la detección solo fuera del hangar.
func _build_escape_guards() -> void:
	var wood := Color(0.38, 0.30, 0.20)
	var dark := Color(0.20, 0.21, 0.20)
	var olive := Color(0.33, 0.39, 0.26)
	var steel := Color(0.30, 0.33, 0.34)
	for spec in [[-1.0, 27.0, 39.0, 0.0], [1.0, 27.0, 39.0, 1.3],
			[-1.0, 52.0, 63.0, 2.6], [1.0, 52.0, 63.0, 3.9]]:
		var side: float = spec[0]
		var phase_off: float = spec[3]
		# Torre de vigilancia a cada lado de la salida y del camino de vuelta.
		var kit := MeshKit.new()
		var at := Vector3(side * (17.0 if spec[1] < 40.0 else 20.0), 0.0, spec[1])
		for leg in [Vector2(-1.9, -1.9), Vector2(1.9, -1.9), Vector2(-1.9, 1.9), Vector2(1.9, 1.9)]:
			kit.paint(wood, MeshKit.WOOD).at(at + Vector3(leg.x * 0.8, 5.0, leg.y * 0.8),
				Vector3(leg.y * 0.04, 0.0, -leg.x * 0.04))
			kit.box(Vector3(0.42, 10.2, 0.42), Vector3.ZERO)
		kit.at(Vector3.ZERO).paint(wood, MeshKit.WOOD)
		for lvl in [2.4, 5.4, 8.4]:
			var half: float = 1.9 - lvl * 0.038
			kit.box(Vector3(half * 2.0, 0.22, 0.22), Vector3(at.x, lvl, at.z + half))
			kit.box(Vector3(half * 2.0, 0.22, 0.22), Vector3(at.x, lvl, at.z - half))
			kit.box(Vector3(0.22, 0.22, half * 2.0), Vector3(at.x + half, lvl, at.z))
			kit.box(Vector3(0.22, 0.22, half * 2.0), Vector3(at.x - half, lvl, at.z))
			kit.at(at + Vector3(0.0, lvl + 1.5, half), Vector3(0.0, 0.0, 0.72))
			kit.box(Vector3(0.16, 4.4, 0.16), Vector3.ZERO)
			kit.at(at + Vector3(0.0, lvl + 1.5, -half), Vector3(0.0, 0.0, -0.72))
			kit.box(Vector3(0.16, 4.4, 0.16), Vector3.ZERO)
			kit.at(Vector3.ZERO)
		kit.paint(wood, MeshKit.WOOD)
		kit.box(Vector3(5.4, 0.4, 5.4), at + Vector3(0.0, 10.15, 0.0))
		kit.paint(olive, MeshKit.WOOD)
		kit.box(Vector3(4.4, 1.5, 4.4), at + Vector3(0.0, 11.05, 0.0))
		kit.paint(Color(0.16, 0.22, 0.26), MeshKit.GLASS)
		kit.box(Vector3(3.8, 0.8, 0.1), at + Vector3(0.0, 11.35, -2.24))
		kit.box(Vector3(0.1, 0.8, 3.8), at + Vector3(-side * 2.24, 11.35, 0.0))
		kit.paint(Color(0.32, 0.27, 0.20), MeshKit.WOOD).at(at + Vector3(0.0, 11.85, 0.0))
		kit.taper(Vector2(6.2, 6.2), Vector2(0.7, 0.7), 1.8, Vector3(0.0, 0.0, 0.0))
		kit.at(Vector3.ZERO)
		var tower := MeshInstance3D.new()
		tower.name = "TorreSalida"
		tower.mesh = kit.commit()
		tower.material_override = VectorMaterials.armor(
			TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
		_hangar.add_child(tower)
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.93, 0.74)
		spot.light_energy = 30.0
		spot.spot_range = 58.0
		spot.spot_angle = 17.0
		spot.spot_attenuation = 0.85
		spot.shadow_enabled = false
		spot.position = at + Vector3(-side * 1.6, 11.2, -1.8)
		spot.set_meta("phase", side * 2.3 + phase_off)
		spot.set_meta("base_yaw", side * 0.55)
		spot.set_meta("sweep_amp", 0.55)
		spot.set_meta("sweep_speed", 0.42)
		spot.set_meta("pitch", -0.34)
		_hangar.add_child(spot)
		_hangar_lights.append(spot)
		_light_beam(spot, 34.0, 9.5, 0.18)
		# Tanque enemigo apostado con los faros barriendo la salida.
		var tkit := MeshKit.new()
		var tp := Vector3(side * (12.5 if spec[2] < 50.0 else 15.0), 0.0, spec[2])
		tkit.paint(olive, MeshKit.ARMOR).at(tp)
		tkit.box(Vector3(3.1, 1.05, 6.4), Vector3(0.0, 1.15, 0.0))
		tkit.at(tp + Vector3(0.0, 1.05, -3.55), Vector3(-0.62, 0.0, 0.0))
		tkit.box(Vector3(3.0, 0.28, 1.5), Vector3.ZERO)
		tkit.at(tp).paint(Color(0.28, 0.34, 0.22), MeshKit.ARMOR)
		tkit.box(Vector3(2.9, 0.35, 5.6), Vector3(0.0, 1.85, 0.2))
		tkit.box(Vector3(0.16, 0.8, 6.9), Vector3(-2.02, 1.22, 0.0))
		tkit.box(Vector3(0.16, 0.8, 6.9), Vector3(2.02, 1.22, 0.0))
		tkit.paint(olive, MeshKit.CAST).at(tp + Vector3(0.0, 2.45, 0.4))
		tkit.taper(Vector2(2.35, 3.1), Vector2(1.85, 2.45), 0.95, Vector3(0.0, -0.42, 0.0), Vector2(0.0, 0.25))
		tkit.paint(dark, MeshKit.STEEL).at(tp + Vector3(0.0, 2.62, -1.55), Vector3(PI * 0.5, 0.0, 0.0))
		tkit.tube(0.30, 0.26, 0.55, 14)
		tkit.at(tp + Vector3(0.0, 2.62, -3.6), Vector3(PI * 0.5, 0.0, 0.0))
		tkit.tube(0.12, 0.10, 3.8, 12)
		tkit.at(tp + Vector3(0.0, 2.62, -5.35), Vector3(PI * 0.5, 0.0, 0.0))
		tkit.tube(0.17, 0.17, 0.7, 12)
		for tside in [-1.0, 1.0]:
			tkit.paint(dark, MeshKit.TRACK).at(tp)
			tkit.box(Vector3(0.62, 0.95, 6.7), Vector3(tside * 1.85, 0.55, 0.0))
			for i in 6:
				var wz: float = -2.6 + float(i) * 1.05
				tkit.paint(dark, MeshKit.RUBBER).at(tp + Vector3(tside * 1.98, 0.55, wz), Vector3(0.0, 0.0, PI * 0.5))
				tkit.tube(0.46, 0.46, 0.18, 16)
				tkit.paint(olive, MeshKit.STEEL).at(tp + Vector3(tside * 2.08, 0.55, wz), Vector3(0.0, 0.0, PI * 0.5))
				tkit.tube(0.3, 0.3, 0.12, 16)
			tkit.paint(dark, MeshKit.TRACK)
			for i in 22:
				tkit.box(Vector3(0.14, 0.3, 0.26), tp + Vector3(tside * 2.16, 0.16, -3.15 + float(i) * 0.3))
				tkit.box(Vector3(0.14, 0.3, 0.26), tp + Vector3(tside * 2.16, 0.95, -3.15 + float(i) * 0.3))
		tkit.at(Vector3.ZERO).paint(steel, MeshKit.STEEL)
		for dx in [-0.95, 0.95]:
			tkit.box(Vector3(0.42, 0.34, 0.3), tp + Vector3(dx, 1.5, -3.25))
		var guard_tank := MeshInstance3D.new()
		guard_tank.name = "TanqueSalida"
		guard_tank.mesh = tkit.commit()
		guard_tank.material_override = VectorMaterials.armor(
			TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
		_hangar.add_child(guard_tank)
		var lamp := SpotLight3D.new()
		lamp.light_color = Color(1.0, 0.92, 0.73)
		lamp.light_energy = 16.0
		lamp.spot_range = 46.0
		lamp.spot_angle = 21.0
		lamp.spot_attenuation = 0.85
		lamp.shadow_enabled = false
		lamp.position = tp + Vector3(0.0, 1.5, -3.4)
		lamp.set_meta("phase", side * 4.1 + phase_off)
		lamp.set_meta("base_yaw", -side * 0.35)
		lamp.set_meta("sweep_amp", 0.5)
		lamp.set_meta("sweep_speed", 0.5)
		lamp.set_meta("pitch", -0.10)
		_hangar.add_child(lamp)
		_hangar_lights.append(lamp)
		_light_beam(lamp, 26.0, 8.5, 0.16)


## Amanecer progresivo tras la noche del hangar (Pablo): la batalla sigue y
## amanece mientras se juega, sin salto brusco ni noche eterna.
func _update_dawn(delta: float) -> void:
	if not _night:
		return
	if _dawn_phase < 0.0:
		_night_left -= delta
		if _night_left <= 0.0:
			_start_dawn()
		return
	_dawn_phase = minf(_dawn_phase + delta / DAWN_TIME, 1.0)
	if _dawn_phase >= 0.55 and _headlights:
		_headlights = false
		_set_night_lights(false)
		var lamps: Node = player.chassis.get_node_or_null("FarosNoche")
		if lamps != null:
			lamps.queue_free()
	if _dawn_phase >= 1.0:
		_night = false
		_dusk = false
		_dawn_phase = -1.0
		message.emit(Loc.t("AMANECE SOBRE EL PUERTO"), false)


func _start_dawn() -> void:
	if _dawn_phase >= 0.0:
		return
	_dawn_phase = 0.0
	if not _day_sky.is_empty():
		_transition_sky(_day_sky, DAWN_TIME)
	message.emit(Loc.t("EMPIEZA A AMANECER"), false)


## Focos que barren y detección: si te pilla un haz, el medidor sube; a cubierto baja.
func _update_hangar_watch(delta: float) -> void:
	if _runner == null or not is_instance_valid(_runner):
		return
	# Dentro del hangar no hay luces ni detección (Pablo): se puede estar y
	# coger las herramientas sin que te vean; la vigilancia es fuera.
	var inside: bool = false
	if _hangar != null and is_instance_valid(_hangar):
		var local: Vector3 = _hangar.global_transform.affine_inverse() * _runner.global_position
		inside = absf(local.x) < 11.0 and local.z > -12.5 and local.z < 12.5
	var seen: bool = false
	for spot in _hangar_lights:
		if not is_instance_valid(spot):
			continue
		var sweep: float = float(spot.get_meta("base_yaw", 0.0)) + sin(_clock * float(spot.get_meta("sweep_speed", 0.55)) + float(spot.get_meta("phase", 0.0))) * float(spot.get_meta("sweep_amp", 0.85))
		spot.rotation = Vector3(float(spot.get_meta("pitch", -0.42)), sweep, 0.0)
		var to_runner: Vector3 = _runner.global_position + Vector3.UP * 1.2 - spot.global_position
		var dist: float = to_runner.length()
		if not inside and dist < 52.0:
			var forward: Vector3 = -spot.global_transform.basis.z
			if forward.angle_to(to_runner.normalized()) < deg_to_rad(23.0):
				# A cubierto tras cajas/paredes/tanque no te ve: zonas de sombra.
				var query := PhysicsRayQueryParameters3D.create(spot.global_position,
					_runner.global_position + Vector3.UP * 1.2, Tank.LAYER_WORLD)
				var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.is_empty() or spot.global_position.distance_to(hit["position"]) > dist - 1.2:
					seen = true
		spot.light_color = Color(1.0, 0.92, 0.72).lerp(Color(1.0, 0.25, 0.15), _detection)
	_detection_grace = maxf(_detection_grace - delta, 0.0)
	_detection = clampf(_detection + delta * (0.55 if seen and _detection_grace <= 0.0 else (-0.60 if inside else -0.30)), 0.0, 1.0)


## ---------------------------------------------------------------- decorado y noche

## Puerto de verdad (Pablo, 21/12): muelle de hormigón hasta el cantil sin
## arena, grúas pórtico sobre raíles, patio de contenedores con calles entre
## pilas, almacenes, silos, farolas y un mercante amarrado. Casi todo va en
## UNA malla fusionada con colisión en las piezas grandes; sin luces reales
## nuevas (de noche, farolas y ventanas falsas como hasta ahora).
## Rutas libres: corredor de la vía del convoy, calles entre filas de pilas,
## pasillos transversales alineados en ambos patios (Pablo, 21/12: «hay que
## dejar espacio entre los contenedores para poder pasar»), explanada del
## cantil y centro urbano despejados.
var _port_stats: Dictionary = {}
var _crane_trolley: Node3D
var _crane_load: Node3D


func _build_port_decor() -> void:
	if _decor != null and is_instance_valid(_decor):
		return
	_decor = Node3D.new()
	_decor.name = "DecoradoPuerto"
	world.add_child(_decor)
	# Torretas con foco en las esquinas del terreno, barriendo despacio.
	for at in [Vector2(-78.0, -78.0), Vector2(78.0, -78.0), Vector2(-84.0, 52.0), Vector2(84.0, 52.0)]:
		_watchtower(at)
	# Farolas altas del muelle y del patio.
	for i in 9:
		_street_lamp(Vector2(-160.0 + float(i) * 40.0, -158.0))
	for at in [Vector2(-118.0, -58.0), Vector2(-118.0, 58.0), Vector2(128.0, -58.0),
			Vector2(128.0, 58.0), Vector2(-60.0, 118.0), Vector2(96.0, 118.0)]:
		_street_lamp(at)
	_real_port()
	# Mercante amarrado al cantil, al este del buque de guerra.
	var merchant := Ship.make(Ship.Kind.MERCHANT)
	merchant.name = "MercanteAmarrado"
	merchant.position = Vector3(148.0, 0.4, -292.0)
	merchant.rotation.y = PI * 0.5
	_decor.add_child(merchant)
	merchant.tie_to_quay(Vector3(-34.0, 0.6, 30.0), Vector3(34.0, 0.6, 30.0))


func _real_port() -> void:
	var kit := MeshKit.new()
	var solids: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	var rail_x: float = _rail_x()
	var stats := {"gruas": 0, "contenedores": 0, "pilas": 0}
	# --- Explanada de hormigón: campo entero y franja hasta el cantil (-262).
	var concrete := Color(0.47, 0.46, 0.43)
	kit.paint(concrete, MeshKit.MATTE).at(Vector3(0.0, 0.0, -31.0))
	kit.box(Vector3(404.0, 0.10, 466.0), Vector3(0.0, 0.0, 0.0))
	# Juntas de dilatación cada 12 m y manchas de rodadura.
	kit.paint(concrete.darkened(0.28), MeshKit.MATTE)
	for i in 34:
		var x := -198.0 + float(i) * 12.0
		kit.at(Vector3(x, 0.06, -31.0))
		kit.box(Vector3(0.14, 0.02, 462.0), Vector3.ZERO)
	for i in 39:
		var z := -258.0 + float(i) * 12.0
		kit.at(Vector3(0.0, 0.06, z))
		kit.box(Vector3(400.0, 0.02, 0.14), Vector3.ZERO)
	# Marcas viales: línea de seguridad del cantil, carriles del muelle y
	# pasos de cebra junto a la estación.
	kit.paint(Color(0.80, 0.68, 0.28), MeshKit.MATTE).at(Vector3(0.0, 0.07, -252.0))
	kit.box(Vector3(400.0, 0.02, 0.45), Vector3.ZERO)
	kit.paint(Color(0.82, 0.82, 0.78), MeshKit.MATTE)
	for z in [-168.0, -146.0, 150.0]:
		for i in 26:
			kit.at(Vector3(-188.0 + float(i) * 15.0, 0.07, z))
			kit.box(Vector3(6.0, 0.02, 0.4), Vector3.ZERO)
	# --- Cantil jugable (borde norte del campo): bordillo, norays, defensas
	# y escaleras al agua; la barandilla deja ver la dársena y el buque.
	kit.paint(concrete.lightened(0.16), MeshKit.MATTE).at(Vector3(0.0, 0.22, -197.5))
	kit.box(Vector3(404.0, 0.45, 1.6), Vector3.ZERO)
	kit.paint(Color(0.17, 0.18, 0.18), MeshKit.STEEL)
	for i in 25:
		var x := -192.0 + float(i) * 16.0
		kit.at(Vector3(x, 0.45, -195.6))
		kit.tube(0.34, 0.26, 0.9, 10)
		kit.at(Vector3(x, 0.95, -195.6))
		kit.tube(0.48, 0.48, 0.22, 10)
		kit.paint(Color(0.12, 0.12, 0.12), MeshKit.RUBBER).at(Vector3(x + 8.0, -0.5, -198.8))
		kit.tube(0.55, 0.55, 1.8, 10)
		kit.paint(Color(0.17, 0.18, 0.18), MeshKit.STEEL)
	for x in [-150.0, -50.0, 60.0, 160.0]:
		for step in 6:
			kit.paint(Color(0.35, 0.37, 0.38), MeshKit.STEEL).at(
				Vector3(x, 0.1 - float(step) * 0.42, -199.2 - float(step) * 0.55))
			kit.box(Vector3(1.6, 0.12, 0.6), Vector3.ZERO)
	# Raíles de las grúas pórtico a lo largo del muelle.
	kit.paint(Color(0.20, 0.20, 0.20), MeshKit.STEEL)
	for z in [-188.0, -164.0]:
		kit.at(Vector3(0.0, 0.10, z))
		kit.box(Vector3(396.0, 0.12, 0.22), Vector3.ZERO)
		for i in 50:
			kit.paint(Color(0.30, 0.24, 0.18), MeshKit.WOOD).at(
				Vector3(-196.0 + float(i) * 8.0, 0.06, z))
			kit.box(Vector3(0.5, 0.05, 1.5), Vector3.ZERO)
			kit.paint(Color(0.20, 0.20, 0.20), MeshKit.STEEL)
	# --- Grúas pórtico del muelle (STS): patas sobre los raíles, viga y
	# pluma sobre el agua, cabina, tirantes y carro con spreader.
	for gx in [-128.0, -44.0, 92.0]:
		if absf(gx - rail_x) < 24.0:
			continue
		_gantry_crane(kit, solids, gx, gx == -44.0)
		stats["gruas"] = int(stats["gruas"]) + 1
	# Grúa móvil de celosía junto al patio oeste.
	_lattice_crane(kit, solids, Vector2(-58.0, -138.0), 0.5)
	stats["gruas"] = int(stats["gruas"]) + 1
	# --- Patio de contenedores: filas con calles anchas entre pilas y
	# pasillos transversales alineados para atravesar el patio de norte a
	# sur (hueco de ~13,6 m entre pilas vecinas, de sobra para el tanque).
	# Oeste y este; el centro urbano, la vía y el cantil quedan libres.
	var aisles: Array[float] = [-134.7, -93.9, 121.3, 148.5]
	stats["pasillos"] = aisles
	var yard_rows: Array = []
	for row_z in [-128.0, -102.0, -76.0, -50.0, 44.0, 70.0, 96.0, 122.0]:
		yard_rows.append([Vector2(-168.0, row_z), Vector2(-72.0, row_z)])
	for row_z in [-128.0, -102.0, -76.0, 70.0, 96.0, 122.0]:
		yard_rows.append([Vector2(88.0, row_z), Vector2(176.0, row_z)])
	for row in yard_rows:
		var from: Vector2 = row[0]
		var to: Vector2 = row[1]
		var x := from.x
		while x + 12.4 <= to.x:
			var center_x: float = x + 6.1
			var in_aisle := false
			for aisle_x in aisles:
				if absf(center_x - aisle_x) < 7.0:
					in_aisle = true
			if in_aisle or absf(center_x - rail_x) < 17.0:
				x += 13.6
				continue
			var levels: int = 3 + rng.randi() % 3
			if rng.randf() < 0.10:
				levels = 2
			for lvl in levels:
				_container(kit, Vector3(center_x, 0.05 + float(lvl) * 2.62, from.y), rng)
				stats["contenedores"] = int(stats["contenedores"]) + 1
			stats["pilas"] = int(stats["pilas"]) + 1
			# Colisión ajustada al contenedor real (2,44 m de fondo), no al
			# doble: el tanque roza la pila, no una pared invisible.
			solids.append([Vector3(center_x, float(levels) * 1.31, from.y),
				Vector3(12.4, float(levels) * 2.62, 2.7)])
			x += 13.6
	# Pilas sueltas junto a la estación y el muelle, sin cerrar calles.
	for at in [Vector2(-34.0, -138.0), Vector2(24.0, -140.0), Vector2(-40.0, 138.0),
			Vector2(164.0, -18.0), Vector2(-160.0, 8.0), Vector2(168.0, 34.0)]:
		if absf(at.x - rail_x) < 18.0:
			continue
		for lvl in 2 + rng.randi() % 2:
			_container(kit, Vector3(at.x, 0.05 + float(lvl) * 2.62, at.y), rng)
			stats["contenedores"] = int(stats["contenedores"]) + 1
		solids.append([Vector3(at.x, 2.6, at.y), Vector3(12.4, 5.2, 2.7)])
	# --- Grúas de patio (RTG) sobre dos calles del patio.
	for at in [Vector2(-116.0, -89.0), Vector2(98.0, 83.0)]:
		_yard_crane(kit, solids, at)
		stats["gruas"] = int(stats["gruas"]) + 1
	# --- Almacenes de muelle con puertas de carga y marquesina.
	for spec in [[Vector2(-150.0, -18.0), PI * 0.5], [Vector2(162.0, -44.0), -PI * 0.5],
			[Vector2(-96.0, 156.0), 0.0], [Vector2(120.0, 156.0), 0.0],
			[Vector2(-172.0, 150.0), PI * 0.5]]:
		_port_warehouse(kit, solids, spec[0], spec[1], rng)
	# Silos y depósitos con tuberías y escalera.
	for at in [Vector2(-178.0, -150.0), Vector2(-166.0, -150.0), Vector2(182.0, -148.0),
			Vector2(-182.0, 44.0), Vector2(184.0, 52.0)]:
		_silo(kit, solids, at)
	# Reach stacker, carretillas, camiones con contenedor, barriles y palés.
	_reach_stacker(kit, solids, Vector2(-110.0, -69.0), 0.12)
	_reach_stacker(kit, solids, Vector2(104.0, -95.0), -0.08)
	for at in [Vector2(-52.0, -120.0), Vector2(70.0, -132.0), Vector2(-64.0, 30.0),
			Vector2(150.0, 12.0), Vector2(-140.0, 136.0)]:
		_forklift(kit, at, rng.randf_range(-0.6, 0.6))
	for spec in [[Vector2(-24.0, -156.0), 0.0], [Vector2(132.0, -156.0), 0.0],
			[Vector2(-150.0, 30.0), PI * 0.5], [Vector2(86.0, 140.0), 0.2]]:
		_container_truck(kit, solids, spec[0], spec[1], rng)
	for cluster in [Vector2(-60.0, -146.0), Vector2(40.0, -148.0), Vector2(-128.0, 22.0),
			Vector2(96.0, 30.0), Vector2(-30.0, 128.0)]:
		_barrels_pallets(kit, cluster, rng)
	# Boyas en la dársena.
	for at in [Vector2(-190.0, -300.0), Vector2(-90.0, -322.0), Vector2(20.0, -306.0),
			Vector2(210.0, -318.0), Vector2(-250.0, -282.0)]:
		kit.paint(Color(0.62, 0.24, 0.16), MeshKit.STEEL).at(Vector3(at.x, 0.55, at.y))
		kit.tube(0.25, 1.05, 1.7, 10)
		kit.paint(Color(0.85, 0.80, 0.70), MeshKit.MATTE).at(Vector3(at.x, 1.15, at.y))
		kit.tube(0.62, 0.42, 0.4, 10)
		_emissive_box(Vector3(0.32, 0.32, 0.32), Vector3(at.x, 1.95, at.y), Color(1.0, 0.4, 0.25))
	var mesh := MeshInstance3D.new()
	mesh.name = "PuertoReal"
	mesh.mesh = kit.commit()
	mesh.material_override = VectorMaterials.armor(
		TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
	_decor.add_child(mesh)
	for solid in solids:
		var body := StaticBody3D.new()
		body.collision_layer = Tank.LAYER_WORLD
		body.collision_mask = 0
		body.position = solid[0]
		if solid.size() > 2:
			body.rotation.y = float(solid[2])
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = solid[1]
		shape.shape = box
		body.add_child(shape)
		_decor.add_child(body)
	_port_stats = stats


## Contenedor de 40 pies: corrugado, puertas con barras, esquineras y
## rotulación discreta en blanco apagado. `at` es la base centrada.
func _container(kit: MeshKit, at: Vector3, rng: RandomNumberGenerator, yaw: float = 0.0) -> void:
	var colors: Array[Color] = [Color(0.62, 0.34, 0.24), Color(0.28, 0.46, 0.56),
		Color(0.40, 0.56, 0.40), Color(0.68, 0.56, 0.32), Color(0.54, 0.40, 0.50),
		Color(0.48, 0.50, 0.52), Color(0.72, 0.44, 0.28), Color(0.32, 0.54, 0.50)]
	var color: Color = colors[rng.randi() % colors.size()]
	kit.paint(color, MeshKit.STEEL).at(at, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(12.2, 2.59, 2.44), Vector3(0.0, 1.30, 0.0))
	# Corrugado de los laterales y el techo.
	kit.paint(color.darkened(0.16), MeshKit.STEEL)
	for i in 8:
		var x := -5.25 + float(i) * 1.5
		kit.box(Vector3(0.34, 2.34, 0.18), Vector3(x, 1.30, 1.26))
		kit.box(Vector3(0.34, 2.34, 0.18), Vector3(x, 1.30, -1.26))
	kit.paint(color.lightened(0.07), MeshKit.STEEL)
	for i in 7:
		kit.box(Vector3(0.5, 0.08, 2.3), Vector3(-4.8 + float(i) * 1.6, 2.62, 0.0))
	# Esquineras y largueros.
	kit.paint(color.darkened(0.30), MeshKit.STEEL)
	for sx in [-6.02, 6.02]:
		for sz in [-1.14, 1.14]:
			kit.box(Vector3(0.24, 2.59, 0.24), Vector3(sx, 1.30, sz))
	kit.box(Vector3(12.3, 0.18, 0.16), Vector3(0.0, 0.12, 1.18))
	kit.box(Vector3(12.3, 0.18, 0.16), Vector3(0.0, 0.12, -1.18))
	# Puertas del testero este con barras de cierre.
	kit.paint(color.darkened(0.10), MeshKit.STEEL)
	kit.box(Vector3(0.10, 2.34, 1.12), Vector3(6.12, 1.30, 0.59))
	kit.box(Vector3(0.10, 2.34, 1.12), Vector3(6.12, 1.30, -0.59))
	kit.paint(Color(0.55, 0.56, 0.55), MeshKit.STEEL)
	for z in [-0.95, -0.35, 0.35, 0.95]:
		kit.box(Vector3(0.09, 2.2, 0.09), Vector3(6.20, 1.30, z))
	# Rotulación discreta: banda clara y código de bloques en el lateral.
	kit.paint(Color(0.82, 0.80, 0.74), MeshKit.MATTE)
	kit.box(Vector3(3.4, 0.55, 0.04), Vector3(-3.4, 1.95, 1.31))
	for i in 6:
		kit.box(Vector3(0.34, 0.34, 0.04), Vector3(2.2 + float(i) * 0.55, 1.95, 1.31))


## Viga entre dos puntos en la malla fusionada (tirantes y celosías).
func _kit_beam(kit: MeshKit, color: Color, from: Vector3, to: Vector3, thick: float) -> void:
	var axis := to - from
	var yaw := -atan2(axis.z, axis.x)
	var tilt := atan2(axis.y, Vector2(axis.x, axis.z).length())
	kit.paint(color, MeshKit.STEEL).at((from + to) * 0.5, Vector3(0.0, yaw, tilt))
	kit.box(Vector3(axis.length(), thick, thick), Vector3.ZERO)


## Grúa pórtico de muelle: cuatro patas sobre raíles, viga, pluma sobre el
## agua, cabina colgante, casa de máquinas, tirantes y carro con spreader.
## La central lleva un contenedor colgando que se desplaza despacio.
func _gantry_crane(kit: MeshKit, solids: Array, gx: float, animated: bool) -> void:
	var paint := Color(0.62, 0.42, 0.20)
	var dark := Color(0.24, 0.25, 0.26)
	var leg_x := 7.5
	var leg_z := [-188.0, -164.0]
	for sx in [-leg_x, leg_x]:
		for z in leg_z:
			kit.paint(dark, MeshKit.STEEL).at(Vector3(gx + sx, 0.55, z))
			kit.box(Vector3(3.6, 1.1, 1.5), Vector3.ZERO)
			for wx in [-1.3, 1.3]:
				kit.at(Vector3(gx + sx + wx, 0.55, z))
				kit.tube(0.55, 0.55, 0.4, 10)
			kit.paint(paint, MeshKit.STEEL).at(Vector3(gx + sx, 15.0, z))
			kit.box(Vector3(1.15, 29.0, 1.15), Vector3.ZERO)
			solids.append([Vector3(gx + sx, 7.0, z), Vector3(1.6, 14.0, 1.6)])
	# Traviesas y arriostramiento entre patas.
	for z in leg_z:
		kit.paint(paint, MeshKit.STEEL).at(Vector3(gx, 29.2, z))
		kit.box(Vector3(leg_x * 2.0 + 1.4, 1.5, 1.3), Vector3.ZERO)
		_kit_beam(kit, paint.darkened(0.15), Vector3(gx - leg_x, 3.0, z),
			Vector3(gx + leg_x, 27.0, z), 0.34)
		_kit_beam(kit, paint.darkened(0.15), Vector3(gx + leg_x, 3.0, z),
			Vector3(gx - leg_x, 27.0, z), 0.34)
	for sx in [-leg_x, leg_x]:
		kit.paint(paint, MeshKit.STEEL).at(Vector3(gx + sx, 29.2, -176.0))
		kit.box(Vector3(1.3, 1.5, 25.4), Vector3.ZERO)
		_kit_beam(kit, paint.darkened(0.15), Vector3(gx + sx, 4.0, -188.0),
			Vector3(gx + sx, 27.0, -164.0), 0.34)
	# Viga principal y pluma sobre el agua con celosía.
	kit.paint(paint, MeshKit.STEEL).at(Vector3(gx, 31.2, -176.0))
	kit.box(Vector3(2.2, 2.4, 30.0), Vector3.ZERO)
	kit.at(Vector3(gx, 31.6, -218.0))
	kit.box(Vector3(1.7, 1.5, 56.0), Vector3.ZERO)
	for i in 9:
		var z := -196.0 - float(i) * 6.0
		_kit_beam(kit, paint.darkened(0.12), Vector3(gx - 0.85, 30.4, z),
			Vector3(gx + 0.85, 32.8, z - 6.0), 0.20)
		_kit_beam(kit, paint.darkened(0.12), Vector3(gx + 0.85, 30.4, z),
			Vector3(gx - 0.85, 32.8, z - 6.0), 0.20)
	# Niveles intermedios entre patas, pasarela y barandilla de la pluma.
	for level_y in [10.0, 19.0]:
		for z in leg_z:
			kit.paint(paint.darkened(0.08), MeshKit.STEEL).at(Vector3(gx, level_y, z))
			kit.box(Vector3(leg_x * 2.0, 0.65, 0.8), Vector3.ZERO)
		for sx in [-leg_x, leg_x]:
			kit.at(Vector3(gx + sx, level_y, -176.0))
			kit.box(Vector3(0.8, 0.65, 24.0), Vector3.ZERO)
	kit.paint(dark, MeshKit.STEEL).at(Vector3(gx + 1.35, 32.55, -205.0))
	kit.box(Vector3(0.9, 0.12, 78.0), Vector3.ZERO)
	for i in 14:
		var rz := -168.0 - float(i) * 5.6
		kit.at(Vector3(gx + 1.78, 33.15, rz))
		kit.box(Vector3(0.07, 1.1, 0.07), Vector3.ZERO)
	kit.at(Vector3(gx + 1.78, 33.68, -205.0))
	kit.box(Vector3(0.07, 0.07, 78.0), Vector3.ZERO)
	# Escalera de gato con aros en una pata y placa de la grúa.
	for i in 16:
		kit.paint(dark, MeshKit.STEEL).at(Vector3(gx - leg_x - 0.85, 1.2 + float(i) * 1.7, -164.0))
		kit.box(Vector3(0.07, 0.07, 0.65), Vector3.ZERO)
	kit.paint(Color(0.84, 0.80, 0.70), MeshKit.MATTE).at(Vector3(gx, 24.0, -163.2))
	kit.box(Vector3(4.6, 1.5, 0.14), Vector3.ZERO)
	# Torre y tirantes a la punta de la pluma y a la contraviga.
	kit.paint(paint, MeshKit.STEEL).at(Vector3(gx, 37.5, -176.0))
	kit.box(Vector3(1.4, 13.0, 1.4), Vector3.ZERO)
	_kit_beam(kit, dark, Vector3(gx, 43.6, -176.0), Vector3(gx, 32.4, -244.0), 0.22)
	_kit_beam(kit, dark, Vector3(gx, 43.6, -176.0), Vector3(gx, 32.4, -150.0), 0.22)
	kit.at(Vector3(gx, 31.4, -152.0))
	kit.box(Vector3(1.8, 1.6, 18.0), Vector3.ZERO)
	# Casa de máquinas y cabina del operador.
	kit.paint(Color(0.52, 0.50, 0.46), MeshKit.STEEL).at(Vector3(gx, 33.6, -158.0))
	kit.box(Vector3(6.5, 3.4, 8.0), Vector3.ZERO)
	kit.paint(Color(0.20, 0.28, 0.34), MeshKit.GLASS).at(Vector3(gx, 29.2, -198.0))
	kit.box(Vector3(2.4, 2.6, 2.6), Vector3.ZERO)
	kit.paint(paint, MeshKit.STEEL).at(Vector3(gx, 30.8, -198.0))
	kit.box(Vector3(2.8, 0.5, 3.0), Vector3.ZERO)
	_emissive_box(Vector3(0.45, 0.45, 0.45), Vector3(gx, 44.4, -176.0), Color(1.0, 0.35, 0.2))
	if animated:
		# Carro con spreader y contenedor colgando, en movimiento lento.
		_crane_trolley = Node3D.new()
		_crane_trolley.name = "CarroGrua"
		_crane_trolley.position = Vector3(gx, 30.4, -205.0)
		_decor.add_child(_crane_trolley)
		var trolley_kit := MeshKit.new()
		trolley_kit.paint(dark, MeshKit.STEEL).at(Vector3.ZERO)
		trolley_kit.box(Vector3(2.6, 1.0, 3.4), Vector3.ZERO)
		var trolley_mesh := MeshInstance3D.new()
		trolley_mesh.mesh = trolley_kit.commit()
		trolley_mesh.material_override = VectorMaterials.armor(
			TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
		_crane_trolley.add_child(trolley_mesh)
		_crane_load = Node3D.new()
		_crane_load.name = "ContenedorColgando"
		_crane_trolley.add_child(_crane_load)
		var load_kit := MeshKit.new()
		for cx in [-5.6, 5.6]:
			for cz in [-1.0, 1.0]:
				_kit_beam(load_kit, dark, Vector3(cx * 0.18, 0.0, cz),
					Vector3(cx, -13.4, cz), 0.07)
		load_kit.paint(Color(0.30, 0.42, 0.30), MeshKit.STEEL).at(Vector3(0.0, -13.2, 0.0))
		load_kit.box(Vector3(12.4, 0.5, 2.6), Vector3.ZERO)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		_container(load_kit, Vector3(0.0, -16.4, 0.0), rng)
		var load_mesh := MeshInstance3D.new()
		load_mesh.mesh = load_kit.commit()
		load_mesh.material_override = trolley_mesh.material_override
		_crane_load.add_child(load_mesh)
	else:
		# Spreader aparcado sobre la viga con sus cables.
		kit.paint(dark, MeshKit.STEEL).at(Vector3(gx, 29.6, -172.0))
		kit.box(Vector3(2.6, 1.0, 3.4), Vector3.ZERO)
		_kit_beam(kit, dark, Vector3(gx - 1.0, 29.2, -172.0), Vector3(gx - 5.6, 18.0, -172.0), 0.07)
		_kit_beam(kit, dark, Vector3(gx + 1.0, 29.2, -172.0), Vector3(gx + 5.6, 18.0, -172.0), 0.07)
		kit.paint(Color(0.30, 0.32, 0.30), MeshKit.STEEL).at(Vector3(gx, 17.8, -172.0))
		kit.box(Vector3(12.4, 0.5, 2.6), Vector3.ZERO)


## El carro de la grúa central recorre la pluma despacio y la carga se
## balancea un poco: el puerto trabaja sin costar frames.
func _update_port_crane() -> void:
	if _crane_trolley == null or not is_instance_valid(_crane_trolley):
		return
	_crane_trolley.position.z = -206.0 + sin(_clock * 0.045) * 26.0
	if _crane_load != null and is_instance_valid(_crane_load):
		_crane_load.rotation.x = sin(_clock * 0.35) * 0.012
		_crane_load.rotation.z = sin(_clock * 0.27 + 1.3) * 0.010


## Grúa de patio sobre neumáticos (RTG) a caballo de una calle de contenedores.
func _yard_crane(kit: MeshKit, solids: Array, at: Vector2) -> void:
	var paint := Color(0.30, 0.44, 0.50)
	var dark := Color(0.20, 0.21, 0.22)
	for sx in [-13.0, 13.0]:
		for sz in [-3.4, 3.4]:
			kit.paint(dark, MeshKit.RUBBER).at(Vector3(at.x + sx, 0.85, at.y + sz))
			kit.tube(0.85, 0.85, 0.6, 12)
			kit.paint(paint, MeshKit.STEEL).at(Vector3(at.x + sx, 7.6, at.y + sz))
			kit.box(Vector3(0.85, 14.4, 0.85), Vector3.ZERO)
			solids.append([Vector3(at.x + sx, 6.0, at.y + sz), Vector3(1.3, 12.0, 1.3)])
		kit.paint(paint, MeshKit.STEEL).at(Vector3(at.x + sx, 15.0, at.y))
		kit.box(Vector3(1.1, 1.3, 8.6), Vector3.ZERO)
		_kit_beam(kit, paint.darkened(0.15), Vector3(at.x + sx, 2.0, at.y - 3.4),
			Vector3(at.x + sx, 14.0, at.y + 3.4), 0.26)
	kit.paint(paint, MeshKit.STEEL).at(Vector3(at.x, 15.6, at.y))
	kit.box(Vector3(28.6, 1.6, 1.7), Vector3.ZERO)
	kit.paint(Color(0.20, 0.28, 0.34), MeshKit.GLASS).at(Vector3(at.x + 4.0, 13.9, at.y))
	kit.box(Vector3(2.2, 2.3, 2.4), Vector3.ZERO)
	kit.paint(dark, MeshKit.STEEL).at(Vector3(at.x - 3.0, 14.6, at.y))
	kit.box(Vector3(2.4, 0.9, 3.0), Vector3.ZERO)
	_kit_beam(kit, dark, Vector3(at.x - 3.8, 14.2, at.y), Vector3(at.x - 8.6, 6.4, at.y), 0.06)
	_kit_beam(kit, dark, Vector3(at.x - 2.2, 14.2, at.y), Vector3(at.x + 2.6, 6.4, at.y), 0.06)
	kit.paint(Color(0.30, 0.32, 0.30), MeshKit.STEEL).at(Vector3(at.x - 3.0, 6.2, at.y))
	kit.box(Vector3(12.4, 0.45, 2.6), Vector3.ZERO)
	_emissive_box(Vector3(0.4, 0.4, 0.4), Vector3(at.x, 16.7, at.y), Color(1.0, 0.35, 0.2))


## Grúa móvil de celosía sobre orugas, pluma inclinada con gancho.
func _lattice_crane(kit: MeshKit, solids: Array, at: Vector2, yaw: float) -> void:
	var paint := Color(0.58, 0.40, 0.18)
	var dark := Color(0.18, 0.18, 0.18)
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var base := Vector3(at.x, 0.0, at.y)
	for s in [-1.7, 1.7]:
		var c: Vector3 = base + side * s + Vector3.UP * 0.65
		kit.paint(dark, MeshKit.TRACK).at(c, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(1.15, 1.3, 6.4), Vector3.ZERO)
	kit.paint(paint, MeshKit.STEEL).at(base + Vector3.UP * 2.6, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(3.6, 2.6, 5.2), Vector3.ZERO)
	kit.paint(Color(0.20, 0.28, 0.34), MeshKit.GLASS).at(
		base + side * 1.5 + fwd * 1.9 + Vector3.UP * 3.4, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(1.1, 1.5, 1.4), Vector3.ZERO)
	solids.append([base + Vector3.UP * 2.0, Vector3(4.6, 4.0, 6.6), yaw])
	var foot: Vector3 = base + fwd * 2.2 + Vector3.UP * 3.4
	var tip: Vector3 = base + fwd * 19.0 + Vector3.UP * 27.0
	for s in [-0.75, 0.75]:
		_kit_beam(kit, paint, foot + side * s, tip + side * s * 0.35, 0.30)
		_kit_beam(kit, paint.darkened(0.15), foot + side * s + Vector3.UP * 1.1,
			tip + side * s * 0.35, 0.20)
	for i in 8:
		var t0 := float(i) / 8.0
		var p0: Vector3 = foot.lerp(tip, t0)
		var p1: Vector3 = foot.lerp(tip, t0 + 0.125)
		_kit_beam(kit, paint.darkened(0.2), p0 - side * 0.75, p1 + side * 0.75, 0.14)
		_kit_beam(kit, paint.darkened(0.2), p0 + side * 0.75, p1 - side * 0.75, 0.14)
	_kit_beam(kit, dark, base - fwd * 1.6 + Vector3.UP * 6.4, tip, 0.10)
	_kit_beam(kit, dark, tip, tip + Vector3.DOWN * 15.0, 0.07)
	kit.paint(dark, MeshKit.STEEL).at(tip + Vector3.DOWN * 15.6)
	kit.box(Vector3(0.7, 1.1, 0.7), Vector3.ZERO)


## Almacén de muelle: nave con cubierta a dos aguas, puertas correderas,
## marquesina de carga y ventanas altas.
func _port_warehouse(kit: MeshKit, solids: Array, at: Vector2, yaw: float,
		rng: RandomNumberGenerator) -> void:
	var w := 34.0
	var d := 16.0
	var h := 8.5
	var wall: Color = [Color(0.50, 0.44, 0.37), Color(0.44, 0.46, 0.44),
		Color(0.52, 0.38, 0.30)][rng.randi() % 3]
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var base := Vector3(at.x, 0.0, at.y)
	kit.paint(wall, MeshKit.MATTE).at(base + Vector3.UP * (h * 0.5), Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(w, h, d), Vector3.ZERO)
	# Cubierta a dos aguas con lucernarios.
	kit.paint(Color(0.30, 0.31, 0.30), MeshKit.STEEL).at(
		base + Vector3.UP * (h + 1.5) - fwd * (d * 0.25), Vector3(0.55, yaw, 0.0))
	kit.box(Vector3(w + 1.2, 0.35, d * 0.62), Vector3.ZERO)
	kit.at(base + Vector3.UP * (h + 1.5) + fwd * (d * 0.25), Vector3(-0.55, yaw, 0.0))
	kit.box(Vector3(w + 1.2, 0.35, d * 0.62), Vector3.ZERO)
	kit.paint(Color(0.24, 0.32, 0.38), MeshKit.GLASS)
	for i in 6:
		var p: Vector3 = base + side * (-w * 0.38 + float(i) * w * 0.15) \
			+ Vector3.UP * (h + 1.85) + fwd * (d * 0.22)
		kit.at(p, Vector3(-0.55, yaw, 0.0))
		kit.box(Vector3(2.6, 0.18, 2.2), Vector3.ZERO)
	# Puertas de carga y marquesina en la fachada que mira al patio.
	for i in 4:
		var p: Vector3 = base + side * (-w * 0.36 + float(i) * w * 0.24) \
			+ fwd * (d * 0.5 + 0.08) + Vector3.UP * 2.4
		kit.paint(Color(0.26, 0.28, 0.28), MeshKit.STEEL).at(p, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(4.6, 4.8, 0.18), Vector3.ZERO)
		kit.paint(Color(0.40, 0.42, 0.42), MeshKit.STEEL)
		for rib in 5:
			kit.at(p + Vector3.UP * (-1.9 + float(rib) * 0.95) + fwd * 0.06,
				Vector3(0.0, yaw, 0.0))
			kit.box(Vector3(4.6, 0.10, 0.10), Vector3.ZERO)
	kit.paint(Color(0.34, 0.35, 0.34), MeshKit.STEEL).at(
		base + fwd * (d * 0.5 + 2.2) + Vector3.UP * 5.6, Vector3(0.10, yaw, 0.0))
	kit.box(Vector3(w * 0.92, 0.22, 4.6), Vector3.ZERO)
	for i in 5:
		var p: Vector3 = base + side * (-w * 0.42 + float(i) * w * 0.21) \
			+ fwd * (d * 0.5 + 4.2) + Vector3.UP * 2.7
		kit.paint(Color(0.24, 0.25, 0.25), MeshKit.STEEL).at(p, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.28, 5.4, 0.28), Vector3.ZERO)
	# Ventanas altas iluminadas de noche.
	for i in 7:
		var p: Vector3 = base + side * (-w * 0.40 + float(i) * w * 0.135) \
			- fwd * (d * 0.5 + 0.06) + Vector3.UP * 6.4
		_emissive_box(Vector3(1.9, 1.5, 0.12), p, Color(1.0, 0.78, 0.44), yaw)
	# Zócalo, pilastras y banda de rotulación: que no se lea como bloque.
	kit.paint(wall.darkened(0.28), MeshKit.MATTE).at(base + Vector3.UP * 0.55, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(w + 0.3, 1.1, d + 0.3), Vector3.ZERO)
	for i in 9:
		var pp: Vector3 = base + side * (-w * 0.5 + float(i) * w * 0.125) \
			+ fwd * (d * 0.5 + 0.14) + Vector3.UP * (h * 0.5)
		kit.paint(wall.darkened(0.16), MeshKit.MATTE).at(pp, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.85, h, 0.30), Vector3.ZERO)
	kit.paint(Color(0.80, 0.76, 0.66), MeshKit.MATTE).at(
		base + fwd * (d * 0.5 + 0.16) + Vector3.UP * 7.3, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(11.0, 1.15, 0.14), Vector3.ZERO)
	solids.append([base + Vector3.UP * (h * 0.5),
		Vector3(w, h, d) if absf(sin(yaw)) < 0.5 else Vector3(d, h, w)])


## Silo/depósito con cúpula, tubería y escalera de gato.
func _silo(kit: MeshKit, solids: Array, at: Vector2) -> void:
	kit.paint(Color(0.58, 0.58, 0.54), MeshKit.STEEL).at(Vector3(at.x, 7.5, at.y))
	kit.tube(4.4, 4.4, 15.0, 16)
	kit.paint(Color(0.42, 0.40, 0.36), MeshKit.STEEL).at(Vector3(at.x, 15.9, at.y))
	kit.tube(4.6, 1.0, 1.9, 16)
	kit.paint(Color(0.36, 0.37, 0.36), MeshKit.STEEL)
	for i in 5:
		kit.at(Vector3(at.x, 2.4 + float(i) * 3.0, at.y))
		kit.tube(4.48, 4.48, 0.28, 16)
	_kit_beam(kit, Color(0.30, 0.31, 0.30), Vector3(at.x + 4.4, 13.5, at.y),
		Vector3(at.x + 9.5, 13.5, at.y), 0.55)
	_kit_beam(kit, Color(0.30, 0.31, 0.30), Vector3(at.x + 9.5, 13.5, at.y),
		Vector3(at.x + 9.5, 0.4, at.y), 0.55)
	for i in 12:
		kit.paint(Color(0.28, 0.29, 0.28), MeshKit.STEEL).at(
			Vector3(at.x - 4.55, 0.8 + float(i) * 1.25, at.y))
		kit.box(Vector3(0.08, 0.08, 0.7), Vector3.ZERO)
	solids.append([Vector3(at.x, 7.5, at.y), Vector3(8.8, 15.0, 8.8)])


## Reach stacker: chasis, cabina, pluma telescópica y spreader sobre una pila.
func _reach_stacker(kit: MeshKit, solids: Array, at: Vector2, yaw: float) -> void:
	var paint := Color(0.62, 0.44, 0.18)
	var dark := Color(0.16, 0.16, 0.16)
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var base := Vector3(at.x, 0.0, at.y)
	for sx in [-1.9, 1.9]:
		for sz in [-2.6, 2.6]:
			kit.paint(dark, MeshKit.RUBBER).at(base + side * sx + fwd * sz + Vector3.UP * 0.95,
				Vector3(PI * 0.5, yaw, 0.0))
			kit.tube(0.95, 0.95, 0.7, 12)
	kit.paint(paint, MeshKit.STEEL).at(base + Vector3.UP * 2.2, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(4.4, 1.9, 8.6), Vector3.ZERO)
	kit.paint(Color(0.20, 0.28, 0.34), MeshKit.GLASS).at(
		base - fwd * 1.4 + Vector3.UP * 4.1, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(2.6, 2.0, 2.6), Vector3.ZERO)
	kit.paint(paint.darkened(0.12), MeshKit.STEEL).at(
		base - fwd * 4.6 + Vector3.UP * 2.9, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(4.0, 3.2, 1.6), Vector3.ZERO)
	var foot: Vector3 = base + fwd * 2.6 + Vector3.UP * 3.6
	var tip: Vector3 = base + fwd * 13.5 + Vector3.UP * 11.5
	_kit_beam(kit, paint, foot, tip, 1.05)
	_kit_beam(kit, paint.darkened(0.18), foot.lerp(tip, 0.55), tip + fwd * 2.2, 0.78)
	kit.paint(dark, MeshKit.STEEL).at(tip + fwd * 2.4 + Vector3.DOWN * 1.2,
		Vector3(0.0, yaw + PI * 0.5, 0.0))
	kit.box(Vector3(12.4, 0.5, 2.6), Vector3.ZERO)
	solids.append([base + Vector3.UP * 2.0, Vector3(4.8, 4.0, 9.2), yaw])


## Carretilla elevadora con palé cargado.
func _forklift(kit: MeshKit, at: Vector2, yaw: float) -> void:
	var paint := Color(0.66, 0.48, 0.16)
	var dark := Color(0.15, 0.15, 0.15)
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var base := Vector3(at.x, 0.0, at.y)
	for sx in [-0.85, 0.85]:
		for sz in [-1.15, 1.15]:
			kit.paint(dark, MeshKit.RUBBER).at(base + side * sx + fwd * sz + Vector3.UP * 0.5,
				Vector3(PI * 0.5, yaw, 0.0))
			kit.tube(0.5, 0.5, 0.36, 10)
	kit.paint(paint, MeshKit.STEEL).at(base + Vector3.UP * 1.25, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(1.9, 1.5, 3.4), Vector3.ZERO)
	for sx in [-0.8, 0.8]:
		for sz in [-1.3, 0.9]:
			kit.paint(dark, MeshKit.STEEL).at(base + side * sx + fwd * sz + Vector3.UP * 2.9,
				Vector3(0.0, yaw, 0.0))
			kit.box(Vector3(0.14, 2.1, 0.14), Vector3.ZERO)
	kit.paint(dark, MeshKit.STEEL).at(base - fwd * 0.2 + Vector3.UP * 4.0, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(1.8, 0.16, 2.5), Vector3.ZERO)
	for sx in [-0.72, 0.72]:
		kit.at(base + side * sx + fwd * 1.85 + Vector3.UP * 2.2, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.18, 4.4, 0.18), Vector3.ZERO)
		kit.at(base + side * sx * 0.6 + fwd * 2.6 + Vector3.UP * 0.32, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.22, 0.09, 1.7), Vector3.ZERO)
	kit.paint(Color(0.52, 0.40, 0.26), MeshKit.WOOD).at(
		base + fwd * 2.7 + Vector3.UP * 0.95, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(1.7, 1.15, 1.5), Vector3.ZERO)


## Camión con semirremolque y contenedor.
func _container_truck(kit: MeshKit, solids: Array, at: Vector2, yaw: float,
		rng: RandomNumberGenerator) -> void:
	var cab := Color(0.34, 0.40, 0.44)
	var dark := Color(0.14, 0.14, 0.14)
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var base := Vector3(at.x, 0.0, at.y)
	for sx in [-1.15, 1.15]:
		for sz in [-6.4, -4.9, 4.6, 7.4]:
			kit.paint(dark, MeshKit.RUBBER).at(base + side * sx + fwd * sz + Vector3.UP * 0.62,
				Vector3(PI * 0.5, yaw, 0.0))
			kit.tube(0.62, 0.62, 0.45, 12)
	kit.paint(cab, MeshKit.STEEL).at(base + fwd * 7.6 + Vector3.UP * 2.1, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(2.6, 2.9, 2.8), Vector3.ZERO)
	kit.paint(Color(0.18, 0.26, 0.32), MeshKit.GLASS).at(
		base + fwd * 9.02 + Vector3.UP * 2.85, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(2.3, 1.15, 0.10), Vector3.ZERO)
	kit.paint(dark, MeshKit.STEEL).at(base + fwd * 0.4 + Vector3.UP * 1.35, Vector3(0.0, yaw, 0.0))
	kit.box(Vector3(2.5, 0.35, 13.6), Vector3.ZERO)
	# Contenedor sobre el remolque, girado con el camión.
	_container(kit, base + fwd * 0.2 + Vector3.UP * 1.55, rng, yaw - PI * 0.5)
	solids.append([base + Vector3.UP * 2.0, Vector3(3.0, 4.0, 17.0), yaw])


## Barriles con aros y palés con cajas.
func _barrels_pallets(kit: MeshKit, at: Vector2, rng: RandomNumberGenerator) -> void:
	for i in 6:
		var p := Vector3(at.x + rng.randf_range(-2.4, 2.4), 0.0,
			at.y + rng.randf_range(-1.8, 1.8))
		var color: Color = [Color(0.36, 0.42, 0.36), Color(0.52, 0.32, 0.20),
			Color(0.30, 0.38, 0.46)][i % 3]
		kit.paint(color, MeshKit.STEEL).at(p + Vector3.UP * 0.75)
		kit.tube(0.42, 0.42, 1.5, 12)
		kit.paint(color.darkened(0.25), MeshKit.STEEL)
		for y in [0.35, 0.8, 1.25]:
			kit.at(p + Vector3.UP * y)
			kit.tube(0.44, 0.44, 0.09, 12)
	for i in 3:
		var p := Vector3(at.x + 3.6 + float(i) * 2.1, 0.0, at.y + rng.randf_range(-1.0, 1.0))
		kit.paint(Color(0.48, 0.38, 0.25), MeshKit.WOOD).at(p + Vector3.UP * 0.09)
		kit.box(Vector3(1.9, 0.18, 1.5), Vector3.ZERO)
		kit.paint(Color(0.54, 0.43, 0.29), MeshKit.WOOD).at(p + Vector3.UP * 0.85)
		kit.box(Vector3(1.7, 1.35, 1.3), Vector3.ZERO)
		kit.paint(Color(0.40, 0.31, 0.20), MeshKit.WOOD)
		for sx in [-0.6, 0.6]:
			kit.at(p + Vector3(sx, 0.85, 0.0))
			kit.box(Vector3(0.18, 1.37, 1.32), Vector3.ZERO)


func _decor_box(size: Vector3, at: Vector3, color: Color, yaw: float = 0.0, solid: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = VectorMaterials.paint(color)
	mesh.position = at
	mesh.rotation.y = yaw
	_decor.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Tank.LAYER_WORLD
		body.collision_mask = 0
		body.position = at
		body.rotation.y = yaw
		var shape := CollisionShape3D.new()
		var solid_box := BoxShape3D.new()
		solid_box.size = size
		shape.shape = solid_box
		body.add_child(shape)
		_decor.add_child(body)
	return mesh


func _glow_disc(at: Vector3, radius: float, color: Color) -> void:
	# Charco de luz falso en el suelo + bombilla emisiva: cero luces reales.
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	disc.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/glow_disc.gdshader")
	mat.set_shader_parameter("tint", color)
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = at + Vector3(0.0, 0.09, 0.0)
	disc.visible = false
	_decor.add_child(disc)
	_night_glows.append(disc)


func _emissive_box(size: Vector3, at: Vector3, color: Color, yaw: float = 0.0) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	mesh.rotation.y = yaw
	mesh.visible = false
	_decor.add_child(mesh)
	_night_glows.append(mesh)


func _street_lamp(at: Vector2) -> void:
	# Farola alta de puerto: mástil troncocónico con base, corona de cuatro
	# proyectores y escalerilla; de noche, resplandor falso sin luz real.
	var y: float = Terrain.height(at.x, at.y)
	var kit := MeshKit.new()
	var steel := Color(0.30, 0.34, 0.36)
	kit.paint(steel.darkened(0.25), MeshKit.STEEL).at(Vector3(at.x, y + 0.5, at.y))
	kit.tube(0.55, 0.42, 1.0, 10)
	kit.paint(steel, MeshKit.STEEL).at(Vector3(at.x, y + 6.5, at.y))
	kit.tube(0.30, 0.16, 12.0, 10)
	kit.at(Vector3(at.x, y + 12.7, at.y))
	kit.tube(1.5, 1.5, 0.22, 12)
	for i in 4:
		var ang := float(i) * PI * 0.5 + 0.4
		var head := Vector3(at.x + cos(ang) * 1.25, y + 12.35, at.y + sin(ang) * 1.25)
		kit.paint(Color(0.18, 0.19, 0.19), MeshKit.STEEL).at(head, Vector3(0.5, -ang, 0.0))
		kit.box(Vector3(0.85, 0.38, 0.6), Vector3.ZERO)
		_emissive_box(Vector3(0.7, 0.12, 0.48), head + Vector3(0.0, -0.22, 0.0),
			Color(1.0, 0.82, 0.5), -ang)
	for i in 9:
		kit.paint(steel.darkened(0.3), MeshKit.STEEL).at(
			Vector3(at.x + 0.42, y + 1.4 + float(i) * 1.25, at.y))
		kit.box(Vector3(0.06, 0.06, 0.5), Vector3.ZERO)
	var mesh := MeshInstance3D.new()
	mesh.mesh = kit.commit()
	mesh.material_override = VectorMaterials.armor(
		TankModel.plain_paint(Color.WHITE), 1.0, Color(0.45, 0.43, 0.38))
	_decor.add_child(mesh)
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.collision_mask = 0
	body.position = Vector3(at.x, y + 6.0, at.y)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 12.0, 0.8)
	shape.shape = box
	body.add_child(shape)
	_decor.add_child(body)
	_glow_disc(Vector3(at.x, y, at.y), 9.0, Color(1.0, 0.8, 0.48))


func _watchtower(at: Vector2) -> void:
	var y: float = Terrain.height(at.x, at.y)
	var wood := Color(0.34, 0.27, 0.19)
	var dark := Color(0.22, 0.23, 0.21)
	for leg in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]:
		_decor_box(Vector3(0.35, 9.0, 0.35), Vector3(at.x + leg.x, y + 4.5, at.y + leg.y), wood)
	_decor_box(Vector3(4.6, 0.4, 4.6), Vector3(at.x, y + 9.1, at.y), wood, 0.0, true)
	_decor_box(Vector3(3.6, 1.1, 3.6), Vector3(at.x, y + 9.85, at.y), dark)
	_decor_box(Vector3(4.9, 0.3, 4.9), Vector3(at.x, y + 11.9, at.y), Color(0.3, 0.24, 0.18))
	for post in [Vector2(-2.1, -2.1), Vector2(2.1, -2.1), Vector2(-2.1, 2.1), Vector2(2.1, 2.1)]:
		_decor_box(Vector3(0.22, 2.4, 0.22), Vector3(at.x + post.x, y + 10.6, at.y + post.y), wood)
	# Foco: SpotLight3D sin sombras + cono visible, solo de noche.
	var pivot := Node3D.new()
	pivot.name = "FocoTorreta"
	pivot.position = Vector3(at.x, y + 10.9, at.y)
	pivot.set_meta("phase", randf() * TAU)
	pivot.set_meta("base_yaw", atan2(-at.x, -at.y))
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.93, 0.74)
	spot.light_energy = 26.0
	spot.spot_range = 95.0
	spot.spot_angle = 13.0
	spot.spot_attenuation = 0.6
	spot.shadow_enabled = false
	pivot.add_child(spot)
	_light_beam(pivot, 62.0, 7.5, 0.20)
	_emissive_box(Vector3(0.55, 0.55, 0.3), Vector3(at.x, y + 10.9, at.y), Color(1.0, 0.9, 0.66))
	pivot.visible = false
	_decor.add_child(pivot)
	_tower_lights.append(pivot)


func _update_tower_lights() -> void:
	for pivot in _tower_lights:
		var phase: float = float(pivot.get_meta("phase", 0.0))
		var base_yaw: float = float(pivot.get_meta("base_yaw", 0.0))
		pivot.rotation = Vector3(-0.30, base_yaw + sin(_clock * 0.22 + phase) * 0.7, 0.0)


## Enciende todo lo nocturno: focos del buque, torretas y resplandores falsos.
func _set_night_lights(on: bool) -> void:
	if _ship != null and is_instance_valid(_ship):
		_ship.set_night(on)
	for pivot in _tower_lights:
		pivot.visible = on
	for glow in _night_glows:
		glow.visible = on


## Atardecer al bajar hacia el hangar: el sol baja y se tiñe de naranja
## durante la ida (transición suave, no un corte).
func _make_dusk() -> void:
	if _night or _dusk:
		return
	_dusk = true
	if _day_sky.is_empty():
		_day_sky = _sky_snapshot()
	_transition_sky({
		"sun_color": Color(1.0, 0.55, 0.30), "sun_energy": 0.85,
		"sun_rot": Vector3(-0.16, -0.90, 0.0),
		"top": Color(0.18, 0.22, 0.42), "horizon": Color(0.98, 0.52, 0.28),
		"ground_h": Color(0.45, 0.30, 0.22), "ground_b": Color(0.16, 0.12, 0.12),
		"ambient": Color(0.55, 0.42, 0.36), "ambient_energy": 0.45,
		"fog": 0.004, "fog_color": Color(0.55, 0.38, 0.30)}, 14.0)


## Al coger las herramientas anochece: cielo oscuro, luna floja, faros del
## tanque encendidos y la batalla continúa de noche el resto de la partida.
func _make_night() -> void:
	if _night:
		return
	_night = true
	_dusk = false
	_night_left = NIGHT_TIME
	_dawn_phase = -1.0
	_transition_sky({
		"sun_color": Color(0.55, 0.65, 0.90), "sun_energy": 0.22,
		"sun_rot": Vector3(-0.70, 0.60, 0.0),
		"top": Color(0.015, 0.03, 0.08), "horizon": Color(0.10, 0.14, 0.24),
		"ground_h": Color(0.05, 0.07, 0.12), "ground_b": Color(0.02, 0.03, 0.06),
		"ambient": Color(0.35, 0.42, 0.58), "ambient_energy": 0.30,
		"fog": 0.006, "fog_color": Color(0.08, 0.11, 0.18)}, 6.0)
	if not _headlights:
		_headlights = true
		var lamps := Node3D.new()
		lamps.name = "FarosNoche"
		player.chassis.add_child(lamps)
		for side in [-1.0, 1.0]:
			var lamp := SpotLight3D.new()
			lamp.light_color = Color(1.0, 0.92, 0.73)
			lamp.light_energy = 7.0
			lamp.spot_range = 52.0
			lamp.spot_angle = 26.0
			lamp.spot_attenuation = 0.7
			lamp.position = Vector3(side * 0.83, 1.31, -2.14)
			lamp.rotation.x = -0.105
			lamps.add_child(lamp)
	_set_night_lights(true)


func _sky_snapshot() -> Dictionary:
	var weather: Weather = get_tree().get_first_node_in_group(&"weather") as Weather
	if weather == null:
		return {}
	var snap := {}
	if weather.sun != null:
		snap["sun_color"] = weather.sun.light_color
		snap["sun_energy"] = weather.sun.light_energy
		snap["sun_rot"] = weather.sun.rotation
	if weather.sky_material != null:
		snap["top"] = weather.sky_material.sky_top_color
		snap["horizon"] = weather.sky_material.sky_horizon_color
		snap["ground_h"] = weather.sky_material.ground_horizon_color
		snap["ground_b"] = weather.sky_material.ground_bottom_color
	if weather.environment != null:
		snap["ambient"] = weather.environment.ambient_light_color
		snap["ambient_energy"] = weather.environment.ambient_light_energy
		snap["fog"] = weather.environment.fog_density
		snap["fog_color"] = weather.environment.fog_light_color
	return snap


func _transition_sky(to: Dictionary, seconds: float) -> void:
	_sky_from = _sky_snapshot()
	_sky_to = to
	_sky_t = 0.0
	_sky_dur = maxf(seconds, 0.01)
	if _sky_from.is_empty():
		_sky_t = 1.0


func _update_sky(delta: float) -> void:
	if _sky_t >= 1.0 or _sky_from.is_empty():
		return
	_sky_t = minf(_sky_t + delta / _sky_dur, 1.0)
	var k: float = _sky_t * _sky_t * (3.0 - 2.0 * _sky_t)
	var weather: Weather = get_tree().get_first_node_in_group(&"weather") as Weather
	if weather == null:
		return
	var mix := func(key: String) -> Variant:
		var a: Variant = _sky_from.get(key, _sky_to.get(key))
		var b: Variant = _sky_to.get(key, a)
		if a is Color and b is Color:
			return (a as Color).lerp(b, k)
		if a is Vector3 and b is Vector3:
			return (a as Vector3).lerp(b, k)
		return lerpf(float(a), float(b), k)
	if weather.sun != null:
		weather.sun.light_color = mix.call("sun_color")
		weather.sun.light_energy = mix.call("sun_energy")
		weather.sun.rotation = mix.call("sun_rot")
	if weather.sky_material != null:
		weather.sky_material.sky_top_color = mix.call("top")
		weather.sky_material.sky_horizon_color = mix.call("horizon")
		weather.sky_material.ground_horizon_color = mix.call("ground_h")
		weather.sky_material.ground_bottom_color = mix.call("ground_b")
	if weather.environment != null:
		weather.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		weather.environment.ambient_light_color = mix.call("ambient")
		weather.environment.ambient_light_energy = mix.call("ambient_energy")
		weather.environment.fog_density = mix.call("fog")
		weather.environment.fog_light_color = mix.call("fog_color")
