extends RefCounted

const INK := Color("2c2119")
const RED := Color("802e20")
const FADED := Color("67503c")
const PAPER := preload("res://assets/dossier/paper.jpg")
const TYPE := preload("res://assets/fonts/SpecialElite-Regular.ttf")
const BOLD := preload("res://assets/dossier/Merriweather_700Bold.ttf")
const PEN := preload("res://assets/dossier/Caveat_700Bold.ttf")

static func font(face: Font) -> Font:
	var f := FontVariation.new()
	f.base_font = face
	f.fallbacks = [ThemeDB.fallback_font]
	return f

static func style_heading(label: Label, pixels: int = 35) -> void:
	var face := font(TYPE) as FontVariation
	face.variation_embolden = 0.9
	label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size", pixels)


static func heading_rule(height: float = 10.0) -> Control:
	var spacer := CenterContainer.new()
	spacer.custom_minimum_size = Vector2(124, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(124, 1)
	line.color = Color("977649ca")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.add_child(line)
	return spacer


static func sheet(host: Control, top := 14) -> void:
	var paper := TextureRect.new()
	paper.texture = PAPER
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(paper)
	host.move_child(paper, 0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	paper.offset_top = top

static func box(tint: Color, pad := 8) -> StyleBoxFlat:
	var style := RankPanel._box(tint, pad)
	style.set_corner_radius_all(3)
	style.set_border_width_all(1)
	style.border_color = Color("694f36aa")
	return style

static func button(b: Button, active := false, tab := false) -> void:
	b.add_theme_font_override("font", font(BOLD))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for state in ["normal","hover","pressed","disabled","hover_pressed"]:
		var tint := Color("f6dfbd") if active else Color("cda876" if tab else "aa773529")
		if state in ["hover","pressed","hover_pressed"]:
			tint = tint.darkened(0.09 if state == "hover" else 0.18)
		var style := box(tint, 5)
		if tab:
			style.corner_radius_top_left = 18
			style.corner_radius_top_right = 18
			style.border_width_bottom = 0 if active else 3
		b.add_theme_stylebox_override(state,style)
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		b.add_theme_color_override(key, FADED if state == "disabled" else (RED if active else INK))

# Pasadores de tela: los colores siguen las familias de medallas de RankBadge.
class MedalRibbon extends Control:
	var family: int

	func _init(id: int) -> void:
		family = ServiceRecord.ribbon_of(id)
		custom_minimum_size = Vector2(92,46)
		size_flags_vertical = SIZE_SHRINK_CENTER
		tooltip_text = ServiceRecord.title(id)

	func _draw() -> void:
		var silk := Color(["994543","385f88","716149","35615a","674878","864121","255164","59662c","863b39","2e5d3a","b07a2a","7a2e2e"][family])
		draw_rect(Rect2(4,11,86,30),Color("35281566"))
		draw_rect(Rect2(2,8,86,30),silk)
		for x in [9,15,72,78]:
			draw_rect(Rect2(x,8,3,30),Color("e9cf95"))
		for x in range(2,88,2):
			draw_line(Vector2(x,8),Vector2(x,38),Color("1c140d44"))
		for y in range(9,38,3):
			draw_line(Vector2(2,y),Vector2(88,y),Color("ffedcb2e"))
		draw_rect(Rect2(2,8,86,30),Color("402d1caa"),false,1)
