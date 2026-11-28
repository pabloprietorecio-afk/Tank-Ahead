extends LoadingArt
## El carro de la pantalla de carga dibujado como icono: el mismo trazo plano, quieto y en llano.
## Dibuja una sola parte del icono (part):
##   backdrop  el fondo
##   tank      el carro, sin fondo
## y en uno de dos estilos (style):
##   carga      como la pantalla de carga: carro claro sobre noche verdosa con colinas
##   atardecer  silueta oscura recortada sobre un cielo de atardecer (como el gráfico destacado)
##   atardecer_blanco  silueta blanca lisa sobre el mismo atardecer
##   atardecer_carga   el carro claro de la pantalla de carga, con sus detalles, sobre el atardecer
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
const DUSK_WHITE := Color8(250, 246, 236)
const DUSK_SOIL_LIT := Color8(92, 58, 36)
const DUSK_SOIL_DARK := Color8(10, 8, 6)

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
		if style.begins_with("atardecer"):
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
	elif style == "atardecer_blanco":
		# Silueta lisa casi blanca (un punto cálido para que no deslumbre).
		self_modulate = Color(DUSK_WHITE.r / INK.r, DUSK_WHITE.g / INK.g, DUSK_WHITE.b / INK.b)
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
	_dusk_ground(side, ground_y)
	draw_line(Vector2(0.0, ground_y), Vector2(side, ground_y), DUSK_LINE, maxf(side * 0.004, 1.0), true)


## Tierra del atardecer: el reflejo cálido junto al horizonte, surcos que se abren hacia delante
## (perspectiva) y terrones sueltos. Siempre la misma semilla: el icono no cambia entre pasadas.
func _dusk_ground(side: float, ground_y: float) -> void:
	var deep: float = side - ground_y
	# Reflejo del cielo en la tierra, que se apaga hacia abajo.
	var bands: int = 32
	for i in bands:
		var t0: float = float(i) / bands
		var t1: float = float(i + 1) / bands
		var c0: Color = DUSK_SOIL_LIT.lerp(DUSK_GROUND, pow(t0, 0.55))
		var c1: Color = DUSK_SOIL_LIT.lerp(DUSK_GROUND, pow(t1, 0.55))
		var y0: float = ground_y + deep * t0
		var y1: float = ground_y + deep * t1
		draw_polygon(PackedVector2Array([Vector2(0.0, y0), Vector2(side, y0), Vector2(side, y1), Vector2(0.0, y1)]),
			PackedColorArray([c0, c0, c1, c1]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1944
	# Manchas de tierra más clara y más oscura, aplastadas por la perspectiva.
	for i in 70:
		var t: float = rng.randf()
		var at := Vector2(rng.randf() * side, ground_y + deep * t)
		var rx: float = side * rng.randf_range(0.03, 0.09) * (0.5 + t)
		var ry: float = rx * rng.randf_range(0.18, 0.3)
		var tone: Color = DUSK_SOIL_LIT if rng.randf() < 0.5 else DUSK_SOIL_DARK
		draw_colored_polygon(_blob(rng, at, rx, ry), Color(tone, rng.randf_range(0.12, 0.28)))
	# Roderas y grietas: trazos cortos y quebrados, con el borde de arriba iluminado.
	for i in 90:
		var t: float = pow(rng.randf(), 1.2)
		var start := Vector2(rng.randf() * side, ground_y + deep * t)
		var length: float = side * rng.randf_range(0.03, 0.11) * (0.5 + t)
		var points := PackedVector2Array()
		var y: float = start.y
		for k in 7:
			y += rng.randf_range(-1.0, 1.0) * side * 0.0015 * (0.5 + t)
			points.append(Vector2(start.x + length * k / 6.0, y))
		var width: float = side * (0.0015 + 0.004 * t)
		draw_polyline(points, Color(DUSK_SOIL_DARK, 0.5), width, true)
		for k in points.size():
			points[k].y -= width
		draw_polyline(points, Color(DUSK_SOIL_LIT, 0.3), width * 0.6, true)
	# Terrones y piedras: pequeños al fondo, mayores delante; luz arriba, sombra abajo.
	for i in 420:
		var t: float = pow(rng.randf(), 1.3)
		var at := Vector2(rng.randf() * side, ground_y + deep * t)
		var r: float = side * (0.001 + 0.005 * t) * rng.randf_range(0.6, 1.5)
		draw_circle(at + Vector2(r * 0.2, r * 0.45), r, Color(DUSK_SOIL_DARK, 0.65))
		draw_circle(at, r * 0.85, DUSK_SOIL_LIT.lerp(DUSK_GROUND, rng.randf_range(0.0, 0.5)))
		draw_circle(at - Vector2(r * 0.25, r * 0.3), r * 0.35, Color(DUSK_LINE, 0.25 * (1.0 - t * 0.5)))


## Borrón irregular (para manchas de tierra).
func _blob(rng: RandomNumberGenerator, at: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 14:
		var angle: float = TAU * k / 14.0
		var wobble: float = rng.randf_range(0.7, 1.15)
		points.append(at + Vector2(cos(angle) * rx, sin(angle) * ry) * wobble)
	return points

func _ridge(side: float, base: float, wave: float, tall: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 49:
		var x: float = side * i / 48.0
		var at: float = x / side * 1000.0
		points.append(Vector2(x, base - (sin(at * wave) * 0.6 + sin(at * wave * 2.3 + 2.0) * 0.4) * tall))
	points.append(Vector2(side, side))
	points.append(Vector2(0.0, side))
	draw_colored_polygon(points, color)
