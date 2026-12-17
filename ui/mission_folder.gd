extends MarginContainer

const Dossier := preload("res://ui/dossier.gd")

const PHOTO := preload("res://assets/dossier/mission_desk.jpg")

var footer := VBoxContainer.new()
var body := VBoxContainer.new()

func populate(mission: Dictionary, on_desk := false, sign_index := StoryMode.next_recon_sign) -> void:
	var column := VBoxContainer.new()
	if on_desk:
		add_child(column)
	else:
		_attach_photo(column)
	_fill(column,mission,on_desk,sign_index)

func _attach_photo(column: VBoxContainer) -> void:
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
	fit_board.call_deferred()

func _fill(column: VBoxContainer, mission: Dictionary, on_desk: bool, sign_index: int) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	column.add_child(footer)
	var lines := [Loc.t(Fronts.NAMES[mission["front"]]), Loc.t(mission["title"]), Loc.t(mission["briefing"]).replace("{route}", Loc.t(StoryMode.NightRoute.ROUTE)).replace("{sign}", Loc.t(StoryMode.RECON_SIGNS[sign_index])).replace("{tank}", "T-34" if mission.front == Fronts.Id.KURSK else "Sherman")]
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
