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
const NAVAL_FROM_WAVE: int = 3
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
var _naval_timer: float = 18.0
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
	message.emit(Loc.t("SUPERVIVENCIA PUERTO — AGUANTA LAS OLEADAS"), false)


func backdrop() -> Dictionary:
	# El mar siempre al norte: ahí fondea el buque de guerra.
	return {"backdrop": {"sea": "n", "sea_extras": [], "smoke": 2}}


func raids_active() -> bool:
	return wave >= 2 and not air_phase


func strafes_active() -> bool:
	return wave >= 3 and not air_phase


func _status_normal() -> String:
	return Loc.t("PUNTOS %d   OLEADA %d   ENEMIGOS %d") % [score, wave, alive]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _on_foot and not is_over:
		_update_on_foot(delta)


func _process(delta: float) -> void:
	_clock += delta
	_update_naval(delta)
	if _parts_button != null:
		_parts_button.visible = _module_broken != "" and not _on_foot and not air_phase and not is_over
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
	if wave == 1 and not _entry_cine_done and _ship != null:
		_entry_cine_done = true
		_play_cine( _ship, Loc.t("SUPERVIVENCIA PUERTO"),
			Loc.t("Ciudad, estación y un buque enemigo en la rada"), 3.6)
	if wave % BOSS_EVERY == 0:
		_spawn_boss()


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
	if wave % AIR_EVERY == 0 and not _on_foot:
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
	_ship = Ship.make(Ship.Kind.GUNBOAT)
	_ship.name = "BuqueDeGuerra"
	_ship.max_health = 650.0
	_ship.health = 650.0
	_ship.prize_points = 0
	var berth: Vector2 = Backdrop.sea_point(38.0, -55.0)
	_ship.position = Vector3(berth.x, 0.4, berth.y)
	_ship.face(Vector2.RIGHT)
	_ship.objective_name = Loc.t("BUQUE DE GUERRA")
	_ship.add_to_group(&"objectives")
	_ship.add_to_group(&"radar_marks")
	_ship.set_meta("radar_color", Color(1.0, 0.35, 0.2))
	_ship.set_meta("radar_shape", "diamond")
	_ship.destroyed.connect(_on_ship_destroyed)
	world.add_child(_ship)


func _on_ship_destroyed(_ship_node: Destructible) -> void:
	score += 1500
	player.health.heal(80.0)
	strikes += 1
	message.emit(Loc.t("¡BUQUE HUNDIDO! +1500 Y BOMBARDEO REPUESTO"), true)


func _update_naval(delta: float) -> void:
	if _ship == null or not is_instance_valid(_ship) or _ship.is_destroyed:
		return
	# Silencio por daños: cada 25 % de vida perdido, 20 s sin disparar.
	var frac: float = _ship.health / _ship.max_health
	if frac < _ship_health_mark - 0.25:
		_ship_health_mark = frac
		_ship_silenced_until = _clock + 20.0
		message.emit(Loc.t("¡BUQUE TOCADO! SU ARTILLERÍA CALLA UN RATO"), true)
	if is_over or air_phase or wave < NAVAL_FROM_WAVE or _clock < _ship_silenced_until:
		return
	_naval_timer -= delta
	if _naval_timer > 0.0:
		return
	# Cada vez más seguido con las oleadas, con tope.
	_naval_timer = clampf(30.0 - float(wave) * 1.6, 15.0, 30.0) * randf_range(0.85, 1.2)
	var center: Vector3 = player.global_position + player.velocity * 1.2 \
		+ Vector3(randf_range(-9.0, 9.0), 0.0, randf_range(-9.0, 9.0))
	center.x = clampf(center.x, -185.0, 185.0)
	center.z = clampf(center.z, -185.0, 185.0)
	NavalStrike.launch(world, center, _ship.global_position + Vector3(10.0, 6.0, 0.0), _ship)
	AirRaidSiren.sound(world, true)
	if not _naval_seen:
		_naval_seen = true
		message.emit(Loc.t("¡EL BUQUE BOMBARDEA! SAL DE LA ZONA ROJA"), true)
		_play_cine( _ship, Loc.t("ARTILLERÍA NAVAL"),
			Loc.t("Sal de la zona marcada y dispárale para silenciarlo"), 3.0)
	else:
		message.emit(Loc.t("¡SALVA NAVAL! SAL DE LA ZONA ROJA"), true)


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
	var origin := Vector2(player.global_position.x, player.global_position.z)
	_boss = spawn_tank(stats, ENEMY_TEAM, edge_point(120.0, true), 0.0)
	_boss.rotation.y = yaw_towards(Vector2(_boss.global_position.x, _boss.global_position.z), origin)
	_boss.is_objective = true
	_boss.refresh_highlight()
	_boss.add_to_group(&"radar_marks")
	_boss.set_meta("radar_color", Color(1.0, 0.2, 0.1))
	_boss.set_meta("radar_shape", "diamond")
	alive += 1
	_boss_wave = wave
	message.emit(Loc.t("¡JEFE! %s SE ACERCA POR EL NORTE") % stats.display_name, true)
	get_tree().call_group(&"voice", &"say", "wave_start", VoiceManager.Priority.CRITICAL)
	_play_cine( _boss, stats.display_name,
		Loc.t("Jefe de la oleada %d — no se retira") % wave, 3.4)


# ---------------------------------------------------------------- averías y pieza

## Daño al jugador: primer impacto serio avisa (amarillo), el siguiente sobre el mismo
## módulo lo rompe (rojo). Máximo una avería grave por oleada y ninguna antes de la 3.
func _on_player_damaged(amount: float, _source: Node) -> void:
	if is_over or _on_foot or amount < BREAKDOWN_MIN_HIT or wave < BREAKDOWN_FROM_WAVE:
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
	_place_parts()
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
func _place_parts() -> void:
	if _parts != null and is_instance_valid(_parts):
		_parts.queue_free()
	var here := Vector2(player.global_position.x, player.global_position.z)
	var spot: Vector2 = free_point_near(here, 35.0, 55.0)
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


# ---------------------------------------------------------------- salida a pie

## Bajar del tanque como soldado (tercera persona, mismo joystick; arrastrar gira).
## El tanque queda quieto, sin disparar y vulnerable hasta que vuelvas con la pieza.
func _go_on_foot() -> void:
	if _on_foot or _module_broken == "" or is_over or air_phase:
		return
	_on_foot = true
	_carrying = false
	player.drive_input = Vector2.ZERO
	player.trigger_held = false
	player.weapon.authorized = false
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
	_build_soldier(_runner)
	var side: Vector3 = player.global_transform.basis.x * 3.2
	_runner.position = player.global_position + side + Vector3.UP * 0.2
	world.add_child(_runner)
	_runner_yaw = player.global_rotation.y
	_runner.rotation.y = _runner_yaw
	_runner_cam = Camera3D.new()
	_runner_cam.far = 1200.0
	world.add_child(_runner_cam)
	_place_runner_cam()
	_runner_cam.current = true
	message.emit(Loc.t("A PIE: COGE LA PIEZA MARCADA Y VUELVE AL TANQUE"), true)


func _build_soldier(body: Node3D) -> void:
	var uniform := VectorMaterials.paint(Color(0.30, 0.34, 0.22))
	var skin := VectorMaterials.paint(Color(0.76, 0.58, 0.44))
	var parts: Array = [
		[Vector3(0.52, 0.72, 0.30), Vector3(0.0, 1.08, 0.0), uniform],
		[Vector3(0.20, 0.72, 0.22), Vector3(-0.15, 0.36, 0.0), uniform],
		[Vector3(0.20, 0.72, 0.22), Vector3(0.15, 0.36, 0.0), uniform],
		[Vector3(0.16, 0.62, 0.18), Vector3(-0.36, 1.08, 0.0), uniform],
		[Vector3(0.16, 0.62, 0.18), Vector3(0.36, 1.08, 0.0), uniform],
		[Vector3(0.34, 0.34, 0.34), Vector3(0.0, 1.62, 0.0), skin],
		[Vector3(0.46, 0.16, 0.46), Vector3(0.0, 1.82, 0.0), uniform],
		[Vector3(0.44, 0.5, 0.2), Vector3(0.0, 1.12, 0.26), VectorMaterials.paint(Color(0.42, 0.36, 0.24))],
	]
	for part: Array in parts:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mesh.mesh = box
		mesh.material_override = part[2]
		mesh.position = part[1]
		body.add_child(mesh)


func _place_runner_cam() -> void:
	if _runner == null or _runner_cam == null:
		return
	var back := Vector3(sin(_runner_yaw), 0.0, cos(_runner_yaw))
	_runner_cam.global_position = _runner.global_position + back * 6.5 + Vector3.UP * 3.4
	_runner_cam.look_at(_runner.global_position + Vector3.UP * 1.5 - back * 8.0, Vector3.UP)


func _update_on_foot(delta: float) -> void:
	if _runner == null or not is_instance_valid(_runner):
		return
	var look: Vector2 = _touch.consume_look_delta() if _touch != null else Vector2.ZERO
	_runner_yaw = wrapf(_runner_yaw - look.x * 0.004, -PI, PI)
	var stick: Vector2 = _touch.move_vector if _touch != null else Vector2.ZERO
	stick += Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up")
	stick = stick.limit_length(1.0)
	if stick.length() > 0.12:
		# El soldado corre hacia donde empuja el joystick respecto a la cámara.
		var move_yaw: float = _runner_yaw + atan2(stick.x, stick.y)
		_runner.rotation.y = move_yaw
		var speed: float = 5.2 if _carrying else 6.8
		_runner.velocity.x = -sin(move_yaw) * speed * stick.length()
		_runner.velocity.z = -cos(move_yaw) * speed * stick.length()
	else:
		_runner.velocity.x = 0.0
		_runner.velocity.z = 0.0
	_runner.velocity.y = minf(_runner.velocity.y, 0.0) - 24.0 * delta
	_runner.move_and_slide()
	_runner.position.x = clampf(_runner.position.x, -192.0, 192.0)
	_runner.position.z = clampf(_runner.position.z, -192.0, 192.0)
	_place_runner_cam()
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
	_on_foot = false
	_carrying = false
	if _runner != null and is_instance_valid(_runner):
		_runner.queue_free()
	_runner = null
	if _runner_cam != null and is_instance_valid(_runner_cam):
		_runner_cam.queue_free()
	_runner_cam = null
	player.camera.current = true
	player.weapon.authorized = true
	if _input != null:
		_input.set_process(true)
	if _touch != null:
		_touch.show_fire_control = true
		_touch.reset_contacts()


## Cine corto con la interfaz escondida; al acabar (o saltarlo) vuelve todo.
func _play_cine(look_at: Node3D, head: String, sub: String, seconds: float) -> void:
	var layer: CanvasLayer = _hud.get_parent() as CanvasLayer if _hud != null else null
	if layer != null:
		layer.visible = false
	var cine := PuertoCine.play(world, player, look_at, head, sub, seconds)
	cine.finished.connect(func() -> void:
		if layer != null and is_instance_valid(layer):
			layer.visible = true)
