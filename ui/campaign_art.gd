extends RefCounted

const TABLE := preload("res://assets/campaign_art/command_table.webp")
const CASE := preload("res://assets/campaign_art/medal_case.webp")
const BOARD := preload("res://assets/campaign_art/noticeboard.webp")
const FRONTS := [preload("res://assets/campaign_art/normandy.webp"), preload("res://assets/campaign_art/africa.webp"), preload("res://assets/campaign_art/kursk.webp")]

static func photo(texture: Texture2D, region: Rect2 = Rect2()) -> TextureRect:
	var result := TextureRect.new()
	if region.has_area():
		var crop := AtlasTexture.new()
		crop.atlas = texture
		crop.region = region
		crop.filter_clip = true
		result.texture = crop
	else:
		result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return result

# Project a photographed paper rectangle from the table plane into menu coordinates.
class MapFolder extends Button:
	var outline := PackedVector2Array()

	func _has_point(point: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(point,outline)

static func front_card(front: int, vehicle: String, action: Callable) -> Button:
	var hit := MapFolder.new()
	hit.flat = true
	for state in ["normal","hover","pressed","focus"]:
		hit.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	hit.accessibility_name = Loc.t(Fronts.NAMES[front]) + " · " + vehicle
	hit.tooltip_text = hit.accessibility_name
	hit.pressed.connect(action)

	# Rasterize once so lettering, the stamp and the photo share the same perspective.
	var canvas := SubViewport.new()
	canvas.disable_3d = true
	canvas.transparent_bg = true
	canvas.size = Vector2i(430,448)
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	hit.add_child(canvas)
	var card := Control.new()
	canvas.add_child(card)
	card.position = Vector2(4,4)
	card.size = Vector2(420,435)

	var width := 426.0
	var height := 295.0
	var far_scale := 0.85
	# All three folders recede towards the same point beyond the far edge of the map.
	var inset := (width * 0.5 + (1-front)*358.0)*(1.0-far_scale)
	hit.outline = PackedVector2Array([Vector2(inset,0),Vector2(inset+width*far_scale,0),Vector2(width,height),Vector2(0,height)])
	hit.size = Vector2(width,height)
	var image := Polygon2D.new()
	image.polygon = hit.outline
	image.uv = PackedVector2Array([Vector2.ZERO,Vector2(430,0),Vector2(430,448),Vector2(0,448)])
	image.texture = canvas.get_texture()
	var project := ShaderMaterial.new()
	project.shader = preload("res://shaders/map_folder.gdshader")
	project.set_shader_parameter("far_scale",far_scale)
	project.set_shader_parameter("top_left",inset/width)
	image.material = project
	hit.add_child(image)
	hit.focus_entered.connect(func(): image.modulate = Color(1.06,1.04,1.0))
	hit.focus_exited.connect(func(): image.modulate = Color.WHITE)
	const D := preload("res://ui/dossier.gd")
	var tab := Panel.new()
	card.add_child(tab)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.size = Vector2(310,46)
	var front_name := RankPanel._label(Loc.t(Fronts.NAMES[front]),26,D.INK,true)
	front_name.add_theme_font_override("font",D.font(D.TYPE))
	tab.add_child(front_name)
	front_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front_name.offset_bottom = -8
	tab.add_theme_stylebox_override("panel",D.box(Color("ccb07e"),3))
	var folder := Panel.new()
	card.add_child(folder)
	folder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	folder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	folder.offset_top = 36
	folder.offset_right = -5
	folder.offset_bottom = -6
	var shell := D.box(Color("b8945f"),5)
	shell.shadow_color = Color("372c2080")
	shell.shadow_size = 3
	shell.shadow_offset = Vector2(1,2)
	folder.add_theme_stylebox_override("panel",shell)
	var sheet := Panel.new()
	folder.add_child(sheet)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,9)
	sheet.add_theme_stylebox_override("panel",D.box(Color("f1e4c9"),2))
	var view := photo(FRONTS[front], Rect2(40,100,784,1394) if front == Fronts.Id.NORMANDY else Rect2())
	sheet.add_child(view)
	view.offset_left = 6
	view.offset_top = 6
	view.offset_right = -6
	view.offset_bottom = -76
	var band := Control.new()
	sheet.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -76
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var names := VBoxContainer.new()
	band.add_child(names)
	names.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.offset_right = -42
	names.add_child(RankPanel._label(vehicle,22,D.FADED,true))
	for label: Label in names.get_children():
		label.add_theme_font_override("font", D.font(D.TYPE))
	var stamp := FieldStamp.new()
	band.add_child(stamp)
	stamp.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	stamp.offset_left = -102
	stamp.offset_right = -50
	stamp.offset_top = -26
	stamp.offset_bottom = 26
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hit

# Leave each brass pin at a fixed scale while extending the paper between pins.
class Noticeboard extends Control:
	func _draw() -> void:
		var k := minf(0.42, size.y / 1000.0)
		var xx := [0,160,397,492,733,864]
		var yy := [55,290,750,850,1225,1455]
		var x := [0.0,160*k,size.x/2-47*k,size.x/2+48*k,size.x-131*k,size.x]
		var y := [0.0,235*k,size.y/2-50*k,size.y/2+50*k,size.y-230*k,size.y]
		for row in 5:
			for col in 5:
				draw_texture_rect_region(BOARD,Rect2(x[col],y[row],x[col+1]-x[col],y[row+1]-y[row]),Rect2(xx[col],yy[row],xx[col+1]-xx[col],yy[row+1]-yy[row]))

class FieldStamp extends Control:
	func _draw() -> void:
		var tint := Color("873f30b8")
		var c := size * 0.5
		draw_arc(c,21,0.12,TAU-0.04,48,tint,2,true)
		draw_arc(c,17,-0.4,TAU-0.45,48,tint,1,true)
		var star := PackedVector2Array()
		for n in 10:
			star.append(c + Vector2.from_angle(n*PI/5 - 1.77) * (13 if n%2 == 0 else 5.6))
		draw_colored_polygon(star,tint)
