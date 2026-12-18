extends MarginContainer

const Dossier := preload("res://ui/dossier.gd")

const PHOTO := preload("res://assets/dossier/mission_desk.jpg")

const Objectives := preload("res://levels/modes/mission_objectives.gd")

var footer := VBoxContainer.new()
var body := VBoxContainer.new()

# The photograph has Spanish print below the badge. Typeset this area in the
# selected language on both the desk and the field clipboard.
class FormHeader extends Node2D:
	var completed := 0
	var total := 0
	var face := Dossier.font(Dossier.TYPE)

	func _draw() -> void:
		var factor := PHOTO.get_width()/800.0
		draw_set_transform(Vector2.ZERO,0,Vector2(.5,.5))
		var paper := Rect2(Vector2(182,140)*factor,Vector2(145,42)*factor)
		var heading := Rect2(296,146,304,33)
		var count := Rect2(596,96,130,82)
		var rule := Rect2(295,179,428,24)
		for area: Rect2 in [heading,count,rule]:
			draw_texture_rect_region(PHOTO,area,paper)
		draw_line(Vector2(297,195),Vector2(722,195),Color("8e7750"),1.2,true)
		var title := Loc.t("ORDEN DE MISIÓN")
		var title_size := 17
		while title_size > 10 and face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x > 297:
			title_size -= 1
		draw_string(face,Vector2(298,170),title,HORIZONTAL_ALIGNMENT_CENTER,297,title_size,Dossier.INK)
		draw_string(face,Vector2(596,127),Loc.t("OBJETIVOS"),HORIZONTAL_ALIGNMENT_CENTER,130,12,Dossier.FADED)
		draw_string(face,Vector2(596,157),"%d / %d" % [completed,total],HORIZONTAL_ALIGNMENT_CENTER,130,21,Dossier.RED)

func populate(mission: Dictionary, on_desk := false, sign_index := StoryMode.next_recon_sign, mode: StoryMode = null) -> void:
	var column := VBoxContainer.new()
	var rows := Objectives.rows(mission,sign_index,mode)
	var header := FormHeader.new()
	header.total = rows.size()
	for row in rows:
		header.completed += int(row.done)
	if on_desk:
		get_parent().add_child(header)
		header.scale = Vector2.ONE*2
		add_child(column)
	else:
		_attach_photo(column,header)
	_fill(column,mission,on_desk,sign_index,rows,mode)

func _attach_photo(column: VBoxContainer, header: FormHeader) -> void:
	# Trace the original clipboard so the game remains visible around the document.
	var frame := Control.new()
	add_child(frame)
	var outline := PackedVector2Array([Vector2(105,334),Vector2(123,36),Vector2(130,24),Vector2(175,19),Vector2(180,12),Vector2(311,6),Vector2(322,17),Vector2(367,16),Vector2(381,26),Vector2(399,194),Vector2(410,203),Vector2(411,218),Vector2(401,224),Vector2(420,334),Vector2(415,346),Vector2(399,351),Vector2(119,351),Vector2(105,344)])
	var board := Polygon2D.new()
	board.texture = PHOTO
	board.polygon = outline
	var uv := PackedVector2Array()
	for point in outline:
		uv.append(point * PHOTO.get_width() / 800.0)
	board.uv = uv
	frame.add_child(board)
	board.add_child(header)
	board.add_child(column)
	column.position = Vector2(157,105)
	column.size = Vector2(207,222)
	# Lay text out at double resolution before fitting the whole document.
	column.scale = Vector2.ONE * 0.5
	column.size *= 2
	var fit_board := func() -> void:
		var factor := minf(frame.size.x / 315.0,frame.size.y / 345.0)
		board.scale = Vector2.ONE * factor
		board.position = frame.size * 0.5 - Vector2(262.5,178.5) * factor
	frame.resized.connect(fit_board)
	fit_board.call()

func _fill(column: VBoxContainer, mission: Dictionary, on_desk: bool, sign_index: int, rows: Array[Dictionary], mode: StoryMode) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	column.add_child(footer)
	var briefing_key: String = mission["briefing"]
	if mission.get("plan_map") == "recon" and (mode == null or mode.route_plan.has("sign")):
		briefing_key = "Localiza {sign} en el mapa. Desde la torreta, encuentra esa misma marca, centra el carro con al menos 10× y pulsa MARCAR antes de 90 segundos."
	if mission.get("plan_map") == "signs":
		briefing_key = "Ruta: {route}. Ilumina los tres carteles en orden. Las patrullas pasan junto a ellos: apaga los faros después de leer cada cartel. Si un tanque mira hacia ti, puede ver tus faros aunque su foco no te alcance."
	var lines := [Loc.t(Fronts.NAMES[mission["front"]]), Loc.t(mission["title"]), Loc.t(briefing_key).replace("{route}", Loc.t(StoryMode.NightRoute.ROUTE)).replace("{sign}", Loc.t(StoryMode.RECON_SIGNS[sign_index])).replace("{tank}", "T-34" if mission.front == Fronts.Id.KURSK else ("Crusader" if mission.front == Fronts.Id.AFRICA else "Sherman"))]
	if mission.get("type") == "night_route" and mission.front == Fronts.Id.NORMANDY:
		lines[2] += "\n%s  ↑  %d m" % [Loc.t("PUESTO ALIADO"),roundi(StoryMode.NightRoute.NORTH_EXIT_METRES)]
	for n in lines.size():
		var label := Label.new()
		body.add_child(label)
		label.text = lines[n]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override("font", Dossier.font(Dossier.TYPE))
		label.add_theme_font_size_override("font_size", [20,27,23][n] if on_desk else [16,24,21][n])
		label.add_theme_color_override("font_color", Dossier.RED if n == 0 else Dossier.INK)
		if n == 1:
			Dossier.style_heading(label, 31 if on_desk else 28)
			body.add_child(Dossier.heading_rule(16))
			_checklist(rows,on_desk)

class ObjectiveMark extends Control:
	var checked := false
	func _draw() -> void:
		var color := Color("365336") if checked else Dossier.INK
		draw_rect(Rect2(1,5,17,17),color,false,2.0)
		if checked:
			draw_polyline(PackedVector2Array([Vector2(3,13),Vector2(8,18),Vector2(20,4)]),color,3.0,true)

func _checklist(rows: Array[Dictionary], on_desk: bool) -> void:
	var heading := Label.new()
	heading.text = Loc.t("OBJETIVOS")
	Dossier.style_heading(heading,22)
	heading.add_theme_color_override("font_color",Dossier.INK)
	body.add_child(heading)
	var first_pending := true
	for item in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",10)
		body.add_child(line)
		var box := ObjectiveMark.new()
		box.checked = item.done
		box.custom_minimum_size = Vector2(21,24)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(box)
		var done: bool = item.done
		var active := first_pending and not done
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = item.title + ("  "+str(item.progress) if item.progress != "" else "")
		label.add_theme_font_override("font", Dossier.font(Dossier.TYPE))
		label.add_theme_font_size_override("font_size",22 if on_desk else 20)
		label.add_theme_color_override("font_color", Color("365336") if done else (Dossier.RED if active else Dossier.INK))
		line.add_child(label)
		if active:
			first_pending = false
	body.add_child(Dossier.heading_rule(12))

func ink(button: Button) -> Button:
	button.flat = true
	button.custom_minimum_size = Vector2(0,44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", Dossier.font(Dossier.PEN))
	button.add_theme_font_size_override("font_size", 27)
	for state in ["normal","pressed","hover","hover_pressed"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for key in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		button.add_theme_color_override(key,Dossier.RED if key == "font_hover_color" else Dossier.INK)
	button.draw.connect(func():
		var length := minf(button.size.x - 16, button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x + 8)
		var left := (button.size.x-length)*0.5
		var y := button.size.y * 0.5 + 15
		button.draw_polyline(PackedVector2Array([Vector2(left,y+1),Vector2(left+length*0.39,y-1),Vector2(left+length*0.76,y),Vector2(left+length,y-2)]),Dossier.RED,1.8,true))
	return button

func action(text: String, callback: Callable, row: Container) -> Button:
	var button := Button.new()
	button.text = text
	row.add_child(button)
	button.pressed.connect(callback)
	return ink(button)
