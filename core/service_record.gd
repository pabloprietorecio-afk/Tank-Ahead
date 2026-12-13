class_name ServiceRecord
extends RefCounted

# Stable medal IDs are family * 5 + tier (zero based).
const KEYS = ["missions", "wave", "games", "wins", "flags", "streak", "ctf", "weeks"]
const TARGETS = [[1,8,16,32,48],[3,5,10,20,30],[1,10,50,100,500],[1,10,50,100,500],
	[1,5,10,25,50],[2,3,5,7,10],[1,5,10,25,50],[1,2,4,8,12]]
const TITLES = ["CAMPAÑA","SUPERVIVENCIA","VETERANO","VICTORIAS","BANDERAS","INVICTO","VICTORIAS CTF","SEMANAS"]
const EN = ["CAMPAIGN","SURVIVAL","VETERAN","VICTORIES","FLAGS","UNDEFEATED","CTF WINS","WEEKS"]
static var challenge := 0
static var awards: Array[int] = []

static func tr2(es: String, en: String) -> String:
	return es if Loc.language == "es" else en

static func week() -> int:
	# Monday 00:00 UTC
	return floori((Time.get_unix_time_from_system() + 259200) / 604800.0)

static func data() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	var d: Dictionary = cfg.get_value("service", "stats", {})
	d.missions = Ranks.missions_won()
	d.wave = GameSession.best_wave()
	for key in KEYS:
		if not d.has(key):
			d[key] = 0
	return d

static func medals(d: Dictionary) -> Array[int]:
	var result: Array[int] = []
	for i in KEYS.size():
		for j in 5:
			if d[KEYS[i]] >= TARGETS[i][j]:
				result.append(i * 5 + j)
	return result

static func title(id: int) -> String:
	var family := floori(id / 5.0)
	return tr2(TITLES[family], EN[family]) + "  " + ["I","II","III","IV","V"][id % 5]

static func record(mode: int, win: bool, flags: int, seconds: int, tank: String, score: int, prior: Array[int]) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GameSession.PROGRESS_PATH) not in [OK, ERR_FILE_NOT_FOUND]:
		return
	var before := Ranks.rank()
	var d := data()
	d.games += 1
	d.seconds = d.get("seconds", 0) + seconds
	var vehicles: Dictionary = d.get("vehicles", {})
	vehicles[tank] = vehicles.get(tank, 0) + 1
	d.vehicles = vehicles
	if mode != GameSession.Mode.SURVIVAL:
		d.matches = d.get("matches", 0) + 1
		d.run = d.get("run", 0) + 1 if win else 0
		d.streak = maxi(d.streak, d.run)
		d.wins += int(win)
	if mode == GameSession.Mode.CTF:
		d.flags += flags
		d.ctf += int(win)
	if challenge > 0 and mode == GameSession.Mode.SURVIVAL and score > 0:
		if challenge > d.get("week", 0):
			d.weeks += 1
			d.week = challenge
			d.best = 0
		if d.week == challenge:
			d.best = maxi(d.best, score)
	var history: Array = d.get("history", [])
	history.push_front([mode, win, score, tank])
	history.resize(mini(10, history.size()))
	d.history = history
	cfg.set_value("service", "stats", d)
	if cfg.save(GameSession.PROGRESS_PATH) != OK:
		return
	for id in medals(d):
		if not prior.has(id):
			awards.append(id)
	var after := Ranks.rank()
	if after > before:
		Ranks.pending = after
