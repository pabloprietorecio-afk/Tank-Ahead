class_name RadarScope
extends Control
## El radar en grande: se abre tocando el radar y la partida sigue. Muestra solo lo que alcanza el
## radar (el mapa táctico, las marcas de misión, aliados, enemigos y el tanque propio), como una
## mesa de radar redonda que se desvanece hacia el borde. Igual que el radar, arriba es hacia donde
## mira la torreta.
##
## Gestos dentro del disco: un dedo lo desplaza; dos dedos lo acercan o alejan (pellizco) y, si se
## mueven juntos arriba o abajo, lo inclinan; dos toques seguidos lo dejan como al abrirlo. Al
## abrirse la tripulación dice «informe radar». Se cierra con la cruz o tocando el radar pequeño.

## Alcance más corto al que se puede acercar (m).
const MIN_VIEW: float = 45.0
## Inclinación máxima de la mesa (radianes).
const MAX_TILT: float = 1.0
## Fuerza de la perspectiva al inclinar.
const DEPTH: float = 0.6

var player: Tank
var touch: TouchControls

## Lo que se ve: radio de la vista (m), desplazamiento respecto al tanque (m) e inclinación.
var view_range: float = Radar.RANGE
var pan: Vector2 = Vector2.ZERO
var tilt: float = 0.0

var _layer: ColorRect
var _material: ShaderMaterial
var _touches: Dictionary = {}
var _last_tap_ms: int = -1000
var _moved: bool = false
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()
	get_viewport().size_changed.connect(_fit)
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/radar_scope.gdshader")
	var map: Dictionary = TacticalMap.of(get_tree())
	if not map.is_empty():
		_material.set_shader_parameter("map_tex", map["texture"])
		_material.set_shader_parameter("origin", map["origin"])
		_material.set_shader_parameter("map_size", map["size"])
	_material.set_shader_parameter("radar_range", Radar.RANGE)
	_material.set_shader_parameter("depth", DEPTH)
	_layer = ColorRect.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.material = _material
	_layer.show_behind_parent = true
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layer)
	if touch != null:
		touch.exclusions.append(self)
	get_tree().call_group(&"voice", &"say", "radar_report", VoiceManager.Priority.HIGH)


## Cuadrado centrado en pantalla, del 84 % del alto.
func _fit() -> void:
	var screen: Vector2 = get_viewport_rect().size
	var side: float = screen.y * 0.84
	position = (screen - Vector2(side, side)) * 0.5
	size = Vector2(side, side)


func close() -> void:
	if touch != null:
		touch.exclusions.erase(self)
	queue_free()


func _process(delta: float) -> void:
	_time += delta
	if player == null or player.is_destroyed:
		close()
		return
	_material.set_shader_parameter("player", Vector2(player.global_position.x, player.global_position.z))
	_material.set_shader_parameter("pan", pan)
	_material.set_shader_parameter("yaw", player.turret_controller.world_yaw)
	_material.set_shader_parameter("view_range", view_range)
	_material.set_shader_parameter("tilt", tilt)
	queue_redraw()


## De un punto del mundo a la pantalla (local de este control). La inversa está en el sombreador.
func project(point: Vector3) -> Vector2:
	var radius: float = size.x * 0.5
	var offset := Vector2(point.x - player.global_position.x, point.z - player.global_position.z) - pan
	var n: Vector2 = offset.rotated(player.turret_controller.world_yaw) / view_range
	var w: float = maxf(1.0 - n.y * sin(tilt) * DEPTH, 0.05)
	return Vector2(radius, radius) + Vector2(n.x / w, n.y * cos(tilt) / w) * radius


## ¿Se ve ese punto? (Dentro del alcance del radar y del disco.)
func shows(point: Vector3) -> bool:
	var from_player := Vector2(point.x - player.global_position.x, point.z - player.global_position.z)
	var n: Vector2 = (from_player - pan).rotated(player.turret_controller.world_yaw) / view_range
	return from_player.length() < Radar.RANGE * 0.97 and n.length() < 0.97


func _draw() -> void:
	if player == null or player.is_destroyed:
		return
	var radius: float = size.x * 0.5
	var center := Vector2(radius, radius)
	var green: Color = VectorMaterials.GREEN
	var to_screen := Callable(self, "project")
	var keep := Callable(self, "shows")
	var px_per_m: float = radius / view_range
	Radar.draw_marks(self, get_tree(), to_screen, px_per_m, _time, keep)
	Radar.draw_tanks(self, get_tree(), player, to_screen, true, keep)
	# El tanque propio, con la flecha hacia donde mira la torreta (arriba).
	var me: Vector2 = project(player.global_position)
	if shows(player.global_position):
		var squash: float = cos(tilt)
		draw_colored_polygon(PackedVector2Array([me + Vector2(0.0, -14.0 * squash), me + Vector2(-9.0, 9.0 * squash), me + Vector2(0.0, 4.0 * squash), me + Vector2(9.0, 9.0 * squash)]), green)
	# Barrido del radar, desde el tanque.
	var sweep: float = fmod(_time / Radar.SWEEP_PERIOD, 1.0) * TAU
	var tip: Vector3 = player.global_position + Vector3(Vector2(0.0, -1.0).rotated(sweep).rotated(-player.turret_controller.world_yaw).x, 0.0, Vector2(0.0, -1.0).rotated(sweep).rotated(-player.turret_controller.world_yaw).y) * Radar.RANGE * 0.95
	if shows(player.global_position):
		draw_line(me, project(tip), Color(green, 0.3), 2.0)
	# Cruz para cerrar, arriba a la derecha.
	var x_at := Vector2(size.x - 34.0, 34.0)
	draw_circle(x_at, 24.0, Color(0.0, 0.1, 0.03, 0.8))
	draw_arc(x_at, 24.0, 0.0, TAU, 32, Color(green, 0.8), 2.0)
	draw_line(x_at + Vector2(-9.0, -9.0), x_at + Vector2(9.0, 9.0), green, 3.0)
	draw_line(x_at + Vector2(-9.0, 9.0), x_at + Vector2(9.0, -9.0), green, 3.0)
	# Escala: el alcance que se ve.
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(16.0, size.y - 16.0), "%d m" % roundi(view_range), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Color(green, 0.85))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		var local: Vector2 = t.position - global_position
		if t.pressed:
			if not Rect2(Vector2.ZERO, size).has_point(local):
				return
			if local.distance_to(Vector2(size.x - 34.0, 34.0)) < 30.0:
				get_viewport().set_input_as_handled()
				close()
				return
			if local.distance_to(size * 0.5) > size.x * 0.5:
				return
			_touches[t.index] = t.position
			_moved = false
			get_viewport().set_input_as_handled()
		elif _touches.has(t.index):
			_touches.erase(t.index)
			if _touches.is_empty() and not _moved:
				# Dos toques seguidos: como al abrirlo.
				if Time.get_ticks_msec() - _last_tap_ms < 350:
					view_range = Radar.RANGE
					pan = Vector2.ZERO
					tilt = 0.0
				_last_tap_ms = Time.get_ticks_msec()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if not _touches.has(d.index):
			return
		get_viewport().set_input_as_handled()
		var before: Dictionary = _touches.duplicate()
		_touches[d.index] = d.position
		if d.relative.length() > 2.0:
			_moved = true
		var radius: float = size.x * 0.5
		if _touches.size() == 1:
			# Un dedo: desplazar (el mapa sigue al dedo).
			var step := Vector2(d.relative.x, d.relative.y / maxf(cos(tilt), 0.3)) / radius * view_range
			pan -= step.rotated(-player.turret_controller.world_yaw)
			pan = pan.limit_length(Radar.RANGE)
		elif _touches.size() >= 2:
			var keys: Array = _touches.keys()
			var a_now: Vector2 = _touches[keys[0]]
			var b_now: Vector2 = _touches[keys[1]]
			var a_was: Vector2 = before[keys[0]]
			var b_was: Vector2 = before[keys[1]]
			# Pellizco: acercar o alejar.
			var was: float = maxf(a_was.distance_to(b_was), 10.0)
			var now: float = maxf(a_now.distance_to(b_now), 10.0)
			view_range = clampf(view_range * was / now, MIN_VIEW, Radar.RANGE)
			# Los dos dedos a la vez arriba o abajo: inclinar.
			var shift: float = ((a_now + b_now) - (a_was + b_was)).y * 0.5
			tilt = clampf(tilt + shift / radius * 1.6, 0.0, MAX_TILT)
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		# En el ordenador: rueda para acercar, clic en la cruz para cerrar.
		var m: InputEventMouseButton = event
		var local: Vector2 = m.position - global_position
		if not Rect2(Vector2.ZERO, size).has_point(local):
			return
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT and local.distance_to(Vector2(size.x - 34.0, 34.0)) < 30.0:
			close()
		elif m.pressed and m.button_index == MOUSE_BUTTON_WHEEL_UP:
			view_range = clampf(view_range * 0.9, MIN_VIEW, Radar.RANGE)
		elif m.pressed and m.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view_range = clampf(view_range / 0.9, MIN_VIEW, Radar.RANGE)
		get_viewport().set_input_as_handled()
