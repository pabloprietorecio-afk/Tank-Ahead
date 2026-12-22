class_name ServiceRecord
extends RefCounted

# Stable medal IDs are family * 5 + tier (zero based).
const KEYS = ["missions", "wave", "games", "wins", "flags", "streak", "ctf", "weeks"]
const TARGETS = [[1,8,16,32,48],[3,5,10,20,30],[1,10,50,100,500],[1,10,50,100,500],
	[1,5,10,25,50],[2,3,5,7,10],[1,5,10,25,50],[1,2,4,8,12]]
const TITLES = ["CAMPAÑA","SUPERVIVENCIA","VETERANO","VICTORIAS","BANDERAS","INVICTO","VICTORIAS CTF","SEMANAS"]
const RESCUE_MEDAL := 40
## Condecoraciones especiales de frente (una por frente, gane el bando que gane).
const FRONT_MEDALS: Array[int] = [41, 42, 43]
const FRONT_MEDAL_TITLES: Array[String] = ["CONDECORACIÓN DE NORMANDÍA", "CONDECORACIÓN DEL DESIERTO", "CONDECORACIÓN DE KURSK"]
const TOTAL_MEDALS: int = 44
static var challenge := 0
static var awards: Array[int] = []

# Play Games resets its weekly public leaderboard on Sunday at 07:00 UTC.
const PERIOD := 604800
const OFFSET := 320400

static func week_at(timestamp: int) -> int:
	return floori(float(timestamp + OFFSET) / PERIOD)

static func seconds_left(timestamp: int) -> int:
	return PERIOD - posmod(timestamp + OFFSET, PERIOD)

static func week() -> int:
	return week_at(int(Time.get_unix_time_from_system()))

static func begin_challenge() -> void:
	challenge = week()
	GameSession.mode = GameSession.Mode.SURVIVAL
	GameSession.front_choice = challenge % 3
	GameSession.faction = challenge % 2
	GameSession.tank_choice = ""
	GameSession.clear_reward_unlock()

static func data() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(GameSession.PROGRESS_PATH)
	var d: Dictionary = cfg.get_value("service", "stats", {})
	d.missions = Ranks.missions_won()
	d.wave = GameSession.best_wave()
	var bosses: Array = []
	for front in 3:
		bosses.append(GameSession.front_completed(front, cfg))
	d.front_bosses = bosses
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
	if d.get("rescue",0) > 0:
		result.append(RESCUE_MEDAL)
	var bosses: Array = d.get("front_bosses", [])
	for front in mini(3, bosses.size()):
		if bosses[front]:
			result.append(FRONT_MEDALS[front])
	return result

static func title(id: int) -> String:
	if id == RESCUE_MEDAL:
		return Loc.t("MEDALLA DE SALVAMENTO")
	if id in FRONT_MEDALS:
		return Loc.t(FRONT_MEDAL_TITLES[FRONT_MEDALS.find(id)])
	var family := floori(id / 5.0)
	return Loc.t(TITLES[family]) + "  " + ["I","II","III","IV","V"][id % 5]

static func record(mode: int, win: bool, flags: int, seconds: int, tank: String, score: int, prior: Array[int], rescued := 0) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GameSession.PROGRESS_PATH) not in [OK, ERR_FILE_NOT_FOUND]:
		return
	var before := Ranks.rank()
	var d := data()
	if win and rescued == 5:
		d.rescue = 1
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
	if challenge == week() and mode == GameSession.Mode.SURVIVAL and score > 0:
		if challenge > d.get("week", 0):
			d.weeks += 1
			d.week = challenge
			d.best = 0
			d.ranked_best = 0
		if d.week == challenge:
			d.best = maxi(d.best, score)
			if PlayLink.competing:
				d.ranked_best = maxi(d.get("ranked_best",0), score)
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
	CloudSave.queue_save()
	if PlayLink.competing and PlayLink.available():
		PlayLink.publish(Engine.get_singleton("TankGames"), challenge == week())


## Color de pasador de cada medalla (las de frente, uno propio por frente).
static func ribbon_of(id: int) -> int:
	if id in FRONT_MEDALS:
		return 9 + FRONT_MEDALS.find(id)
	return floori(id / 5.0)
