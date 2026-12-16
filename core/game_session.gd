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
static func mission_completed(index: int) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	return _mission_won(cfg, index)


static func _has_convoy() -> bool:
	return faction == Fronts.Faction.ALLIES and front_choice == Fronts.Id.NORMANDY


## El contador antiguo incluye solo la campaña original. Desde la inserción,
## el total incluye también la escolta si el jugador ya la ha ganado.
static func _mission_won(cfg: ConfigFile, index: int) -> bool:
	var total := int(cfg.get_value("campaign", _campaign_key(), 0))
	if not _has_convoy() or index == 0:
		return index < total
	var escorted := bool(cfg.get_value("campaign", "normandy_convoy", false))
	if index == 1:
		return escorted
	return index - 1 < total - int(escorted)


static func mission_available(index: int) -> bool:
	return index == 0 or mission_completed(index - 1) or mission_completed(index)


## Repetir una misión con otro tanque: solo las ya superadas y solo con premium.
static func can_choose_tank(index: int) -> bool:
	return mode == Mode.STORY and mission_completed(index) and Premium.is_premium()


## Tanque con el que se juega la partida en curso: el de serie, salvo que se repita una misión
## superada con otro de los del bando en ese frente.
static func player_tank_id(for_front: int = -1) -> String:
	if for_front < 0:
		for_front = front
	var standard: String = Fronts.PLAYER_TANK[for_front][faction]
	if has_tank_trial(mission_index) and _trial_tank in Fronts.ROSTERS[for_front][faction]:
		return _trial_tank
	if tank_choice == "" or not can_choose_tank(mission_index):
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
	if _has_convoy():
		if index == 1:
			return "normandy_convoy"
		if index > 1:
			index -= 1
	return "f%d_c%d_m%d" % [faction, front_choice, index]


## ¿La misión exige premium y aún no se tiene? (El anuncio recompensado la abre una vez.)
static func mission_locked(index: int) -> bool:
	return Premium.mission_locked(index) and reward_unlock != _reward_key(index)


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
	return cfg.get_value("campaign", _campaign_key(), 0)


static func mark_mission_completed(index: int) -> int:
	Ranks.merits()  # (cuenta lo de antes, si aún no se había hecho, sin la misión de ahora)
	var cfg := ConfigFile.new()
	cfg.load(PROGRESS_PATH)
	var current: int = cfg.get_value("campaign", _campaign_key(), 0)
	if _mission_won(cfg, index):
		return 0
	var total := maxi(current, index + 1)
	if _has_convoy():
		if index == 1:
			cfg.set_value("campaign", "normandy_convoy", true)
			total = current + 1
		elif index > 1:
			total = maxi(current, index + int(cfg.get_value("campaign", "normandy_convoy", false)))
	cfg.set_value("campaign", _campaign_key(), total)
	cfg.save(PROGRESS_PATH)
	# Méritos solo la primera vez que se gana.
	var earned := (total - current) * Ranks.MISSION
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
