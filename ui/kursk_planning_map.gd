extends CanvasLayer
## Paso previo al combate. Es un croquis del escenario ficticio, no cartografía histórica.
signal confirmed

const INK := Color("#372c23")
const PENCIL := Color("#a33224")
const PAPER := preload("res://assets/dossier/paper.jpg")
const SANS := preload("res://assets/fonts/SpecialElite-Regular.ttf")
var board: Board
var launch: Button
var clear_route: Button
var note: Label
var _closed := false


func _ready() -> void:
	layer = 60
	var backdrop := ColorRect.new()
	backdrop.color = Color("#181c17")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := MarginContainer.new()
	frame.add_theme_constant_override("margin_left", 28)
	frame.add_theme_constant_override("margin_right", 28)
	frame.add_theme_constant_override("margin_top", 17)
	frame.add_theme_constant_override("margin_bottom", 17)
	backdrop.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	frame.add_child(page)
	var title := _label("KURSK  /  " + Loc.t("EL PUESTO DE MANDO"), 30, true)
	page.add_child(title)
	note = _label("", 23)
	note.custom_minimum_size.y = 56
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)
	board = Board.new()
	board.custom_minimum_size.y = 220
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.changed.connect(_refresh)
	page.add_child(board)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	page.add_child(bar)
	var back := _button(Loc.t("VOLVER"))
	back.pressed.connect(_cancel)
	bar.add_child(back)
	clear_route = _button(Loc.t("BORRAR TRAZO"))
	clear_route.pressed.connect(board.clear_route)
	bar.add_child(clear_route)
	launch = _button(Loc.t("▶ COMENZAR").trim_prefix("▶ "))
	launch.pressed.connect(_confirm)
	bar.add_child(launch)
	_refresh()


func _label(words: String, height: int, heading: bool = false) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", Color("#f0dbab"))
	if heading and Loc.language not in ["ja", "hi", "ru"]:
		label.add_theme_font_override("font", SANS)
	return label


func _button(words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 62
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = {"normal": Color("#535c3a"), "hover": Color("#6a7449"),
			"pressed": Color("#383f2a"), "disabled": Color("#2d3026")}[state]
		panel.border_color = Color("#887856")
		panel.set_border_width_all(2)
		panel.set_corner_radius_all(4)
		button.add_theme_stylebox_override(state, panel)
	return button


func _refresh() -> void:
	var found: bool = board.target_found
	var ready: bool = board.route_ready()
	launch.disabled = not ready
	clear_route.disabled = board.route.is_empty()
	if ready:
		note.text = Loc.t("Ruta marcada. Ya puedes comenzar.")
	elif found:
		note.text = Loc.t("Traza la ruta desde SALIDA, pasando por el CRUCE, hasta el puesto. También puedes tocar los tres puntos.")
	else:
		note.text = Loc.t("Busca el edificio con antena en el mapa y tócalo para marcar el objetivo.")


func _cancel() -> void:
	if _closed:
		return
	_closed = true
	queue_free()


func _confirm() -> void:
	if _closed or not board.route_ready():
		return
	_closed = true
	hide()
	confirmed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()


class Board extends Control:
	signal changed
	const POINTS := [Vector2(.23, .79), Vector2(.48, .55), Vector2(.69, .25)]
	const ROAD_SEGMENTS := [
		[POINTS[0], Vector2(.29,.71), Vector2(.39,.66), POINTS[1]],
		[POINTS[1], Vector2(.55,.45), Vector2(.60,.33), POINTS[2]],
	]
	const VILLAGE := Vector2(.34, .27)
	const BARN := Vector2(.81, .63)
	const INK := Color("#372c23")
	const PENCIL := Color("#a33224")
	var target_found := false
	var route: Array[Vector2] = []
	var down := false
	var last := Vector2.ZERO
	var tip := Vector2.ZERO

	func route_ready() -> bool:
		return target_found and route.size() == POINTS.size()

	func clear_route() -> void:
		route.clear()
		_redraw()

	func _redraw() -> void:
		queue_redraw()
		changed.emit()

	func _gui_input(event: InputEvent) -> void:
		# El proyecto emula ratón desde toque; procesar también ScreenTouch duplicaría el gesto.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			down = event.pressed
			if down:
				tip = event.position
				_try_point(tip, tip)
				last = tip
			else:
				queue_redraw()
		elif event is InputEventMouseMotion and down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			accept_event()
			tip = event.position
			_try_point(last, tip)
			last = tip

	func _try_point(from: Vector2, to: Vector2) -> void:
		var radius := clampf(size.y * .075, 24.0, 38.0)
		if not target_found:
			if to.distance_to(_pos(POINTS[2])) <= radius:
				target_found = true
			_redraw()
			return
		while route.size() < POINTS.size():
			var next: Vector2 = _pos(POINTS[route.size()])
			var nearest := to if from.is_equal_approx(to) else Geometry2D.get_closest_point_to_segment(next, from, to)
			if nearest.distance_to(next) > radius:
				break
			route.append(POINTS[route.size()])
			from = nearest
		_redraw()

	func _pos(p: Vector2) -> Vector2:
		return p * size

	func _line(points: Array, color: Color, width: float) -> void:
		var pixels := PackedVector2Array()
		for p: Vector2 in points:
			pixels.append(_pos(p))
		draw_polyline(pixels, color, width, true)

	func _word(at: Vector2, label: String, color: Color = INK, height: int = 20) -> void:
		var font := get_theme_default_font()
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
		draw_string(font, at - Vector2(width * .5, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_texture_rect(PAPER, rect, false, Color("#ead2a6"))
		draw_rect(rect.grow(-8.0), Color("#64563d"), false, 2.0)
		for j in range(1, 10):
			var x := float(j) / 10.0
			_line([Vector2(x,.035), Vector2(x,.965)], Color("#68574538"), 1)
		for j in range(1, 6):
			var y := float(j) / 6.0
			_line([Vector2(.015,y), Vector2(.985,y)], Color("#68574538"), 1)
		var rng := RandomNumberGenerator.new()
		rng.seed = 190743
		for i in 235:
			var group: Vector2 = [Vector2(.16,.42), Vector2(.65,.77), Vector2(.86,.31), Vector2(.49,.24)][i % 4]
			var p := group + Vector2(rng.randfn(0,.044), rng.randfn(0,.09))
			if p.x < .035 or p.x > .97 or p.y < .07 or p.y > .93:
				continue
			var center := _pos(p)
			if POINTS.any(func(k: Vector2) -> bool: return center.distance_to(_pos(k)) < 45.0):
				continue
			var r := rng.randf_range(3, 10)
			draw_arc(center, r, 0.1, TAU, 9, Color("#5e693c82"), 1.15, true)
			draw_line(center, center + Vector2(0, r+2), Color("#5e693c82"), 1.1, true)
		_line([Vector2(.05,.63),Vector2(.13,.60),Vector2(.29,.64),Vector2(.48,.55),
			Vector2(.59,.59),Vector2(.72,.49),Vector2(.85,.51),Vector2(.96,.43)], Color("#607d87a8"), 8)
		var road: Array = ROAD_SEGMENTS[0] + ROAD_SEGMENTS[1].slice(1) + [Vector2(.76,.19),Vector2(.88,.16)]
		_line(road, Color("#806c48"), 10)
		_line(road, Color("#ddbf8b"), 6)
		_line([VILLAGE,Vector2(.40,.38),POINTS[1],Vector2(.62,.60),Vector2(.74,.57),BARN], Color("#896b40"), 3)
		_building(_pos(VILLAGE), false)
		_building(_pos(BARN), false)
		_building(_pos(POINTS[2]), true)
		var north := _pos(Vector2(.92,.17))
		draw_colored_polygon(PackedVector2Array([north + Vector2(0,-29),north + Vector2(11,7),north,north + Vector2(-11,7)]), INK)
		_word(north - Vector2(0,34), "N", INK, 17)
		if target_found:
			draw_arc(_pos(POINTS[2]), 33, .1, TAU + .22, 38, PENCIL, 3.8, true)
			_word(_pos(POINTS[2]) + Vector2(0,-43), Loc.t("EL PUESTO DE MANDO"), INK, 19)
			_pin(POINTS[0], Loc.t("SALIDA"))
			_pin(POINTS[1], Loc.t("CRUCE"))
		for i in range(1, route.size()):
			var stroke := PackedVector2Array()
			for j in ROAD_SEGMENTS[i-1].size():
				var p: Vector2 = ROAD_SEGMENTS[i-1][j]
				stroke.append(_pos(p) + Vector2(0, [0.0, -2.0, 3.0, 0.0][j]))
			draw_polyline(stroke, PENCIL, 5, true)
		if down and not route.is_empty() and not route_ready():
			draw_line(_pos(route.back()), tip, Color("#a3322490"), 3, true)

	func _pin(p: Vector2, name_text: String) -> void:
		var center := _pos(p)
		draw_circle(center, 11, PENCIL, true, -1, true)
		draw_circle(center, 5, Color("#f2d6a1"), true, -1, true)
		_word(center + Vector2(0,34), name_text)

	func _building(p: Vector2, radio: bool) -> void:
		draw_rect(Rect2(p - Vector2(19,5), Vector2(38,25)), Color("#b68e59"))
		draw_polyline(PackedVector2Array([p+Vector2(-24,-4),p+Vector2(0,-17),p+Vector2(24,-4)]), INK, 3, true)
		draw_rect(Rect2(p - Vector2(18,4), Vector2(36,24)), INK, false, 2)
		if radio:
			draw_line(p + Vector2(6,-14), p + Vector2(6,-32), INK, 2, true)
			draw_line(p + Vector2(-4,-26), p + Vector2(16,-26), INK, 2, true)
