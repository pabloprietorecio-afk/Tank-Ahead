class_name RankBadge
extends Control
## Chapa redonda con la divisa de una graduación (Ranks), dibujada por código: esmalte verde
## oliva con canto de latón y, encima, galones para la tropa (soldado, cabo, sargento; el brigada
## con su arco debajo), barras para los oficiales subalternos (alférez, teniente, capitán) y
## estrellas para los jefes (comandante, teniente coronel, coronel). Genéricas a propósito: el
## jugador lucha con los dos bandos.

const ENAMEL := Color(0.2, 0.24, 0.16)
const RIM := Color(0.78, 0.62, 0.3)
const RIM_DARK := Color(0.42, 0.31, 0.14)
const GOLD := Color(0.95, 0.8, 0.4)
const KHAKI := Color(0.86, 0.76, 0.5)

var ribbon := -1
var rank: int = 0:
	set(value):
		rank = value
		queue_redraw()
## Apagada (graduaciones aún no alcanzadas, en el escalafón).
var dim: bool = false:
	set(value):
		dim = value
		queue_redraw()


static func create(index: int, side: float) -> RankBadge:
	var badge := RankBadge.new()
	badge.rank = index
	badge.custom_minimum_size = Vector2(side, side)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5
	var c: Vector2 = size * 0.5
	var fade: float = 0.35 if dim else 1.0
	if ribbon >= 0:
		var silk := Color(["994543","385f88","716149","35615a","674878","864121","255164","59662c","476b70","2e5d3a","b07a2a","7a2e2e"][ribbon], fade)
		draw_rect(Rect2(c.x-r*0.56, c.y-r, r*1.12, r*0.95), silk)
		for edge in [-0.4,0.4]:
			draw_rect(Rect2(c.x+r*edge-r*0.05, c.y-r, r*0.1, r*0.84), Color(GOLD,fade))
		c.y += r*0.28
		r *= 0.70
	draw_circle(c + Vector2(0.0, r * 0.05), r, Color(0.0, 0.0, 0.0, 0.35 * fade))
	draw_circle(c, r, Color(RIM_DARK, fade))
	draw_circle(c, r * 0.94, Color(RIM, fade))
	draw_circle(c, r * 0.82, Color(RIM_DARK, fade))
	draw_circle(c, r * 0.79, Color(ENAMEL, fade))
	# Brillo del esmalte.
	draw_arc(c, r * 0.68, PI * 1.1, PI * 1.6, 16, Color(1.0, 1.0, 1.0, 0.08 * fade), r * 0.12, true)
	var ink := Color(GOLD if rank >= 5 else KHAKI, fade)
	var w: float = r * 0.11
	if rank >= 1 and rank <= 4:
		# Galones (en V hacia arriba).
		var count: int = mini(rank, 3)
		var top: float = c.y - r * 0.28 + (3 - count) * r * 0.1
		for i in count:
			var y: float = top + i * r * 0.22
			_chevron(Vector2(c.x, y), r * 0.42, r * 0.2, w, ink)
		if rank == 4:
			draw_arc(Vector2(c.x, c.y + r * 0.05), r * 0.44, PI * 0.18, PI * 0.82, 20, ink, w, true)
	elif rank >= 5 and rank <= 7:
		# Barras de oficial.
		var count: int = rank - 4
		var gap: float = r * 0.24
		var y0: float = c.y - (count - 1) * gap * 0.5
		for i in count:
			var y: float = y0 + i * gap
			draw_rect(Rect2(c.x - r * 0.42, y - r * 0.075, r * 0.84, r * 0.15), ink)
			draw_rect(Rect2(c.x - r * 0.42, y - r * 0.075, r * 0.84, r * 0.04), Color(1.0, 1.0, 1.0, 0.25 * fade))
	elif rank > 10:
		draw_arc(c, r * 0.63, 0.3, PI - 0.3, 32, ink, w * 0.5, true)
		_star(c, r * 0.33, ink)
		for j in rank - 10:
			var a := -PI / 2 + (j - (rank - 11) * 0.5) * 0.53
			_star(c + Vector2.from_angle(a) * r * 0.56, r * 0.14, ink)
	elif rank >= 8:
		# Estrellas de jefe.
		var count: int = rank - 7
		var star_r: float = r * (0.3 if count == 1 else 0.22)
		var points: Array[Vector2] = []
		match count:
			1:
				points = [c]
			2:
				points = [c + Vector2(-r * 0.24, 0.0), c + Vector2(r * 0.24, 0.0)]
			_:
				points = [c + Vector2(0.0, -r * 0.2), c + Vector2(-r * 0.27, r * 0.18), c + Vector2(r * 0.27, r * 0.18)]
		for p in points:
			_star(p, star_r, ink)


func _chevron(tip: Vector2, half: float, drop: float, w: float, color: Color) -> void:
	var left := tip + Vector2(-half, drop)
	var right := tip + Vector2(half, drop)
	draw_polyline(PackedVector2Array([left, tip, right]), color, w, true)


func _star(centre: Vector2, radius: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a: float = -PI * 0.5 + i * PI / 5.0
		pts.append(centre + Vector2(cos(a), sin(a)) * (radius if i % 2 == 0 else radius * 0.42))
	draw_colored_polygon(pts, color)
