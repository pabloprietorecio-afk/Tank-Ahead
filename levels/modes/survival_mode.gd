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


func start(player_tank: Tank, world_root: Node3D) -> void:
	await super.start(player_tank, world_root)
	message.emit(Loc.t("%s — PREPÁRATE") % Loc.t(Fronts.NAMES[front]), false)


func backdrop() -> Dictionary:
	return coast_backdrop(["n", "s", "e", "w"])


func raids_active() -> bool:
	return wave >= 2 and not air_phase


func strafes_active() -> bool:
	return wave >= 3 and not air_phase


func _status_normal() -> String:
	return Loc.t("PUNTOS %d   OLEADA %d   ENEMIGOS %d") % [score, wave, alive]


func _process(delta: float) -> void:
	if is_over:
		if air_phase:
			_end_air_phase()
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


## Cada WEATHER_EVERY oleadas (la 4, la 7, la 10…) cambia el tiempo, a otro de los del frente.
## Si el jugador eligió un clima concreto en el menú, se respeta.
func _change_weather() -> void:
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
	if wave % AIR_EVERY == 0:
		_air_warning = AIR_WARNING
	# Cada 4 oleadas se repone el arsenal especial.
	if wave % 4 == 0:
		missiles = 2
		strikes = 1
		message.emit(Loc.t("ARSENAL REPUESTO: 2 MISILES Y 1 BOMBARDEO"), false)


func _start_air_phase() -> void:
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


func status_text() -> String:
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
	if tank.team == ENEMY_TEAM:
		alive -= 1


func _on_player_destroyed(_tank: Tank, _killer: Node) -> void:
	GameSession.record_wave(wave)
	finish(false, Loc.t("TANQUE DESTRUIDO"), Loc.t("PUNTOS %d   OLEADA %d   (RÉCORD %d)") % [score, wave, GameSession.best_wave()])
