extends PanelContainer
const Paper := preload("res://ui/dossier.gd")
const RED := Color("882d24")

func _init(reason: String, headlamp: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxTexture.new()
	style.texture = Paper.PAPER
	style.modulate_color = Color("ffebce")
	style.set_content_margin_all(11)
	add_theme_stylebox_override("panel",style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",12)
	add_child(row)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(40,38)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(_draw_stamp.bind(mark,headlamp))
	row.add_child(mark)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",3)
	row.add_child(words)
	var caption := _label(Loc.t("CAUSA DE LA DERROTA"),15,RED)
	words.add_child(caption)
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color(RED,.58)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(line)
	var detail := _label(reason,22,Paper.INK)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(detail)

func _label(words: String, pixels: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Paper.font(Paper.TYPE))
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",tint)
	return label

func _draw_stamp(mark: Control, headlamp: bool) -> void:
	var at := mark.size * .5
	if headlamp:
		var lamp := at + Vector2(-9,0)
		mark.draw_arc(lamp,8,0,TAU,32,RED,3,true)
		for y: int in [-1,0,1]:
			mark.draw_line(lamp + Vector2(12,4*y),lamp + Vector2(27,10*y),RED,3,true)
	else:
		mark.draw_arc(at,15,0,TAU,40,RED,2,true)
		mark.draw_line(at + Vector2(0,-8),at + Vector2(0,3),RED,3,true)
		mark.draw_circle(at + Vector2(0,8),1.8,RED)
