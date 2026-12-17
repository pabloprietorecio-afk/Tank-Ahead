class_name Radar
extends Control
## Radar circular. Arriba = hacia donde mira la torreta (la vista del jugador).
## Dibuja tanques (enemigos por nivel de amenaza, aliados en azul) y marcas de misión sobre el
## mapa táctico del campo, en tenue (TacticalMap). Al tocarlo se abre en grande (RadarScope), sin
## parar la partida; otro toque lo cierra.

const RADIUS: float = 90.0
const RANGE: float = 200.0
const SWEEP_PERIOD: float = 2.5

@export var player: Tank
var observer: Node3D
var center_position: Vector3:
	get: return observer.global_position if is_instance_valid(observer) else player.global_position
var heading: float:
	get: return observer.global_rotation.y if is_instance_valid(observer) else player.turret_controller.world_yaw

var _time: float = 0.0
## Fondo con el mapa táctico (se monta en cuanto el campo está listo).
var _map_layer: ColorRect
var _map_material: ShaderMaterial
var _map_ready: bool = false
## Controles táctiles (el radar grande les quita sus toques) y el radar grande abierto.
var touch: TouchControls
var _scope: RadarScope


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * RADIUS * 2.0 + Vector2(8.0, 8.0)
	size = custom_minimum_size
	_map_material = ShaderMaterial.new()
	_map_material.shader = load("res://shaders/radar_map.gdshader")
	_map_material.set_shader_parameter("range", RANGE)
	_map_material.set_shader_parameter("radius_px", RADIUS)
	_map_material.set_shader_parameter("rect_size", custom_minimum_size)
	_map_layer = ColorRect.new()
	_map_layer.name = "Mapa"
	_map_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_layer.material = _map_material
	_map_layer.show_behind_parent = true
	_map_layer.visible = false
	_map_layer.size = custom_minimum_size
	add_child(_map_layer)


func _process(delta: float) -> void:
	_time += delta
	# El mapa se dibuja con el campo ya montado (al poco de empezar).
	if not _map_ready and _time > 0.4:
		_map_ready = true
		var map: Dictionary = TacticalMap.of(get_tree())
		if not map.is_empty():
			_map_material.set_shader_parameter("map_tex", map["texture"])
			_map_material.set_shader_parameter("origin", map["origin"])
			_map_material.set_shader_parameter("map_size", map["size"])
			_map_layer.visible = true
	if _map_layer.visible and player != null and not player.is_destroyed:
		_map_material.set_shader_parameter("player", Vector2(center_position.x, center_position.z))
		_map_material.set_shader_parameter("yaw", heading)
	queue_redraw()


## Un toque en el radar lo abre en grande o, si ya lo está, lo cierra.
func _input(event: InputEvent) -> void:
	var at := Vector2(-1.0, -1.0)
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		at = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		at = (event as InputEventMouseButton).position
	if at.x < 0.0 or get_tree().paused or not is_visible_in_tree() or not _map_layer.visible:
		return
	var c: Vector2 = get_global_rect().position + Vector2(RADIUS + 4.0, RADIUS + 4.0)
	if at.distance_to(c) > RADIUS:
		return
	get_viewport().set_input_as_handled()
	toggle_scope()


## Abre el radar en grande (o lo cierra si ya está abierto). Devuelve el abierto, o null.
## El radar en grande si está abierto (si no, null).
func scope() -> RadarScope:
	return _scope if is_instance_valid(_scope) else null


func toggle_scope() -> RadarScope:
	if is_instance_valid(_scope):
		_scope.close()
		_scope = null
		return null
	_scope = RadarScope.new()
	_scope.player = player
	_scope.radar = self
	_scope.touch = touch
	get_parent().add_child(_scope)
	return _scope


func _draw() -> void:
	var c := Vector2(RADIUS + 4.0, RADIUS + 4.0)
	var green: Color = VectorMaterials.GREEN
	# (Con el mapa táctico, el fondo oscuro lo pone su sombreador, debajo del mapa.)
	if not _map_layer.visible:
		draw_circle(c, RADIUS, Color(0.0, 0.12, 0.03, 0.55))
	draw_arc(c, RADIUS, 0.0, TAU, 48, Color(green, 0.7), 2.0)
	draw_arc(c, RADIUS * 0.5, 0.0, TAU, 32, Color(green, 0.25), 1.0)
	draw_line(c + Vector2(-RADIUS, 0.0), c + Vector2(RADIUS, 0.0), Color(green, 0.2), 1.0)
	draw_line(c + Vector2(0.0, -RADIUS), c + Vector2(0.0, RADIUS), Color(green, 0.2), 1.0)
	var sweep: float = fmod(_time / SWEEP_PERIOD, 1.0) * TAU
	draw_line(c, c + Vector2(sin(sweep), -cos(sweep)) * RADIUS, Color(green, 0.35), 2.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -9.0), c + Vector2(-6.0, 7.0), c + Vector2(6.0, 7.0)]), green)
	if player == null or player.is_destroyed:
		return
	var yaw: float = heading
	var origin := center_position
	# Ríos y arroyos: una línea azul (más gruesa la de los ríos, que no se vadean).
	# (Con el mapa táctico ya se ven en él.)
	for course in Water.courses():
		if course.kind == Water.Kind.WADI or _map_layer.visible:
			continue
		var river: bool = course.kind == Water.Kind.RIVER
		var last_ok: bool = false
		var last := Vector2.ZERO
		for point in course.points:
			var offset := Vector3(point.x - origin.x, 0.0, point.y - origin.z)
			var ok: bool = Vector2(offset.x, offset.z).length() < RANGE
			var at: Vector2 = _to_radar(c, offset, yaw)
			if ok and last_ok:
				draw_line(last, at, Color(0.3, 0.6, 1.0, 0.75 if river else 0.45), 4.0 if river else 2.0)
			last = at
			last_ok = ok
	var to_screen := func(point: Vector3) -> Vector2: return _to_radar(c, point - origin, yaw)
	Radar.draw_marks(self, get_tree(), to_screen, (RADIUS - 6.0) / RANGE, _time)
	Radar.draw_tanks(self, get_tree(), player, to_screen, false)


## Pasa un desplazamiento del mundo al radar ("arriba" = rumbo de la torreta).
func _to_radar(c: Vector2, offset: Vector3, yaw: float) -> Vector2:
	var local := Vector2(offset.x, offset.z).rotated(yaw)
	return c + local.limit_length(RANGE) / RANGE * (RADIUS - 6.0)


## Dibuja en `canvas` las marcas de misión (banderas, objetivos, pasos, zonas de bombardeo...).
## `to_screen` pasa un punto del mundo a la pantalla y `px_per_m` son píxeles por metro.
static func draw_marks(canvas: CanvasItem, tree: SceneTree, to_screen: Callable, px_per_m: float, time: float, keep: Callable = Callable()) -> void:
	# Marcas de misión (banderas, objetivos): cuadrados.
	for node in tree.get_nodes_in_group(&"radar_marks"):
		var mark := node as Node3D
		if mark == null or not mark.is_visible_in_tree():
			continue
		if keep.is_valid() and not keep.call(mark.global_position):
			continue
		var pos: Vector2 = to_screen.call(mark.global_position)
		var mark_color: Color = mark.get_meta("radar_color", Color.WHITE)
		if mark.get_meta("radar_blink", false) and fmod(time, 0.4) > 0.2:
			continue
		match mark.get_meta("radar_shape", "square"):
			"star":
				# Premio: cruz brillante.
				canvas.draw_line(pos + Vector2(-6.0, 0.0), pos + Vector2(6.0, 0.0), mark_color, 3.0)
				canvas.draw_line(pos + Vector2(0.0, -6.0), pos + Vector2(0.0, 6.0), mark_color, 3.0)
				canvas.draw_circle(pos, 2.5, Color.WHITE)
			"diamond":
				# Objetivo de misión: rombo.
				var d := PackedVector2Array([pos + Vector2(0.0, -8.0), pos + Vector2(8.0, 0.0), pos + Vector2(0.0, 8.0), pos + Vector2(-8.0, 0.0)])
				canvas.draw_colored_polygon(d, Color(mark_color, 0.85))
				d.append(d[0])
				canvas.draw_polyline(d, Color.WHITE, 1.5)
			"zone":
				# Zona de bombardeo: círculo a escala.
				var r: float = float(mark.get_meta("radar_radius", 10.0)) * px_per_m
				canvas.draw_circle(pos, r, Color(mark_color, 0.35))
				canvas.draw_arc(pos, r, 0.0, TAU, 24, mark_color, 2.0)
			"strip":
				# Pasillo de un ametrallamiento: una raya a escala con la punta hacia donde va el caza.
				var half: Vector3 = (mark.get_meta("radar_along", Vector3.FORWARD) as Vector3) * float(mark.get_meta("radar_length", 100.0)) * 0.5
				var tail: Vector2 = to_screen.call(mark.global_position - half)
				var tip: Vector2 = to_screen.call(mark.global_position + half)
				canvas.draw_line(tail, tip, Color(mark_color, 0.55), 4.0)
				var back: Vector2 = (tail - tip).normalized() * 7.0
				canvas.draw_colored_polygon(PackedVector2Array([tip, tip + back + back.orthogonal() * 0.7, tip + back - back.orthogonal() * 0.7]), mark_color)
			"crossing":
				# Puente o vado: dos rayas claras, por donde se cruza el río.
				for shift: float in [-3.0, 3.0]:
					canvas.draw_line(pos + Vector2(-6.0, shift), pos + Vector2(6.0, shift), mark_color, 2.0)
			"ring":
				# Edificio con premio: anillo.
				canvas.draw_arc(pos, 5.0, 0.0, TAU, 12, mark_color, 2.5)
			_:
				canvas.draw_rect(Rect2(pos - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), mark_color, true)
				canvas.draw_rect(Rect2(pos - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), Color(mark_color, 0.6), false, 1.5)


## Dibuja los demás tanques (enemigos por nivel de amenaza, aliados en azul). Con
## `hide_far_enemies` no salen los enemigos fuera del alcance del radar.
static func draw_tanks(canvas: CanvasItem, tree: SceneTree, player: Tank, to_screen: Callable, hide_far_enemies: bool, keep: Callable = Callable()) -> void:
	for node in tree.get_nodes_in_group(&"tanks"):
		var other := node as Tank
		if other == null or other == player or other.is_destroyed or other.concealed_from_instruments:
			continue
		var offset: Vector3 = other.global_position - player.global_position
		var out_of_range: bool = Vector2(offset.x, offset.z).length() > RANGE
		var hostile: bool = player.is_hostile_to(other)
		if hide_far_enemies and hostile and out_of_range:
			continue
		if keep.is_valid() and not keep.call(other.global_position):
			continue
		var pos: Vector2 = to_screen.call(other.global_position)
		var base: Color = other.stats.color if hostile else Color(0.35, 0.65, 1.0)
		var color: Color = Color(base, 0.45 if out_of_range else 1.0)
		var dot: float = (4.0 if out_of_range else 5.0) * other.stats.body_scale
		if hostile:
			canvas.draw_circle(pos, dot, color)
		else:
			canvas.draw_rect(Rect2(pos - Vector2(dot, dot) * 0.8, Vector2(dot, dot) * 1.6), color, false, 2.0)
		if other == player.aim_lock:
			canvas.draw_arc(pos, dot + 4.0, 0.0, TAU, 16, VectorMaterials.ORANGE, 2.0)
