class_name BattleMap
extends Control
## Mapa grande del campo de batalla, con el norte arriba: el mapa táctico (TacticalMap) con una
## cuadrícula de 50 m, las marcas de misión, los aliados, los enemigos que alcanza el radar y el
## tanque propio (la flecha apunta hacia donde mira la torreta). Se abre tocando el radar, con el
## juego en pausa, y se cierra con cualquier toque.

const GRID_M: float = 50.0
const FIELD_COLOR := Color(0.25, 0.31, 0.19, 1.0)
const GRID_COLOR := Color(0.85, 0.95, 0.7, 0.12)

var player: Tank

var _map: Dictionary = {}
var _was_paused: bool = false
var _opened_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map = TacticalMap.of(get_tree())
	_was_paused = get_tree().paused
	get_tree().paused = true
	_opened_ms = Time.get_ticks_msec()
	queue_redraw()


## Recuadro del mapa en pantalla (cuadrado, centrado).
func _frame() -> Rect2:
	var side: float = minf(size.x, size.y) - 48.0
	return Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))


func _to_screen(point: Vector3) -> Vector2:
	var frame: Rect2 = _frame()
	var origin: Vector2 = _map.get("origin", Vector2(-220.0, -220.0))
	var span: float = _map.get("size", 440.0)
	return frame.position + (Vector2(point.x, point.z) - origin) / span * frame.size.x


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.72))
	if _map.is_empty():
		return
	var frame: Rect2 = _frame()
	draw_rect(frame, _map.get("field", FIELD_COLOR))
	draw_texture_rect(_map["texture"], frame, false)
	# Cuadrícula de 50 m, como en un mapa militar.
	var origin: Vector2 = _map["origin"]
	var span: float = _map["size"]
	var px_per_m: float = frame.size.x / span
	var first: float = ceilf(origin.x / GRID_M) * GRID_M
	var line_at: float = first
	while line_at < origin.x + span:
		var x: float = frame.position.x + (line_at - origin.x) * px_per_m
		draw_line(Vector2(x, frame.position.y), Vector2(x, frame.end.y), GRID_COLOR, 1.0)
		var y: float = frame.position.y + (line_at - origin.y) * px_per_m
		draw_line(Vector2(frame.position.x, y), Vector2(frame.end.x, y), GRID_COLOR, 1.0)
		line_at += GRID_M
	draw_rect(frame, Color(0.2, 1.0, 0.33, 0.7), false, 2.0)
	# Norte arriba.
	var font: Font = ThemeDB.fallback_font
	var north := Vector2(frame.end.x - 26.0, frame.position.y + 34.0)
	draw_colored_polygon(PackedVector2Array([north + Vector2(0.0, -22.0), north + Vector2(-8.0, -6.0), north + Vector2(8.0, -6.0)]), Color(0.95, 0.95, 0.9))
	draw_string(font, north + Vector2(-8.0, 16.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Color(0.95, 0.95, 0.9))
	var to_screen := Callable(self, "_to_screen")
	Radar.draw_marks(self, get_tree(), to_screen, px_per_m, Time.get_ticks_msec() / 1000.0)
	if player == null or player.is_destroyed:
		return
	Radar.draw_tanks(self, get_tree(), player, to_screen, true)
	# Alcance del radar y el tanque propio: flecha hacia donde mira la torreta.
	var at: Vector2 = _to_screen(player.global_position)
	draw_arc(at, Radar.RANGE * px_per_m, 0.0, TAU, 64, Color(0.2, 1.0, 0.33, 0.35), 1.5)
	var ahead: Vector2 = Vector2(0.0, -1.0).rotated(-player.turret_controller.world_yaw)
	var side := Vector2(-ahead.y, ahead.x)
	var tip: Vector2 = at + ahead * 14.0
	draw_colored_polygon(PackedVector2Array([tip, at - ahead * 8.0 + side * 8.0, at - ahead * 4.0, at - ahead * 8.0 - side * 8.0]), Color(0.2, 1.0, 0.33))
	draw_polyline(PackedVector2Array([tip, at - ahead * 8.0 + side * 8.0, at - ahead * 4.0, at - ahead * 8.0 - side * 8.0, tip]), Color(0.0, 0.0, 0.0, 0.8), 1.5)


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	# (Un respiro al abrir, para que el mismo toque que lo abre no lo cierre.)
	if pressed and Time.get_ticks_msec() - _opened_ms > 250:
		accept_event()
		close()


func close() -> void:
	get_tree().paused = _was_paused
	queue_free()
