extends Panel
## An informational instrument, never a button. It only renders data supplied by the mission.
signal confirmations_finished
# Do not derive the panel height from an autowrapping label. During a resize
# its temporary width can be nearly zero and produce dozens of wrapped lines.
const PLATE_SIZE := Vector2(416,74)
const CONFIRM_SECONDS := 2.7
const CONFIRM_SOUND := preload("res://assets/audio/objective_cling.wav")
const AMBER := Color("ffba3c")
var _caption := Label.new()
var _goal := Label.new()
var _distance := Label.new()
var _divider := ColorRect.new()
var _arrow := Control.new()
var _sector := -1
var _box := Control.new()
var _cue := AudioStreamPlayer.new()
var _active_goal := ""
var _bearing := Vector2i.ZERO
var _completed: Array[String] = []
var _confirm_left := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101b26ed")
	style.border_color = Color("b18b52")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	add_theme_stylebox_override("panel",style)
	_label(_caption,12,Color("eed49d"))
	_caption.text = Loc.t("OBJETIVO")
	_place(_caption,Rect2(8,5,267,19))
	_box.draw.connect(_draw_box)
	_place(_box,Rect2(8,37,16,16))
	_label(_goal,17,Color("faf5e8"))
	_goal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.max_lines_visible = 2
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(_goal,Rect2(30,23,244,45))
	_divider.color = Color("b18b5280")
	_place(_divider,Rect2(282,8,1,58))
	_arrow.draw.connect(_draw_arrow)
	_place(_arrow,Rect2(292,23,27,27))
	_label(_distance,26,AMBER)
	_distance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_distance,Rect2(324,8,84,58))
	_cue.name = "ObjectiveCling"
	_cue.stream = CONFIRM_SOUND
	_cue.bus = AudioSetup.SFX
	_cue.volume_db = -5.0
	add_child(_cue)

func _place(control: Control, bounds: Rect2) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.clip_contents = true
	control.position = bounds.position
	control.size = bounds.size
	add_child(control)


func _label(label: Label, pixels: int, tint: Color) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",tint)

func update_guidance(goal: String, bearing: Vector2i) -> void:
	_active_goal = goal
	_bearing = bearing
	if not confirming():
		_render_active()


func complete_objective(goal: String) -> void:
	_completed.append(goal)
	if _completed.size() == 1:
		_show_completion()


func confirming() -> bool:
	return not _completed.is_empty()


func advance_confirmation(delta: float) -> void:
	if not confirming():
		return
	_confirm_left -= delta
	if _confirm_left > 0.0:
		return
	_completed.pop_front()
	if confirming():
		_show_completion()
	else:
		_box.queue_redraw()
		_render_active()
		confirmations_finished.emit()


func clear_confirmations() -> void:
	_completed.clear()
	_confirm_left = 0.0
	_cue.stop()
	_box.queue_redraw()
	_render_active()


func _show_completion() -> void:
	_confirm_left = CONFIRM_SECONDS
	_goal.text = _completed.front()
	_goal.add_theme_color_override("font_color",Color("d9e8ae"))
	# No display of the next destination beside the completed objective.
	_set_destination_visible(false)
	_box.queue_redraw()
	_cue.play()


func _render_active() -> void:
	var caption := Loc.t("OBJETIVO")
	if _caption.text != caption:
		_caption.text = caption
	if _goal.text != _active_goal:
		_goal.text = _active_goal
	_goal.add_theme_color_override("font_color",Color("faf5e8"))
	_set_destination_visible(_bearing.x >= 0)
	var distance := "%d m" % _bearing.y if _bearing.x >= 0 else ""
	if _distance.text != distance:
		_distance.text = distance
	if _sector != _bearing.x:
		_sector = _bearing.x
		_arrow.queue_redraw()


func _set_destination_visible(show_direction: bool) -> void:
	var opacity := 1.0 if show_direction else 0.0
	_arrow.modulate.a = opacity
	_distance.modulate.a = opacity
	_divider.visible = show_direction
	_goal.size.x = 244 if show_direction else PLATE_SIZE.x - 42


func _draw_box() -> void:
	var tint := Color("c5dc86") if confirming() else Color("e0c495")
	_box.draw_rect(Rect2(1,1,14,14),tint,false,1.35)
	if confirming():
		_box.draw_polyline(PackedVector2Array([Vector2(3.9,8.2),Vector2(7.0,11.3),Vector2(12.8,4.7)]),tint,2.0,true)


func _draw_arrow() -> void:
	if _sector < 0:
		return
	_arrow.draw_set_transform(_arrow.size * .5, float(_sector) * PI / 4.0, Vector2(.84,.84))
	var points := PackedVector2Array([Vector2(-2.6,13),Vector2(-2.6,-4),Vector2(-11,-4),
		Vector2(0,-15),Vector2(11,-4),Vector2(2.6,-4),Vector2(2.6,13)])
	_arrow.draw_colored_polygon(points,AMBER)
