class_name Ranks
extends RefCounted
## Graduación del jugador: se ganan méritos jugando y con ellos se asciende de recluta a mariscal.
##
## Méritos:
## - ganar una misión de la historia por primera vez: MISSION;
## - completar el tutorial (la primera vez): TUTORIAL;
## - supervivencia: WAVE por cada oleada que mejore el récord;
## - ganar una partida de captura la bandera: CTF_WIN.
## Coronel, además de sus méritos, pide todas las misiones de la historia ganadas.
##
## Se guarda en progress.cfg ([ranks] merits). A quien ya jugaba antes de que existiera se le
## cuentan, la primera vez, las misiones ganadas, el tutorial y su récord de supervivencia.

const MISSION: int = 100
const TUTORIAL: int = 50
const WAVE: int = 10
const CTF_WIN: int = 40
const FRONT_BOSS: int = 300

## Nombres (en español; se traducen con Loc) y méritos para alcanzar cada graduación.
const NAMES: Array[String] = [
	"RECLUTA", "SOLDADO", "CABO", "SARGENTO", "BRIGADA", "ALFÉREZ",
	"TENIENTE", "CAPITÁN", "COMANDANTE", "TENIENTE CORONEL", "CORONEL",
	"GENERAL DE BRIGADA", "GENERAL DE DIVISIÓN", "TENIENTE GENERAL", "GENERAL DE EJÉRCITO", "MARISCAL DE CAMPO",
]
const MERITS: Array[int] = [0, 50, 200, 450, 800, 1200, 1700, 2400, 3200, 4000, 4800, 6000, 8000, 11000, 15000, 20000]
const TOP: int = 15
const REQUIRED = [0, 10, 15, 20, 25, 30]
## Misiones de la historia: Normandía 15+9, África 13+8, Kursk 13+8 (con las especiales
## insertadas y el jefe final de Normandía en ambos bandos).
const ALL_MISSIONS: int = 66

## Graduación recién alcanzada que aún no se ha enseñado (-1 si no hay).
static var pending: int = -1


static func merits() -> int:
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	if not cfg.has_section_key("ranks", "merits"):
		var start: int = _earned_before(cfg)
		cfg.set_value("ranks", "merits", start)
		cfg.save(GameSession.PROGRESS_PATH)
		return start
	return cfg.get_value("ranks", "merits", 0)


## Suma méritos; si con ellos se asciende, queda en `pending` para enseñarlo.
static func add(amount: int) -> void:
	if amount <= 0:
		return
	var before: int = rank()
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	var total: int = merits() + amount
	cfg.load(GameSession.PROGRESS_PATH)
	cfg.set_value("ranks", "merits", total)
	cfg.save(GameSession.PROGRESS_PATH)
	var after: int = rank()
	if after > before:
		pending = after


## Graduación actual (índice en NAMES).
static func rank() -> int:
	return rank_for(merits(), missions_won(), ServiceRecord.medals(ServiceRecord.data()).size())


static func rank_for(points: int, won: int, medals: int = 0) -> int:
	var best: int = 0
	for i in MERITS.size():
		if points >= MERITS[i] and (i < 10 or (won >= ALL_MISSIONS and medals >= REQUIRED[i - 10])):
			best = i
	return best


static func name_of(index: int) -> String:
	return Loc.tc(NAMES[clampi(index, 0, TOP)], "rango")


## Méritos que faltan para la siguiente graduación (0 en la última).
static func next_threshold(index: int) -> int:
	return MERITS[index + 1] if index < TOP else MERITS[TOP]


## La graduación recién alcanzada (y la da por enseñada), o -1.
static func take_pending() -> int:
	var value: int = pending
	pending = -1
	return value


## Misiones de la historia ganadas en todas las campañas.
static func missions_won() -> int:
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	var total: int = 0
	for faction in 2:
		for front in 3:
			total += GameSession.campaign_completed_missions(cfg, faction, front)
	return total


static func _earned_before(cfg: ConfigFile) -> int:
	var total: int = 0
	for faction in 2:
		for front in 3:
			total += GameSession.campaign_completed_missions(cfg, faction, front) * MISSION
	if cfg.get_value("tutorial", "completed", false):
		total += TUTORIAL
	total += int(cfg.get_value("survival", "best_wave", 0)) * WAVE
	return total
