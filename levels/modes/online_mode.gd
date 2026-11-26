class_name OnlineMode
extends GameMode
## Online (prueba): aliados contra alemanes en una sala por código, sin fin. Sirve para medir el retraso real
## y ver si se juega bien antes de construir el modo online de verdad.
##
## Cada móvil manda la posición de su tanque 15 veces por segundo y sus disparos (NetClient), y decide él si sus
## proyectiles dan: entonces avisa al otro con un impacto («i») y el otro se resta el blindaje. Los tanques de los
## demás («remotos») no tienen IA ni física propia: se pintan un poco en el pasado (INTERP_DELAY), interpolando
## entre los dos últimos estados recibidos, para que se muevan suaves aunque los mensajes lleguen a golpes.
## Sus disparos se ven (proyectil «fantasma»: rompe el decorado pero no daña tanques).
##
## Todos montan el mismo campo con la semilla de la sala; la huella del mapa (MAP_HASH) se compara para saber si
## de verdad ha salido igual. Sin aviación, premios ni bombardeos: solo tanques.

const SEND_RATE: float = 15.0
## Retraso con el que se pintan los remotos (ms): margen para que siempre haya dos estados entre los que
## interpolar aunque alguno llegue tarde.
const INTERP_DELAY: float = 120.0
## Como mucho, cuánto se adelanta un remoto si dejan de llegar estados (ms).
const MAX_EXTRAPOLATION: float = 250.0
const RESPAWN_TIME: float = 5.0
## Línea de salida de cada bando (m desde el centro): los aliados en el sur, los alemanes en el norte.
const SPAWN_LINE: float = 150.0
const SPAWN_GAP: float = 14.0
## Estados que se guardan por remoto.
const BUFFER_SIZE: int = 30

class Remote:
	var id: int = 0
	var side: int = 0
	var is_bot: bool = false
	var tank: Tank
	## Estados: [hora del que lo manda (ms), posición, giro del casco, giro de la torreta, alza, inclinación].
	var states: Array = []
	## Diferencia entre nuestro reloj y el suyo (ms): la menor vista, que es la del mensaje que menos tardó.
	var offset: float = INF
	var last_seq: int = 0
	var got: int = 0
	var lost: int = 0
	var dead: bool = false
	var seen: bool = false
	var map_hash: String = ""
	var name: String = ""
	var last_heard: int = 0

var client: NetClient
var kills: int = 0
var deaths: int = 0
var map_hash: String = ""
var remotes: Dictionary = {}

var _send_due: float = 0.0
var _seq: int = 0
var _seed: int = 0


func _init() -> void:
	super()
	client = NetClient.current
	_seed = GameSession.online_seed
	missiles = 0
	strikes = 0
	raid_interval = Vector2.ZERO
	# Sigue al día aunque se abra la pausa (los demás no se paran).
	process_mode = Node.PROCESS_MODE_ALWAYS


func wants_pickups() -> bool:
	return false


func wants_commands() -> bool:
	return false


func raids_active() -> bool:
	return false


## El trazado y el clima salen de la semilla de la sala: iguales en todos los móviles.
func map_layout() -> String:
	var names: Array = Layouts.OPEN.get(front, [""])
	return names[_seed % names.size()]


func forced_weather() -> int:
	var options: Array[int] = Fronts.weathers(front)
	return options[(_seed >> 3) % options.size()]


func my_id() -> int:
	return client.id if client != null else 1


func spawn_for(id: int, side: int) -> Transform3D:
	var north: bool = side == Fronts.Faction.AXIS
	var x: float = (float((id - 1) >> 1) - 1.5) * SPAWN_GAP + (SPAWN_GAP * 0.5 if id % 2 == 0 else 0.0)
	var z: float = -SPAWN_LINE if north else SPAWN_LINE
	return Transform3D(Basis(Vector3.UP, PI if north else 0.0), Vector3(x, 0.2 + Terrain.height(x, z), z))


func player_spawn() -> Transform3D:
	return spawn_for(my_id(), GameSession.faction)


## Las dos líneas de salida quedan libres de decorado.
func reserved_zones() -> Array[Rect2]:
	return [Rect2(-70.0, SPAWN_LINE - 22.0, 140.0, 44.0), Rect2(-70.0, -SPAWN_LINE - 22.0, 140.0, 44.0)]


func start(player_tank: Tank, world_root: Node3D) -> void:
	await super(player_tank, world_root)
	map_hash = compute_map_hash(world)
	player.weapon.fired.connect(_on_player_fired)
	if client == null:
		finish(false, Loc.t("SIN CONEXIÓN"), Loc.t("NO HAY SALA ONLINE"))
		return
	client.received.connect(_on_message)
	client.failed.connect(_on_failed)
	for other: Dictionary in client.hello.get("jugadores", []):
		_remote(int(other.get("id", 0)), int(other.get("bando", 0)), bool(other.get("bot", false)))
	# Lo que llegó mientras se montaba el campo (quién entró o salió, su presentación...).
	for msg in client.take_backlog():
		_on_message(msg)
	_say_hello(true)
	if not client.is_open:
		_on_failed(Loc.t("SE HA PERDIDO LA CONEXIÓN"))


func _say_hello(ask_back: bool) -> void:
	client.send({"t": "yo", "h": map_hash, "bando": GameSession.faction, "r": 1 if ask_back else 0})


## Huella del campo: dónde ha quedado todo lo que estorba al paso (edificios, muros, rocas, árboles...).
static func compute_map_hash(root: Node) -> String:
	var values := PackedInt32Array()
	_collect_hash(root, values)
	return "%d-%08x" % [values.size() >> 1, hash(values)]


static func _collect_hash(node: Node, values: PackedInt32Array) -> void:
	for child in node.get_children():
		if child is Tank:
			continue
		if child is StaticBody3D and (child as StaticBody3D).collision_layer & Tank.LAYER_WORLD != 0:
			var at: Vector3 = (child as StaticBody3D).global_position
			values.append(roundi(at.x * 10.0))
			values.append(roundi(at.z * 10.0))
		_collect_hash(child, values)


func _remote(id: int, side: int, is_bot: bool = false) -> Remote:
	if id <= 0 or id == my_id():
		return null
	if remotes.has(id):
		return remotes[id]
	var r := Remote.new()
	r.id = id
	r.side = side
	r.is_bot = is_bot
	r.name = Loc.t("BOT") if is_bot else Loc.t("JUGADOR %d") % id
	var stats: TankStats = Fronts.player_stats(front, side)
	var tank := Tank.new()
	tank.name = "Remote%d" % id
	tank.stats = stats
	tank.team = PLAYER_TEAM if side == GameSession.faction else ENEMY_TEAM
	tank.paint = Fronts.paint(front, side, stats.nation)
	tank.transform = spawn_for(id, side)
	world.add_child(tank)
	# Lo mueve la red: ni física, ni torreta con mando propio, ni blindaje que se reste aquí.
	(tank.get_node("TankMovement") as Node).set_physics_process(false)
	tank.turret_controller.set_process(false)
	tank.hurtbox.health = null
	tank.hurtbox.hit.connect(_on_remote_hit.bind(r))
	# Hasta su primer estado no se ve ni sale en el radar.
	tank.visible = false
	tank.remove_from_group(&"tanks")
	r.tank = tank
	remotes[id] = r
	if tank.team == ENEMY_TEAM:
		message.emit(Loc.t("%s HA ENTRADO EN LA PARTIDA") % r.name, false)
	return r


func _drop_remote(id: int) -> void:
	var r: Remote = remotes.get(id)
	if r == null:
		return
	remotes.erase(id)
	if is_instance_valid(r.tank):
		r.tank.queue_free()
	message.emit(Loc.t("%s HA SALIDO DE LA PARTIDA") % r.name, false)


func _on_message(msg: Dictionary) -> void:
	var kind: String = String(msg.get("t", ""))
	match kind:
		"entra":
			_remote(int(msg.get("id", 0)), int(msg.get("bando", 0)))
			return
		"sale":
			_drop_remote(int(msg.get("id", 0)))
			return
	var from: int = int(msg.get("de", 0))
	var r: Remote = remotes.get(from)
	if r == null:
		if kind == "yo":
			r = _remote(from, int(msg.get("bando", 0)), bool(msg.get("bot", false)))
		if r == null:
			return
	r.last_heard = client.now_ms()
	match kind:
		"yo":
			r.map_hash = String(msg.get("h", ""))
			if int(msg.get("r", 0)) == 1:
				_say_hello(false)
		"e":
			_on_state(r, msg)
		"f":
			_on_remote_fire(r, msg)
		"i":
			_on_impact(r, msg)
		"m":
			_on_remote_died(r, msg)
		"v":
			_on_remote_back(r)


func _on_state(r: Remote, msg: Dictionary) -> void:
	var seq: int = int(msg.get("s", 0))
	if seq <= r.last_seq:
		return
	if r.last_seq > 0 and seq > r.last_seq + 1:
		r.lost += seq - r.last_seq - 1
	r.got += 1
	r.last_seq = seq
	var sent: float = float(msg.get("k", 0))
	var local: float = float(client.now_ms())
	r.offset = minf(r.offset, local - sent)
	var p: Array = msg.get("p", [0.0, null, 0.0])
	if p.size() < 3:
		return
	var x: float = float(p[0])
	var z: float = float(p[2])
	# El bot no conoce el relieve: va sobre el terreno.
	var y: float = float(p[1]) if p[1] != null else 0.2 + Terrain.height(x, z)
	var chassis: Array = msg.get("ch", [0.0, 0.0])
	r.states.append([sent, Vector3(x, y, z), float(msg.get("r", 0.0)), float(msg.get("ty", 0.0)), float(msg.get("gp", 0.0)), Vector2(float(chassis[0]), float(chassis[1])) if chassis.size() >= 2 else Vector2.ZERO])
	if r.states.size() > BUFFER_SIZE:
		r.states.pop_front()
	if not r.seen and not r.dead:
		r.seen = true
		r.tank.visible = true
		r.tank.add_to_group(&"tanks")


func _process(_delta: float) -> void:
	if client == null:
		return
	var local: float = float(client.now_ms())
	for r: Remote in remotes.values():
		if r.dead or r.states.is_empty() or not is_instance_valid(r.tank):
			continue
		# La reloj del otro, sin nuestro desfase, un poco en el pasado.
		_place(r, local - r.offset - INTERP_DELAY)
		# La deriva entre relojes sube el desfase mínimo poco a poco: se le deja subir para no quedarse corto.
		r.offset += 0.002


func _place(r: Remote, at: float) -> void:
	var states: Array = r.states
	var a: Array = states[0]
	var b: Array = states[0]
	var t: float = 0.0
	if at <= float(states[0][0]):
		a = states[0]
		b = a
	elif at >= float(states[-1][0]):
		# Sin estado más nuevo: sigue un poco por donde iba.
		a = states[-2] if states.size() >= 2 else states[-1]
		b = states[-1]
		var span: float = float(b[0]) - float(a[0])
		var ahead: float = minf(at - float(b[0]), MAX_EXTRAPOLATION)
		t = 1.0 + ahead / span if span > 1.0 else 1.0
	else:
		for i in range(states.size() - 1, 0, -1):
			if float(states[i - 1][0]) <= at:
				a = states[i - 1]
				b = states[i]
				break
		var span: float = float(b[0]) - float(a[0])
		t = (at - float(a[0])) / span if span > 1.0 else 1.0
	var tank: Tank = r.tank
	var before: Vector3 = tank.global_position
	var pos: Vector3 = (a[1] as Vector3).lerp(b[1], t) if t <= 1.0 else (b[1] as Vector3) + ((b[1] as Vector3) - (a[1] as Vector3)) * (t - 1.0)
	tank.global_position = pos
	tank.global_rotation = Vector3(0.0, lerp_angle(float(a[2]), float(b[2]), minf(t, 1.0)), 0.0)
	var turret: float = lerp_angle(float(a[3]), float(b[3]), minf(t, 1.0))
	var pitch: float = lerpf(float(a[4]), float(b[4]), minf(t, 1.0))
	tank.turret_controller.local_yaw = turret
	tank.turret_controller.pitch = pitch
	tank.turret.rotation.y = turret
	tank.gun_pivot.rotation.x = pitch
	var tilt: Vector2 = (a[5] as Vector2).lerp(b[5], minf(t, 1.0))
	tank.chassis.rotation = Vector3(tilt.x, 0.0, tilt.y)
	# Velocidad aparente: mueve orugas y motor como si lo condujera alguien aquí.
	var delta: float = get_process_delta_time()
	if delta > 0.0:
		tank.velocity = (pos - before) / delta
		var forward: Vector3 = -tank.global_transform.basis.z
		tank.drive_input.y = clampf(tank.velocity.dot(forward) / maxf(tank.stats.max_speed, 0.1), -1.0, 1.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if client == null or not client.is_open or player == null:
		return
	_send_due -= delta
	if _send_due > 0.0:
		return
	_send_due = 1.0 / SEND_RATE
	_seq += 1
	var at: Vector3 = player.global_position
	var tilt: Vector3 = player.chassis.rotation
	client.send({
		"t": "e", "s": _seq, "k": client.now_ms(),
		"p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)],
		"r": snappedf(player.global_rotation.y, 0.001),
		"ty": snappedf(player.turret_controller.local_yaw, 0.001),
		"gp": snappedf(player.turret_controller.pitch, 0.001),
		"ch": [snappedf(tilt.x, 0.001), snappedf(tilt.z, 0.001)],
		"hp": roundi(player.health.current),
	})


func _on_player_fired() -> void:
	if client == null:
		return
	var from: Vector3 = player.muzzle.global_position
	var aim: Vector3 = -player.muzzle.global_transform.basis.z
	client.send({"t": "f", "o": [snappedf(from.x, 0.01), snappedf(from.y, 0.01), snappedf(from.z, 0.01)], "d": [snappedf(aim.x, 0.0001), snappedf(aim.y, 0.0001), snappedf(aim.z, 0.0001)]})


## Disparo de otro jugador: sale de su cañón tal como se le ve aquí, en la dirección en la que disparó.
func _on_remote_fire(r: Remote, msg: Dictionary) -> void:
	if r.dead or not is_instance_valid(r.tank):
		return
	var d: Array = msg.get("d", [])
	if d.size() < 3:
		return
	var aim := Vector3(float(d[0]), float(d[1]), float(d[2])).normalized()
	if aim == Vector3.ZERO:
		return
	var weapon: TankWeapon = r.tank.weapon
	var scene: Node = get_tree().current_scene
	var shell: Projectile = Projectile.acquire(weapon.projectile_scene, scene if scene != null else get_tree().root)
	shell.launch(r.tank.muzzle.global_position, aim * weapon.projectile_speed, weapon.damage, r.tank, weapon.ignore_rids, r.tank.team)
	shell.net_ghost = true
	weapon.fired.emit()


## Un proyectil nuestro ha dado a un remoto: se lo decimos a su móvil (el blindaje lo lleva él).
func _on_remote_hit(amount: float, source: Node, r: Remote) -> void:
	if source != player or r.dead:
		return
	client.send({"t": "i", "a": r.id, "d": snappedf(amount, 0.1)})


## Otro móvil dice que nos ha dado.
func _on_impact(r: Remote, msg: Dictionary) -> void:
	if int(msg.get("a", 0)) != my_id() or player.is_destroyed or is_over:
		return
	var amount: float = clampf(float(msg.get("d", 0.0)), 0.0, 200.0)
	player.hurtbox.take_hit(amount, r.tank if is_instance_valid(r.tank) else null, player.global_position)


func _on_remote_died(r: Remote, msg: Dictionary) -> void:
	if r.dead:
		return
	r.dead = true
	var by: int = int(msg.get("por", 0))
	var killer: Node = player if by == my_id() else null
	if is_instance_valid(r.tank) and not r.tank.is_destroyed:
		r.tank.health.apply_damage(r.tank.health.current + 1.0, killer)
	if by == my_id() and is_instance_valid(r.tank):
		kills += 1
		score += r.tank.stats.score_value
		get_tree().call_group(&"voice", &"say", "kill", VoiceManager.Priority.NORMAL)
		message.emit(Loc.t("%s DESTRUIDO  +%d") % [r.name, r.tank.stats.score_value], false)


func _on_remote_back(r: Remote) -> void:
	if not r.dead:
		return
	r.dead = false
	r.states.clear()
	r.last_seq = 0
	r.seen = false
	if is_instance_valid(r.tank):
		r.tank.revive(spawn_for(r.id, r.side))
		r.tank.visible = false
		r.tank.remove_from_group(&"tanks")


func _on_player_destroyed(_tank: Tank, killer: Node) -> void:
	deaths += 1
	var by: int = 0
	for r: Remote in remotes.values():
		if r.tank == killer:
			by = r.id
	client.send({"t": "m", "por": by})
	message.emit(Loc.t("TANQUE DESTRUIDO — REAPARECES EN %d s") % int(RESPAWN_TIME), true)
	get_tree().create_timer(RESPAWN_TIME).timeout.connect(func() -> void:
		if is_over or not is_instance_valid(player):
			return
		player.revive(player_spawn())
		client.send({"t": "v"})
		message.emit(Loc.t("DE VUELTA AL COMBATE"), false))


func _on_failed(reason: String) -> void:
	finish(false, Loc.t("CONEXIÓN PERDIDA"), reason)


func _exit_tree() -> void:
	# Al salir de la arena (al menú o a reiniciar) se deja la sala.
	NetClient.leave()


func status_text() -> String:
	return Loc.t("BAJAS %d · MUERTES %d") % [kills, deaths]


## Lo que se mide en esta prueba, en el recuadro de objetivos.
func objective_lines() -> Array[String]:
	var lines: Array[String] = []
	if client == null:
		return lines
	lines.append(Loc.t("SALA %s · %s") % [client.code, Loc.t(Fronts.FACTION_NAMES[GameSession.faction])])
	if client.rtt_avg >= 0.0:
		lines.append(Loc.t("PING %d ms (media %d · máx %d)") % [roundi(client.rtt_last), roundi(client.rtt_avg), roundi(client.rtt_max)])
	else:
		lines.append(Loc.t("PING: midiendo..."))
	var shown: int = 0
	for r: Remote in remotes.values():
		if shown >= 3:
			break
		shown += 1
		var total: int = r.got + r.lost
		var lost: float = 100.0 * r.lost / total if total > 0 else 0.0
		var silent: float = float(client.now_ms() - r.last_heard) / 1000.0
		var state: String
		if r.got == 0:
			state = Loc.t("sin noticias")
		elif silent > 2.0:
			state = Loc.t("callado %.0f s") % silent
		else:
			state = Loc.t("lo ves ~%d ms tarde · pérdidas %.0f%%") % [roundi(client.rtt_avg + INTERP_DELAY), lost]
		lines.append("%s: %s" % [r.name, state])
		if not r.is_bot and r.map_hash != "":
			lines.append(Loc.t("✔ MISMO MAPA") if r.map_hash == map_hash else Loc.t("MAPA DISTINTO (%s / %s)") % [map_hash, r.map_hash])
	if remotes.is_empty():
		lines.append(Loc.t("ESPERANDO RIVAL: comparte el código"))
	return lines
