extends PanelContainer
## An informational instrument, never a button. It only renders data supplied by the mission.
const AMBER := Color("ffba3c")
var _caption := Label.new()
var _goal := Label.new()
var _distance := Label.new()
var _arrow := Control.new()
var _sector := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101b26ed")
	style.border_color = Color("b18b52")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(9)
	add_theme_stylebox_override("panel",style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",10)
	add_child(row)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",1)
	row.add_child(words)
	_label(_caption,14,Color("eed49d"))
	words.add_child(_caption)
	_caption.text = Loc.t("OBJETIVO")
	_label(_goal,21,Color("faf5e8"))
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_goal)
	var divider := ColorRect.new()
	divider.color = Color("b18b5280")
	divider.custom_minimum_size.x = 1
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(divider)
	_arrow.custom_minimum_size = Vector2(32,32)
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	row.add_child(_arrow)
	_label(_distance,32,AMBER)
	_distance.custom_minimum_size.x = 95
	_distance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_distance)

func _label(label: Label, pixels: int, tint: Color) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",tint)

func update_guidance(goal: String, bearing: Vector2i) -> void:
	var caption := Loc.t("OBJETIVO")
	if _caption.text != caption:
		_caption.text = caption
	if _goal.text != goal:
		_goal.text = goal
	var distance := "%d m" % bearing.y
	if _distance.text != distance:
		_distance.text = distance
	if _sector != bearing.x:
		_sector = bearing.x
		_arrow.queue_redraw()

func _draw_arrow() -> void:
	if _sector < 0:
		return
	_arrow.draw_set_transform(_arrow.size * .5, float(_sector) * PI / 4.0)
	var points := PackedVector2Array([Vector2(-2.6,13),Vector2(-2.6,-4),Vector2(-11,-4),
		Vector2(0,-15),Vector2(11,-4),Vector2(2.6,-4),Vector2(2.6,13)])
	_arrow.draw_colored_polygon(points,AMBER)
