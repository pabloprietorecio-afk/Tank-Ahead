class_name HudIcon
extends Button
## Botón del HUD con un icono dibujado por código en vez de texto (sobre el fondo de siempre):
## GEAR opciones (rueda dentada), BINOCULARS prismáticos (encendidos: ámbar), CAMERA cambio de
## vista (cámara de cine; en la vista de cabina, con la mirilla), MISSILE misil, PLANE avión de
## ataque (con `count`, el número que quedan en una esquina), RELEASE soltar el objetivo fijado
## (mira tachada), HISTORY la ficha histórica del vehículo (libro abierto) y FIRE el proyectil del
## disparo (solo en la leyenda del tutorial: el botón de disparo lo dibuja TouchControls).

enum Kind { GEAR, BINOCULARS, CAMERA, MISSILE, PLANE, RELEASE, HISTORY, FIRE, HEADLIGHT, WRENCH }

const IDLE := Color(0.86, 0.9, 0.84)
const ON := Color(1.0, 0.68, 0.22)
const OFF := Color(0.5, 0.52, 0.5)

var kind: int = Kind.GEAR
## Encendido (prismáticos puestos, vista de cabina...): el icono en ámbar.
var active: bool = false:
	set(value):
		if value != active:
			active = value
			queue_redraw()
## Lo que queda (misiles, aviones); -1 = no se muestra.
var count: int = -1:
	set(value):
		if value != count:
			count = value
			queue_redraw()
## Color del icono (si no, el de su estado).
var tint: Color = Color(0.0, 0.0, 0.0, 0.0)


static func create(icon_kind: int) -> HudIcon:
	var button := HudIcon.new()
	button.kind = icon_kind
	return button


## El icono suelto, sin fondo ni pulsación (para leyendas).
static func legend(icon_kind: int, side: float, color: Color) -> HudIcon:
	var icon := create(icon_kind)
	icon.flat = true
	icon.tint = color
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(side, side)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return icon


func _init() -> void:
	text = ""
	focus_mode = Control.FOCUS_NONE


func _draw() -> void:
	var box: float = minf(size.x, size.y)
	var c: Vector2 = Vector2(size.y * 0.5, size.y * 0.5) if text != "" else size * 0.5
	# (En los botones anchos el dibujo crece algo con el ancho, sin salirse del alto.)
	var r: float = box * 0.46 if flat else minf(box * 0.34 + maxf(size.x - size.y, 0.0) * 0.12, size.y * 0.4)
	var color: Color = tint if tint.a > 0.0 else (ON if active else IDLE)
	if disabled:
		color = OFF
	var w: float = maxf(box * 0.045, 2.0)
	match kind:
		Kind.GEAR:
			_gear(c, r, color)
		Kind.BINOCULARS:
			_binoculars(c, r, color, w)
		Kind.CAMERA:
			_camera(c, r, color, w)
		Kind.MISSILE:
			_missile(c, r, color)
		Kind.PLANE:
			_plane(c, r, color)
		Kind.RELEASE:
			draw_texture_rect(preload("res://ui/hud/release_lock.svg"),Rect2(c - Vector2.ONE * box * .5,Vector2.ONE * box),false)
		Kind.HISTORY:
			_book(c, r, color, w)
		Kind.HEADLIGHT:
			_headlight(c, r, color, w)
		Kind.FIRE:
			_shell(c, r, color)
		Kind.WRENCH:
			_wrench(c, r, color, w)
	if count >= 0:
		var font: Font = ThemeDB.fallback_font
		var size_px: int = int(box * 0.28)
		var at := Vector2(size.x - box * 0.12, size.y - box * 0.1)
		draw_string_outline(font, at - Vector2(size_px * 0.62, 0.0), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px, 5, Color(0.0, 0.0, 0.0, 0.85))
		draw_string(font, at - Vector2(size_px * 0.62, 0.0), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px, color)


func _gear(c: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	var teeth: int = 8
	for i in teeth * 4:
		var a: float = TAU * i / (teeth * 4) - PI / (teeth * 4)
		var outer: bool = (i % 4) == 1 or (i % 4) == 2
		points.append(c + Vector2.from_angle(a) * r * (1.0 if outer else 0.76))
	draw_colored_polygon(points, color)
	draw_circle(c, r * 0.34, Color(0.08, 0.1, 0.08))


func _binoculars(c: Vector2, r: float, color: Color, w: float) -> void:
	# Dos tubos con sus oculares, el puente y la rueda de enfoque.
	for side: float in [-1.0, 1.0]:
		var x: float = c.x + side * r * 0.48
		draw_rect(Rect2(x - r * 0.36, c.y - r * 0.55, r * 0.72, r * 0.62), color)
		draw_circle(Vector2(x, c.y + r * 0.38), r * 0.42, color)
		draw_circle(Vector2(x, c.y + r * 0.38), r * 0.22, Color(0.08, 0.1, 0.08))
		draw_rect(Rect2(x - r * 0.22, c.y - r * 0.82, r * 0.44, r * 0.3), color.darkened(0.15))
	draw_rect(Rect2(c.x - r * 0.16, c.y - r * 0.4, r * 0.32, r * 0.34), color.darkened(0.25))


func _camera(c: Vector2, r: float, color: Color, w: float) -> void:
	# Cámara: cuerpo, objetivo y visor; en la vista de cabina (activa), además una mirilla.
	draw_rect(Rect2(c.x - r * 0.85, c.y - r * 0.42, r * 1.25, r * 0.92), color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.4, -r * 0.1), c + Vector2(r * 0.95, -r * 0.42), c + Vector2(r * 0.95, r * 0.5), c + Vector2(r * 0.4, r * 0.2)]), color)
	draw_circle(c + Vector2(-r * 0.52, -r * 0.62), r * 0.24, color)
	draw_circle(c + Vector2(-r * 0.05, -r * 0.62), r * 0.24, color)
	draw_circle(c + Vector2(-r * 0.22, r * 0.04), r * 0.24, Color(0.08, 0.1, 0.08))
	if active:
		draw_arc(c + Vector2(-r * 0.22, r * 0.04), r * 0.14, 0.0, TAU, 16, color, 1.5, true)


func _missile(c: Vector2, r: float, color: Color) -> void:
	# Cohete inclinado hacia arriba a la derecha, con aletas y estela.
	var dir := Vector2(1.0, -1.0).normalized()
	var side := Vector2(-dir.y, dir.x)
	var tail: Vector2 = c - dir * r * 0.75
	var nose: Vector2 = c + dir * r * 0.85
	var body := r * 0.17
	draw_colored_polygon(PackedVector2Array([tail + side * body, nose - dir * r * 0.3 + side * body, nose, nose - dir * r * 0.3 - side * body, tail - side * body]), color)
	draw_colored_polygon(PackedVector2Array([tail + side * body, tail + side * body * 2.6 - dir * r * 0.2, tail + dir * r * 0.3 + side * body]), color)
	draw_colored_polygon(PackedVector2Array([tail - side * body, tail - side * body * 2.6 - dir * r * 0.2, tail + dir * r * 0.3 - side * body]), color)
	for k in 3:
		draw_circle(tail - dir * r * (0.25 + k * 0.2), r * (0.11 - k * 0.025), Color(color, 0.6 - k * 0.15))


func _plane(c: Vector2, r: float, color: Color) -> void:
	# Avión visto desde arriba: fuselaje, alas, cola y una bomba debajo.
	draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -r * 0.95), c + Vector2(r * 0.12, -r * 0.6), c + Vector2(r * 0.12, r * 0.6), c + Vector2(0.0, r * 0.75), c + Vector2(-r * 0.12, r * 0.6), c + Vector2(-r * 0.12, -r * 0.6)]), color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.95, -r * 0.05), c + Vector2(r * 0.95, -r * 0.05), c + Vector2(r * 0.85, r * 0.18), c + Vector2(-r * 0.85, r * 0.18)]), color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.4, r * 0.55), c + Vector2(r * 0.4, r * 0.55), c + Vector2(r * 0.35, r * 0.7), c + Vector2(-r * 0.35, r * 0.7)]), color)


func _book(c: Vector2, r: float, color: Color, w: float) -> void:
	# Libro abierto con renglones.
	for side: float in [-1.0, 1.0]:
		var page := PackedVector2Array([c + Vector2(0.0, -r * 0.55), c + Vector2(side * r * 0.9, -r * 0.7), c + Vector2(side * r * 0.9, r * 0.55), c + Vector2(0.0, r * 0.7)])
		draw_colored_polygon(page, color)
		for line in 3:
			var y: float = -r * 0.35 + line * r * 0.28
			draw_line(c + Vector2(side * r * 0.18, y), c + Vector2(side * r * 0.72, y - r * 0.08), Color(0.08, 0.1, 0.08), maxf(w * 0.6, 1.5))


func _shell(c: Vector2, r: float, color: Color) -> void:
	# Proyectil de pie: vaina, ojiva y el culote.
	var k: float = r / 34.0
	var shell := PackedVector2Array([c + Vector2(-11.0, 30.0) * k, c + Vector2(-11.0, -6.0) * k, c + Vector2(-7.0, -22.0) * k, c + Vector2(0.0, -34.0) * k, c + Vector2(7.0, -22.0) * k, c + Vector2(11.0, -6.0) * k, c + Vector2(11.0, 30.0) * k])
	draw_colored_polygon(shell, color)
	draw_line(c + Vector2(-13.0, 30.0) * k, c + Vector2(13.0, 30.0) * k, color, maxf(4.0 * k, 1.5))

func _headlight(c: Vector2, r: float, color: Color, w: float) -> void:
	var lens := c + Vector2(r * 0.14, 0)
	draw_line(lens + Vector2.UP*r*0.68, lens + Vector2.DOWN*r*0.68, color, w, true)
	draw_arc(lens, r*0.68, -PI/2, PI/2, 24, color, w, true)
	if active:
		for row in [-1,0,1]:
			var tip := lens + Vector2(-0.25, row*0.39)*r
			draw_line(tip, tip + Vector2(-0.84,0.19)*r, color, w, true)
	else:
		draw_line(c + Vector2(-0.88,0.69)*r, c + Vector2(-0.22,-0.69)*r, color, w, true)


## Llave inglesa diagonal: bajar a reparar / coger la pieza.
func _wrench(c: Vector2, r: float, color: Color, w: float) -> void:
	var dir := Vector2(1.0, 1.0).normalized()
	var side := Vector2(-dir.y, dir.x)
	var head: Vector2 = c - dir * r * 0.55
	var tail: Vector2 = c + dir * r * 0.85
	draw_line(head, tail, color, w * 2.6, true)
	draw_circle(head, r * 0.42, color)
	# Boca abierta de la llave.
	var notch := PackedVector2Array([
		head + Vector2(-r * 0.55, -r * 0.55), head + Vector2(r * 0.05, -r * 0.62),
		head + Vector2(-r * 0.08, -r * 0.05), head + Vector2(-r * 0.62, r * 0.05)])
	draw_colored_polygon(notch, Color(0.08, 0.1, 0.08))
	draw_circle(tail, r * 0.20, color)
