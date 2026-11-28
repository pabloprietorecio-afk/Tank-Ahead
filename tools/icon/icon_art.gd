extends LoadingArt
## El carro de la pantalla de carga dibujado como icono: el mismo trazo plano, quieto y en llano.
## Dibuja una sola parte del icono (part):
##   backdrop  el fondo
##   tank      el carro, sin fondo
## y en uno de dos estilos (style):
##   carga      como la pantalla de carga: carro claro sobre noche verdosa con colinas
##   atardecer  silueta oscura recortada sobre un cielo de atardecer (como el gráfico destacado)
## Las medidas son las de la capa de un icono adaptable de Android (108 dp de lado, de los que se
## ven los 72 del centro): el carro cabe en la zona segura.

## Ancho de la silueta del carro respecto al lado de la capa (108 dp).
const TANK_WIDTH: float = 0.56
## Silueta del carro en su sistema (de la cola de la caja de herramientas al freno de boca, y de
## la punta de la antena a la cadena).
const BOX := Rect2(-106.0, -124.0, 241.0, 139.0)
## Colores del atardecer.
const DUSK_TOP := Color8(40, 22, 18)
const DUSK_LOW := Color8(214, 120, 62)
const DUSK_GROUND := Color8(26, 20, 16)
const DUSK_LINE := Color8(235, 200, 140)
const DUSK_TANK := Color8(18, 14, 12)

var part: String = "tank"
var style: String = "carga"


## Terreno llano: el carro no cabecea.
func _height(_x: float) -> float:
	return 0.0


## Sin polvo: a tamaño de icono solo ensucia.
func _dust(_center: Vector2, _unit: float) -> void:
	pass


func _process(_delta: float) -> void:
	queue_redraw()


func _scale_for(side: float) -> float:
	return side * TANK_WIDTH / BOX.size.x


## Altura del suelo: justo bajo la cadena (borde de abajo de la silueta, centrada en la capa).
func _ground_y(side: float) -> float:
	return side * 0.5 + (BOX.end.y - BOX.get_center().y + 1.0) * _scale_for(side)


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if part == "backdrop":
		if style == "atardecer":
			_dusk(side)
		else:
			_night(side)
		return
	var scale_now: float = _scale_for(side)
	var at: Vector2 = Vector2(side, side) * 0.5 - BOX.get_center() * scale_now
	# _tank coloca el carro con `center - (WHEEL_R + 1.7) * escala` en vertical; se compensa.
	var center: Vector2 = at + Vector2(0.0, (WHEEL_R + 1.7) * scale_now)
	if style == "atardecer":
		# El carro se pinta con su tinta clara y el nodo lo oscurece entero: silueta lisa.
		self_modulate = Color(DUSK_TANK.r / INK.r, DUSK_TANK.g / INK.g, DUSK_TANK.b / INK.b)
	_tank(center, scale_now / SCALE)


func _night(side: float) -> void:
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(side, 0.0), Vector2(side, side), Vector2(0.0, side)])
	draw_polygon(corners, PackedColorArray([SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW]))
	var ground_y: float = _ground_y(side)
	_ridge(side, ground_y - side * 0.16, 0.010, side * 0.035, HILL_FAR)
	_ridge(side, ground_y - side * 0.08, 0.017, side * 0.025, HILL_MID)
	draw_rect(Rect2(0.0, ground_y, side, side - ground_y), GROUND)
	draw_line(Vector2(0.0, ground_y), Vector2(side, ground_y), INK_SOFT, maxf(side * 0.004, 1.0), true)


func _dusk(side: float) -> void:
	var ground_y: float = _ground_y(side) + side * 0.002
	# Cielo: oscuro arriba y encendido en el horizonte (más deprisa cerca de este).
	var bands: int = 48
	for i in bands:
		var t0: float = float(i) / bands
		var t1: float = float(i + 1) / bands
		var c0: Color = DUSK_TOP.lerp(DUSK_LOW, pow(t0, 1.6))
		var c1: Color = DUSK_TOP.lerp(DUSK_LOW, pow(t1, 1.6))
		var y0: float = ground_y * t0
		var y1: float = ground_y * t1
		draw_polygon(PackedVector2Array([Vector2(0.0, y0), Vector2(side, y0), Vector2(side, y1), Vector2(0.0, y1)]),
			PackedColorArray([c0, c0, c1, c1]))
	draw_rect(Rect2(0.0, ground_y, side, side - ground_y), DUSK_GROUND)
	draw_line(Vector2(0.0, ground_y), Vector2(side, ground_y), DUSK_LINE, maxf(side * 0.004, 1.0), true)


func _ridge(side: float, base: float, wave: float, tall: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 49:
		var x: float = side * i / 48.0
		var at: float = x / side * 1000.0
		points.append(Vector2(x, base - (sin(at * wave) * 0.6 + sin(at * wave * 2.3 + 2.0) * 0.4) * tall))
	points.append(Vector2(side, side))
	points.append(Vector2(0.0, side))
	draw_colored_polygon(points, color)
