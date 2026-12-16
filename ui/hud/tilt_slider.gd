class_name TiltSlider
extends Control
## Flecha vertical de doble sentido, encima del botón FIRE y pegada al borde derecho, con un
## marcador que indica el picado de la cámara exterior: arriba, la cámara sube y mira más desde lo
## alto; abajo, baja y mira más rasante. Se desliza con el dedo.
##
## Sigue los dedos por su índice (como `TouchControls`), así que funciona mientras otro dedo lleva
## el joystick o dispara. Solo responde a un toque que empiece sobre ella; `TouchControls` la tiene
## entre sus exclusiones para que ese toque no mueva además la torreta.

signal changed(value: float)
## Un dedo ha cogido la flecha: se agranda a todo el alto de la pantalla (el juego lo pausa).
signal grabbed
## El dedo se ha levantado (momento de guardar el ajuste).
signal released

const WIDTH: float = 64.0
## Lo que cabe entre el radar (arriba) y el botón FIRE (abajo) en una pantalla de 720 de alto.
const HEIGHT: float = 150.0
## Margen arriba y abajo hasta las puntas de la flecha.
const PAD: float = 16.0
const COLOR := Color(0.92, 0.9, 0.8)
## Agarrada, la flecha ocupa todo el alto de la pantalla menos este margen arriba y abajo.
const GRAB_MARGIN: float = 12.0

## 0 = rasante (abajo), 1 = lo más picado (arriba).
var value: float = 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
## El tutorial la atenúa y bloquea hasta que toca enseñarla.
var locked: bool = false:
	set(v):
		locked = v
		if v:
			_finger = -1
		queue_redraw()

var _finger: int = -1
## Posición (y global) y valor del marcador en el momento de agarrar la flecha.
var _press_y: float = 0.0
var _press_value: float = 0.0
var _rest_top: float = 0.0
var _rest_bottom: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	visibility_changed.connect(_let_go)


func _input(event: InputEvent) -> void:
	if locked or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _finger == -1 and get_global_rect().has_point(touch.position):
			_finger = touch.index
			_grab(touch.position.y)
		elif not touch.pressed and touch.index == _finger:
			_let_go()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _finger:
			_follow(drag.position)


func is_held() -> bool:
	return _finger != -1


## Agarrada la flecha se agranda a todo el alto de la pantalla, para mover la cámara con mucha
## más precisión, y el marcador se queda donde estaba el dedo (sin saltos): desde ahí, hacia arriba
## recorre lo que le falta hasta el máximo y hacia abajo hasta el mínimo, con todo el alto.
func _grab(y: float) -> void:
	_press_y = clampf(y, global_position.y, global_position.y + size.y)
	_press_value = value
	_rest_top = offset_top
	_rest_bottom = offset_bottom
	var screen: float = get_parent_control().size.y if get_parent_control() != null else 720.0
	offset_top = -(screen - GRAB_MARGIN)
	offset_bottom = -GRAB_MARGIN
	_press_y = clampf(_press_y, global_position.y + PAD, global_position.y + size.y - PAD)
	queue_redraw()
	grabbed.emit()


## Se suelta (o desaparece): vuelve a su tamaño y se guarda el ajuste.
func _let_go() -> void:
	if _finger == -1:
		return
	_finger = -1
	offset_top = _rest_top
	offset_bottom = _rest_bottom
	queue_redraw()
	released.emit()


## Valor al que corresponde un dedo en la altura global `y` (ver `_grab`).
func value_at(y: float) -> float:
	var top: float = global_position.y + PAD
	var bottom: float = global_position.y + size.y - PAD
	y = clampf(y, top, bottom)
	if y <= _press_y:
		return lerpf(_press_value, 1.0, (_press_y - y) / maxf(_press_y - top, 1.0))
	return lerpf(_press_value, 0.0, (y - _press_y) / maxf(bottom - _press_y, 1.0))


## Altura local en la que se pinta el marcador con el valor `v`: la inversa de `value_at`.
func _marker_y(v: float) -> float:
	var top: float = PAD
	var bottom: float = size.y - PAD
	var press: float = _press_y - global_position.y
	if v >= _press_value:
		return lerpf(press, top, (v - _press_value) / maxf(1.0 - _press_value, 0.0001))
	return lerpf(press, bottom, (_press_value - v) / maxf(_press_value, 0.0001))


## El marcador va a la altura del dedo.
func _follow(at: Vector2) -> void:
	var next: float = value_at(at.y)
	if not is_equal_approx(next, value):
		value = next
		changed.emit(value)
	queue_redraw()


func _draw() -> void:
	var held: bool = _finger != -1
	var color := Color(COLOR, 0.15 if locked else (0.98 if held else 0.92))
	if held:
		# Agrandada: un fondo oscuro para que se vea bien sobre el campo.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.35))
	var x: float = size.x * 0.5
	var top: float = PAD
	var bottom: float = size.y - PAD
	# Carril de contraste: sigue legible sobre hierba, arena y cielo claro.
	draw_line(Vector2(x, top), Vector2(x, bottom), Color(0.04, 0.05, 0.04, color.a * 0.60), 21.0, true)
	draw_circle(Vector2(x, top), 10.5, Color(0.04, 0.05, 0.04, color.a * 0.60))
	draw_circle(Vector2(x, bottom), 10.5, Color(0.04, 0.05, 0.04, color.a * 0.60))
	# El astil y las dos puntas.
	draw_line(Vector2(x, top + 10.0), Vector2(x, bottom - 10.0), color, 4.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(x, top - 8.0), Vector2(x - 13.0, top + 12.0), Vector2(x + 13.0, top + 12.0)]), color)
	draw_colored_polygon(PackedVector2Array([Vector2(x, bottom + 8.0), Vector2(x - 13.0, bottom - 12.0), Vector2(x + 13.0, bottom - 12.0)]), color)
	# El marcador: un disco con borde, a la altura del picado actual.
	var at := Vector2(x, _marker_y(value) if held else lerpf(bottom, top, value))
	draw_circle(at, 15.0 if held else 13.0, Color(0.05, 0.05, 0.04, color.a * 0.75))
	draw_arc(at, 15.0 if held else 13.0, 0.0, TAU, 32, color, 3.5, true)
	draw_line(at + Vector2(-22.0, 0.0), at + Vector2(-15.0, 0.0), color, 3.0)
	draw_line(at + Vector2(15.0, 0.0), at + Vector2(22.0, 0.0), color, 3.0)
