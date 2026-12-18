extends CanvasLayer
## Plan previo de la misión ficticia sobre la ilustración original del frente.
signal confirmed(plan: Dictionary)

const INK := Color("#372c23")
const PENCIL := Color("#a33224")
const SANS := preload("res://assets/fonts/SpecialElite-Regular.ttf")
var board: Board
var launch: Button
var clear_route: Button
var note: Label
var _closed := false
var mission: Dictionary
var sign_index := 0
var recon_flank := 1
var review_count := -1


func configure(entry: Dictionary, sign_value: int = 0, flank: int = 1, illuminated: int = -1) -> void:
	mission = entry
	sign_index = sign_value
	recon_flank = flank
	review_count = illuminated
	if review_count >= 0:
		process_mode = Node.PROCESS_MODE_ALWAYS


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
	var title := _label(Loc.t(Fronts.NAMES[mission.front]) + "  /  " + Loc.t(mission.title), 28, true)
	page.add_child(title)
	note = _label("", 23)
	note.custom_minimum_size.y = 56
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)
	board = Board.new()
	board.setup(mission, sign_index, recon_flank, review_count)
	board.custom_minimum_size.y = 220
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.changed.connect(_refresh)
	page.add_child(board)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	page.add_child(bar)
	var back := _button(Loc.t("◀ VOLVER").trim_prefix("◀ "))
	back.pressed.connect(_cancel)
	bar.add_child(back)
	clear_route = _button(Loc.t("BORRAR TRAZO"))
	clear_route.pressed.connect(board.clear_route)
	bar.add_child(clear_route)
	launch = _button(Loc.t("▶ COMENZAR").trim_prefix("▶ "))
	launch.pressed.connect(_confirm)
	bar.add_child(launch)
	if review_count >= 0:
		clear_route.hide()
		launch.hide()
		back.text = Loc.t("CONTINUAR")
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
	var ready := board.route_ready()
	launch.disabled = not ready
	clear_route.disabled = board.route.is_empty()
	if review_count >= 0:
		note.text = "%s  %d / 3" % [Loc.t("CARTELES ILUMINADOS"), review_count]
		return
	if ready:
		match board.kind:
			"recon": note.text = Loc.t("Sector marcado. Identifica el mismo símbolo con la óptica.")
			"desert": note.text = Loc.t("Entrada marcada. Ya puedes comenzar.")
			_: note.text = Loc.t("Ruta marcada. Ya puedes comenzar.")
		return
	match board.kind:
		"hq":
			note.text = Loc.t("Traza la ruta desde SALIDA, pasando por el CRUCE, hasta el puesto. También puedes tocar los tres puntos.") if board.target_found else Loc.t("Busca el edificio con antena en el mapa y tócalo para marcar el objetivo.")
		"signs":
			note.text = Loc.t("Marca en orden: cruce, puente y puesto aliado.")
		"desert":
			note.text = Loc.t("Elige por dónde entrar: por la pista o junto al cauce seco.")
		"recon":
			note.text = Loc.t("Último avistamiento: %s. Marca el sector de ese tanque.") % Loc.t(StoryMode.RECON_SIGNS[sign_index])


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
	confirmed.emit(board.result())
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()


class Board extends Control:
	signal changed
	const ART := [preload("res://assets/campaign_art/map_normandy.webp"),
		preload("res://assets/campaign_art/map_africa.webp"), preload("res://assets/campaign_art/map_kursk.webp")]
	const RECON_ART := preload("res://assets/recon_signs.svg")
	const RECON_PINS := [
		[Vector2(.27,.58), Vector2(.51,.68), Vector2(.77,.49)],
		[Vector2(.24,.57), Vector2(.54,.65), Vector2(.82,.43)],
		[Vector2(.19,.35), Vector2(.42,.64), Vector2(.73,.73)],
	]
	const HQ_POINTS := [Vector2(.040,.844), Vector2(.179,.345), Vector2(.453,.074)]
	const HQ_ROAD := [
		[HQ_POINTS[0],Vector2(.071,.782),Vector2(.103,.696),Vector2(.136,.622),Vector2(.138,.575),
			Vector2(.148,.519),Vector2(.155,.463),Vector2(.175,.419),HQ_POINTS[1]],
		[HQ_POINTS[1],Vector2(.190,.258),Vector2(.223,.210),Vector2(.273,.176),Vector2(.312,.118),
			Vector2(.349,.094),Vector2(.404,.084),HQ_POINTS[2]],
	]
	const SIGNS := [Vector2(.45,.72), Vector2(.59,.62), Vector2(.73,.45)]
	const APPROACHES := [Vector2(.44,.55),Vector2(.77,.39)]
	const INK := Color("#392a20")
	const PENCIL := Color("#94281a")
	const PAPER := Color("#f5dfb1")
	var kind := "hq"
	var front := Fronts.Id.KURSK
	var points: Array = HQ_POINTS
	var target_found := false
	var route: Array[int] = []
	var down := false
	var last := Vector2.ZERO
	var tip := Vector2.ZERO
	var mark := 0
	var target_sector := 0
	var illuminated := -1

	func setup(entry: Dictionary, mark_index: int, flank: int, seen: int) -> void:
		kind = entry.plan_map
		front = entry.front
		mark = mark_index
		target_sector = 0 if flank < 0 else 2
		illuminated = seen
		match kind:
			"signs": points = SIGNS
			"desert": points = APPROACHES
			"recon": points = RECON_PINS[front]
		if seen >= 0:
			mouse_filter = Control.MOUSE_FILTER_IGNORE

	func route_ready() -> bool:
		if kind in ["recon", "desert"]:
			return route.size() == 1
		return route.size() == points.size() and (kind != "hq" or target_found)

	func result() -> Dictionary:
		match kind:
			"desert": return {"entry": route[0]}
			"recon": return {"sign": mark, "flank": -1 if target_sector == 0 else 1}
		return {"marked": true}

	func clear_route() -> void:
		route.clear()
		_redraw()

	func _redraw() -> void:
		queue_redraw()
		changed.emit()

	func _gui_input(event: InputEvent) -> void:
		# Godot emula ratón desde toque; no duplicar el gesto con ScreenTouch.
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
			if kind == "hq":
				_try_point(last, tip)
			last = tip

	func _try_point(from: Vector2, to: Vector2) -> void:
		if illuminated >= 0:
			return
		var radius := clampf(_map_rect().size.y * .075, 24.0, 38.0)
		if kind == "desert":
			for i in points.size():
				if to.distance_to(_pos(points[i])) <= radius + 16:
					route.assign([i])
		elif kind == "recon":
			if to.distance_to(_pos(points[target_sector])) <= radius + 12:
				route.assign([target_sector])
		elif kind == "hq" and not target_found:
			if to.distance_to(_pos(points[2])) <= radius:
				target_found = true
		else:
			while route.size() < points.size():
				var next_point := _pos(points[route.size()])
				var nearest := to if from.is_equal_approx(to) else Geometry2D.get_closest_point_to_segment(next_point, from, to)
				if nearest.distance_to(next_point) > radius:
					break
				route.append(route.size())
				from = nearest
		_redraw()

	func _map_rect() -> Rect2:
		var texture: Texture2D = ART[front]
		var fit := size - Vector2(16, 16)
		var fitted := texture.get_size() * minf(fit.x / texture.get_width(), fit.y / texture.get_height())
		return Rect2((size-fitted)*.5, fitted)

	func _pos(p: Vector2) -> Vector2:
		var rect := _map_rect()
		return rect.position + p * rect.size

	func _word(at: Vector2, label: String, height: int = 20) -> void:
		var font := get_theme_default_font()
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
		draw_style_line(font, at - Vector2(width * .5, 0), label, height)

	func draw_style_line(font: Font, point: Vector2, label: String, height: int) -> void:
		draw_string_outline(font, point, label, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 5, PAPER)
		draw_string(font, point, label, HORIZONTAL_ALIGNMENT_LEFT, -1, height, INK)

	func _line(nodes: Array, color: Color, width: float) -> void:
		var line := PackedVector2Array()
		for p: Vector2 in nodes:
			line.append(_pos(p))
		draw_polyline(line, color, width, true)

	func _ring(center: Vector2, radius: float, color: Color) -> void:
		var stroke := PackedVector2Array()
		for i in 41:
			var a := float(i) * .16
			stroke.append(center + Vector2.from_angle(a) * (radius + sin(a * 3.0) * 1.1 + float(i) * .04))
		draw_polyline(stroke, color, 3.6, true)

	func _badge(center: Vector2, caption: String, active: bool) -> void:
		draw_circle(center, 16, PENCIL if active else INK, true, -1, true)
		draw_circle(center, 16, PAPER, false, 2.0, true)
		var font := get_theme_default_font()
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		draw_string(font, center + Vector2(-width * .5, 7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, PAPER)

	func _draw() -> void:
		if size.x < 32 or size.y < 32:
			return
		var rect := _map_rect()
		draw_rect(rect.grow(8), Color("#241b13"))
		draw_rect(rect.grow(4), Color("#bca783"))
		draw_texture_rect(ART[front], rect, false)
		match kind:
			"hq": _draw_hq()
			"signs": _draw_signs()
			"desert": _draw_desert()
			"recon": _draw_recon()

	func _draw_hq() -> void:
		var target := _pos(points[2])
		var mast := PackedVector2Array([target + Vector2(-10,-5),target + Vector2(0,-15),target + Vector2(10,-5)])
		draw_polyline(mast,PAPER,5,true)
		draw_polyline(mast,INK,2,true)
		draw_rect(Rect2(target + Vector2(-8,-5),Vector2(16,12)),PAPER)
		draw_rect(Rect2(target + Vector2(-8,-5),Vector2(16,12)),INK,false,2)
		draw_line(target + Vector2(3,-11),target + Vector2(3,-22),INK,2,true)
		draw_line(target + Vector2(-2,-18),target + Vector2(8,-18),INK,2,true)
		if target_found:
			_ring(target,25,PENCIL)
			var font := get_theme_default_font()
			draw_style_line(font,target + Vector2(36,5),Loc.t("EL PUESTO DE MANDO"),19)
			_badge(_pos(points[0]),"1",not route.is_empty())
			_word(_pos(points[0])+Vector2(24,36),Loc.t("SALIDA"))
			_badge(_pos(points[1]),"2",route.size() > 1)
			_word(_pos(points[1])+Vector2(0,37),Loc.t("CRUCE"))
		for i in range(1,route.size()):
			_line(HQ_ROAD[i-1],PAPER,7)
			_line(HQ_ROAD[i-1],PENCIL,3.8)
		if down and not route.is_empty() and not route_ready():
			draw_line(_pos(points[route.back()]),tip,Color("#94281aac"),3,true)

	func _draw_signs() -> void:
		var current := route.size() if illuminated < 0 else mini(illuminated, 3)
		if route.size() > 1 or illuminated >= 0:
			_line(points.slice(0,route.size()) if illuminated < 0 else points,PENCIL,3.5)
		var names := ["CRUCE","PUENTE","PUESTO ALIADO"]
		for i in points.size():
			var center := _pos(points[i])
			_badge(center,"✓" if illuminated >= 0 and i < current else str(i+1),i < current)
			_word(center + Vector2(0,37),Loc.t(names[i]))

	func _draw_desert() -> void:
		var trails := [
			[points[0],Vector2(.41,.44),Vector2(.40,.35),Vector2(.36,.23)],
			[points[1],Vector2(.72,.49),Vector2(.66,.57),Vector2(.59,.67),Vector2(.52,.70)],
		]
		for i in points.size():
			var selected := i in route
			if selected:
				_line(trails[i],PAPER,7)
				_line(trails[i],PENCIL,4)
			var center := _pos(points[i])
			_badge(center,str(i+1),selected)
			_word(center + Vector2(0,37),Loc.t("CAUCE SECO" if i == 0 else "PISTA"))

	func _draw_recon() -> void:
		for i in points.size():
			var center := _pos(points[i])
			var decoy_order := i if i < target_sector else i-1
			var symbol := mark if i == target_sector else (mark + decoy_order + 1) % 3
			draw_rect(Rect2(center - Vector2(28,21),Vector2(56,42)),Color("#43392c"))
			draw_rect(Rect2(center - Vector2(28,21),Vector2(56,42)),PAPER,false,2)
			draw_texture_rect_region(RECON_ART,Rect2(center-Vector2(22,16),Vector2(44,32)),Rect2(symbol*120,0,120,88))
			if i in route:
				_ring(center,35,PENCIL)
				_word(center+Vector2(0,53),Loc.t("ÚLTIMO AVISTAMIENTO"),18)
