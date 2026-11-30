class_name Achievements
extends RefCounted
## Logros (versión de PC). Se guardan en user://achievements.cfg y, si el juego lleva la
## integración de Steam (el complemento GodotSteam, que da el objeto «Steam»), se envían también
## a Steam con el mismo identificador. Los identificadores (ACH_…) son los que hay que dar de alta
## en Steamworks → Logros, con el nombre y la descripción de LIST.
##
## Se comprueban todos juntos en check(), que se llama al ganar una misión, una oleada o una
## partida de captura la bandera, al acabar el tutorial y al derribar un avión: así también se
## conceden los que ya se habían ganado antes de existir (al primer check).

const PATH: String = "user://achievements.cfg"

## [identificador, nombre, descripción] (en español; Steam lleva sus propias traducciones).
const LIST: Array = [
	["ACH_TUTORIAL", "Instrucción completada", "Termina el tutorial."],
	["ACH_FIRST_MISSION", "Bautismo de fuego", "Gana tu primera misión de la historia."],
	["ACH_CAMPAIGN", "Frente asegurado", "Gana las ocho misiones de una campaña."],
	["ACH_ALL_MISSIONS", "Historia completa", "Gana las 48 misiones de la historia."],
	["ACH_WAVE_5", "Resistir", "Llega a la oleada 5 en supervivencia."],
	["ACH_WAVE_10", "Muro de acero", "Llega a la oleada 10 en supervivencia."],
	["ACH_CTF_WIN", "Bandera capturada", "Gana una partida de captura la bandera."],
	["ACH_PLANE", "Ojo de halcón", "Derriba un avión con la batería antiaérea."],
	["ACH_SERGEANT", "Sargento", "Asciende a sargento."],
	["ACH_CAPTAIN", "Capitán", "Asciende a capitán."],
	["ACH_COLONEL", "Coronel", "Asciende a coronel."],
]

static var _plane_down: bool = false


static func unlocked(id: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	return bool(cfg.get_value("done", id, false))


static func unlock(id: String) -> void:
	if unlocked(id):
		return
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("done", id, true)
	cfg.save(PATH)
	print("Logro: ", id)
	if Engine.has_singleton("Steam"):
		var steam: Object = Engine.get_singleton("Steam")
		steam.call("setAchievement", id)
		steam.call("storeStats")


## Un avión derribado con la batería antiaérea.
static func plane_downed() -> void:
	_plane_down = true
	check()


## Revisa el progreso guardado y concede lo que toque.
static func check() -> void:
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	if bool(cfg.get_value("tutorial", "completed", false)):
		unlock("ACH_TUTORIAL")
	var best_campaign: int = 0
	for faction in 2:
		for front in 3:
			best_campaign = maxi(best_campaign, int(cfg.get_value("campaign", "f%d_c%d" % [faction, front], 0)))
	if best_campaign >= 1:
		unlock("ACH_FIRST_MISSION")
	if best_campaign >= 8:
		unlock("ACH_CAMPAIGN")
	if Ranks.missions_won() >= Ranks.ALL_MISSIONS:
		unlock("ACH_ALL_MISSIONS")
	var wave: int = int(cfg.get_value("survival", "best_wave", 0))
	if wave >= 5:
		unlock("ACH_WAVE_5")
	if wave >= 10:
		unlock("ACH_WAVE_10")
	if int(cfg.get_value("ranks", "ctf_wins", 0)) > 0:
		unlock("ACH_CTF_WIN")
	if _plane_down:
		unlock("ACH_PLANE")
	var rank: int = Ranks.rank()
	if rank >= Ranks.NAMES.find("SARGENTO"):
		unlock("ACH_SERGEANT")
	if rank >= Ranks.NAMES.find("CAPITÁN"):
		unlock("ACH_CAPTAIN")
	if rank >= Ranks.NAMES.find("CORONEL"):
		unlock("ACH_COLONEL")
