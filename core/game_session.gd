class_name GameSession
## Elecciones del menú (modo, bando, frente, misión) y progreso de la campaña.

enum Mode { SURVIVAL, CTF, STORY, TUTORIAL }

const MODE_NAMES: Array[String] = ["SUPERVIVENCIA", "CAPTURA LA BANDERA", "HISTORIA", "TUTORIAL"]
const PROGRESS_PATH: String = "user://progress.cfg"

static var mode: int = Mode.SURVIVAL
static var faction: int = Fronts.Faction.ALLIES
## Frente elegido en el menú.
static var front_choice: int = Fronts.Id.NORMANDY
static var mission_index: int = 0
## Frente de la partida en curso (resuelto a partir de front_choice).
static var front: int = Fronts.Id.NORMANDY
## Página con la que debe abrirse el menú principal la próxima vez ("" = la normal).
static var menu_page: String = ""
## Clima forzado para pruebas y capturas (Weather.Kind); -1 = el que toque.
static var debug_weather: int = -1
## Herramientas de capturas: semilla fija del mapa para comparar dos versiones (0 = al azar).
static var debug_seed: int = 0
## Campo sin decorado (solo suelo, muros y clima), para pruebas y capturas de comparación.
static var debug_bare: bool = false
## Sin el vuelo de entrada de las misiones (las pruebas lo ponen: quieren la partida en marcha ya).
static var skip_intro: bool = false
## Pruebas: trazado del campo forzado para los modos que lo sortean ("" = sortearlo).
static var debug_layout: String = ""
## Costa en supervivencia y captura la bandera: "" la sortea, "none" nunca, o el lado del mar
## ("n", "s", "e", "w"). Las pruebas la fijan.
static var debug_coast: String = ""
## Tanque elegido para repetir una misión ya superada (premium); "" = el de serie del frente.
static var tank_choice: String = ""
## Plan de esta salida, sin afectar a guardados ni a otras misiones.
static var _planning_key: Array = []
static var _planning_data: Dictionary = {}


static func set_mission_plan(plan: Dictionary) -> void:
	_planning_key = [front_choice, faction, mission_index] if not plan.is_empty() else []
	_planning_data = plan.duplicate()


static func mission_plan() -> Dictionary:
	return _planning_data.duplicate() if _planning_key == [front_choice, faction, mission_index] else {}

## Bonificaciones de apoyo ligadas a una misión; se consumen al montar la siguiente arena.
static var _repair_key: String = ""
static var _trial_key: String = ""
static var _trial_tank: String = ""
const REPAIR_FRACTION: float = 0.25
const FAILURE_MERITS_MAX: int = 25



static func enemy_faction() -> int:
	return Fronts.Faction.AXIS if faction == Fronts.Faction.ALLIES else Fronts.Faction.ALLIES


## Decide el frente de esta partida (en el modo historia, el de la misión).
static func resolve_front() -> void:
	if mode == Mode.TUTORIAL:
		front = Fronts.Id.NORMANDY
	elif mode == Mode.STORY:
		front = current_mission().get("front", Fronts.Id.NORMANDY)
	else:
		front = front_choice


## Clima de la partida que va a empezar en `for_front`: el que eligió el jugador si existe en ese
## frente; si no (o si eligió «aleatorio»), -1 para sortearlo.
static func chosen_weather(for_front: int) -> int:
	GameSettings.ensure_loaded()
	return GameSettings.weather if GameSettings.weather in Fronts.weather_choices(for_front) else -1


## ¿Está ya superada la misión `index` de la campaña elegida?
static func mission_completed(index: int, cfg: ConfigFile = null) -> bool:
	if cfg == null:
		cfg = ConfigFile.new()
		cfg.load(PROGRESS_PATH)
	return _mission_won(cfg, index)


## Cero si no hay calificación guardada. No se asignan estrellas a victorias antiguas.
static func mission_stars(index: int, cfg: ConfigFile = null) -> int:
	if cfg == null:
		cfg = ConfigFile.new()
		cfg.load(PROGRESS_PATH)
	var value: Variant = cfg.get_value("mission_stars", _reward_key(index), 0)
	return int(value) if value is int and value >= 1 and value <= 3 else 0


static func _has_inserted_missions() -> bool:
	return faction == Fronts.Faction.ALLIES


# Los índices originales conservan sus claves de progreso y recompensa.
const INSERTED_MISSIONS := {1: "normandy_convoy", 3: "normandy_infiltration", 5: "normandy_recon", 7: "normandy_rescue", 9: "normandy_night"}

const FRONT_PREFIX := ["normandy", "africa", "kursk"]

# Fuga conserva su índice histórico: lo usan las recompensas y las partidas guardadas.
const FUGA_LEGACY_INDEX: int = 13
const FUGA_SLOT: int = 2
# Contador 0/1 (no bool), para que también lo acepte el lector de copias v1 anterior.
const FUGA_EARLY_KEY: String = "normandy_fuga_early"


static func _has_early_fuga(for_faction: int, for_front: int) -> bool:
	return for_faction == Fronts.Faction.ALLIES and for_front == Fronts.Id.NORMANDY


static func is_fuga(index: int) -> bool:
	return index == FUGA_LEGACY_INDEX and _has_early_fuga(faction, front_choice)


static func campaign_progress_limit(key: String) -> int:
	match key:
		FUGA_EARLY_KEY:
			return 1
		"f0_c0":
			return 10 + INSERTED_MISSIONS.size()
		"f0_c1", "f0_c2":
			return 8 + INSERTED_MISSIONS.size()
		"f1_c0":
			return 9
		_:
			return 8


static func inserted_key(index: int, campaign_front: int) -> String:
	return String(INSERTED_MISSIONS[index]).replace("normandy", FRONT_PREFIX[campaign_front])


static func is_inserted_key(key: String) -> bool:
	for campaign_front in FRONT_PREFIX.size():
		for index: int in INSERTED_MISSIONS:
			if inserted_key(index, campaign_front) == key:
				return true
	return false


static func _original_index(index: int) -> int:
	var original := index
	for inserted: int in INSERTED_MISSIONS:
		if inserted < index:
			original -= 1
	return original


static func _inserted_wins(cfg: ConfigFile, for_front: int) -> int:
	var count := 0
	for index: int in INSERTED_MISSIONS:
		count += int(cfg.get_value("campaign", inserted_key(index, for_front), false))
	return count


static func _mission_won(cfg: ConfigFile, index: int, for_faction: int = -1, for_front: int = -1) -> bool:
	if for_faction < 0:
		for_faction = faction
	if for_front < 0:
		for_front = front_choice
	var total := int(cfg.get_value("campaign", "f%d_c%d" % [for_faction, for_front], 0))
	if for_faction != Fronts.Faction.ALLIES:
		return index < total
	if INSERTED_MISSIONS.has(index):
		return cfg.get_value("campaign", inserted_key(index, for_front), false)
	if index == FUGA_LEGACY_INDEX and for_front == Fronts.Id.NORMANDY and cfg.get_value("campaign", FUGA_EARLY_KEY, 0) == 1:
		return true
	return _original_index(index) < total - _inserted_wins(cfg, for_front)


## ¿Está superada la misión `index` de una campaña concreta (sin tocar la elección actual)?
static func mission_won_at(cfg: ConfigFile, for_faction: int, for_front: int, index: int) -> bool:
	return index >= 0 and _mission_won(cfg, index, for_faction, for_front)


## Frente completado: jefe final abatido con cualquiera de los dos bandos.
static func front_completed(for_front: int, cfg: ConfigFile = null) -> bool:
	if cfg == null:
		cfg = ConfigFile.new()
		cfg.load(PROGRESS_PATH)
	for for_faction in 2:
		if mission_won_at(cfg, for_faction, for_front, Campaign.front_boss_index(for_faction, for_front)):
			return true
	return false


static func mission_available(index: int, cfg: ConfigFile = null) -> bool:
	if cfg == null:
		cfg = ConfigFile.new()
		cfg.load(PROGRESS_PATH)
	# Fuga se puede jugar tras la segunda misión. Las demás conservan los accesos previos.
	if is_fuga(index) and _mission_won(cfg, 1):
		return true
	if _mission_won(cfg, index):
		return true
	# La misión final se abre al superar la anterior en el orden de presentación (Fuga va
	# pronto en la lista aliada de Normandía y no debe bloquear al jefe).
	if index >= 0 and index < missions().size() and missions()[index].get("type") == "front_boss":
		var order := story_order()
		var slot := order.find(index)
		return slot > 0 and _mission_won(cfg, order[slot - 1])
	return index == 0 or _mission_won(cfg, index - 1)


## Tanques desbloqueados para siempre: viendo un anuncio recompensado (uno por tanque) o
## como recompensa del jefe de frente. Premium los da todos sin anuncios.
static func tank_unlocked(id: String) -> bool:
	if id == "" or Premium.is_premium():
		return true
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return cfg.get_value("tank_unlocks", id, false)


static func grant_tank_unlock(id: String) -> void:
	if id == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	cfg.set_value("tank_unlocks", id, true)
	cfg.save(PROGRESS_PATH)
	CloudSave.queue_save()


## Repetir una misión con otro tanque: solo las ya superadas, con premium o con ese tanque
## desbloqueado (anuncio o recompensa del jefe).
static func can_choose_tank(index: int, id: String = "") -> bool:
	return mode == Mode.STORY and mission_completed(index) and (Premium.is_premium() or (id != "" and tank_unlocked(id)))


## Tanque con el que se juega la partida en curso: el de serie, salvo que se repita una misión
## superada con otro de los del bando en ese frente.
static func player_tank_id(for_front: int = -1) -> String:
	if for_front < 0:
		for_front = front
	var standard: String = Fronts.PLAYER_TANK[for_front][faction]
	if mode == Mode.STORY and current_mission().get("type") == "rescue":
		return "m4_sherman"
	if has_tank_trial(mission_index) and _trial_tank in Fronts.ROSTERS[for_front][faction]:
		return _trial_tank
	if tank_choice == "" or not can_choose_tank(mission_index, tank_choice):
		return standard
	return tank_choice if tank_choice in Fronts.ROSTERS[for_front][faction] else standard


static func has_repair(index: int) -> bool:
	return mode == Mode.STORY and _repair_key == _reward_key(index)


static func grant_repair(index: int) -> void:
	if mode == Mode.STORY:
		_repair_key = _reward_key(index)


static func has_tank_trial(index: int) -> bool:
	return mode == Mode.STORY and _trial_key == _reward_key(index) and not _trial_tank.is_empty()


static func trial_tank(index: int) -> String:
	return _trial_tank if has_tank_trial(index) else ""


static func grant_tank_trial(index: int, id: String) -> void:
	if mode == Mode.STORY and id in Fronts.ROSTERS[front_choice][faction] and id != Fronts.PLAYER_TANK[front_choice][faction]:
		_trial_key = _reward_key(index)
		_trial_tank = id


## Se llama después de resolver el tanque, incluso si se inicia otro modo.
static func consume_reward_support() -> bool:
	var repair: bool = has_repair(mission_index)
	_repair_key = ""
	_trial_key = ""
	_trial_tank = ""
	return repair


## Conservar mérito parcial solo una vez por misión aún no superada. El juego no tiene moneda ni XP.
static func failure_reward(index: int, points: int) -> int:
	if mode != Mode.STORY or mission_completed(index):
		return 0
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	if cfg.get_value("rewarded_failure", _reward_key(index), false):
		return 0
	return clampi(floori(points / 100.0), 0, FAILURE_MERITS_MAX)


static func claim_failure_reward(index: int, points: int) -> int:
	var reward: int = failure_reward(index, points)
	if reward <= 0:
		return 0
	# Persistir la reclamación junto con el saldo: no se puede cobrar dos veces.
	var total: int = Ranks.merits()
	var before: int = Ranks.rank()
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	cfg.set_value("rewarded_failure", _reward_key(index), true)
	cfg.set_value("ranks", "merits", total + reward)
	if cfg.save(PROGRESS_PATH) != OK:
		return 0
	var after: int = Ranks.rank()
	if after > before:
		Ranks.pending = after
	return reward


static func missions() -> Array[Dictionary]:
	return Campaign.missions(faction, front_choice)


static func current_mission() -> Dictionary:
	var list: Array[Dictionary] = missions()
	return list[clampi(mission_index, 0, list.size() - 1)]


## Misión de pago desbloqueada una vez viendo un anuncio recompensado («frente/bando/posición»).
## Solo vive en memoria: dura hasta superar esa misión o cerrar el juego.
static var reward_unlock: String = ""


static func _reward_key(index: int) -> String:
	if _has_inserted_missions():
		if INSERTED_MISSIONS.has(index):
			return inserted_key(index, front_choice)
		index = _original_index(index)
	return "f%d_c%d_m%d" % [faction, front_choice, index]


## ¿La misión exige premium y aún no se tiene? (El anuncio recompensado la abre una vez.)
## SOLO PRUEBA: «boss_preview» lo pone únicamente el preset «Jefes prueba» de la rama
## feature/jefes-frentes; abre el parte del jefe de Normandía al arrancar, sin campaña
## ni premium. No debe llegar a main ni a producción así.
static func boss_preview_only() -> bool:
	return OS.has_feature("boss_preview")


static func test_missions_only() -> bool:
	return OS.has_feature("mission_preview") or boss_preview_only()


## Orden de presentación; los índices de Campaign.missions() no se renumeran.
static func story_order() -> Array[int]:
	var order: Array[int] = []
	for index in missions().size():
		order.append(index)
	if _has_early_fuga(faction, front_choice):
		order.remove_at(FUGA_LEGACY_INDEX)
		order.insert(FUGA_SLOT, FUGA_LEGACY_INDEX)
	return order


static func next_story_index() -> int:
	var order := story_order()
	var slot := order.find(mission_index)
	return order[slot + 1] if slot >= 0 and slot + 1 < order.size() else order.size()


static func mission_locked(index: int) -> bool:
	return not test_missions_only() and Premium.mission_locked(index) and reward_unlock != _reward_key(index)


static func grant_reward_unlock(index: int) -> void:
	reward_unlock = _reward_key(index)


static func clear_reward_unlock() -> void:
	reward_unlock = ""


static func _campaign_key() -> String:
	return "f%d_c%d" % [faction, front_choice]


## Número de misiones superadas en la campaña elegida.
static func completed_missions() -> int:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return campaign_completed_missions(cfg, faction, front_choice)


static func campaign_completed_missions(cfg: ConfigFile, for_faction: int, for_front: int) -> int:
	var total: int = cfg.get_value("campaign", "f%d_c%d" % [for_faction, for_front], 0)
	if _has_early_fuga(for_faction, for_front) and cfg.get_value("campaign", FUGA_EARLY_KEY, 0) == 1:
		# Una versión anterior podía haber contado Fuga al final. No contarla dos veces.
		if total - _inserted_wins(cfg, for_front) <= _original_index(FUGA_LEGACY_INDEX):
			total += 1
	return total


static func mark_mission_completed(index: int) -> int:
	Ranks.merits()  # (cuenta lo de antes, si aún no se había hecho, sin la misión de ahora)
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	var current: int = cfg.get_value("campaign", _campaign_key(), 0)
	if _mission_won(cfg, index):
		return 0
	if is_fuga(index):
		# Ganarla pronto no debe dar por superadas las misiones intermedias.
		cfg.set_value("campaign", FUGA_EARLY_KEY, 1)
		if cfg.save(PROGRESS_PATH) != OK:
			return 0
		Ranks.add(Ranks.MISSION)
		return Ranks.MISSION
	var total := maxi(current, index + 1)
	if _has_inserted_missions():
		if INSERTED_MISSIONS.has(index):
			cfg.set_value("campaign", inserted_key(index, front_choice), true)
			total = current + 1
		else:
			total = maxi(current, _original_index(index) + 1 + _inserted_wins(cfg, front_choice))
	cfg.set_value("campaign", _campaign_key(), total)
	cfg.save(PROGRESS_PATH)
	# Méritos solo la primera vez que se gana. El jefe de frente paga 300 y desbloquea su tanque.
	var earned := (total - current) * Ranks.MISSION
	var mission: Dictionary = missions()[index] if index >= 0 and index < missions().size() else {}
	if mission.get("type") == "front_boss":
		earned = Ranks.FRONT_BOSS
		grant_tank_unlock(str(mission.get("reward_tank", "")))
	Ranks.add(earned)
	return earned


static func best_wave() -> int:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return cfg.get_value("survival", "best_wave", 0)


static func record_wave(wave: int) -> void:
	Ranks.merits()
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	var best: int = cfg.get_value("survival", "best_wave", 0)
	if wave > best:
		cfg.set_value("survival", "best_wave", wave)
		cfg.save(PROGRESS_PATH)
		Ranks.add((wave - best) * Ranks.WAVE)


## Victoria en captura la bandera: méritos.
static func record_ctf_win() -> void:
	Ranks.add(Ranks.CTF_WIN)


## ¿Ha elegido ya idioma en la pantalla de bienvenida? Quien ya jugaba antes de que existiera
## (se le ofreció el tutorial) también cuenta: no se le vuelve a preguntar.
static func language_chosen() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return cfg.get_value("intro", "language_chosen", false) or cfg.get_value("tutorial", "offered", false)


static func mark_language_chosen() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	cfg.set_value("intro", "language_chosen", true)
	cfg.save(PROGRESS_PATH)


## Tutorial: si ya se ofreció al abrir el juego y si se ha completado alguna vez.
static func tutorial_offered() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return cfg.get_value("tutorial", "offered", false)


static func tutorial_completed() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return cfg.get_value("tutorial", "completed", false)


static func mark_tutorial(key: String) -> void:
	Ranks.merits()
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	if cfg.get_value("tutorial", key, false):
		return
	cfg.set_value("tutorial", key, true)
	cfg.save(PROGRESS_PATH)
	if key == "completed":
		Ranks.add(Ranks.TUTORIAL)
		CloudSave.queue_save()
