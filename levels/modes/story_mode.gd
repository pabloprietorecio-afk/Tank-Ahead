class_name StoryMode
extends GameMode
## Modo historia: una misión de la campaña. Si destruyen al jugador, la misión fracasa.
## assault: destruir una fuerza enemiga · destroy: volar depósitos · sabotage: destruir un
## complejo (aeródromo, puerto, central, fábrica, cuartel general) · defend: resistir en la
## posición · boss: abatir al comandante · liberate: derribar las alambradas de un campo ·
## breakthrough: cruzar las líneas enemigas hasta la salida, en el extremo norte del mapa.
## front_boss: jefe que cierra el frente, atrincherado y con repliegue por fases.

const ZONE_RADIUS: float = 22.0
const TARGET_CENTER := Vector3(0.0, 0.0, -110.0)
const PENALTY_ARMOR: float = 10.0
const PENALTY_POINTS: int = 200

enum InfiltrationPhase { COLUMN, SEARCH, CONTACT, ESCAPE }
var _phase := InfiltrationPhase.COLUMN
var _column: Array[Tank] = []
var _suspicion := 0.0
const GENERAL_POST := Vector2(89, -12)
var _general: Node3D
var _general_hitbox: Hurtbox
var _right_guards: Array[Tank] = []
var _shot_pending := false
const RECON_SIGNS := ["27 BLANCO","CALAVERA BLANCA","Z ROJA"]
static var next_recon_sign := randi_range(0,2)
var recon_sign := 0
var route_plan: Dictionary = {}
const COLUMN_GAP := 15.0

signal objective_completed(goal: String)

signal gun_post_offered
enum EscortPost { SHERMAN, OFFER, GUN }
var escort_post := EscortPost.SHERMAN
var convoy: RailConvoy
var _raiders: Array[Tank] = []
var _escort_state := ""
const RAID_AT_Z := [105.0, 70.0, 30.0, -12.0, -52.0, -96.0, -136.0]
const RAID_SIZES := [2, 2, 3, 2, 3, 3, 4]

var mission: Dictionary
var kind: String
const DEPOTS := [Vector2(-140.0, -130.0), Vector2(0.0, -160.0), Vector2(140.0, -120.0), Vector2(-160.0, 20.0), Vector2(160.0, 40.0)]
var initial_targets := 0
var goals_ready := false
var remaining: int = 0
var time_left: float = 0.0
var alive: int = 0

var _to_spawn: int = 0
var _spawn_timer: float = 3.0
const BaseAlert := preload("res://levels/modes/base_alert.gd")
var base_alert: BaseAlert

const NightRoute := preload("res://levels/modes/night_route.gd")
var night: NightRoute
const RescueParty := preload("res://levels/modes/rescue_party.gd")
var rescue: RescueParty
const ReconTower := preload("res://levels/modes/recon_tower.gd")
var recon_tower: ReconTower
var recon_seconds := 90.0
var recon_marked := false
var _recon_exit := Vector3.ZERO
var _recon_guards: Array[Tank] = []
var _commander: Tank
## Jefe de frente: fase actual (0..2), si se está replegando y a dónde.
var _boss_phase: int = 0
var _boss_retreating: bool = false
var _boss_post := Vector2.ZERO
# 700 = 28 cañonazos del jugador de serie (25 de daño, Fronts.PLAYER_DAMAGE).
# Con 400 eran 16, y el misil (120) se comía el 30 % —casi una fase entera de 136—,
# así que entre el misil, unos pocos cañonazos y los 4 aliados caía enseguida
# (prueba de Pablo, 23/12/2026). Ahora el misil es el 17 % y media fase (233):
# hace daño sin resolverla de un golpe.
const BOSS_ARMOR: float = 700.0
const BOSS_DAMAGE: float = 18.0
const BOSS_RELOAD: float = 2.9
const BOSS_PHASE_AT: Array[float] = [0.66, 0.33]
const BOSS_POSTS: Array[Vector2] = [Vector2(0.0, -70.0), Vector2(-48.0, -115.0), Vector2(36.0, -155.0)]
var _objectives: Array[Destructible] = []
var _objective_names: Array[String] = []
var _depot_points: Array[Vector2] = []
var _reinforce_timer: float = 40.0
## Enemigos que esperan en posición (atrincherados o en apoyo) y siguen vivos.
var _waiting: int = 0
var _penalty_cooldown: float = 0.0
## Objetivos secundarios repartidos lejos del complejo principal (alargan la misión).
var _outposts: Array[Vector2] = []
## Misión de hundir barcos: la flotilla (en el orden en que zarpa), cuántos hay que hundir,
## cuántos se han hundido y cuáles han escapado.
var _fleet: Array[Ship] = []
var _ships_needed: int = 0
var _sunk: int = 0
var _escaped: Array[String] = []
var _next_ship: int = 0
var _sail_timer: float = SHIP_DELAY
const MAX_ALIVE: int = 6
## Asaltos: el enemigo llega en oleadas, cada una junta y por el mismo lado del mapa, en vez
## de gotear de uno en uno. Carros por oleada y máximo de enemigos vivos, por dificultad.
const WAVE_SIZE: Array[int] = [2, 3, 4, 4]
const WAVE_ALIVE: Array[int] = [4, 6, 7, 8]
## Segundos entre una oleada y la siguiente (si caben).
const WAVE_GAP: float = 10.0
## Separación entre los carros de una oleada al entrar (m).
const WAVE_SPACING: float = 13.0
## Aliados: dos más de los que marca cada misión, con algo más de blindaje que el modelo de
## serie (son los que aguantan a tu lado) y con refuerzos: por cada uno que cae entra otro por
## la retaguardia al cabo de un rato, hasta agotar la reserva (tantos como al empezar).
const EXTRA_ALLIES: int = 2
const ALLY_ARMOR: float = 1.4
const ALLY_REINFORCE_DELAY: float = 14.0
var allies_reserve: int = 0
## Ruptura: salida al norte y líneas de defensa que hay que cruzar por el camino.
## Barcos: segundos hasta que zarpa el primero, segundos entre uno y el siguiente y velocidad
## (m/s) según la dificultad.
const SHIP_DELAY: float = 50.0
const SHIP_GAP: float = 16.0
const SHIP_SPEED: Array[float] = [2.3, 2.7, 3.1, 3.5]
const EXIT_POINT := Vector3(0.0, 0.0, -165.0)
const EXIT_RADIUS: float = 14.0
const DEFENCE_LINES: Array[Vector2] = [Vector2(-55.0, 75.0), Vector2(60.0, 55.0), Vector2(0.0, -10.0), Vector2(-75.0, -70.0), Vector2(70.0, -85.0)]


func _init() -> void:
	super._init()
	mission = GameSession.current_mission()
	route_plan = GameSession.mission_plan()
	kind = mission["type"]


func forced_weather() -> int:
	if kind in ["night_route","base_alert"]:
		return Weather.Kind.FOG
	return Weather.Kind.CLEAR if kind in ["rescue", "recon"] else super.forced_weather()


func rescue_count() -> int:
	return rescue.aboard if is_instance_valid(rescue) else 0


func raids_active() -> bool:
	return kind not in ["rescue", "recon", "infiltration", "night_route", "base_alert"] or _phase == InfiltrationPhase.ESCAPE


## Los cazas ametrallan desde la tercera misión de cada campaña.
func strafes_active() -> bool:
	return kind not in ["rescue", "recon", "infiltration", "night_route", "base_alert"] and GameSession.mission_index >= 2


func backdrop() -> Dictionary:
	return mission


func map_layout() -> String:
	return mission.get("map", "")


func player_spawn() -> Transform3D:
	if kind == "base_alert":
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.2, -30))
	if kind == "rail_escort":
		var start := Vector3(0, 0.2, RailConvoy.START_Z + RailConvoy.PROTECTED_Z + 4.0)
		var focus := Vector3(RailConvoy.RAIL_X, start.y, RailConvoy.START_Z + RailConvoy.PROTECTED_Z - 10.0)
		return Transform3D(Basis.looking_at(focus - start), start)
	if kind == "defend":
		return Transform3D(Basis(), Vector3(0.0, 0.2, 8.0))
	if kind == "recon" and route_plan.has("flank"):
		return Transform3D(Basis(), Vector3(float(route_plan.flank) * 32.0, .2, 126.0))
	if mission.get("plan_map") == "desert" and route_plan.has("entry"):
		var west: bool = route_plan.entry == 0
		return Transform3D(Basis(Vector3.UP, .45 if west else 0.0), Vector3(-70.0 if west else 66.0, .2, 150.0))
	return Transform3D(Basis(), Vector3(0.0, 0.2, 150.0))


func reserved_zones() -> Array[Rect2]:
	var zones: Array[Rect2] = [Rect2(Vector2(-25.0, 125.0), Vector2(50.0, 50.0))]
	if mission.get("plan_map") == "desert":
		zones.append(Rect2(-92,128,44,44))
		zones.append(Rect2(44,128,44,44))
	match kind:
		"base_alert":
			zones.append(Rect2(-33, -50, 66, 160))
		"night_route":
			zones.append(Rect2(-60,45,115,44))
			zones.append(Rect2(28,-94,32,28))
			if front == Fronts.Id.NORMANDY:
				# Keep the patrol lanes clear of randomly placed buildings and hedges.
				zones.append(Rect2(27,43,51,33))
				zones.append(Rect2(7,-88,72,44))
		"rescue":
			zones.append(Rect2(-30,-113,60,57))
		"recon":
			zones.append(Rect2(-70, -30, 140, 171))
		"infiltration":
			zones.append(Rect2(-18, -184, 46, 364))
			zones.append(Rect2(18,-22,82,60))
		"rail_escort":
			zones.append(Rect2(-8, -185, 26, 370))
		"defend":
			zones.append(Rect2(Vector2(-ZONE_RADIUS - 8.0, -ZONE_RADIUS - 8.0), Vector2.ONE * (ZONE_RADIUS + 8.0) * 2.0))
		"destroy":
			_depot_points.assign(DEPOTS)
			for p in _depot_points:
				zones.append(Rect2(p - Vector2(15.0, 15.0), Vector2(30.0, 30.0)))
		"breakthrough":
			zones.append(Rect2(Vector2(EXIT_POINT.x, EXIT_POINT.z) - Vector2.ONE * (EXIT_RADIUS + 8.0), Vector2.ONE * (EXIT_RADIUS + 8.0) * 2.0))
		"sabotage", "liberate":
			zones.append(Rect2(Vector2(TARGET_CENTER.x, TARGET_CENTER.z) - Vector2(55.0, 50.0), Vector2(110.0, 100.0)))
			# Tres puestos secundarios en otras zonas del mapa.
			var candidates: Array[Vector2] = [Vector2(-150.0, -10.0), Vector2(150.0, 20.0), Vector2(-120.0, 90.0), Vector2(130.0, 100.0), Vector2(-160.0, -150.0), Vector2(160.0, -150.0)]
			candidates.shuffle()
			for i in 3:
				var p: Vector2 = candidates[i] + Vector2(randf_range(-15.0, 15.0), randf_range(-15.0, 15.0))
				_outposts.append(p)
				zones.append(Rect2(p - Vector2(14.0, 14.0), Vector2(28.0, 28.0)))
	return zones


func start(player_tank: Tank, world_root: Node3D) -> void:
	await super.start(player_tank, world_root)
	get_tree().call_group(&"voice", &"say", "mission_start", VoiceManager.Priority.HIGH)
	# Una misión marcada `"solo": true` se juega sin aliados ni refuerzos propios.
	var allies: int = 0 if mission.get("solo", false) else mission.get("allies", 0) + EXTRA_ALLIES
	var spawn: Vector3 = player_spawn().origin
	for i in allies:
		await Loading.breathe()
		# En abanico a los dos lados del jugador; cada pareja, un poco más atrás.
		var rank: int = i / 2 + 1
		var side: float = 1.0 if i % 2 == 0 else -1.0
		spawn_tank(_ally_stats(), PLAYER_TEAM, Vector2(spawn.x + side * rank * 9.0, spawn.z + 6.0 + (rank - 1) * 4.0))
	allies_reserve = allies
	match kind:
		"base_alert":
			base_alert.begin(self)
		"night_route":
			night = NightRoute.new()
			world.add_child(night)
			night.setup(self)
		"rescue":
			rescue = RescueParty.new()
			world.add_child(rescue)
			rescue.setup(self)
		"recon":
			recon_sign = clampi(int(route_plan.get("sign", next_recon_sign)), 0, RECON_SIGNS.size() - 1)
			if not route_plan.has("sign") or next_recon_sign == recon_sign:
				next_recon_sign = (recon_sign + randi_range(1,2)) % RECON_SIGNS.size()
			_start_observation()
			var flank: int = route_plan.get("flank", -1 if randf() < 0.5 else 1)
			_commander = spawn_tank(Fronts.tank("panzer4"), ENEMY_TEAM, Vector2(flank * 32 if route_plan.has("flank") else flank * 36 - 1, -12), flank * 1.15, true)
			_commander.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
			_recon_start = _commander.position
			_commander.health.invulnerable = true
			_commander.remove_from_group(&"tanks")
			for side: float in [-1,1]:
				var number := Sprite3D.new()
				number.texture = preload("res://assets/recon_signs.svg")
				number.region_enabled = true
				number.region_rect = Rect2(120 * recon_sign,0,120,88)
				number.pixel_size = .0064
				number.shaded = true
				# Follow the aft side panel of the Panzer IV turret screen.
				var stats := _commander.stats
				var dims := TankModel.TURRET_SIZE * stats.turret_proportions * stats.turret_scale * stats.body_scale * stats.model_unit_factor
				var panel := Vector2(-0.16 * dims.x * side, 0.43 * dims.z)
				number.rotation.y = side * PI / 2 + atan2(panel.x, panel.y)
				number.position = Vector3(side * 0.54 * dims.x, 0.03 * dims.y, 0.375 * dims.z) + number.basis.z * 0.035
				_commander.turret.add_child(number)
			_commander.refresh_highlight()
			for entry in [Vector2(-95,-46), Vector2(94,-35)]:
				var guard := _spawn_enemy(free_point_near(entry,0,12))
				guard.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
				_recon_guards.append(guard)
		"infiltration":
			_start_column()
		"rail_escort":
			convoy = RailConvoy.new()
			convoy.name = "RailConvoy"
			convoy.position = Vector3(RailConvoy.RAIL_X, 0, RailConvoy.START_Z)
			world.add_child(convoy)
			await _deploy_escort_raiders()
		"assault":
			_to_spawn = maxi(roundi(mission["count"] * 2 * GameSettings.total_factor()), 2)
			# Carros que esperan en posición (atrincherados o en apoyo) además de las oleadas.
			remaining = _to_spawn + await _dig_in(int(mission.get("dug_in", 0)), true) + await _dig_in(int(mission.get("overwatch", 0)), false)
		"destroy":
			for n in _depot_points.size():
				await Loading.breathe()
				var point: Vector2 = _depot_points[n]
				var depot := PropFactory.supply_depot()
				depot.remove_from_group(&"radar_marks")
				StructureFactory._objective(depot, Loc.t("DEPÓSITO %d") % (n + 1))
				depot.position = Vector3(point.x, 0.0, point.y)
				world.add_child(depot)
				_track(depot)
				await _guards(point, 2 if n < 3 else 1)
		"sabotage":
			for part in StructureFactory.build(mission["target"], world, TARGET_CENTER, 0.0):
				await Loading.breathe()
				_track(part)
			await _guards(Vector2(TARGET_CENTER.x, TARGET_CENTER.z), 6)
			await _build_outposts()
		"sink":
			await _moor_fleet()
			await _guards(Vector2(0.0, -110.0), 6, 15.0, 70.0)
		"liberate":
			for part in StructureFactory.camp(world, TARGET_CENTER, mission["count"]):
				await Loading.breathe()
				_track(part)
			# La guardia vigila desde fuera de las alambradas, no encerrada en el campo.
			await _guards(Vector2(TARGET_CENTER.x, TARGET_CENTER.z), 5, 52.0, 78.0)
			await _build_outposts()
		"defend":
			time_left = mission["time"]
			_build_zone()
		"breakthrough":
			_build_exit()
			for point in DEFENCE_LINES:
				await Loading.breathe()
				await _guards(point, 2)
			await _guards(Vector2(EXIT_POINT.x, EXIT_POINT.z), 2)
		"front_boss":
			_start_front_boss()
		"boss":
			var heaviest: TankStats = roster(ENEMY_TEAM)[0]
			for stats in roster(ENEMY_TEAM):
				await Loading.breathe()
				if stats.max_armor > heaviest.max_armor:
					heaviest = stats
			var boss_stats: TankStats = heaviest.duplicate()
			boss_stats.max_armor *= 1.5
			boss_stats.display_name = Loc.t("COMANDANTE (%s)") % heaviest.display_name
			boss_stats.score_value *= 3
			_commander = spawn_tank(boss_stats, ENEMY_TEAM, Vector2(randf_range(-60.0, 60.0), -150.0), 0.0)
			if mission.get("observation_post",false):
				_start_observation()
			_commander.is_objective = true
			_commander.refresh_highlight()
			_commander.add_to_group(&"radar_marks")
			_commander.set_meta("radar_color", Color(0.85, 0.3, 1.0))
			_commander.set_meta("radar_shape", "diamond")
			_to_spawn = maxi(roundi(mission["count"] * 2 * GameSettings.total_factor()), 1)
	remaining = _objectives.size() if not _objectives.is_empty() else remaining
	initial_targets = remaining
	goals_ready = true
	# El objetivo se anuncia con las cifras ya echadas (dependen de la dificultad).
	message.emit("%s — %s" % [Loc.t(mission["title"]), _objective_line()], true)


## Ficha del jefe de frente: blindaje y pegada fijos (~28 impactos del jugador), sea el
## vehículo que sea. La última fase recarga más rápido.
static func boss_stats_for(mission_data: Dictionary) -> TankStats:
	var stats: TankStats = Fronts.tank(str(mission_data.get("boss_tank", "tiger2"))).duplicate()
	stats.max_armor = BOSS_ARMOR
	stats.damage = BOSS_DAMAGE
	stats.reload_time = BOSS_RELOAD
	stats.display_name = Loc.t(str(mission_data.get("title", "EL REY DEL BOCAGE")))
	stats.score_value *= 5
	stats.attack_range = maxf(stats.attack_range, 105.0)
	stats.detect_range = maxf(stats.detect_range, 160.0)
	return stats


func _start_front_boss() -> void:
	_boss_phase = 0
	_boss_retreating = false
	_boss_post = free_point_near(BOSS_POSTS[0], 0.0, 14.0)
	_commander = spawn_tank(boss_stats_for(mission), ENEMY_TEAM, _boss_post, PI)
	alive += 1
	_commander.is_objective = true
	_commander.refresh_highlight()
	_commander.add_to_group(&"radar_marks")
	_commander.set_meta("radar_color", Color(0.95, 0.75, 0.2))
	_commander.set_meta("radar_shape", "diamond")
	_boss_hold()
	# Escolta ligera junto al primer portillo.
	for side: float in [-1.0, 1.0]:
		var guard := _spawn_enemy(free_point_near(_boss_post + Vector2(side * 26.0, 10.0), 0.0, 12.0))
		var brain: AIBrain = guard.get_node("AIBrain")
		brain.hunt = false
		brain.hold_position = true
		brain.objective = Vector3(_boss_post.x, 0.0, _boss_post.y)
		brain.objective_radius = 6.0
		guard.set_meta(&"waiting", true)
		_waiting += 1


func _boss_hold() -> void:
	var brain: AIBrain = _commander.get_node("AIBrain")
	brain.hunt = false
	brain.hold_position = true
	brain.objective = Vector3(_boss_post.x, 0.0, _boss_post.y)
	brain.objective_radius = 2.0


## Barra del jefe para el HUD: nombre, fracción de blindaje y fase (1..3).
func boss_bar() -> Dictionary:
	if kind != "front_boss" or not is_instance_valid(_commander):
		return {}
	return {"name": _commander.stats.display_name, "fraction": _commander.health.fraction(),
		"phase": _boss_phase + 1, "destroyed": _commander.is_destroyed}


func _tick_front_boss() -> void:
	if not is_instance_valid(_commander) or _commander.is_destroyed:
		return
	if _boss_retreating:
		var here := Vector2(_commander.global_position.x, _commander.global_position.z)
		if here.distance_to(_boss_post) <= 7.0:
			_boss_retreating = false
			_commander.stats.max_speed = 4.5
			_boss_hold()
			message.emit(Loc.t("¡%s SE HA REPLEGADO A LA SIGUIENTE LÍNEA!") % _commander.stats.display_name, true)
		return
	if _boss_phase < BOSS_PHASE_AT.size() and _commander.health.fraction() <= BOSS_PHASE_AT[_boss_phase]:
		_boss_phase += 1
		_boss_retreating = true
		_boss_post = free_point_near(BOSS_POSTS[_boss_phase], 0.0, 14.0)
		if _boss_phase == 2:
			_commander.stats.reload_time = BOSS_RELOAD * 0.75
		_commander.stats.max_speed = 9.0
		var brain: AIBrain = _commander.get_node("AIBrain")
		brain.hold_position = false
		brain.order(Vector3(_boss_post.x, 0.0, _boss_post.y), 2.0, true)
		_spawn_wave(3)
		if is_instance_valid(player) and not player.is_destroyed:
			player.health.heal(30.0)
		message.emit(Loc.t("¡%s SE REPLIEGA! REFUERZOS EN CAMINO · REPARACIÓN +30") % _commander.stats.display_name, true)


## Carros enemigos que no salen a buscar al jugador: esperan repartidos a lo ancho del campo,
## entre él y el norte, y disparan a lo que se les pone a tiro. Con `revetted` cada uno está
## metido en un pozo de tirador (taludes que le cubren el casco). Devuelve cuántos ha puesto.
func _dig_in(count: int, revetted: bool) -> int:
	if count <= 0:
		return 0
	var spawn: Vector3 = player_spawn().origin
	var heavies: Array[TankStats] = roster(ENEMY_TEAM).filter(func(s: TankStats) -> bool: return s.tier == 2)
	if heavies.is_empty():
		heavies = roster(ENEMY_TEAM)
	var soil: Color = Fronts.ground_colors(front)[2]
	for i in count:
		await Loading.breathe()
		var wanted := Vector2(lerpf(-115.0, 115.0, (i + 0.5) / count) + randf_range(-18.0, 18.0), randf_range(-80.0, 5.0) if revetted else randf_range(-120.0, -50.0))
		var point: Vector2 = wanted
		for attempt in 12:
			await Loading.breathe()
			point = free_point_near(wanted, 0.0, 22.0 + attempt * 3.0)
			if is_free_point.call(point) and fits(point, 9.0) and not _in_crops(point):
				break
		var yaw: float = yaw_towards(point, Vector2(spawn.x, spawn.z))
		alive += 1
		_waiting += 1
		# Quietos solo valen si alcanzan lejos: ven y tiran a más distancia que el modelo de serie.
		var stats: TankStats = (heavies.pick_random() as TankStats).duplicate()
		stats.attack_range = maxf(stats.attack_range, 105.0)
		stats.detect_range = maxf(stats.detect_range, 150.0)
		var tank: Tank = spawn_tank(stats, ENEMY_TEAM, point, yaw)
		tank.set_meta(&"waiting", true)
		var brain: AIBrain = tank.get_node("AIBrain")
		brain.hunt = false
		brain.hold_position = true
		brain.objective = Vector3(point.x, 0.0, point.y)
		brain.objective_radius = 2.0
		if revetted:
			# El pozo se pone después que el carro, que así no lo toma por un estorbo al aparecer.
			var pit: Node3D = PropFactory.revetment(soil)
			pit.position = Vector3(point.x, 0.0, point.y)
			pit.rotation.y = yaw
			world.add_child(pit)
	return count


## Puestos secundarios: antiaéreo, antena de radio y puesto de mando, cada uno con guardia.
## Los barcos de la misión, fondeados en la rada a distintas distancias de la orilla. Zarpan
## de uno en uno (primero el que está más cerca de la bocana) y, si nadie los hunde, ganan mar
## abierto por un lado del mapa.
func _moor_fleet() -> void:
	var count: int = int(mission["count"])
	_ships_needed = mini(int(mission.get("needed", count)), count)
	var transports: int = 0
	for i in count:
		await Loading.breathe()
		var gunboat: bool = i == count / 2
		var ship := Ship.make(Ship.Kind.GUNBOAT if gunboat else Ship.Kind.TRANSPORT)
		ship.speed = SHIP_SPEED[GameSettings.difficulty] * (1.15 if gunboat else 1.0)
		ship.target = player
		ship.hold_for_retry = true
		if not gunboat:
			transports += 1
		StructureFactory._objective(ship, Loc.t("CAÑONERA") if gunboat else Loc.t("TRANSPORTE %d") % transports)
		var along: float = 150.0 - i * (300.0 / maxf(count - 1, 1.0))
		var out: float = 44.0 + (i % 3) * 30.0
		var berth: Vector2 = Backdrop.sea_point(out, along)
		var mouth: Vector2 = Backdrop.sea_point(out, 310.0)
		ship.position = Vector3(berth.x, 0.4, berth.y)
		ship.face(mouth - berth)
		ship.course = PackedVector2Array([mouth, Backdrop.sea_point(out + 170.0, 480.0)])
		ship.berth_pose = ship.transform
		world.add_child(ship)
		_track(ship)
		ship.escaped.connect(_on_ship_escaped)
		_fleet.append(ship)


func _on_ship_escaped(ship: Ship) -> void:
	if is_over:
		return
	_escaped.append(ship.objective_name)
	message.emit(Loc.t("¡%s HA ESCAPADO!") % ship.objective_name, true)
	if _escaped.size() > _fleet.size() - _ships_needed:
		finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("%s — DEMASIADOS BARCOS HAN GANADO MAR ABIERTO") % Loc.t(mission["title"]))


func _build_outposts() -> void:
	var builders: Array = [[StructureFactory.flak_gun, Loc.t("ANTIAÉREO")], [StructureFactory.radio_mast, Loc.t("ANTENA")], [StructureFactory.command_tent, Loc.t("PUESTO AVANZADO")]]
	for i in _outposts.size():
		await Loading.breathe()
		var point: Vector2 = _outposts[i]
		var prop: Destructible = builders[i % builders.size()][0].call()
		prop.prize_points = 0
		StructureFactory._objective(prop, Loc.t("%s (SECUNDARIO)") % builders[i % builders.size()][1])
		prop.position = Vector3(point.x, 0.0, point.y)
		world.add_child(prop)
		_track(prop)
		await _guards(point, 2)


func _track(part: Destructible) -> void:
	_objectives.append(part)
	_objective_names.append(part.objective_name)
	part.destroyed.connect(_on_objective_destroyed)


func _guards(point: Vector2, count: int, min_radius: float = 15.0, max_radius: float = 45.0) -> void:
	for g in count:
		await Loading.breathe()
		var guard: Tank = _spawn_enemy(free_point_near(point, min_radius, max_radius))
		var brain: AIBrain = guard.get_node("AIBrain")
		brain.hunt = false
		brain.objective = Vector3(point.x, 0.0, point.y)
		brain.objective_radius = 30.0 if max_radius <= 45.0 else max_radius


func _objective_line() -> String:
	match kind:
		"base_alert":
			if base_alert == null or not base_alert.has_plans:
				return Loc.t("LOCALIZA LOS PLANOS")
			if base_alert.leaving_hangar:
				return Loc.t("SACA EL TANQUE DEL HANGAR")
			return Loc.t("ALCANZA EL HANGAR") if base_alert.on_foot else Loc.t("DESTRUYE %d BLINDADOS") % alive
		"night_route":
			return night.objective() if night != null else Loc.t("ILUMINA EL CARTEL DEL CRUCE")
		"rescue":
			return Loc.t("REGRESA AL PUESTO AZUL") if rescue != null and rescue.aboard >= 3 else Loc.t("DETENTE JUNTO A LA BENGALA ROJA")
		"recon":
			return Loc.t("DESTRUYE EL PANZER IV") if recon_marked else Loc.t("TORRETA · %s · 10× O MÁS" if route_plan.has("sign") else "TORRE · %s · 10× O MÁS") % Loc.t(RECON_SIGNS[recon_sign])
		"infiltration":
			return Loc.t(["MANTÉN TU PUESTO EN LA COLUMNA", "BUSCA AL GENERAL CON LOS PRISMÁTICOS, A LA DERECHA", "DISPARA AL GENERAL A PIE", "HUYE HACIA EL ROMBO AZUL DEL NORTE"][_phase])
		"rail_escort":
			return Loc.t("ACOMPAÑA AL TREN HASTA LA ESTACIÓN")
		"assault":
			return Loc.t("DESTRUYE %d BLINDADOS") % remaining
		"destroy":
			return Loc.t("DESTRUYE LOS DEPÓSITOS (ROMBOS EN EL RADAR)")
		"sabotage":
			return Loc.t("DESTRUYE EL %s (ROMBOS EN EL RADAR)") % Loc.t(StructureFactory.COMPLEX_NAMES[mission["target"]])
		"sink":
			return Loc.t("HUNDE %d DE LOS %d BARCOS ANTES DE QUE GANEN MAR ABIERTO (ROMBOS EN EL RADAR)") % [_ships_needed, _fleet.size()]
		"liberate":
			return Loc.t("DERRIBA LAS ALAMBRADAS. NO DISPARES A LOS BARRACONES")
		"defend":
			return Loc.t("RESISTE EN LA POSICIÓN %d s") % int(mission["time"])
		"breakthrough":
			return Loc.t("CRUZA LAS LÍNEAS ENEMIGAS HASTA LA SALIDA (ROMBO AZUL EN EL RADAR)")
		"front_boss":
			return Loc.t("DESTRUYE A %s (ROMBO DORADO EN EL RADAR)") % Loc.t(str(mission.get("title", "")))
		_:
			return Loc.t("DESTRUYE AL COMANDANTE (ROMBO VIOLETA EN EL RADAR)")


## Only milestones already visible in the world or on the radar may have bearings.
func goal_bearing(index: int) -> Vector2i:
	if index < 0 or not is_instance_valid(player):
		return Vector2i(-1,0)
	var observer: Node3D = player
	var destination := Vector3.INF
	match kind:
		"night_route":
			return night.bearing() if is_instance_valid(night) else Vector2i(-1,0)
		"rescue":
			if index == 0:
				destination = RescueParty.DOOR
			elif index == 2:
				destination = RescueParty.POST
		"base_alert":
			if index == 1 and is_instance_valid(base_alert) and base_alert.has_plans and base_alert.on_foot:
				observer = base_alert.eyes
				destination = base_alert.hangar_mark.global_position
		"breakthrough":
			destination = EXIT_POINT
		"infiltration":
			if _phase == InfiltrationPhase.ESCAPE:
				destination = EXIT_POINT
		"boss", "front_boss", "recon":
			if (kind in ["boss", "front_boss"] or recon_marked) and is_instance_valid(_commander) and not _commander.is_destroyed:
				destination = _commander.global_position
		"destroy", "liberate", "sabotage":
			if index < _objectives.size() and is_instance_valid(_objectives[index]) and _objectives[index].is_in_group(&"radar_marks"):
				destination = _objectives[index].global_position
	if not destination.is_finite():
		return Vector2i(-1,0)
	var offset := destination - observer.global_position
	offset.y = 0.0
	var local := observer.global_basis.inverse() * offset
	return Vector2i(posmod(roundi(atan2(local.x,-local.z) / (PI / 4.0)),8),roundi(offset.length()))



func status_text() -> String:
	match kind:
		"base_alert":
			return _objective_line()
		"night_route":
			var lights := Loc.t("FAROS ENCENDIDOS") if night == null or night.headlights else Loc.t("FAROS APAGADOS")
			return lights + " · %d/3 · " % (night.signs_read if night != null else 0) + _objective_line() + ("\n" + night.guidance() if night != null else "")
		"rescue":
			return Loc.t("TRIPULACIÓN A BORDO · %d/5") % (rescue.aboard if rescue != null else 0)
		"recon":
			return _objective_line()
		"infiltration":
			return _objective_line()
		"rail_escort":
			if not is_instance_valid(convoy) or not is_instance_valid(player):
				return Loc.t(mission["title"])
			var progress := Loc.t("TREN %d%%  ·  ESTACIÓN A %d m") % [ceili(convoy.integrity), ceili(convoy.position.z - RailConvoy.END_Z)]
			if escort_post == EscortPost.GUN:
				return progress
			return progress + "  ·  " + Loc.t("VAGÓN %d/300 m") % ceili(convoy.protected_offset(player.position).length())
		"assault":
			return Loc.t("%s   ENEMIGOS RESTANTES %d") % [Loc.t(mission["title"]), remaining]
		"destroy", "sabotage", "liberate":
			return Loc.t("%s   OBJETIVOS %d / %d") % [Loc.t(mission["title"]), _objectives.size() - remaining, _objectives.size()]
		"sink":
			return Loc.t("%s   BARCOS HUNDIDOS %d / %d") % [Loc.t(mission["title"]), _sunk, _ships_needed]
		"defend":
			return Loc.t("%s   RESISTE %d s") % [Loc.t(mission["title"]), ceili(time_left)]
		"breakthrough":
			return Loc.t("%s   SALIDA A %d m") % [Loc.t(mission["title"]), roundi(_exit_distance())]
		"front_boss":
			return Loc.t("%s   FASE %d/3   %d%%") % [Loc.t(mission["title"]), _boss_phase + 1, roundi(_commander.health.fraction() * 100.0) if is_instance_valid(_commander) else 0]
		_:
			return Loc.t("%s   COMANDANTE %d%%") % [Loc.t(mission["title"]), roundi(_commander.health.fraction() * 100.0) if is_instance_valid(_commander) else 0]


## Lista de objetivos para el HUD: ✔ cumplido, ▢ pendiente.
func objective_lines() -> Array[String]:
	var lines: Array[String] = []
	for i in _objectives.size():
		var done: bool = not is_instance_valid(_objectives[i]) or _objectives[i].is_destroyed
		lines.append("%s %s" % ["✘" if _escaped.has(_objective_names[i]) else ("✔" if done else "▢"), _objective_names[i]])
	if kind == "rescue":
		lines.append(_objective_line())
	if kind == "infiltration" and _phase == InfiltrationPhase.COLUMN:
		lines.append(_objective_line())
	if kind == "rail_escort":
		lines.append(Loc.t(_escort_state) if _escort_state != "" else _objective_line())
	if kind == "breakthrough":
		lines.append(Loc.t("%s ALCANZAR LA SALIDA (NORTE)") % ("✔" if is_over and _exit_distance() <= EXIT_RADIUS else "▢"))
	if kind == "boss":
		lines.append("%s %s" % ["▢" if is_instance_valid(_commander) and not _commander.is_destroyed else "✔", Loc.t("COMANDANTE")])
	if kind == "front_boss":
		lines.append("%s %s · %s %d/3" % ["▢" if is_instance_valid(_commander) and not _commander.is_destroyed else "✔", Loc.t(str(mission.get("title", ""))), Loc.t("FASE"), _boss_phase + 1])
	return lines


## Disparo contra zona protegida (barracones con prisioneros).
func penalize(_source: Node) -> void:
	if _penalty_cooldown > 0.0 or is_over:
		return
	_penalty_cooldown = 1.0
	player.health.apply_damage(PENALTY_ARMOR, null)
	score = maxi(score - PENALTY_POINTS, 0)
	message.emit(Loc.t("¡ALTO EL FUEGO! HAY PRISIONEROS EN LOS BARRACONES  −%d") % PENALTY_POINTS, true)
	get_tree().call_group(&"voice", &"say", "cease_fire", VoiceManager.Priority.CRITICAL)


func _process(delta: float) -> void:
	if is_over:
		if is_instance_valid(convoy):
			convoy.moving = false
		return
	if continuation_grace > 0.0:
		continuation_grace = maxf(0.0,continuation_grace-delta)
		if continuation_grace == 0.0 and not (base_alert and (base_alert.on_foot or base_alert.leaving_hangar)):
			player.health.invulnerable = false
	_penalty_cooldown = maxf(_penalty_cooldown - delta, 0.0)
	_spawn_timer -= delta
	if kind == "sink" and _next_ship < _fleet.size():
		_sail_timer -= delta
		if _sail_timer <= 0.0:
			_sail_timer = SHIP_GAP
			var ship: Ship = _fleet[_next_ship]
			if _next_ship == 0:
				message.emit(Loc.t("¡LOS BARCOS ZARPAN! HÚNDELOS ANTES DE QUE GANEN MAR ABIERTO"), true)
			_next_ship += 1
			if is_instance_valid(ship) and not ship.is_destroyed:
				ship.sailing = true
	match kind:
		"night_route":
			if is_instance_valid(night):
				night.tick(delta)
		"rescue":
			if is_instance_valid(rescue):
				rescue.tick(delta)
		"recon":
			if is_instance_valid(_commander) and not recon_marked:
				var before := recon_seconds
				recon_seconds = maxf(0, recon_seconds - delta)
				if before > 65 and recon_seconds <= 65:
					var hint := "PRUEBA EL PORTILLO IZQUIERDO" if _commander.position.x < 0 else "PRUEBA EL PORTILLO DERECHO"
					message.emit(Loc.t(hint), false)
				if recon_seconds == 0:
					finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("EL BLINDADO HA ESCAPADO SIN IDENTIFICAR"))
			elif recon_marked and is_instance_valid(_commander) and not _commander.is_destroyed:
				if _commander.position.distance_to(_recon_exit) < 8.0:
					finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("¡%s HA ESCAPADO!") % _commander.stats.display_name)
		"rail_escort":
			_tick_escort(delta)
		"infiltration":
			_tick_infiltration(delta)
		"front_boss":
			_tick_front_boss()
		"assault", "boss":
			var group: int = mini(_to_spawn, WAVE_SIZE[GameSettings.difficulty])
			if group > 0 and _spawn_timer <= 0.0 and _roaming() + group <= WAVE_ALIVE[GameSettings.difficulty]:
				_spawn_timer = WAVE_GAP
				_to_spawn -= group
				_spawn_wave(group)
		"destroy", "sabotage", "liberate", "sink":
			_reinforce_timer -= delta
			if _reinforce_timer <= 0.0 and alive < MAX_ALIVE + 2:
				_reinforce_timer = 25.0 / minf(GameSettings.total_factor(), 1.0)
				# Los refuerzos entran por los límites del mapa y van a por el jugador.
				get_tree().call_group(&"voice", &"say", "reinforcements", VoiceManager.Priority.NORMAL)
				for i in GameSettings.batch(2):
					_spawn_enemy(edge_point())
		"breakthrough":
			if _exit_distance() <= EXIT_RADIUS:
				_win(Loc.t("LÍNEAS ENEMIGAS ATRAVESADAS"))
				return
			_reinforce_timer -= delta
			if _reinforce_timer <= 0.0 and alive < MAX_ALIVE + 6:
				_reinforce_timer = 35.0 / minf(GameSettings.total_factor(), 1.0)
				# Perseguidores que entran por los límites del mapa.
				get_tree().call_group(&"voice", &"say", "reinforcements", VoiceManager.Priority.NORMAL)
				for i in GameSettings.batch(1):
					_spawn_enemy(edge_point())
		"defend":
			time_left -= delta
			if time_left <= 0.0:
				_win(Loc.t("POSICIÓN DEFENDIDA"))
				return
			var elapsed: float = mission["time"] - time_left
			if alive < 4 + GameSettings.batch_extra() + int(elapsed / 40.0) and _spawn_timer <= 0.0:
				_spawn_timer = 4.0
				var tank: Tank = _spawn_enemy(edge_point(110.0, true))
				var brain: AIBrain = tank.get_node("AIBrain")
				brain.hunt = false
				brain.objective = Vector3.ZERO
				brain.objective_radius = ZONE_RADIUS


func _start_observation() -> void:
	recon_tower = ReconTower.new()
	if kind == "recon" and route_plan.has("sign"):
		recon_tower.on_vehicle = true
		player.turret.add_child(recon_tower)
		recon_tower.optics.rotation.y = float(route_plan.flank) * .17
	else:
		recon_tower.position = Terrain.on_ground(Vector3(8,0,143))
		world.add_child(recon_tower)
	world.get_node("PlayerInputSource").observation_post = recon_tower
	player.weapon.authorized = false

func observing() -> bool:
	return is_instance_valid(recon_tower) and recon_tower.optics.current and not is_over

func leave_observation() -> void:
	world.get_node("PlayerInputSource").observation_post = null
	player.camera.make_current()
	player.weapon.authorized = true

func can_mark_recon() -> bool:
	if kind != "recon" or recon_marked or is_over or not is_instance_valid(_commander):
		return false
	if recon_tower == null or not recon_tower.optics.current or recon_tower.magnification < 10 or player.is_destroyed:
		return false
	var camera := recon_tower.optics
	var point := _commander.global_position + Vector3.UP * 1.6
	var origin := camera.global_position
	if (-camera.global_basis.z).angle_to(point - origin) > deg_to_rad(camera.fov * 0.18):
		return false
	var ray := PhysicsRayQueryParameters3D.create(origin, point, Tank.LAYER_WORLD | Terrain.LAYER)
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


var _tower_radar: Radar

func bind_ui(_hud: Hud, _touch: TouchControls, radar: Radar, _input: PlayerInputSource) -> void:
	if kind == "base_alert":
		base_alert = BaseAlert.new()
		add_child(base_alert)
		base_alert.bind(_hud, _touch, radar, _input)
	if kind == "recon":
		_tower_radar = radar
		radar.hide()


func mark_recon() -> void:
	if not can_mark_recon():
		return
	recon_marked = true
	leave_observation()
	if is_instance_valid(_tower_radar):
		_tower_radar.show()
	_commander.set_meta("radar_shape","diamond")
	_commander.set_meta("radar_color",Color("#ffb444"))
	for guard in _recon_guards:
		if is_instance_valid(guard) and not guard.is_destroyed:
			guard.get_node("AIBrain").process_mode = Node.PROCESS_MODE_INHERIT
	_commander.add_to_group(&"tanks")
	_commander.add_to_group(&"radar_marks")
	_commander.is_objective = true
	_commander.health.invulnerable = false
	_commander.refresh_highlight()
	var away := _commander.position - player.position
	var exit_point := free_point_near(Vector2(_commander.position.x + away.x, -formation_limit()), 0.0, 6.0)
	_recon_exit = Terrain.on_ground(Vector3(exit_point.x, 0, exit_point.y))
	var brain: AIBrain = _commander.get_node("AIBrain")
	brain.process_mode = Node.PROCESS_MODE_INHERIT
	brain.order(_recon_exit, 0.0, true)
	var report := Loc.t("TRIPULACIÓN · %s IDENTIFICADO") % _commander.stats.display_name
	message.emit(report, true)
	get_tree().call_group(&"voice", &"mission_line", "recon_identified", "locked")



func _start_column() -> void:
	for offset: float in [-COLUMN_GAP, COLUMN_GAP, -2 * COLUMN_GAP, -3 * COLUMN_GAP]:
		var guard := spawn_tank(Fronts.tank("panzer4"), ENEMY_TEAM, Vector2(0, player.position.z + offset))
		guard.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
		_column.append(guard)
		alive += 1
	_commander = spawn_tank(Fronts.tank("stug3"), ENEMY_TEAM, GENERAL_POST)
	_commander.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
	alive += 1
	var officer := preload("res://entities/rescue/crewman.gd").new()
	officer.officer_uniform = true
	world.add_child(officer)
	officer.position = Terrain.on_ground(_commander.position + Vector3(-2,0,6))
	officer.rotation.y = 1.94
	officer.pose(0.0)
	_general = officer
	_general_hitbox = Hurtbox.new()
	_general_hitbox.team = ENEMY_TEAM
	_general_hitbox.collision_layer = Tank.LAYER_HURTBOX
	_general_hitbox.collision_mask = 0
	officer.add_child(_general_hitbox)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .35
	capsule.height = 1.65
	shape.shape = capsule
	shape.position.y = .825
	_general_hitbox.add_child(shape)
	for post in [Vector2(70,-33),Vector2(107,16)]:
		var guard := spawn_tank(Fronts.tank("panzer4"), ENEMY_TEAM,post)
		guard.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
		_right_guards.append(guard)
		alive += 1
	player.weapon.shell_launched.connect(_on_column_shot)


func _on_column_shot(shell: Projectile) -> void:
	if is_over:
		return
	if _phase < InfiltrationPhase.CONTACT:
		finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("TE HAN DESCUBIERTO"))
	elif _phase == InfiltrationPhase.CONTACT and not _shot_pending:
		_shot_pending = true
		shell.resolved.connect(_resolve_general_shot,CONNECT_ONE_SHOT)

func _resolve_general_shot(collider: Object) -> void:
	if is_over:
		return
	_general.hide()
	_general_hitbox.set_deferred("collision_layer",0)
	if collider != _general_hitbox:
		finish(false,Loc.t("MISIÓN FRACASADA"),Loc.t("EL GENERAL HA ESCAPADO"))
		return
	_phase = InfiltrationPhase.ESCAPE
	player.remove_meta(&"manual_general_aim")
	for guard in _column + _right_guards:
		if is_instance_valid(guard) and not guard.is_destroyed:
			var brain := guard.get_node("AIBrain") as AIBrain
			brain.process_mode = Node.PROCESS_MODE_INHERIT
			brain.forced_target = player
	_build_exit()
	message.emit(_objective_line(),true)

func _tick_infiltration(delta: float) -> void:
	if _column.is_empty() or not is_instance_valid(player) or player.is_destroyed:
		return
	match _phase:
		InfiltrationPhase.COLUMN:
			var lead := _column[0]
			var tail := _column[1]
			if not is_instance_valid(lead) or lead.is_destroyed or not is_instance_valid(tail) or tail.is_destroyed:
				finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("TE HAN DESCUBIERTO"))
				return
			var slot := lead.position + Vector3.BACK * COLUMN_GAP
			var pace := 0.58 if lead.position.z > 77 or lead.position.z < 40 else 0.30
			lead.drive_input.y = pace if lead.position.z > 10 else 0.0
			for i in range(2,_column.size()):
				var forward_guard := _column[i]
				var spacing_error := forward_guard.position.z - (lead.position.z - COLUMN_GAP * (i-1))
				forward_guard.drive_input.y = clampf(lead.drive_input.y + spacing_error * 0.12,0,0.8)
			tail.drive_input.y = clampf((tail.position.z - slot.z - COLUMN_GAP) * 0.12 + pace, 0.0, 0.7)
			var error := Vector2(slot.x - player.position.x, slot.z - player.position.z).length()
			_suspicion = clampf(_suspicion + delta * (12.0 if error > 7.0 else -6.0), 0.0, 100.0)
			if _suspicion >= 100:
				finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("TE HAN DESCUBIERTO"))
			elif lead.position.z <= 10:
				lead.drive_input = Vector2.ZERO
				tail.drive_input = Vector2.ZERO
				# Espera al jugador si llega un poco rezagado.
				if error <= 8:
					for guard in _column:
						guard.drive_input = Vector2.ZERO
					_phase = InfiltrationPhase.SEARCH
					player.set_meta(&"manual_general_aim",true)
					message.emit(_objective_line(), true)
		InfiltrationPhase.SEARCH:
			if player.binoculars and player.camera != null:
				var target := _general.global_position + Vector3.UP
				var direction := player.camera.global_position.direction_to(target)
				var brain: AIBrain = _commander.get_node("AIBrain")
				if direction.dot(-player.camera.global_basis.z) > cos(deg_to_rad(5.0)) and player.global_position.distance_to(target) < 155 and brain.perception.line_of_sight(player):
					_phase = InfiltrationPhase.CONTACT
					message.emit(_objective_line(), true)
		InfiltrationPhase.ESCAPE:
			if _exit_distance() <= EXIT_RADIUS:
				_win(Loc.t("EVASIÓN COMPLETADA"))


func _deploy_escort_raiders() -> void:
	for wave in RAID_AT_Z.size():
		for i in GameSettings.batch(RAID_SIZES[wave]):
			var side := 1 if (wave + i) % 2 == 0 else -1
			var car := (wave + i * 2) % (RailConvoy.CAR_COUNT + 1)
			var offset := Vector3(side * 5, 0, car * RailConvoy.CAR_GAP)
			var entry := Vector2(RailConvoy.RAIL_X + side * (64 + i * 8), clampf(RAID_AT_Z[wave] + offset.z - 25, -175, 175))
			var raider := _spawn_enemy(free_point_near(entry, 0, 14))
			raider.set_meta("escort_offset", offset)
			raider.set_meta("attacks_train", i % 2 == 0)
			raider.set_meta("departure_z", RAID_AT_Z[wave])
			raider.get_node("AIBrain").process_mode = Node.PROCESS_MODE_DISABLED
			_raiders.append(raider)
			await Loading.breathe()


func _tick_escort(delta: float) -> void:
	if not is_instance_valid(convoy) or not is_instance_valid(player):
		return
	var offset_to_car := convoy.protected_offset(player.position)
	var distance := offset_to_car.length() if escort_post == EscortPost.SHERMAN else 0.0
	if _return_to_convoy and distance <= RailConvoy.ESCORT_LIMIT:
		_return_to_convoy = false
	if distance > RailConvoy.ESCORT_LIMIT and _return_to_convoy:
		convoy.moving = false
		return
	if distance > RailConvoy.ESCORT_LIMIT:
		convoy.moving = false
		finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("HAS SUPERADO LOS 300 m DEL VAGÓN"))
		return
	var z := convoy.position.z
	var threatened := false
	for i in range(_raiders.size() - 1, -1, -1):
		if not is_instance_valid(_raiders[i]) or _raiders[i].is_destroyed:
			_raiders.remove_at(i)
			continue
		var raider := _raiders[i]
		var brain: AIBrain = raider.get_node("AIBrain")
		if z > float(raider.get_meta("departure_z")):
			continue
		brain.process_mode = Node.PROCESS_MODE_INHERIT
		brain.hunt = false
		var offset: Vector3 = raider.get_meta("escort_offset")
		if raider.get_meta("attacks_train") or escort_post == EscortPost.GUN:
			brain.train_target = convoy
			brain.train_car_offset = offset.z
			var approach := convoy.position + Vector3(signf(offset.x) * 31, 0, offset.z)
			brain.order(approach, 4.0, true)
		else:
			brain.objective = convoy.position + offset
			brain.objective_radius = 4.0
		if convoy.escort_distance(raider.position) < 20.0:
			threatened = true
	convoy.moving = escort_post == EscortPost.GUN or not threatened
	var state := "Defiende el tren hasta la estación." if escort_post == EscortPost.GUN else "ACOMPAÑA AL TREN HASTA LA ESTACIÓN"
	if distance >= RailConvoy.ESCORT_LIMIT * 0.9:
		state = "ACÉRCATE AL VAGÓN · LÍMITE 300 m"
	elif threatened:
		state = "¡TREN BAJO ATAQUE!"
	if state != _escort_state:
		_escort_state = state
		message.emit(Loc.t(state), true)
	if convoy.integrity <= 0.0:
		convoy.moving = false
		finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("CONVOY PERDIDO"))
	elif z <= RailConvoy.END_Z and (escort_post == EscortPost.GUN or not threatened):
		convoy.moving = false
		_win(Loc.t("CONVOY A SALVO"))


## ¿Cae el punto en un trigal? (Un pozo de tirador en mitad del trigo no se vería.)
func _in_crops(point: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group(&"crop_fields"):
		var field := node as Node3D
		var size: Vector2 = field.get_meta(&"size", Vector2.ZERO)
		if Rect2(Vector2(field.global_position.x, field.global_position.z) - size * 0.5, size).grow(7.0).has_point(point):
			return true
	return false


## Enemigos vivos que andan sueltos (los que esperan en posición no cuentan para las oleadas).
func _roaming() -> int:
	return alive - _waiting


## Una oleada: `count` carros que entran juntos, en línea, por el mismo lado del mapa.
func _spawn_wave(count: int) -> void:
	var lead: Vector2 = edge_point()
	# La línea sigue el borde por el que entran.
	var along: Vector2 = Vector2(1.0, 0.0) if absf(lead.y) > absf(lead.x) else Vector2(0.0, 1.0)
	for i in count:
		var point: Vector2 = (lead + along * (i - (count - 1) * 0.5) * WAVE_SPACING).clampf(-EDGE, EDGE)
		if not is_free_point.call(point) or not fits(point):
			point = free_point_near(point, 0.0, 14.0)
		_spawn_enemy(point)


func _spawn_enemy(point: Vector2, assigned: TankStats = null) -> Tank:
	var pool: Array[TankStats] = roster(ENEMY_TEAM)
	var index: int = GameSession.mission_index
	# Cuanto más avanzada la misión, más pesados pueden salir.
	var max_tier: int = 2 if index < 2 else 3
	var options: Array[TankStats] = pool.filter(func(s: TankStats) -> bool: return s.tier <= max_tier)
	alive += 1
	var yaw: float = PI
	if is_instance_valid(player):
		yaw = yaw_towards(point, Vector2(player.global_position.x, player.global_position.z))
	return spawn_tank(assigned if assigned != null else options.pick_random(), ENEMY_TEAM, point, yaw)


## Distancia del jugador a la salida (misiones de ruptura).
func _exit_distance() -> float:
	if not is_instance_valid(player):
		return INF
	return Vector2(player.global_position.x - EXIT_POINT.x, player.global_position.z - EXIT_POINT.z).length()


## Salida de las misiones de ruptura: un círculo de postes azules y un rombo en el radar.
func _build_exit() -> void:
	var marker := ExitMarker.new()
	for i in 16:
		var angle: float = TAU * i / 16.0
		var post := VectorMaterials.make_box(Vector3(0.3, 2.2, 0.3), Color(0.3, 0.9, 1.0), 0, 1.0)
		post.position = Vector3(cos(angle) * EXIT_RADIUS, 1.1, sin(angle) * EXIT_RADIUS)
		marker.add_child(post)
	marker.add_to_group(&"objectives")
	marker.add_to_group(&"radar_marks")
	marker.set_meta("radar_color", Color(0.3, 0.9, 1.0))
	marker.set_meta("radar_shape", "diamond")
	world.add_child(marker)
	marker.position = EXIT_POINT
	marker.refresh_highlight()


## Salida de las misiones de ruptura: sus postes llevan el borde azul de los objetivos.
class ExitMarker extends Node3D:
	func refresh_highlight() -> void:
		VectorMaterials.set_outline(self, VectorMaterials.OBJECTIVE_OUTLINE if GameSettings.highlight_objectives else Color(0.0, 0.0, 0.0, 0.0), 0.06, 2.0)


func _build_zone() -> void:
	for i in 16:
		var angle: float = TAU * i / 16.0
		var post := VectorMaterials.make_box(Vector3(0.3, 1.5, 0.3), Color(0.9, 0.75, 0.2), 0, 1.0)
		post.position = Vector3(cos(angle) * ZONE_RADIUS, 0.75, sin(angle) * ZONE_RADIUS)
		world.add_child(post)
	var marker := Node3D.new()
	marker.add_to_group(&"radar_marks")
	marker.set_meta("radar_color", Color(0.3, 0.9, 1.0))
	marker.set_meta("radar_shape", "diamond")
	world.add_child(marker)
	for side in [-1.0, 1.0]:
		var bags := PropFactory.sandbags(10.0)
		bags.position = Vector3(side * 12.0, 0.0, -10.0)
		bags.rotation.y = side * 0.4
		world.add_child(bags)


func _on_objective_destroyed(prop: Destructible) -> void:
	if kind == "sink":
		_sunk += 1
		score += 400
		if is_over:
			if _sunk >= _ships_needed:
				_win(Loc.t("LOS BARCOS NO HAN GANADO MAR ABIERTO"))
			return
		message.emit(Loc.t("%s HUNDIDO — %d DE %d") % [prop.objective_name, _sunk, _ships_needed], true)
		if _sunk >= _ships_needed:
			_win(Loc.t("LOS BARCOS NO HAN GANADO MAR ABIERTO"))
		else:
			get_tree().call_group(&"voice", &"say", "objective", VoiceManager.Priority.HIGH)
		return
	remaining -= 1
	score += 300
	message.emit(Loc.t("%s DESTRUIDO — QUEDAN %d") % [prop.objective_name, remaining], true)
	if remaining > 0:
		get_tree().call_group(&"voice", &"say", "objective", VoiceManager.Priority.HIGH)
	if remaining <= 0:
		_win(Loc.t("LAS ALAMBRADAS HAN CAÍDO. LOS PRISIONEROS SON LIBRES") if kind == "liberate" else Loc.t("OBJETIVOS CUMPLIDOS"))


## Ficha de un aliado: un modelo ligero o medio del bando, con el blindaje reforzado.
func _ally_stats() -> TankStats:
	var stats: TankStats = (roster(PLAYER_TEAM).filter(func(s: TankStats) -> bool: return s.tier <= 2).pick_random() as TankStats).duplicate()
	stats.max_armor = roundf(stats.max_armor * ALLY_ARMOR)
	return stats


## Cae un aliado: si queda reserva, al rato entra otro por la retaguardia (el borde sur).
func _ally_lost() -> void:
	if is_over or allies_reserve <= 0:
		return
	allies_reserve -= 1
	get_tree().create_timer(ALLY_REINFORCE_DELAY, false).timeout.connect(_reinforce_ally)


func _reinforce_ally() -> void:
	if is_over or not is_inside_tree() or not is_instance_valid(player):
		return
	var stats: TankStats = _ally_stats()
	var point: Vector2 = edge_point(0.0, false, true)
	spawn_tank(stats, PLAYER_TEAM, point, yaw_towards(point, Vector2(player.global_position.x, player.global_position.z)))
	message.emit(Loc.t("REFUERZO ALIADO: LLEGA UN %s") % stats.display_name, false)


func _on_tank_destroyed(tank: Tank, killer: Node) -> void:
	super._on_tank_destroyed(tank, killer)
	if tank.team != ENEMY_TEAM:
		if tank != player:
			_ally_lost()
		return
	alive -= 1
	if kind == "base_alert" and not base_alert.on_foot and alive == 0:
		_win(Loc.t("PLANOS RECUPERADOS"))
		return
	if tank.has_meta(&"waiting"):
		_waiting -= 1
	if kind == "recon" and tank == _commander:
		if recon_marked:
			_commander.remove_from_group(&"radar_marks")
			_win(Loc.t("PANZER IV DESTRUIDO"))
		return
	if tank == _commander:
		if kind == "infiltration":
			return
		_commander.remove_from_group(&"radar_marks")
		get_tree().call_group(&"voice", &"say", "commander", VoiceManager.Priority.HIGH)
		_win(Loc.t("¡FRENTE COMPLETADO!") if kind == "front_boss" else Loc.t("COMANDANTE ABATIDO"))
	elif kind == "assault":
		remaining -= 1
		if remaining <= 0:
			_win(Loc.t("ZONA DESPEJADA"))


## Méritos ganados en esta misión, antes de ofrecer el doble.
var earned_merits: int = 0
var defeat_pose := Transform3D.IDENTITY
var continuation_grace := 0.0
var _return_to_convoy := false
var _recon_start := Vector3.ZERO
var rewarded_double_used: bool = false
var _deferred_victory: String = ""


func _win(detail: String) -> void:
	if is_over:
		if _pending_loss and is_instance_valid(player) and player.is_destroyed:
			_deferred_victory = detail
		return
	earned_merits = GameSession.mark_mission_completed(GameSession.mission_index)
	if kind == "liberate":
		get_tree().call_group(&"voice", &"say", "liberation", VoiceManager.Priority.CRITICAL)
	finish(true, Loc.t("¡MISIÓN CUMPLIDA!"), "%s — %s" % [Loc.t(mission["title"]), detail])


func occupy_train_gun() -> void:
	if is_over or escort_post != EscortPost.OFFER:
		return
	escort_post = EscortPost.GUN
	player.set_binoculars(false)
	var toward := convoy.position + Vector3(60,0,-15)
	var nearest := INF
	for raider in _raiders:
		if is_instance_valid(raider) and not raider.is_destroyed:
			var distance := convoy.battery.global_position.distance_squared_to(raider.position)
			if distance < nearest:
				nearest = distance
				toward = raider.position
	convoy.battery.man(player, player.camera, toward)
	_escort_state = "Defiende el tren hasta la estación."
	message.emit(Loc.t(_escort_state), true)
	get_tree().paused = false


func _on_player_destroyed(_tank: Tank, _killer: Node) -> void:
	if is_over:
		return
	if kind == "night_route" and night != null:
		if _killer is Tank and night.show_attacker(_killer):
			if night.defeat_detail.is_empty():
				night.defeat_detail = Loc.t("TE HAN ABATIDO")
			return
		if night.caught:
			finish(false,Loc.t("MISIÓN FRACASADA"),Loc.t("EL FARO ENEMIGO TE HA DESCUBIERTO"))
			return
	if kind == "rail_escort" and is_instance_valid(convoy) and convoy.integrity > 0 and escort_post == EscortPost.SHERMAN:
		escort_post = EscortPost.OFFER
		get_tree().paused = true
		get_tree().call_group(&"voice", &"mission_line", "train_gun", "")
		gun_post_offered.emit()
		return
	finish(false, Loc.t("MISIÓN FRACASADA"), Loc.t("%s — TU TANQUE HA SIDO DESTRUIDO") % Loc.t(mission["title"]))


func finish(victory: bool, title: String, detail: String) -> void:
	if not victory and not is_over:
		defeat_pose = player.global_transform
		if escort_post == EscortPost.GUN and is_instance_valid(convoy):
			# The gunner was on the wagon. Place the new hull beside it, off the rails.
			defeat_pose.origin = Terrain.on_ground(convoy.battery.global_position + Vector3(8,0,0))
	super.finish(victory,title,detail)


var _continue_used := false


func can_continue() -> bool:
	return is_over and _pending_loss and not _continue_used and is_instance_valid(player)


## Once per attempt, regardless of Premium or a rewarded advertisement.
func revive_after_reward() -> bool:
	if not can_continue():
		return false
	_continue_used = true
	_pending_loss = false
	is_over = false
	continuation_grace = 4.0
	player.health.invulnerable = true
	if base_alert and base_alert.resume_foot():
		return true
	player.revive(defeat_pose)
	player.drive_input = Vector2.ZERO
	player.trigger_held = false
	player.weapon.reset_reload()
	if is_instance_valid(AaBattery.active):
		AaBattery.active.leave()
	if kind == "rail_escort":
		escort_post = EscortPost.SHERMAN
		if convoy.integrity <= 0:
			convoy.integrity = 100
		_return_to_convoy = convoy.escort_distance(player.position) > RailConvoy.ESCORT_LIMIT
	elif kind == "night_route":
		night.caught = false
		night.defeat_detail = ""
		night.restore_player_camera()
	elif kind == "recon":
		if not recon_marked and recon_seconds <= 0.0:
			recon_seconds = 90.0
		elif recon_marked and is_instance_valid(_commander) and _commander.position.distance_to(_recon_exit) < 8.0:
			_commander.position = _recon_start
			_commander.velocity = Vector3.ZERO
	elif kind == "infiltration":
		_suspicion = 0
		if _phase == InfiltrationPhase.COLUMN:
			for guard in _column:
				if is_instance_valid(guard) and guard.is_destroyed:
					guard.revive(guard.global_transform)
		if _phase == InfiltrationPhase.CONTACT:
			_shot_pending = false
			_general.show()
			_general_hitbox.set_deferred("collision_layer",Tank.LAYER_HURTBOX)
	elif kind == "rescue":
		rescue.restore_required_crew()
	elif kind == "sink":
		for ship in _fleet:
			if is_instance_valid(ship) and ship.has_escaped:
				ship.return_to_berth()
				_escaped.erase(ship.objective_name)
	if not _deferred_victory.is_empty():
		_win.call_deferred(_deferred_victory)
		_deferred_victory = ""
	return true


func has_next_mission() -> bool:
	return GameSession.next_story_index() < GameSession.missions().size()
