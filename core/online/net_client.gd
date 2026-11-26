class_name NetClient
extends Node
## Conexión con el servidor de partidas online (prueba): una sala por código en un Durable Object de Cloudflare
## (servidor en el repositorio Chesssome-, carpeta tanques_online). Vive colgado de la raíz del árbol, así que
## sobrevive al cambio de escena del menú a la arena. Mensajes JSON por WebSocket; el servidor no simula nada:
## reenvía lo de cada jugador a los demás con su número en «de» y responde al ping.
##
## Del servidor: hola {id, bando, frente, semilla, bot, jugadores}, entra {id, bando}, sale {id}, pong {c}.
## Entre jugadores: yo (presentación), e (estado), f (disparo), i (impacto), m (muerto) y v (vuelve).

signal joined(hello: Dictionary)
signal received(msg: Dictionary)
signal failed(reason: String)

const SERVER: String = "wss://atankstory-online.pablo-prieto-recio.workers.dev"
## Para pruebas en local (wrangler dev): variable de entorno TANK_ONLINE_SERVER=ws://127.0.0.1:8787.
const ENV_SERVER: String = "TANK_ONLINE_SERVER"
const CONNECT_TIMEOUT: float = 10.0
const PING_EVERY: float = 1.0
## Pings que se recuerdan para la media y el peor caso.
const PING_WINDOW: int = 20

static var current: NetClient = null

var code: String = ""
var id: int = 0
var hello: Dictionary = {}
var is_open: bool = false
## Retraso de ida y vuelta al servidor (ms): el último, la media y el peor de los últimos PING_WINDOW.
var rtt_last: float = -1.0
var rtt_avg: float = -1.0
var rtt_max: float = -1.0
var sent_count: int = 0
var received_count: int = 0

const BACKLOG_MAX: int = 400

var _peer := WebSocketPeer.new()
var _backlog: Array[Dictionary] = []
var _connecting: float = 0.0
var _ping_due: float = 0.0
var _pings: Array[float] = []
var _closed_reported: bool = false
## Tiempo de juego en ms (monótono), para medir el ping sin depender del reloj del móvil.
var _clock_start: int = 0


## Crea (o reutiliza) la conexión y entra en la sala `room`. `front`, `side` y `bot` solo cuentan si la sala es
## nueva: si ya hay alguien, el servidor manda la que hay.
static func join(tree: SceneTree, room: String, front: int, side: int, bot: bool) -> NetClient:
	leave()
	var client := NetClient.new()
	client.name = "NetClient"
	client.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(client)
	current = client
	client._open(room, front, side, bot)
	return client


static func leave() -> void:
	if is_instance_valid(current):
		current.close()
		current.queue_free()
	current = null


static func server_url() -> String:
	var local: String = OS.get_environment(ENV_SERVER)
	return local if local != "" else SERVER


## Código de sala al azar: cuatro letras y cifras sin las que se confunden (0/O, 1/I).
static func random_code() -> String:
	var alphabet: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out: String = ""
	for i in 4:
		out += alphabet[randi() % alphabet.length()]
	return out


static func clean_code(text: String) -> String:
	var out: String = ""
	for c in text.strip_edges().to_upper():
		if (c >= "A" and c <= "Z") or (c >= "0" and c <= "9"):
			out += c
	return out


func _open(room: String, front: int, side: int, bot: bool) -> void:
	code = room
	_clock_start = Time.get_ticks_msec()
	_peer.inbound_buffer_size = 1 << 18
	_peer.outbound_buffer_size = 1 << 18
	var url: String = "%s/sala/%s?frente=%d&bando=%d&bot=%d" % [server_url(), room, front, side, 1 if bot else 0]
	var err: int = _peer.connect_to_url(url)
	if err != OK:
		_fail(Loc.t("NO SE PUDO CONECTAR CON EL SERVIDOR"))
		return
	_connecting = CONNECT_TIMEOUT


## Milisegundos desde que se abrió la conexión.
func now_ms() -> int:
	return Time.get_ticks_msec() - _clock_start


func send(msg: Dictionary) -> void:
	if not is_open:
		return
	if _peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_peer.send_text(JSON.stringify(msg))
	sent_count += 1


## Guarda un mensaje para cuando haya quien escuche. Del estado de cada jugador basta el último: así una carga
## lenta no llena la lista de estados viejos y no se pierde quién entra o sale.
func _keep(msg: Dictionary) -> void:
	if String(msg.get("t", "")) == "e":
		for i in _backlog.size():
			if String(_backlog[i].get("t", "")) == "e" and _backlog[i].get("de") == msg.get("de"):
				_backlog[i] = msg
				return
	if _backlog.size() < BACKLOG_MAX:
		_backlog.append(msg)


## Lo que llegó mientras nadie escuchaba (y lo olvida).
func take_backlog() -> Array[Dictionary]:
	var out: Array[Dictionary] = _backlog
	_backlog = []
	return out


func close() -> void:
	is_open = false
	_closed_reported = true
	if _peer.get_ready_state() == WebSocketPeer.STATE_OPEN or _peer.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		_peer.close(1000, "fin")


func _process(delta: float) -> void:
	_peer.poll()
	var state: int = _peer.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		_connecting -= delta
		if _connecting <= 0.0:
			_fail(Loc.t("EL SERVIDOR NO RESPONDE"))
		return
	if state == WebSocketPeer.STATE_CLOSED:
		if not _closed_reported:
			# Sin «hola» no se llegó a entrar (sala llena, código no válido, sin conexión...).
			_fail(Loc.t("SE HA PERDIDO LA CONEXIÓN") if not hello.is_empty() else Loc.t("NO SE PUDO ENTRAR EN LA SALA"))
		is_open = false
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	while _peer.get_available_packet_count() > 0:
		var text: String = _peer.get_packet().get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		_handle(parsed)
	if is_open:
		_ping_due -= delta
		if _ping_due <= 0.0:
			_ping_due = PING_EVERY
			_peer.send_text(JSON.stringify({"t": "ping", "c": now_ms()}))


func _handle(msg: Dictionary) -> void:
	received_count += 1
	match String(msg.get("t", "")):
		"hola":
			hello = msg
			id = int(msg.get("id", 0))
			is_open = true
			_ping_due = 0.0
			joined.emit(msg)
		"pong":
			var rtt: float = float(now_ms() - int(msg.get("c", 0)))
			if rtt >= 0.0 and rtt < 60000.0:
				rtt_last = rtt
				_pings.append(rtt)
				if _pings.size() > PING_WINDOW:
					_pings.pop_front()
				var total: float = 0.0
				rtt_max = 0.0
				for p in _pings:
					total += p
					rtt_max = maxf(rtt_max, p)
				rtt_avg = total / _pings.size()
		_:
			# Mientras se monta la arena nadie escucha todavía: se guarda para dárselo al modo online al empezar.
			if received.get_connections().is_empty():
				_keep(msg)
			else:
				received.emit(msg)


func _fail(reason: String) -> void:
	if _closed_reported:
		return
	_closed_reported = true
	is_open = false
	failed.emit(reason)
