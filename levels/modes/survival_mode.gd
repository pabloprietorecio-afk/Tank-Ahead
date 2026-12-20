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
var _breath: AudioStreamPlayer
var _stride: float = 0.0
var _exertion: float = 0.0
const FOOT_PHASE_TIME: float = 90.0
## Fase del convoy: cada 4 oleadas el tren de suministros cruza el puerto y el jugador
## dispara la ametralladora/antiaérea de un vagón a los aviones que lo atacan.
const CONVOY_EVERY: int = 4
const CONVOY_TIME: float = 30.0
var convoy_phase: bool = false
var _convoy_warning: float = -1.0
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
var _night: bool = false
var _decor: Node3D
var _tower_lights: Array[Node3D] = []
var _night_glows: Array[Node3D] = []
var _hud: Hud
var _touch: TouchControls
var _input: PlayerInputSource
var _parts_button: Button
var _entry_cine_done: bool = false


func bind_ui(hud: Hud, touch: TouchControls, _radar: Radar, input: PlayerInputSource) -> void:
	_hud = hud
	_touch = touch
	_input = input
	_parts_button = Button.new()
	_parts_button.text = Loc.t("BAJAR A POR LA PIEZA")
	_parts_button.add_theme_font_size_override("font_size", 24)
	_parts_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_parts_button.offset_left = -170.0
	_parts_button.offset_right = 170.0
	_parts_button.offset_top = -150.0
	_parts_button.offset_bottom = -82.0
	_parts_button.hide()
	hud.get_parent().add_child(_parts_button)
	touch.exclusions.append(_parts_button)
	_parts_button.pressed.connect(_go_on_foot)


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
	return {"backdrop": {"sea": "n", "sea_extras": [], "smoke": 2}}


func raids_active() -> bool:
	# Sin bombardeos aéreos durante las fases separadas: a pie, antiaérea y convoy.
	# (GameMode._physics_process los lanzaba aunque la oleada estuviera en pausa.)
	return wave >= 2 and not air_phase and not _on_foot and not convoy_phase


func strafes_active() -> bool:
	return wave >= 3 and not air_phase and not _on_foot and not convoy_phase


func _status_normal() -> String:
	return Loc.t("PUNTOS %d   OLEADA %d   ENEMIGOS %d") % [score, wave, alive]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _on_foot and not is_over:
		_update_on_foot(delta)


func _process(delta: float) -> void:
	_clock += delta
	if _night:
		_update_tower_lights()
	if _on_foot and not is_over:
		# Fase a pie separada (como la antiaérea): oleada y buque en pausa, sin fuego al tanque.
		# Alto el fuego reimpuesto cada fotograma: ningún enemigo que aparezca o se
		# reactive por otro sistema puede disparar al tanque vacío.
		_freeze_enemies(true)
		_foot_left -= delta
		if _foot_left <= 0.0:
			_foot_timeout()
		return
	_update_naval(delta)
	if _parts_button != null:
		_parts_button.visible = _module_broken != "" and not _on_foot and not air_phase and not is_over
	if is_over:
		if air_phase:
			_end_air_phase()
		return
	if convoy_phase:
		_update_convoy_phase(delta)
		return
	if _convoy_warning >= 0.0:
		_convoy_warning -= delta
		if _convoy_warning < 0.0:
			_convoy_warning = -1.0
			_start_convoy_phase()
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
	if _night:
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
		_convoy_warning = AIR_WARNING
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
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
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

## Tanques que atacan el convoy: 3 la primera vez y dos más cada vez que toca
## convoy (oleadas 4, 8, 12…: 3, 5, 7, 9, 11 con tope).
func convoy_tank_total() -> int:
	return mini(3 + 2 * maxi(wave / CONVOY_EVERY - 1, 0), 11)


func _start_convoy_phase() -> void:
	# Como en la antiaérea: nada de salvas cayendo sobre el tanque vacío ni cines
	# robando la cámara de la ametralladora del vagón.
	_cancel_incoming_fire()
	_naval_timer = maxf(_naval_timer, 6.0)
	convoy_phase = true
	_convoy_left = CONVOY_TIME + 4.0 * float(convoy_tank_total())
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
	_convoy.position = Vector3(RailConvoy.RAIL_X, 0.0, 95.0)
	world.add_child(_convoy)
	_convoy.moving = true
	if _convoy.battery != null:
		_convoy.battery.arc_half = PI
		_convoy.battery.man(player, player.camera, Vector3(RailConvoy.RAIL_X, 0.0, -120.0))
	message.emit(Loc.t("¡EL CONVOY CRUZA EL PUERTO! A LA AMETRALLADORA: %d TANQUES LO ATACAN") % _convoy_tank_total, true)


func _update_convoy_phase(delta: float) -> void:
	_convoy_left -= delta
	if _convoy_left <= 0.0 or _convoy == null or not is_instance_valid(_convoy):
		_end_convoy_phase()
		return
	_convoy_spawn_timer -= delta
	if _convoy_spawn_timer <= 0.0 and _convoy_tanks_spawned < _convoy_tank_total:
		_convoy_spawn_timer = 3.2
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
	var light: Array[TankStats] = pool.filter(func(s: TankStats) -> bool: return s.unlock_wave <= maxi(wave, 4))
	var stats: TankStats = (light if not light.is_empty() else pool).pick_random().duplicate()
	stats.max_armor *= 0.55
	stats.damage *= 0.7
	var side: float = 1.0 if _convoy_tanks_spawned % 2 == 0 else -1.0
	var at := Vector2(RailConvoy.RAIL_X + side * randf_range(34.0, 52.0),
		clampf(_convoy.global_position.z - randf_range(55.0, 95.0), -175.0, 175.0))
	var tank := spawn_tank(stats, ENEMY_TEAM, at, yaw_towards(at, Vector2(RailConvoy.RAIL_X, _convoy.global_position.z)))
	tank.weapon.authorized = true
	var brain: Node = tank.get_node_or_null("AIBrain")
	if brain != null:
		brain.set("train_target", _convoy)
		brain.set("objective", _convoy.global_position + Vector3(side * 26.0, 0.0, 10.0))
	tank.add_to_group(&"radar_marks")
	tank.set_meta("radar_color", Color(1.0, 0.45, 0.15))
	tank.set_meta("radar_shape", "diamond")
	_convoy_tanks.append(tank)


func _end_convoy_phase() -> void:
	convoy_phase = false
	for tank in _convoy_tanks:
		if is_instance_valid(tank) and not tank.is_destroyed:
			tank.queue_free()
	_convoy_tanks.clear()
	if _convoy != null and is_instance_valid(_convoy):
		if _convoy.battery != null:
			_convoy.battery.leave()
		_convoy.queue_free()
	_convoy = null
	for node in get_tree().get_nodes_in_group(&"air_targets"):
		(node as AirTarget).leave()
	if not _on_foot:
		player.health.invulnerable = false
		_freeze_enemies(false)
	if not is_over:
		var heal: float = 25.0 + 15.0 * float(_convoy_kills)
		player.health.heal(heal)
		if _convoy_kills >= 3:
			strikes = maxi(strikes, 1)
		message.emit(Loc.t("CONVOY A SALVO: %d DESTRUIDOS, BLINDAJE +%d — VUELVES AL TANQUE") % [_convoy_kills, int(heal)], true)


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
		lines.append(Loc.t("BUQUE ENEMIGO EN LA RADA — DISPÁRALE PARA SILENCIARLO"))
	return lines


func status_text() -> String:
	if convoy_phase:
		return Loc.t("CONVOY   TANQUES %d / %d   %d s") % [_convoy_kills, _convoy_tank_total, ceili(maxf(_convoy_left, 0.0))]
	if _on_foot:
		if _foot_variant == "hangar":
			return Loc.t("HANGAR ENEMIGO   DETECCIÓN %d%%   %d s") % [int(_detection * 100.0), ceili(maxf(_foot_left, 0.0))]
		return Loc.t("¡CONTRARRELOJ!   %s   %d s") % [Loc.t("VUELVE AL TANQUE CON LA PIEZA") if _carrying else Loc.t("COGE LA PIEZA MARCADA"), ceili(maxf(_foot_left, 0.0))]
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
	GameSession.record_wave(wave)
	finish(false, Loc.t("TANQUE DESTRUIDO"), Loc.t("PUNTOS %d   OLEADA %d   (RÉCORD %d)") % [score, wave, GameSession.best_wave()])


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
	world.add_child(_ship)
	if _night:
		_ship.set_night(true)


func _on_ship_destroyed(_ship_node: Destructible) -> void:
	score += 1500
	player.health.heal(80.0)
	strikes += 1
	_ship_respawn_at = _clock + 50.0
	message.emit(Loc.t("¡BUQUE HUNDIDO! +1500 — PERO OTRO OCUPARÁ LA RADA"), true)


func _update_naval(delta: float) -> void:
	if _ship == null or not is_instance_valid(_ship) or _ship.is_destroyed:
		if _ship_respawn_at > 0.0 and _clock >= _ship_respawn_at and not is_over:
			_ship_respawn_at = -1.0
			_place_warship()
			_naval_timer = 8.0
			message.emit(Loc.t("OTRO BUQUE DE GUERRA FONDEA EN LA RADA"), true)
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
	if is_over or air_phase or convoy_phase or _on_foot or _air_warning >= 0.0 \
			or _convoy_warning >= 0.0 or wave < NAVAL_FROM_WAVE or _clock < _ship_silenced_until:
		return
	_naval_timer -= delta
	if _naval_timer > 0.0:
		return
	# Más seguido que antes (feedback de Pablo): de ~12 s en la oleada 2 a 7 s con tope.
	_naval_timer = clampf(13.5 - float(wave) * 0.75, 7.0, 12.0) * randf_range(0.85, 1.15)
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

## Jefe cada BOSS_EVERY oleadas: el tanque más pesado del roster enemigo, más grande,
## con mucha más vida, sin retirada y recargando antes. Presentación con cine y nombre.
func _spawn_boss() -> void:
	var pool: Array[TankStats] = roster(ENEMY_TEAM)
	if pool.is_empty():
		return
	var base: TankStats = pool[0]
	for stats in pool:
		if stats.cost > base.cost or (stats.cost == base.cost and stats.max_armor > base.max_armor):
			base = stats
	var stats: TankStats = base.duplicate()
	var tier: int = wave / BOSS_EVERY
	stats.display_name = Loc.t(BOSS_NAMES[(tier - 1) % BOSS_NAMES.size()])
	stats.max_armor = base.max_armor * (3.2 + 0.5 * float(tier - 1))
	stats.body_scale = base.body_scale * 1.18
	stats.score_value = 1500
	stats.retreat_fraction = 0.0
	stats.reload_time = base.reload_time * 0.78
	stats.damage = base.damage * 1.15
	stats.aim_error_deg = base.aim_error_deg * 0.7
	# Jefe rápido: velocidad de tanque medio aunque el casco sea pesado (feedback de Pablo).
	stats.max_speed = maxf(base.max_speed * 1.6, 13.5)
	stats.hull_turn_speed = base.hull_turn_speed * 1.35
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
		Loc.t("Jefe de la oleada %d — no se retira") % wave, 3.4)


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


func _repair_module() -> void:
	player.speed_factor = 1.0
	player.turret_controller.speed_factor = 1.0
	_module_broken = ""
	_module_warned = ""
	if _parts != null and is_instance_valid(_parts):
		_parts.queue_free()
	_parts = null
	score += 300
	message.emit(Loc.t("REPARADO +300 — DE VUELTA AL COMBATE"), true)


## Punto de piezas a 35-55 m del tanque, en sitio libre y con cobertura alrededor:
## caja con baliza luminosa y marca en el radar.
func _place_parts(min_dist: float = 35.0, max_dist: float = 55.0) -> float:
	if _parts != null and is_instance_valid(_parts):
		_parts.queue_free()
	var here := Vector2(player.global_position.x, player.global_position.z)
	var spot: Vector2 = free_point_near(here, min_dist, max_dist)
	_parts = Node3D.new()
	_parts.name = "PuntoDePiezas"
	_parts.position = Vector3(spot.x, Terrain.height(spot.x, spot.y), spot.y)
	_parts.add_to_group(&"radar_marks")
	_parts.set_meta("radar_color", Color(0.35, 1.0, 0.45))
	_parts.set_meta("radar_shape", "diamond")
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
	var label := Label3D.new()
	label.text = Loc.t("PIEZAS")
	label.font_size = 96
	label.pixel_size = 0.012
	label.modulate = Color(0.55, 1.0, 0.6)
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 3.2
	_parts.add_child(label)
	return here.distance_to(spot)


# ---------------------------------------------------------------- salida a pie

## Bajar del tanque en PRIMERA PERSONA, como la misión de robar los planos
## (base_alert.gd): sin muñeco, ojos a 1,64 m, balanceo al correr y respiración.
## Es una fase separada, como la antiaérea: la oleada se pausa, los enemigos dejan
## de disparar y el tanque vacío es invulnerable hasta que vuelvas.
func _go_on_foot() -> void:
	if _on_foot or _module_broken == "" or is_over or air_phase or convoy_phase or _air_warning >= 0.0 or _convoy_warning >= 0.0:
		return
	_on_foot = true
	_carrying = false
	if _parts_button != null:
		_parts_button.hide()
	# Dos retos alternos (feedback de Pablo): contrarreloj e infiltración en hangar.
	_foot_runs += 1
	_foot_variant = "reloj" if _foot_runs % 2 == 1 else "hangar"
	_detection = 0.0
	if _foot_variant == "reloj":
		var dist: float = _place_parts(48.0, 62.0)
		# Ida y vuelta a la carrera (6,8 m/s, 5,2 cargando) con un margen corto:
		# aprieta de verdad pero se puede.
		_foot_left = clampf(dist / 6.8 + dist / 5.2 + 9.0, 26.0, 34.0)
	else:
		_place_parts(58.0, 72.0)
		_build_hangar()
		_foot_left = FOOT_PHASE_TIME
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
	_breath = AudioStreamPlayer.new()
	_breath.stream = preload("res://assets/audio/running_breath.ogg")
	_breath.bus = AudioSetup.SFX
	_breath.volume_db = -52.0
	add_child(_breath)
	if _foot_variant == "reloj":
		message.emit(Loc.t("¡CONTRARRELOJ! COGE LA PIEZA Y VUELVE ANTES DE QUE ACABE EL CONTADOR"), true)
	else:
		message.emit(Loc.t("INFÍLTRATE EN EL HANGAR ENEMIGO: COGE LA PIEZA SIN QUE TE VEAN LOS FOCOS"), true)


## Cancela el fuego ya en camino al bajar a pie: salvas navales, bombardeos y
## ametrallamientos en curso no deben caer sobre el tanque vacío.
func _cancel_incoming_fire() -> void:
	for group: StringName in [&"naval_strikes", &"air_strikes", &"strafes"]:
		for node in get_tree().get_nodes_in_group(group):
			(node as Node).queue_free()


## Congela o despierta a los enemigos durante la fase a pie: sin IA, sin fuego, sin avance.
func _freeze_enemies(frozen: bool) -> void:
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


func _foot_timeout() -> void:
	if not _on_foot:
		return
	message.emit(Loc.t("SIN TIEMPO A PIE — VUELVES AL TANQUE SIN REPARAR"), true)
	_back_in_tank()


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
			message.emit(Loc.t("¡TE HAN VISTO! ALARMA EN EL HANGAR — SALES SIN LA PIEZA"), true)
			_back_in_tank()
			return
	if not _carrying and _parts != null and is_instance_valid(_parts) \
			and _runner.global_position.distance_to(_parts.global_position) < 3.0:
		_carrying = true
		_parts.hide()
		_parts.remove_from_group(&"radar_marks")
		Sfx.play_2d(self, Sfx.PICKUP, -9.0)
		message.emit(Loc.t("PIEZA COGIDA — VUELVE AL TANQUE"), true)
	elif _carrying and _runner.global_position.distance_to(player.global_position) < 6.0:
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
	player.camera.current = true
	player.weapon.authorized = true
	player.health.invulnerable = false
	_freeze_enemies(false)
	if _input != null:
		_input.set_process(true)
	if _touch != null:
		_touch.show_fire_control = true
		_touch.reset_contacts()
	if was_hangar and not _night:
		_make_night()


## Cine corto con la interfaz escondida; al acabar (o saltarlo) vuelve todo.
## Nunca durante una fase separada: pausaría la partida y al terminar devolvería
## la cámara del tanque en vez de la de la batería/convoy/a pie.
func _play_cine(look_at: Node3D, head: String, sub: String, seconds: float) -> void:
	if air_phase or convoy_phase or _on_foot:
		return
	var layer: CanvasLayer = _hud.get_parent() as CanvasLayer if _hud != null else null
	if layer != null:
		layer.visible = false
	var cine := PuertoCine.play(world, player, look_at, head, sub, seconds)
	cine.finished.connect(func() -> void:
		if layer != null and is_instance_valid(layer):
			layer.visible = true)


# ---------------------------------------------------------------- hangar y noche

## Hangar enemigo alrededor del punto de piezas: paredes con puerta hacia el tanque,
## tejado, cajas dentro y dos focos que barren el patio. La pieza está al fondo.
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
	var wall := Color(0.36, 0.38, 0.34)
	var dark := Color(0.22, 0.24, 0.22)
	# Paredes: fondo, laterales y frontal con hueco de puerta de 5 m.
	_hangar_wall(Vector3(18.0, 6.5, 0.6), Vector3(0.0, 3.25, -9.0), wall)
	_hangar_wall(Vector3(0.6, 6.5, 18.0), Vector3(-9.0, 3.25, 0.0), wall)
	_hangar_wall(Vector3(0.6, 6.5, 18.0), Vector3(9.0, 3.25, 0.0), wall)
	_hangar_wall(Vector3(6.5, 6.5, 0.6), Vector3(-5.75, 3.25, 9.0), wall)
	_hangar_wall(Vector3(6.5, 6.5, 0.6), Vector3(5.75, 3.25, 9.0), wall)
	_hangar_wall(Vector3(5.0, 1.8, 0.6), Vector3(0.0, 5.6, 9.0), wall)
	# Tejado a dos aguas y cumbrera.
	for side in [-1.0, 1.0]:
		var roof := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(10.6, 0.35, 19.4)
		roof.mesh = slab
		roof.material_override = VectorMaterials.paint(dark)
		roof.position = Vector3(side * 4.4, 8.1, 0.0)
		roof.rotation.z = -side * 0.36
		_hangar.add_child(roof)
	# Cajas y bidones dentro: cobertura contra los focos.
	for at in [Vector3(-5.5, 0.0, 3.0), Vector3(5.0, 0.0, -2.0), Vector3(-4.0, 0.0, -5.5),
			Vector3(6.0, 0.0, 5.5), Vector3(0.0, 0.0, -6.5)]:
		_hangar_wall(Vector3(2.4, 1.6, 2.4), at + Vector3(0.0, 0.8, 0.0), Color(0.42, 0.36, 0.24))
	var sign := Label3D.new()
	sign.text = Loc.t("HANGAR ENEMIGO")
	sign.font_size = 96
	sign.pixel_size = 0.014
	sign.modulate = Color(1.0, 0.75, 0.4)
	sign.outline_size = 12
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0.0, 7.6, 9.6)
	_hangar.add_child(sign)
	# Dos focos en postes a los lados de la puerta, barriendo el patio y el interior.
	for side in [-1.0, 1.0]:
		var pole := MeshInstance3D.new()
		var post := CylinderMesh.new()
		post.top_radius = 0.09
		post.bottom_radius = 0.09
		post.height = 6.0
		pole.mesh = post
		pole.material_override = VectorMaterials.paint(dark)
		pole.position = Vector3(side * 7.5, 3.0, 11.5)
		_hangar.add_child(pole)
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.92, 0.72)
		spot.light_energy = 9.0
		spot.spot_range = 42.0
		spot.spot_angle = 24.0
		spot.spot_attenuation = 0.6
		spot.position = Vector3(side * 7.5, 6.1, 11.5)
		spot.set_meta("phase", side * 1.7)
		_hangar.add_child(spot)
		_hangar_lights.append(spot)
	# La pieza, al fondo del hangar.
	_parts.position = _hangar.global_transform * Vector3(0.0, 0.0, -6.5)


func _hangar_wall(size: Vector3, at: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Tank.LAYER_WORLD
	body.collision_mask = 0
	body.position = at
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = VectorMaterials.paint(color)
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	body.add_child(shape)
	_hangar.add_child(body)


## Focos que barren y detección: si te pilla un haz, el medidor sube; a cubierto baja.
func _update_hangar_watch(delta: float) -> void:
	if _runner == null or not is_instance_valid(_runner):
		return
	var seen: bool = false
	for spot in _hangar_lights:
		if not is_instance_valid(spot):
			continue
		var sweep: float = sin(_clock * 0.55 + float(spot.get_meta("phase", 0.0))) * 0.85
		spot.rotation = Vector3(-0.42, sweep, 0.0)
		var to_runner: Vector3 = _runner.global_position + Vector3.UP * 1.2 - spot.global_position
		var dist: float = to_runner.length()
		if dist < 40.0:
			var forward: Vector3 = -spot.global_transform.basis.z
			if forward.angle_to(to_runner.normalized()) < deg_to_rad(23.0):
				seen = true
		spot.light_color = Color(1.0, 0.92, 0.72).lerp(Color(1.0, 0.25, 0.15), _detection)
	_detection = clampf(_detection + delta * (0.55 if seen else -0.30), 0.0, 1.0)


## ---------------------------------------------------------------- decorado y noche

## Atrezo del puerto y luces nocturnas baratas: torretas con foco (4 SpotLight3D
## sin sombras), farolas y ventanas falsas (emisivo + charco de luz en el suelo,
## sin luces reales), grúa, almacenes, cajas, barriles y un camión viejo.
## De día se ve el decorado; los resplandores solo aparecen de noche.
func _build_port_decor() -> void:
	if _decor != null and is_instance_valid(_decor):
		return
	_decor = Node3D.new()
	_decor.name = "DecoradoPuerto"
	world.add_child(_decor)
	# Torretas con foco en las esquinas del terreno, barriendo despacio.
	for at in [Vector2(-78.0, -78.0), Vector2(78.0, -78.0), Vector2(-84.0, 52.0), Vector2(84.0, 52.0)]:
		_watchtower(at)
	# Farolas del paseo de la rada y de la calle sur.
	for i in 7:
		_street_lamp(Vector2(-90.0 + float(i) * 30.0, -108.0))
	for i in 5:
		_street_lamp(Vector2(-60.0 + float(i) * 30.0, 34.0))
	# Grúa del muelle, al noroeste.
	_crane(Vector2(-104.0, -122.0))
	# Almacenes con ventanas a los lados, mirando al centro.
	_warehouse(Vector2(-118.0, -30.0), PI * 0.5)
	_warehouse(Vector2(118.0, -18.0), -PI * 0.5)
	_warehouse(Vector2(-112.0, 66.0), PI * 0.5)
	# Cajas y barriles junto al muelle y la estación.
	for cluster in [Vector2(-52.0, -118.0), Vector2(38.0, -120.0), Vector2(66.0, 18.0), Vector2(-68.0, 22.0)]:
		_crates(cluster)
	# Camión viejo aparcado y cartel del puerto.
	_old_truck(Vector2(52.0, -96.0), 0.4)
	_port_sign(Vector2(0.0, -126.0))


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
	var y: float = Terrain.height(at.x, at.y)
	_decor_box(Vector3(0.22, 5.6, 0.22), Vector3(at.x, y + 2.8, at.y), Color(0.16, 0.17, 0.16), 0.0, true)
	_decor_box(Vector3(0.7, 0.35, 0.7), Vector3(at.x, y + 5.75, at.y), Color(0.2, 0.21, 0.2))
	_emissive_box(Vector3(0.45, 0.22, 0.45), Vector3(at.x, y + 5.6, at.y), Color(1.0, 0.82, 0.5))
	_glow_disc(Vector3(at.x, y, at.y), 6.5, Color(1.0, 0.8, 0.48))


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
	var cone := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.4
	shape.bottom_radius = 7.5
	shape.height = 62.0
	shape.radial_segments = 18
	shape.rings = 1
	shape.cap_top = false
	shape.cap_bottom = false
	cone.mesh = shape
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = preload("res://shaders/searchlight_cone.gdshader")
	cone.material_override = cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation.x = PI * 0.5
	cone.position.z = -31.0
	pivot.add_child(cone)
	_emissive_box(Vector3(0.55, 0.55, 0.3), Vector3(at.x, y + 10.9, at.y), Color(1.0, 0.9, 0.66))
	pivot.visible = false
	_decor.add_child(pivot)
	_tower_lights.append(pivot)


func _update_tower_lights() -> void:
	for pivot in _tower_lights:
		var phase: float = float(pivot.get_meta("phase", 0.0))
		var base_yaw: float = float(pivot.get_meta("base_yaw", 0.0))
		pivot.rotation = Vector3(-0.30, base_yaw + sin(_clock * 0.22 + phase) * 0.7, 0.0)


func _crane(at: Vector2) -> void:
	var y: float = Terrain.height(at.x, at.y)
	var steel := Color(0.32, 0.36, 0.38)
	_decor_box(Vector3(3.2, 2.0, 3.2), Vector3(at.x, y + 1.0, at.y), Color(0.4, 0.4, 0.38), 0.0, true)
	_decor_box(Vector3(0.8, 17.0, 0.8), Vector3(at.x, y + 10.5, at.y), steel)
	var jib := _decor_box(Vector3(26.0, 0.7, 0.7), Vector3(at.x + 9.0, y + 18.6, at.y), steel)
	jib.rotation.z = 0.10
	_decor_box(Vector3(0.12, 9.0, 0.12), Vector3(at.x + 19.5, y + 14.6, at.y), Color(0.12, 0.12, 0.12))
	_decor_box(Vector3(2.4, 2.0, 2.4), Vector3(at.x + 19.5, y + 9.2, at.y), Color(0.45, 0.36, 0.24))
	_emissive_box(Vector3(0.4, 0.4, 0.4), Vector3(at.x, y + 19.4, at.y), Color(1.0, 0.35, 0.2))


func _warehouse(at: Vector2, yaw: float) -> void:
	var y: float = Terrain.height(at.x, at.y)
	var wall := Color(0.48, 0.42, 0.36)
	_decor_box(Vector3(26.0, 8.0, 12.0), Vector3(at.x, y + 4.0, at.y), wall, yaw, true)
	var roof := _decor_box(Vector3(27.0, 0.5, 13.0), Vector3(at.x, y + 8.4, at.y), Color(0.3, 0.26, 0.22), yaw)
	roof.rotation.x = 0.0
	# Ventanas iluminadas de noche en la fachada que mira al centro.
	var facing := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	for i in 6:
		for row in 2:
			if (i + row) % 3 == 0:
				continue
			var p: Vector3 = Vector3(at.x, y + 2.6 + float(row) * 3.2, at.y) \
				+ side * (-10.0 + float(i) * 4.0) + facing * 6.08
			_emissive_box(Vector3(1.7, 1.9, 0.12), p, Color(1.0, 0.78, 0.44), yaw)


func _crates(at: Vector2) -> void:
	var y: float = Terrain.height(at.x, at.y)
	var wood := Color(0.5, 0.4, 0.27)
	_decor_box(Vector3(2.6, 2.0, 2.6), Vector3(at.x, y + 1.0, at.y), wood, 0.3, true)
	_decor_box(Vector3(2.2, 1.8, 2.2), Vector3(at.x + 2.8, y + 0.9, at.y + 0.6), wood.darkened(0.12), -0.2, true)
	_decor_box(Vector3(2.0, 1.6, 2.0), Vector3(at.x + 0.4, y + 2.8, at.y - 0.3), wood.lightened(0.08), 0.7)
	for i in 3:
		var barrel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.55
		cyl.height = 1.5
		cyl.radial_segments = 12
		barrel.mesh = cyl
		barrel.material_override = VectorMaterials.paint(Color(0.36, 0.4, 0.34) if i % 2 == 0 else Color(0.5, 0.3, 0.2))
		barrel.position = Vector3(at.x - 2.6 + float(i) * 1.3, y + 0.75, at.y + 2.4)
		_decor.add_child(barrel)


func _old_truck(at: Vector2, yaw: float) -> void:
	var y: float = Terrain.height(at.x, at.y)
	var body := Color(0.32, 0.38, 0.3)
	_decor_box(Vector3(7.5, 1.1, 2.6), Vector3(at.x, y + 1.15, at.y), body, yaw, true)
	_decor_box(Vector3(4.6, 2.0, 2.5), Vector3(at.x - 1.2, y + 2.6, at.y), Color(0.55, 0.5, 0.4), yaw)
	_decor_box(Vector3(1.9, 1.7, 2.4), Vector3(at.x + 2.9, y + 2.2, at.y), body.darkened(0.08), yaw)
	for wheel in [Vector2(-2.6, -1.25), Vector2(-2.6, 1.25), Vector2(2.7, -1.25), Vector2(2.7, 1.25)]:
		var tyre := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.62
		cyl.bottom_radius = 0.62
		cyl.height = 0.4
		cyl.radial_segments = 14
		tyre.mesh = cyl
		tyre.material_override = VectorMaterials.paint(Color(0.1, 0.1, 0.1))
		tyre.rotation.x = PI * 0.5
		tyre.rotation.y = yaw
		tyre.position = Vector3(at.x + wheel.x, y + 0.62, at.y + wheel.y)
		_decor.add_child(tyre)


func _port_sign(at: Vector2) -> void:
	var y: float = Terrain.height(at.x, at.y)
	for side in [-1.0, 1.0]:
		_decor_box(Vector3(0.35, 6.4, 0.35), Vector3(at.x + side * 5.5, y + 3.2, at.y), Color(0.25, 0.26, 0.25), 0.0, true)
	_decor_box(Vector3(12.5, 2.0, 0.35), Vector3(at.x, y + 6.6, at.y), Color(0.2, 0.32, 0.38))
	var label := Label3D.new()
	label.text = Loc.t("PUERTO")
	label.font_size = 192
	label.pixel_size = 0.012
	label.modulate = Color(0.95, 0.9, 0.78)
	label.outline_size = 10
	label.position = Vector3(at.x, y + 6.6, at.y + 0.25)
	_decor.add_child(label)
	_emissive_box(Vector3(11.8, 0.22, 0.14), Vector3(at.x, y + 7.75, at.y + 0.22), Color(1.0, 0.8, 0.45))


## Enciende todo lo nocturno: focos del buque, torretas y resplandores falsos.
func _set_night_lights(on: bool) -> void:
	if _ship != null and is_instance_valid(_ship):
		_ship.set_night(on)
	for pivot in _tower_lights:
		pivot.visible = on
	for glow in _night_glows:
		glow.visible = on


## Al salir del hangar es de noche y la batalla continúa de noche el resto de la
## partida: cielo oscuro, luna floja, faros del tanque encendidos.
func _make_night() -> void:
	_night = true
	var weather: Weather = get_tree().get_first_node_in_group(&"weather") as Weather
	if weather != null:
		if weather.sun != null:
			weather.sun.light_color = Color(0.55, 0.65, 0.9)
			weather.sun.light_energy = 0.22
		if weather.sky_material != null:
			weather.sky_material.sky_top_color = Color(0.015, 0.03, 0.08)
			weather.sky_material.sky_horizon_color = Color(0.10, 0.14, 0.24)
			weather.sky_material.ground_horizon_color = Color(0.05, 0.07, 0.12)
			weather.sky_material.ground_bottom_color = Color(0.02, 0.03, 0.06)
		if weather.environment != null:
			weather.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			weather.environment.ambient_light_color = Color(0.35, 0.42, 0.58)
			weather.environment.ambient_light_energy = 0.30
			weather.environment.fog_density = 0.006
			weather.environment.fog_light_color = Color(0.08, 0.11, 0.18)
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
	message.emit(Loc.t("HA CAÍDO LA NOCHE — LA BATALLA SIGUE A OSCURAS, FAROS ENCENDIDOS"), true)
